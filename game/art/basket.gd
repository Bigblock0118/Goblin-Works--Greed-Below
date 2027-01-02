extends RefCounted
## The basket a porter carries, woven from split oak, with what is in it. Its rim is where the
## goblin's hands go.

const Models := preload("res://art/models.gd")
const Y := Vector3.UP
const TALL := 0.17
const SPOTS := [Vector3(-0.07, 0.05, 0.03), Vector3(0.075, 0.055, -0.03), Vector3(0.0, 0.1, 0.05), Vector3(-0.05, 0.125, -0.045), Vector3(0.05, 0.15, 0.02)]

## Oval, so that it can be held close, and hung so that its rim is between the hands.
const HELD := Transform3D(Vector3(0.76, 0, 0), Vector3(0, 0.76, 0), Vector3(0, 0, 0.6), Vector3(0.01, -0.07, 0.0))

static var _made: Dictionary = {}


## A basket holding `count` of a cargo model, as one mesh.
static func holding(kind: String, count: int) -> Mesh:
	var key := "%s:%d" % [kind, clampi(count, 1, SPOTS.size())]
	if not _made.has(key):
		_made[key] = _pack(kind, clampi(count, 1, SPOTS.size()))
	return _made[key]


static func _pack(kind: String, count: int) -> ArrayMesh:
	var kit := Shapes.new(61)
	_weave(kit)
	var out := ArrayMesh.new()
	_add(out, kit.build(), [HELD])
	var places: Array[Transform3D] = []
	for i in count:
		var turn := Basis(Y, i * 2.4) * Basis(Vector3.RIGHT, 0.25 * sin(i * 1.9))
		places.append(HELD * Transform3D(turn.scaled(Vector3.ONE * 0.62), SPOTS[i]))
	_add(out, Models.cargo(kind), places)
	return out


static func _add(out: ArrayMesh, mesh: Mesh, places: Array[Transform3D]) -> void:
	for surface in mesh.get_surface_count():
		var tool := SurfaceTool.new()
		for place in places:
			tool.append_from(mesh, surface, place)
		tool.set_material(mesh.surface_get_material(surface))
		tool.commit(out)


static func _weave(kit: Shapes) -> void:
	kit.turned(Vector3.ZERO, Y, [Vector2(0, 0), Vector2(0, 0.145), Vector2(0.012, 0.145), Vector2(0.012, 0)], "oak_board", 18)
	# Bands that run in and out between the staves.
	for band in 5:
		var up := 0.022 + band * 0.032
		var wide := 0.148 + band * 0.009
		kit.hoop(Vector3(0, up, 0), Y, wide, 0.026, 0.007, "oak_board" if band % 2 == 0 else "leather", 18)
	for i in 12:
		var out := Basis(Y, i * TAU / 12) * Vector3.RIGHT
		kit.bar(out * 0.156, out * 0.2 + Y * TALL, 0.024, 0.008, out, "oak_planks", 0.002)
	kit.hoop(Vector3(0, TALL, 0), Y, 0.196, 0.024, 0.02, "oak_beam", 20)
	for side: float in [-1.0, 1.0]:
		for turn: float in [-0.25, 0.25]:
			kit.hoop(Vector3(side * 0.196 * cos(turn), TALL, 0.196 * sin(turn)), Basis(Y, -turn * side) * Vector3(0, 0, 1), 0.017, 0.022, 0.008, "rope", 10)
