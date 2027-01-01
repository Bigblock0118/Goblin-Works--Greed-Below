extends Node3D
## First-person tools: aim, preview, and turn key presses into world commands.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")

const REACH := 10.0
const GRID := 0.25
const TURN := 15
const DIG_EVERY := 0.25  # Seconds between scoops while X is held.
const PART_KEYS := {KEY_1: "beam", KEY_2: "deck", KEY_3: "hinge", KEY_4: "ram", KEY_5: "winch",
		KEY_6: "wheel", KEY_7: "miner", KEY_8: "crusher", KEY_9: "smelter", KEY_0: "chest", KEY_B: "bin"}
const HELP := """1 beam  2 deck  3 hinge  4 ram  5 winch  6 waterwheel  7 miner  8 crusher  9 smelter  0 chest  B bin
Left place  Right remove  Wheel/R turn  V upright  G snap  [ ] length or setting  ; ' deck width
L link (source, then target)  O unlink  T run/reverse  P power  I fit silk cable
F select  N group  U ungroup  K copy to blueprint  J stamp  H next blueprint  Ctrl+Z/Y undo/redo
E harvest / collect / unlock   F1 yard  F2 quarry  F3 grove
X dig (hold)   C fill   M level to your feet   Q ramp (start, then end)   , . digging size
F4 reset quarry test  F6 build example here  F5 save  F9 load  WASD Space  Esc mouse  Tab help"""

var world: World
var player: CharacterBody3D
var send: Callable  # Sends a command to the world (or to the co-op host).

var kind := "deck"
var yaw := 0
var upright := false
var snap := true
var length := 2.0
var width := 2.0
var candidate: Dictionary = {}
var problem := ""
var aimed_id := 0
var aimed_tag := ""
var hit_point := Vector3.ZERO
var hit_normal := Vector3.UP
var selected: Array = []
var link_from := 0
var blueprint := ""
var message := ""
var dig_size := 1.25  # Radius in metres.
var ramp_from := Vector3.INF
var show_help := true

var _ghosts := Node3D.new()
var _next_dig := 0.0
var _hud := Label.new()
var _good := StandardMaterial3D.new()
var _bad := StandardMaterial3D.new()
var _mark := StandardMaterial3D.new()


func _ready() -> void:
	for pair: Array in [[_good, Color(0.3, 1.0, 0.4, 0.35)], [_bad, Color(1.0, 0.25, 0.2, 0.35)], [_mark, Color(1.0, 0.9, 0.2, 0.3)]]:
		pair[0].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pair[0].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pair[0].albedo_color = pair[1]
	add_child(_ghosts)
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud.position = Vector2(12, 12)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.add_theme_constant_override("outline_size", 5)
	layer.add_child(_hud)
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	layer.add_child(crosshair)


func _ghost(xf: Transform3D, spec: Dictionary, look: Material, grow := 1.0) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = Models.part(spec.k, World.size_of(spec))
	mesh.material_override = look
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.transform = xf.scaled_local(Vector3.ONE * grow)
	_ghosts.add_child(mesh)


func aim() -> void:
	candidate = {}
	aimed_id = 0
	aimed_tag = ""
	problem = "Nothing in reach."
	var camera: Camera3D = player.camera
	var from := camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH)
	ray.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	aimed_id = hit.collider.get_meta("part_id", 0)
	aimed_tag = hit.collider.get_meta("tag", "")
	hit_point = hit.position
	hit_normal = hit.normal
	var command := {"c": "place", "k": kind, "p": Vector3.ZERO, "yaw": yaw, "up": upright, "len": length, "wid": width, "on": aimed_id}
	var spec := {"k": kind, "len": length, "wid": width, "p": [0, 0, 0], "yaw": yaw, "up": upright}
	var size := World.size_of(spec)
	var turned := World.base_of(spec).basis
	# Push the part out along the surface so that it rests flush against it.
	var extent := (absf(hit_normal.dot(turned.x)) * size.x + absf(hit_normal.dot(turned.y)) * size.y
			+ absf(hit_normal.dot(turned.z)) * size.z) / 2.0
	var at := hit_point + hit_normal * extent
	if snap:
		# Line up with the part being built on. Parts are rarely on the world's own grid.
		var centre := world.pose(aimed_id).origin if aimed_id != 0 else Vector3.ZERO
		for axis in 3:
			if absf(hit_normal[axis]) < 0.5:
				at[axis] = centre[axis] + snappedf(at[axis] - centre[axis], GRID)
	command.p = at
	candidate = command
	problem = world.place_problem(command)
	var body := Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 0.65)
	if problem == "" and Geo.overlap(Transform3D(turned, at), size / 2.0, body, Vector3(0.3, 0.65, 0.3)):
		problem = "You are standing there."


