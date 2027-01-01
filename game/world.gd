extends RefCounted
## The whole game state and every rule that changes it. `data` is what gets saved
## and sent to co-op players; every player action is a command passed to execute().

const Geo := preload("res://geo.gd")

# All numbers here are placeholders to be tuned by playtesting.
const KINDS := {
	"beam": {"size": Vector3(3.0, 0.2, 0.2), "color": Color(0.42, 0.26, 0.12)},
	"deck": {"size": Vector3(2.0, 0.15, 2.0), "color": Color(0.55, 0.36, 0.17)},
	"hinge": {"size": Vector3(0.15, 0.15, 2.0), "color": Color(0.2, 0.2, 0.22)},
	"ram": {"size": Vector3(0.3, 1.0, 0.3), "color": Color(0.75, 0.45, 0.2)},
	"winch": {"size": Vector3(0.6, 0.6, 0.6), "color": Color(0.25, 0.25, 0.3)},
	"wheel": {"size": Vector3(1.5, 1.5, 0.5), "color": Color(0.2, 0.4, 0.6)},
	"miner": {"size": Vector3(1, 1, 1), "color": Color(0.6, 0.2, 0.15)},
	"crusher": {"size": Vector3(1, 1, 1), "color": Color(0.35, 0.35, 0.35)},
	"smelter": {"size": Vector3(1, 1, 1), "color": Color(0.8, 0.35, 0.05)},
	"chest": {"size": Vector3(1, 0.8, 1), "color": Color(0.7, 0.6, 0.15)},
	"bin": {"size": Vector3(0.8, 0.8, 0.8), "color": Color(0.35, 0.22, 0.1)},
}
## Adjustable setting per kind: default, minimum, maximum, step.
const SETTINGS := {
	"winch": [12.0, 0.5, 14.0, 0.5], "ram": [0.88, 0.22, 1.54, 0.11],
	"bin": [4.0, 1.0, 6.0, 1.0], "chest": [30.0, 5.0, 60.0, 5.0],
}
const FEEDS := {"miner": ["crusher", "bin"], "bin": ["crusher"], "crusher": ["smelter"], "smelter": ["chest"]}
const TIMBER := 200
const ORE := 60
const CHARCOAL := 30
const POWER_RANGE := 30.0
const RAM_ARM := 0.88
const SILK_COST := 6
const IRON_COST := 5

var data: Dictionary = fresh()
var revision := 0  # Bumped whenever the build changes.
var save_path := "user://goblinworks.json"
var last_id := 0
var _undo: Array = []
var _redo: Array = []
var _driven: Dictionary = {}  # member id -> driver id
var _driven_revision := -1


static func fresh() -> Dictionary:
	return {"version": 2, "parts": {}, "state": {}, "next": 1, "ore": ORE, "charcoal": CHARCOAL,
			"salvage": 0, "iron": 0, "silk": 0, "stone": 0, "spent": 0, "unlocked": false,
			"power": true, "dug": {}, "filled": {}, "webs": {}, "blueprints": {}}


static func new_state() -> Dictionary:
	return {"in": 0, "out": 0, "t": 0.0, "wait": 0.0, "belt": [], "prog": 0.0, "goal": 0, "cycles": 0, "status": ""}


# ---------------------------------------------------------------- Queries

func part(id: int) -> Dictionary:
	return data.parts.get(str(id), {})


func state(id: int) -> Dictionary:
	return data.state.get(str(id), {})


func ids() -> Array[int]:
	var out: Array[int] = []
	for key: String in data.parts:
		out.append(int(key))
	return out


static func size_of(spec: Dictionary) -> Vector3:
	var size: Vector3 = KINDS[spec.k].size
	if spec.k == "beam":
		size.x = spec.len
	elif spec.k == "deck":
		size = Vector3(spec.len, size.y, spec.wid)
	return size


static func cost_of(spec: Dictionary) -> int:
	if spec.k == "beam":
		return ceili(spec.len / 3.0)
	if spec.k == "deck":
		return ceili(spec.len * spec.wid / 2.0)
	return 0


