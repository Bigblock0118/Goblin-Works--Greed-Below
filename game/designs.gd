extends RefCounted
## Copies of things that were built: the shelf that every save shares, and how one looks before it
## is put down. The rules for copies are in factory/rules/src/stamps.rs.

const World := preload("res://world.gd")
const SHELF := "user://goblinworks_designs.json"
const LOOK_EVERY := 0.1  # Seconds between looks while the player aims about.

var path := SHELF  # Tests use their own.
var look: Dictionary = {}  # As world.look_at_stamp() gives it, or empty.
var _seen: Array = []  # What `look` is of.
var _waiting: Dictionary = {}  # Names saved here that are not on the shelf yet.
var _shelf: Dictionary = {}
var _read := false
var _next_look := 0.0


## Every copy a player can use: this world's, then others from the shelf.
func all(world: World) -> Dictionary:
	return (world.data.blueprints as Dictionary).merged(shelf())


func shelf() -> Dictionary:
	if not _read:
		_read = true
		var file := FileAccess.open(path, FileAccess.READ)
		var found: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
		if found is Dictionary:
			for title: Variant in found:
				if found[title] is Array and not (found[title] as Array).is_empty():
					_shelf[str(title)] = found[title]
	return _shelf


func new_name(world: World) -> String:
	var taken := all(world)
	var number := taken.size() + 1
	while taken.has("design %d" % number):
		number += 1
	return "design %d" % number


## Puts a copy on the shelf as soon as this world has it. A guest's comes back from the host.
func keep(title: String) -> void:
	_waiting[title] = true


## Puts a design from a file on the shelf, and gives its name here. One that is there already
## keeps its place, and a different one of the same name gets a number.
func take_in(title: String, parts: Array, world: World) -> String:
	var taken := all(world)
	var name := title
	var number := 2
	while taken.has(name) and not _alike(taken[name], parts):
		name = "%s %d" % [title, number]
		number += 1
	if not shelf().has(name):
		shelf()[name] = parts.duplicate(true)
		_write_shelf()
	return name


static func _alike(a: Array, b: Array) -> bool:
	return JSON.stringify(JSON.parse_string(JSON.stringify(a)), "", true) == JSON.stringify(JSON.parse_string(JSON.stringify(b)), "", true)


func _write_shelf() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_shelf))


func update(world: World, delta: float) -> void:
	_next_look -= delta
	for title: String in _waiting.keys():
		if world.data.blueprints.has(title):
			_waiting.erase(title)
			shelf()[title] = (world.data.blueprints[title] as Array).duplicate(true)
			_write_shelf()


## Works out how a copy would stand, unless nothing has changed.
func aim(world: World, title: String, at: Vector3, yaw: int, mirror: bool) -> void:
	var now := [title, at, yaw, mirror, world.revision, world.timber_left(), world.data.blueprints.has(title)]
	if now == _seen or _next_look > 0.0:
		return
	_seen = now
	_next_look = LOOK_EVERY
	look = world.look_at_stamp(title, at, yaw, mirror)


func forget() -> void:
	look = {}
	_seen = []


## The part that stands lowest. A copy is aimed with that one, so that it rests on the ground.
static func foot(parts: Array) -> Dictionary:
	var best: Dictionary = parts[0]
	for part: Dictionary in parts:
		if _bottom(part) < _bottom(best) - 0.05:
			best = part
	return best


static func _bottom(part: Dictionary) -> float:
	var half := World.size_of(part) / 2.0
	var turned := World.base_of(part)
	return turned.origin.y - absf(turned.basis.x.y) * half.x - absf(turned.basis.y.y) * half.y - absf(turned.basis.z.y) * half.z


## Where the first part of a copy goes when its lowest part is put at `at`.
static func start(parts: Array, at: Vector3, yaw: int, mirror: bool) -> Vector3:
	var low: Array = foot(parts).p
	return at - Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(-float(low[0]) if mirror else float(low[0]), float(low[1]), float(low[2]))


## What the panel says about where it would go.
func says() -> String:
	if look.is_empty():
		return ""
	if look.problem != "":
		return look.problem
	var drives: int = look.joins.filter(func(join: Array) -> bool: return join[2]).size()
	var feeds: int = look.joins.size() - drives
	var said: Array[String] = []
	if feeds > 0:
		said.append("%d outlet%s" % [feeds, "" if feeds == 1 else "s"])
	if drives > 0:
		said.append("%d drive belt%s" % [drives, "" if drives == 1 else "s"])
	return "Joins %s here" % " and ".join(said) if not said.is_empty() else "Connect it to the rest with L"


## The new links as lines with an arrow in the middle, in world space.
func lines() -> ImmediateMesh:
	return null if look.is_empty() else links(look.joins)


static func links(joins: Array) -> ImmediateMesh:
	if joins.is_empty():
		return null
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for join: Array in joins:
		var from: Vector3 = join[0]
		var to: Vector3 = join[1]
		var along := (to - from).normalized()
		var side := along.cross(Vector3.UP).normalized() if absf(along.y) < 0.99 else Vector3.RIGHT
		var up := side.cross(along)
		# Lines are one pixel wide, so several lie together.
		for off: Vector3 in [Vector3.ZERO, side, -side, up, -up]:
			mesh.surface_add_vertex(from + off * 0.02)
			mesh.surface_add_vertex(to + off * 0.02)
		var tip := from.lerp(to, 0.55)
		for wing: Vector3 in [side, -side, up, -up]:
			mesh.surface_add_vertex(tip)
			mesh.surface_add_vertex(tip - along * 0.25 + wing * 0.14)
	mesh.surface_end()
	return mesh