func try_place() -> void:
	aim()
	if problem != "":
		message = problem
		return
	message = send.call(candidate)


func _targets() -> Array:
	if not selected.is_empty():
		return selected.duplicate()
	return Array(world.assembly(aimed_id))


func _do(command: Dictionary, done := "") -> void:
	var result: String = send.call(command)
	message = result if result != "" else done


func _on_land() -> bool:
	if aimed_tag != "land":
		message = "Aim at the ground."
	return aimed_tag == "land"


## Worn ground lies a little below the level it was made at.
func _floor_height() -> float:
	return snappedf(player.global_position.y, 0.5)


func _dig() -> void:
	if _on_land():
		_next_dig = DIG_EVERY
		_do({"c": "dig", "p": hit_point, "size": dig_size})


func _draw_preview() -> void:
	for child in _ghosts.get_children():
		_ghosts.remove_child(child)
		child.queue_free()
	if not candidate.is_empty():
		var spec := {"k": kind, "len": length, "wid": width, "p": [candidate.p.x, candidate.p.y, candidate.p.z], "yaw": yaw, "up": upright}
		_ghost(World.base_of(spec), spec, _good if problem == "" else _bad)
	for id: int in selected:
		if not world.part(id).is_empty():
			_ghost(world.pose(id), world.part(id), _mark, 1.05)
	# Travel preview: where an aimed hinge or winch would carry its load.
	var driver := aimed_id
	var spec := world.part(aimed_id)
	if spec.get("k") == "ram":
		driver = spec.to
	if world.part(driver).get("k", "") in ["hinge", "winch"] and world.part(driver).to != 0:
		var shift := world.motion(driver, 1.0)
		for member in world.assembly(world.part(driver).to):
			var xf := shift * World.base_of(world.part(member))
			var size := World.size_of(world.part(member))
			var clear := world.blocker(xf, size / 2.0, world.assembly(world.part(driver).to) + [driver]) == ""
			_ghost(xf, world.part(member), _mark if clear else _bad)


func _physics_process(delta: float) -> void:
	selected = selected.filter(func(id: int) -> bool: return not world.part(id).is_empty())
	aim()
	_draw_preview()
	_next_dig -= delta
	if _next_dig <= 0.0 and Input.is_physical_key_pressed(KEY_X) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_dig()
	var d := world.stock()
	var lines: Array[String] = [
		"Timber %d   Stone %.1f m³   Silk %d   Iron ingots %d   |   Seam %d   Charcoal %d   Power %s" % [
				world.timber_left(), d.stone / 1000.0, d.silk, d.iron, d.ore, d.charcoal, "on" if d.power else "OFF"],
		"Holding %s   angle %d   %s   snap %s   size %.1f x %.1f" % [
				kind, yaw, "upright" if upright else "flat", "on" if snap else "off", length, width],
		"Next unlock: silk cable (silk %d/%d, iron %d/%d)" % [d.silk, World.SILK_COST, d.iron, World.IRON_COST]
				if not d.unlocked else "Silk cable unlocked: aim at a winch and press I (faster, lifts more).",
	]
	var spec := world.part(aimed_id)
	if not spec.is_empty():
		var info := "Aiming at %s #%d  %s" % [spec.k, aimed_id, world.state(aimed_id).status]
		if spec.k in World.SETTINGS:
			info += "   setting %.2f" % spec.set
		if spec.to != 0:
			info += "   -> %s #%d" % [world.part(spec.to).get("k", "?"), spec.to]
		lines.append(info)
	if link_from != 0:
		lines.append("Linking from #%d: aim at the target and press L." % link_from)
	if show_help:
		lines.append(HELP)
	lines.append(message if message != "" else problem)
	_hud.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		match button.button_index:
			MOUSE_BUTTON_LEFT: try_place()
			MOUSE_BUTTON_RIGHT:
				aim()
				_do({"c": "remove", "ids": selected.duplicate() if aimed_id in selected else [aimed_id]})
			MOUSE_BUTTON_WHEEL_UP: yaw = posmod(yaw + TURN, 360)
			MOUSE_BUTTON_WHEEL_DOWN: yaw = posmod(yaw - TURN, 360)
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		press(key.physical_keycode, key.ctrl_pressed)