func timber_left() -> int:
	var used := 0
	for spec: Dictionary in data.parts.values():
		used += cost_of(spec)
	return TIMBER - used


static func base_of(spec: Dictionary) -> Transform3D:
	var tilt := Basis(Vector3.BACK, PI / 2.0) if spec.up else Basis.IDENTITY
	return Transform3D(Basis(Vector3.UP, deg_to_rad(spec.yaw)) * tilt, Vector3(spec.p[0], spec.p[1], spec.p[2]))


## Where a part is right now, including the movement of whatever drives it.
func pose(id: int) -> Transform3D:
	var base := base_of(part(id))
	var driver := driver_of(id)
	return base if driver == 0 else motion(driver, state(driver).prog) * base


func driver_of(id: int) -> int:
	if _driven_revision != revision:
		_driven_revision = revision
		_driven = {}
		for driver in ids():
			var spec := part(driver)
			if spec.k in ["winch", "hinge"] and spec.to != 0 and not part(spec.to).is_empty():
				for member in assembly(spec.to):
					if member != driver:
						_driven[member] = driver
	return _driven.get(id, 0)


## A part's group, or the part plus everything built on top of it.
func assembly(id: int) -> Array[int]:
	var out: Array[int] = []
	var spec := part(id)
	if spec.is_empty():
		return out
	if spec.group != 0:
		for other in ids():
			if part(other).group == spec.group:
				out.append(other)
		return out
	out.append(id)
	var i := 0
	while i < out.size():
		for other in ids():
			if part(other).on == out[i] and not other in out:
				out.append(other)
		i += 1
	return out


func ram_of(hinge: int) -> int:
	for id in ids():
		if part(id).k == "ram" and part(id).to == hinge:
			return id
	return 0


func swing_angle(hinge: int) -> float:
	var ram := ram_of(hinge)
	return 0.0 if ram == 0 else 2.0 * asin(minf(part(ram).set / (2.0 * RAM_ARM), 1.0))


## Movement applied to a driver's members at progress 0..1.
func motion(driver: int, progress: float) -> Transform3D:
	var spec := part(driver)
	if spec.k == "winch":
		return Transform3D(Basis.IDENTITY, Vector3.UP * spec.set * progress)
	var pivot := base_of(spec)
	var axis := pivot.basis.z.normalized()
	# Swing whichever way lifts the load.
	var load_at := base_of(part(spec.to)).origin - pivot.origin
	var sense := 1.0 if axis.cross(load_at).y >= 0.0 else -1.0
	var turn := Basis(axis, sense * swing_angle(driver) * progress)
	return Transform3D(turn, pivot.origin - turn * pivot.origin)


func powered(id: int) -> bool:
	if not data.power:
		return false
	var at := pose(id).origin
	for other in ids():
		if part(other).k == "wheel" and pose(other).origin.distance_to(at) <= POWER_RANGE:
			return true
	return false


func load_of(driver: int) -> int:
	var total := 0
	for id in assembly(part(driver).to):
		var spec := part(id)
		total += maxi(cost_of(spec), 1) + (int(state(id).in) if spec.k == "bin" else 0)
	return total


func capacity_of(winch: int) -> int:
	return 18 if part(winch).silk else 12


func patch_cell_solid(site: String, cell: Vector3i) -> bool:
	var key := "%s:%d,%d,%d" % [site, cell.x, cell.y, cell.z]
	var size: Vector3i = Geo.PATCHES[site].size
	if data.filled.has(key):
		return true
	return cell.y < size.y and not data.dug.has(key)