func press(code: Key, ctrl := false) -> void:
	aim()
	message = ""
	if code in PART_KEYS:
		kind = PART_KEYS[code]
		var size: Vector3 = World.KINDS[kind].size
		length = size.x
		width = size.z
		return
	match code:
		KEY_R: yaw = posmod(yaw + TURN, 360)
		KEY_V: upright = not upright
		KEY_G: snap = not snap
		KEY_TAB: show_help = not show_help
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_SEMICOLON, KEY_APOSTROPHE:
			var direction := -1 if code in [KEY_BRACKETLEFT, KEY_SEMICOLON] else 1
			var wide := code in [KEY_SEMICOLON, KEY_APOSTROPHE]
			if aimed_id != 0:
				_do({"c": "adjust", "id": aimed_id, "dir": direction, "wide": wide})
			elif wide:
				width = clampf(width + direction * 0.5, 0.5, 6.0)
			else:
				length = clampf(length + direction * 0.5, 0.5, 8.0)
		KEY_L:
			if link_from == 0:
				link_from = aimed_id
			elif aimed_id == 0:
				message = "No part there. Still linking: aim at the first part and press L to cancel."
			elif aimed_id == link_from:
				link_from = 0
				message = "Link cancelled."
			else:
				_do({"c": "link", "from": link_from, "to": aimed_id}, "Linked.")
				link_from = 0
		KEY_O: _do({"c": "unlink", "id": aimed_id}, "Unlinked.")
		KEY_T: _do({"c": "toggle", "id": aimed_id})
		KEY_P: _do({"c": "power"})
		KEY_I: _do({"c": "silk", "id": aimed_id}, "Silk cable fitted.")
		KEY_F:
			if aimed_id in selected:
				selected.erase(aimed_id)
			elif aimed_id != 0:
				selected.append(aimed_id)
		KEY_N:
			_do({"c": "group", "ids": selected.duplicate()}, "Grouped.")
			selected.clear()
		KEY_U: _do({"c": "ungroup", "ids": _targets()}, "Ungrouped.")
		KEY_K:
			blueprint = "design %d" % (world.data.blueprints.size() + 1)
			_do({"c": "blueprint", "name": blueprint, "ids": _targets()}, "Saved " + blueprint + ".")
			selected.clear()
		KEY_H:
			var titles: Array = world.data.blueprints.keys()
			if not titles.is_empty():
				blueprint = titles[(titles.find(blueprint) + 1) % titles.size()]
				message = "Blueprint: " + blueprint
		KEY_J:
			if not candidate.is_empty():
				# The first copied part lands where the ghost is.
				_do({"c": "stamp", "name": blueprint, "p": candidate.p, "yaw": yaw}, "Stamped.")
		KEY_Z:
			if ctrl:
				_do({"c": "undo"})
		KEY_Y:
			if ctrl:
				_do({"c": "redo"})
		KEY_E:
			if aimed_tag.begins_with("web:"):
				_do({"c": "harvest", "web": int(aimed_tag.get_slice(":", 1))}, "Silk gathered.")
			elif aimed_tag == "bench":
				_do({"c": "unlock"}, "Silk cable unlocked!")
			else:
				_do({"c": "collect", "id": aimed_id}, "Collected.")
		KEY_X: _dig()
		KEY_C:
			if _on_land():
				_do({"c": "fill", "p": hit_point, "size": dig_size})
		KEY_M:
			if _on_land():
				# At the height you stand on, so it also cuts a level way into a slope.
				_do({"c": "level", "p": Vector3(hit_point.x, _floor_height(), hit_point.z), "size": dig_size}, "Leveled.")
		KEY_Q:
			if not _on_land():
				pass
			elif ramp_from == Vector3.INF:
				ramp_from = hit_point
				message = "Ramp starts here. Aim at its other end and press Q."
			else:
				_do({"c": "grade", "from": ramp_from, "to": hit_point, "size": dig_size * 1.5}, "Ramp made.")
				ramp_from = Vector3.INF
		KEY_COMMA, KEY_PERIOD:
			dig_size = clampf(dig_size + (-0.25 if code == KEY_COMMA else 0.25), 0.5, 2.5)
			message = "Digging %.1f m wide." % (dig_size * 2.0)
		KEY_F1, KEY_F2, KEY_F3:
			player.position = Geo.SPAWNS[code - KEY_F1]
			player.velocity = Vector3.ZERO
		KEY_F4: _do({"c": "reset_test"}, "Quarry test stock reset.")
		KEY_F5: _do({"c": "save"}, "Saved.")
		KEY_F9: _do({"c": "load"}, "Loaded.")
		KEY_F6: _do({"c": "example", "site": Geo.site_at(player.position)}, "Example built.")