func terrain_boxes(site: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not Geo.PATCHES.has(site):
		return out
	var patch: Dictionary = Geo.PATCHES[site]
	var size: Vector3i = patch.size
	for x in size.x:
		for y in size.y + 2:
			for z in size.z:
				if patch_cell_solid(site, Vector3i(x, y, z)):
					var at: Vector3 = Geo.origin(site) + patch.origin + Vector3(x + 0.5, y + 0.5, z + 0.5)
					out.append({"xf": Transform3D(Basis.IDENTITY, at), "half": Vector3.ONE * 0.5,
							"color": Color(0.4, 0.28, 0.16), "tag": "cell:%d,%d,%d" % [x, y, z]})
	return out


## Name of whatever a box would collide with, or "" if the space is free.
func blocker(xf: Transform3D, half: Vector3, ignore: Array = []) -> String:
	var site := Geo.site_at(xf.origin)
	for box in Geo.static_boxes(site) + terrain_boxes(site):
		if Geo.overlap(xf, half, box.xf, box.half):
			return box.tag.get_slice(":", 0)
	for id in ids():
		if not id in ignore and Geo.overlap(xf, half, pose(id), size_of(part(id)) / 2.0):
			return part(id).k
	return ""


## How material gets from one machine to another: a short downhill chute, or a powered belt.
func route(from: int, to: int) -> Dictionary:
	var a := pose(from).origin
	var b := pose(to).origin
	if a.distance_to(b) <= 3.0 and b.y <= a.y + 0.2:
		return {"ok": true, "chute": true, "length": a.distance_to(b), "why": ""}
	var bad := {"ok": false, "chute": false, "length": 0.0, "why": "out of reach"}
	if part(from).k == "bin" or part(to).k == "bin":
		return bad
	a += Vector3.UP * 0.5
	b += Vector3.UP * 0.5
	var run := Vector2(b.x - a.x, b.z - a.z).length()
	if a.distance_to(b) > 25.0:
		bad.why = "belt too long (25 m max)"
	elif absf(b.y - a.y) > run + 0.01:
		bad.why = "belt too steep (45 degrees max)"
	else:
		var site := Geo.site_at(a)
		for box in Geo.static_boxes(site) + terrain_boxes(site):
			if box.tag != "ground" and Geo.segment_hits(a, b, box):
				bad.why = "belt blocked by " + box.tag.get_slice(":", 0)
				return bad
		return {"ok": true, "chute": false, "length": a.distance_to(b), "why": ""}
	return bad


## Iron in the whole world, counted in ore units (an ingot is two). Should stay at ORE.
func iron_total() -> int:
	var total: int = data.ore + data.salvage + 2 * (data.iron + data.spent)
	for id in ids():
		total += _iron_in(part(id).k, state(id))
	return total


func _iron_in(kind: String, s: Dictionary) -> int:
	match kind:
		"miner", "crusher", "bin": return s.in + s.out + s.belt.size()
		"smelter": return s.in + 2 * (s.out + s.belt.size())
		"chest": return 2 * s.in
	return 0


# ---------------------------------------------------------------- Commands

## Applies one player command. Returns "" on success, otherwise the reason it was refused.
func execute(c: Dictionary) -> String:
	match c.get("c", ""):
		"place": return _place(c)
		"remove": return _remove(c.ids)
		"link": return _link(c.from, c.to)
		"unlink": return _set_field(c.id, "to", 0)
		"group": return _group(c.ids)
		"ungroup": return _ungroup(c.ids)
		"adjust": return _adjust(c.id, c.dir, c.get("wide", false))
		"toggle": return _toggle(c.id)
		"power":
			data.power = not data.power
		"silk": return _fit_silk(c.id)
		"undo": return _step_history(_undo, _redo, 1, "undo")
		"redo": return _step_history(_redo, _undo, 2, "redo")
		"blueprint": return _save_blueprint(c.name, c.ids)
		"stamp": return _stamp(c.name, c.p, c.yaw)
		"dig": return _dig(c.site, c.cell)
		"fill": return _fill(c.site, c.cell)
		"harvest":
			var key := str(c.web)
			if data.webs.has(key) or c.web < 0 or c.web >= Geo.WEBS:
				return "Already harvested."
			data.webs[key] = true
			data.silk += 1
		"collect":
			if part(c.id).get("k") != "chest":
				return "That is not a chest."
			data.iron += state(c.id).in
			state(c.id).in = 0
		"unlock": return _unlock()
		"reset_test": _reset_test()
		"save": return "" if save_game() else "Save failed."
		"load": return "" if load_game() else "No usable save found."
		_: return "Unknown command."
	return ""


func _spec(c: Dictionary) -> Dictionary:
	var base: Vector3 = KINDS[c.k].size
	var at: Vector3 = c.p
	return {"k": c.k, "p": [at.x, at.y, at.z], "yaw": posmod(int(c.get("yaw", 0)), 360), "up": bool(c.get("up", false)),
			"len": clampf(c.get("len", base.x), 0.5, 8.0), "wid": clampf(c.get("wid", base.z), 0.5, 6.0),
			"group": 0, "on": 0, "to": 0, "set": float(SETTINGS.get(c.k, [0.0])[0]), "silk": false}


## Why a new part cannot go here, or "".
func place_problem(c: Dictionary) -> String:
	if not KINDS.has(c.get("k", "")) or not c.get("p") is Vector3:
		return "Unknown part."
	var spec := _spec(c)
	if cost_of(spec) > timber_left():
		return "Not enough timber."
	var hit := blocker(base_of(spec), size_of(spec) / 2.0)
	return "" if hit == "" else "Blocked by %s." % hit


func _place(c: Dictionary) -> String:
	var problem := place_problem(c)
	if problem != "":
		return problem
	var spec := _spec(c)
	var under := part(int(c.get("on", 0)))
	if not under.is_empty():
		var support := int(c.on)
		var driver := driver_of(support)
		if driver != 0 and state(driver).prog > 0.0:
			return "Return the machine to its start before building on it."
		spec.on = support
		spec.group = under.group
	last_id = data.next
	data.next += 1
	return _commit([[str(last_id), null, spec]])


func _remove(targets: Array) -> String:
	var changes: Array = []
	var gone: Array = []
	for id: int in targets:
		if not part(id).is_empty() and not id in gone:
			gone.append(id)
			changes.append([str(id), part(id), null])
	if gone.is_empty():
		return "Nothing to remove."
	for id in ids():
		var spec := part(id)
		if not id in gone and (spec.to in gone or spec.on in gone):
			var after := spec.duplicate(true)
			if after.to in gone:
				after.to = 0
			if after.on in gone:
				after.on = 0
			changes.append([str(id), spec, after])
	return _commit(changes)


func _link(from: int, to: int) -> String:
	var a := part(from)
	var b := part(to)
	if a.is_empty() or b.is_empty() or from == to:
		return "Link two different parts."
	var here := pose(from).origin
	var there := pose(to).origin
	if a.k == "ram":
		if b.k != "hinge" or here.distance_to(there) > 4.0:
			return "A ram links to a hinge within 4 m."
		if ram_of(to) not in [0, from]:
			return "That hinge already has a ram."
	elif a.k in ["winch", "hinge"]:
		if b.k in ["winch", "hinge", "wheel", "ram"]:
			return "Link it to the deck or beam it should move."
		if a.k == "winch" and Vector2(here.x - there.x, here.z - there.z).length() > 4.0:
			return "The winch is more than 4 m from the load."
		if a.k == "hinge":
			var local := base_of(b).affine_inverse() * here
			var half := size_of(b) / 2.0
			if local.distance_to(local.clamp(-half, half)) > 0.6:
				return "Put the hinge against the edge of what it swings."
		for member in assembly(to):
			if driver_of(member) not in [0, from]:
				return "Something already moves that assembly."
			if member == from:
				return "A driver cannot move itself."
	elif a.k in FEEDS:
		if not b.k in FEEDS[a.k]:
			return "A %s feeds: %s." % [a.k, ", ".join(FEEDS[a.k])]
		if a.k != "bin" and b.k != "bin":
			var path := route(from, to)
			if not path.ok:
				return path.why.capitalize() + "."
	else:
		return "A %s has no output." % a.k
	return _set_field(from, "to", to)


func _set_field(id: int, field: String, value: Variant) -> String:
	var before := part(id)
	if before.is_empty():
		return "Aim at a part first."
	var after := before.duplicate(true)
	after[field] = value
	return _commit([[str(id), before, after]])


func _group(targets: Array) -> String:
	var changes: Array = []
	var group: int = data.next
	for id: int in targets:
		if not part(id).is_empty():
			var after := part(id).duplicate(true)
			after.group = group
			changes.append([str(id), part(id), after])
	if changes.size() < 2:
		return "Select at least two parts (F)."
	data.next += 1
	return _commit(changes)


func _ungroup(targets: Array) -> String:
	var changes: Array = []
	for id: int in targets:
		if part(id).get("group", 0) != 0:
			var after := part(id).duplicate(true)
			after.group = 0
			changes.append([str(id), part(id), after])
	return "Nothing is grouped there." if changes.is_empty() else _commit(changes)


func _adjust(id: int, direction: int, wide: bool) -> String:
	var before := part(id)
	if before.is_empty():
		return "Aim at a part first."
	var after := before.duplicate(true)
	if before.k in SETTINGS:
		var limits: Array = SETTINGS[before.k]
		after.set = snappedf(clampf(before.set + signi(direction) * limits[3], limits[1], limits[2]), 0.01)
		if before.k == "ram" and before.to != 0 and state(before.to).get("prog", 0.0) > 0.0:
			return "Close the hinge before changing the stroke."
	elif before.k == "deck" and wide:
		after.wid = clampf(before.wid + signi(direction) * 0.5, 0.5, 6.0)
	elif before.k in ["beam", "deck"]:
		after.len = clampf(before.len + signi(direction) * 0.5, 0.5, 8.0)
	else:
		return "Nothing to adjust on that."
	if cost_of(after) - cost_of(before) > timber_left():
		return "Not enough timber."
	if size_of(after) != size_of(before):
		var hit := blocker(base_of(after), size_of(after) / 2.0, [id])
		if hit != "":
			return "Blocked by %s." % hit
	return _commit([[str(id), before, after]])


## Refuses edits to anything that is part-way through its movement.
func _busy(changes: Array, column: int) -> bool:
	for change: Array in changes:
		var id := int(change[0])
		var drivers := [driver_of(id), id]
		if change[column] != null:
			drivers.append(change[column].to)
		for driver: int in drivers:
			if part(driver).get("k", "") in ["winch", "hinge"] and state(driver).prog > 0.0:
				return true
	return false


func _commit(changes: Array) -> String:
	if _busy(changes, 2):
		return "Return the machine to its start position before editing it."
	_apply(changes, 2)
	_undo.append(changes.duplicate(true))
	_redo.clear()
	return ""


## column 2 applies a change, column 1 reverses it.
func _apply(changes: Array, column: int) -> void:
	for change: Array in changes:
		var key: String = change[0]
		var spec: Variant = change[column]
		var old: Variant = data.parts.get(key)
		# Whatever a removed or rerouted machine was holding becomes salvage, never duplicated.
		if old != null and (spec == null or spec.to != old.to):
			var s: Dictionary = data.state[key]
			if spec == null:
				data.salvage += _iron_in(old.k, s)
			else:
				data.salvage += s.belt.size() * (2 if old.k == "smelter" else 1)
				s.belt = []
		if spec == null:
			data.parts.erase(key)
			data.state.erase(key)
		else:
			data.parts[key] = spec.duplicate(true)
			if not data.state.has(key):
				data.state[key] = new_state()
	revision += 1


func _step_history(from: Array, to: Array, column: int, word: String) -> String:
	if from.is_empty():
		return "Nothing to %s." % word
	var changes: Array = from.back()
	var cost := 0
	for change: Array in changes:
		var now: Variant = data.parts.get(change[0])
		var then: Variant = change[column]
		cost += (0 if then == null else cost_of(then)) - (0 if now == null else cost_of(now))
	if cost > timber_left():
		return "Not enough timber."
	if _busy(changes, column):
		return "Return the machine to its start position first."
	from.pop_back()
	_apply(changes, column)
	to.append(changes)
	return ""


func _toggle(id: int) -> String:
	var driver := id
	var spec := part(id)
	if spec.is_empty():
		return "Aim at a machine first."
	if spec.k == "ram":
		driver = spec.to
	elif not spec.k in ["winch", "hinge"]:
		driver = driver_of(id)
	if driver == 0 or part(driver).is_empty() or part(driver).to == 0:
		return "That is not linked to a hinge or winch."
	state(driver).goal = 1 - state(driver).goal
	return ""


func _fit_silk(id: int) -> String:
	if part(id).get("k") != "winch":
		return "Aim at a winch."
	if not data.unlocked:
		return "Unlock the silk cable at the grove workbench first."
	return _set_field(id, "silk", true)


func _unlock() -> String:
	if data.unlocked:
		return "Silk cable is already unlocked."
	if data.silk < SILK_COST or data.iron < IRON_COST:
		return "Need %d silk and %d iron ingots." % [SILK_COST, IRON_COST]
	data.silk -= SILK_COST
	data.iron -= IRON_COST
	data.spent += IRON_COST
	data.unlocked = true
	return ""


func _save_blueprint(title: String, targets: Array) -> String:
	var members: Array = []
	for id: int in targets:
		if not part(id).is_empty():
			members.append(id)
	if members.is_empty():
		return "Select or aim at something to copy."
	var anchor := base_of(part(members[0])).origin
	var specs: Array = []
	for id: int in members:
		var spec := part(id).duplicate(true)
		spec.p = [spec.p[0] - anchor.x, spec.p[1] - anchor.y, spec.p[2] - anchor.z]
		# Links inside the blueprint become positions in its list; outside links are dropped.
		spec.to = members.find(spec.to) + 1
		spec.on = members.find(spec.on) + 1
		spec.group = 1 if spec.group != 0 else 0
		spec.silk = false
		specs.append(spec)
	data.blueprints[title] = specs
	return ""


func _stamp(title: String, at: Vector3, yaw: int) -> String:
	if not data.blueprints.has(title):
		return "No blueprint saved yet (K)."
	var specs: Array = data.blueprints[title]
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var first: int = data.next
	var changes: Array = []
	var cost := 0
	for i in specs.size():
		var spec: Dictionary = specs[i].duplicate(true)
		var world_at := at + turn * Vector3(spec.p[0], spec.p[1], spec.p[2])
		spec.p = [world_at.x, world_at.y, world_at.z]
		spec.yaw = posmod(spec.yaw + yaw, 360)
		spec.to = 0 if spec.to == 0 else first + int(spec.to) - 1
		spec.on = 0 if spec.on == 0 else first + int(spec.on) - 1
		spec.group = 0 if spec.group == 0 else first + specs.size()
		cost += cost_of(spec)
		var hit := blocker(base_of(spec), size_of(spec) / 2.0)
		if hit != "":
			return "Blueprint blocked by %s." % hit
		changes.append([str(first + i), null, spec])
	if cost > timber_left():
		return "Not enough timber."
	data.next += specs.size() + 1
	last_id = first
	return _commit(changes)


func _dig(site: String, cell: Vector3i) -> String:
	if not Geo.PATCHES.has(site) or not patch_cell_solid(site, cell):
		return "Nothing to dig there."
	var key := "%s:%d,%d,%d" % [site, cell.x, cell.y, cell.z]
	if not data.filled.erase(key):
		data.dug[key] = true
	data.stone += 1
	revision += 1
	return ""


func _fill(site: String, cell: Vector3i) -> String:
	if not Geo.PATCHES.has(site):
		return "You can only fill inside a dig patch."
	var patch: Dictionary = Geo.PATCHES[site]
	var size: Vector3i = patch.size
	if cell.clamp(Vector3i.ZERO, size + Vector3i(-1, 1, -1)) != cell or patch_cell_solid(site, cell):
		return "You can only fill empty space inside a dig patch."
	if data.stone < 1:
		return "Dig some stone first."
	var at: Vector3 = Geo.origin(site) + patch.origin + Vector3(cell) + Vector3.ONE * 0.5
	for id in ids():
		if Geo.overlap(Transform3D(Basis.IDENTITY, at), Vector3.ONE * 0.5, pose(id), size_of(part(id)) / 2.0):
			return "A part is in the way."
	var key := "%s:%d,%d,%d" % [site, cell.x, cell.y, cell.z]
	if not data.dug.erase(key):
		data.filled[key] = true
	data.stone -= 1
	revision += 1
	return ""


## Restores the quarry test's starting stock without touching the build.
func _reset_test() -> void:
	for id in ids():
		var old := state(id)
		var clean := new_state()
		if part(id).k in ["winch", "hinge"]:
			clean.prog = old.prog
		data.state[str(id)] = clean
	data.ore = ORE
	data.charcoal = CHARCOAL
	data.salvage = 0
	data.iron = 0
	data.spent = 0


# ---------------------------------------------------------------- Simulation

func step(delta: float) -> void:
	var list := ids()
	for id in list:
		match part(id).k:
			"winch", "hinge": _drive(id, delta)
	for id in list:
		_work(id, delta)


func _drive(id: int, delta: float) -> void:
	var spec := part(id)
	var s := state(id)
	if spec.to == 0 or part(spec.to).is_empty():
		s.status = "not linked"
		return
	var members := assembly(spec.to)
	if spec.k == "winch":
		for member in members:
			if part(member).k == "bin":
				var held: int = state(member).in
				if s.prog == 0.0 and (held >= int(part(member).set) or (held > 0 and data.ore == 0)):
					s.goal = 1
				elif s.prog == 1.0 and held == 0:
					s.goal = 0
	if s.prog == float(s.goal):
		s.status = "ready"
		return
	var travel: float = spec.set if spec.k == "winch" else rad_to_deg(swing_angle(id))
	var rate := (2.5 if spec.silk else 1.5) if spec.k == "winch" else 20.0
	if not powered(id):
		s.status = "no power"
	elif spec.k == "hinge" and ram_of(id) == 0:
		s.status = "needs a ram"
	elif spec.k == "winch" and load_of(id) > capacity_of(id):
		s.status = "overloaded %d/%d" % [load_of(id), capacity_of(id)]
	else:
		var next := move_toward(s.prog, float(s.goal), delta * rate / maxf(travel, 0.01))
		var shift := motion(id, next)
		for member in members:
			var hit := blocker(shift * base_of(part(member)), size_of(part(member)) / 2.0, members + [id])
			if hit != "":
				s.status = "jammed by " + hit
				return
		s.prog = next
		s.status = "moving"
		if next == 0.0:
			s.cycles += 1


func _accepts(id: int) -> bool:
	var s := state(id)
	match part(id).k:
		"crusher": return s.in < 8
		"smelter": return s.in < 4
		"chest": return s.in < int(part(id).set)
		"bin":
			var driver := driver_of(id)
			return s.in < int(part(id).set) and (driver == 0 or state(driver).prog == 0.0)
	return false


func _work(id: int, delta: float) -> void:
	var spec := part(id)
	var s := state(id)
	var kind: String = spec.k
	match kind:
		"miner":
			var local := pose(id).origin - Geo.origin("quarry")
			if not Geo.ORE_ZONE.has_point(Vector2(local.x, local.z)) or local.y > 1.5:
				s.status = "no ore here"
			elif not powered(id):
				s.status = "no power"
			elif data.ore == 0:
				s.status = "seam empty"
			elif s.out >= 4:
				s.status = "output full"
			else:
				s.status = "mining"
				s.t += delta
				if s.t >= 5.0:
					s.t = 0.0
					data.ore -= 1
					s.out += 1
		"crusher":
			if not powered(id):
				s.status = "no power"
			elif s.in == 0:
				s.status = "waiting for ore"
			elif s.out >= 2:
				s.status = "output full"
			else:
				s.status = "crushing"
				s.t += delta
				if s.t >= 5.0 - 0.001:
					s.t = 0.0
					s.in -= 1
					s.out += 1
		"smelter":
			if data.charcoal == 0:
				s.status = "out of charcoal"
			elif s.in < 2:
				s.status = "waiting for ore"
			elif s.out >= 2:
				s.status = "output full"
			else:
				s.status = "smelting"
				s.t += delta
				if s.t >= 10.0 - 0.001:
					s.t = 0.0
					s.in -= 2
					s.out += 1
					data.charcoal -= 1
		"chest":
			s.status = "full" if s.in >= int(spec.set) else "%d ingots" % s.in
		"bin":
			s.status = "%d/%d ore" % [s.in, int(spec.set)]
	if kind in FEEDS:
		_feed(id, delta)


func _feed(id: int, delta: float) -> void:
	var spec := part(id)
	var s := state(id)
	var to: int = spec.to
	if to == 0 or part(to).is_empty():
		return
	var stock := "in" if spec.k == "bin" else "out"
	var path := route(id, to)
	if not path.ok:
		# A bin is only expected to reach its outlet at the top of the lift.
		if spec.k != "bin":
			s.status = path.why
		return
	if spec.k == "bin":
		var driver := driver_of(id)
		if driver != 0 and state(driver).prog < 1.0:
			return
	if path.chute and s.belt.is_empty():
		s.wait += delta
		if s.wait >= 0.25 and s[stock] > 0 and _accepts(to):
			s.wait = 0.0
			s[stock] -= 1
			state(to).in += 1
		return
	if not powered(id):
		s.status = "belt has no power"
		return
	var ahead: float = path.length + 1.0
	for i in s.belt.size():
		s.belt[i] = minf(s.belt[i] + delta, minf(path.length, ahead - 1.0))
		ahead = s.belt[i]
	if not s.belt.is_empty() and s.belt[0] >= path.length and _accepts(to):
		s.belt.pop_front()
		state(to).in += 1
	if s[stock] > 0 and (s.belt.is_empty() or s.belt.back() >= 1.0):
		s[stock] -= 1
		s.belt.append(0.0)


# ---------------------------------------------------------------- Saving

func save_game() -> bool:
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t", false, true))
	file.close()
	return DirAccess.rename_absolute(save_path + ".tmp", save_path) == OK


## A missing or damaged save changes nothing.
func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK:
		return false
	var loaded: Variant = _typed(json.data, fresh())
	if loaded == null or loaded.version != 2:
		return false
	var template := _spec({"k": "deck", "p": Vector3.ZERO})
	for key: String in loaded.parts:
		var spec: Variant = _typed(loaded.parts[key], template)
		if spec == null or not KINDS.has(spec.k) or spec.p.size() != 3:
			return false
		var s: Variant = _typed(loaded.state.get(key), new_state())
		if s == null:
			return false
		loaded.parts[key] = spec
		loaded.state[key] = s
	for title: String in loaded.blueprints:
		var specs: Variant = loaded.blueprints[title]
		if not specs is Array:
			return false
		for i in specs.size():
			specs[i] = _typed(specs[i], template)
			if specs[i] == null or not KINDS.has(specs[i].k):
				return false
	data = loaded
	_undo.clear()
	_redo.clear()
	revision += 1
	return true


## JSON turns every number into a float. Restores the template's types, or returns null.
static func _typed(value: Variant, template: Dictionary) -> Variant:
	if not value is Dictionary:
		return null
	var out := {}
	for key: String in template:
		if not value.has(key):
			return null
		var want := typeof(template[key])
		var got: Variant = value[key]
		if want == TYPE_INT and got is float:
			out[key] = int(got)
		elif typeof(got) == want:
			out[key] = got
		else:
			return null
	return out
