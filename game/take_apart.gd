extends RefCounted
## Taking things apart: what the player points at, built parts and whatever runs between them.
## The mode itself is in builder.gd (X).

const World := preload("res://world.gd")
const NEAR := 0.22  # Metres from the middle of a belt that still count as pointing at it.
## What these hold or push goes with the part, and is no belt.
const HOLDERS := ["hinge", "ram", "rail", "hauler", "cart"]


## Everything that runs between two parts: {"from", "to", "what", "a", "b"}.
static func runs(world: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in world.ids():
		var spec := world.part(id)
		if not spec.k in HOLDERS:
			for other: int in [spec.to, spec.get("alt", 0)]:
				if other != 0:
					_add(out, world, id, other, "rope" if spec.k in ["winch", "sheave"] else "pipe" if "water_pipe" in [spec.k, world.part(other).get("k", "")] else "conveyor", 0.3 if spec.k in World.FEEDS else 0.0)
		if spec.from != 0:
			_add(out, world, spec.from, id, "driveshaft" if spec.k == "joint" and world.part(spec.from).get("k", "") == "joint" else "drive belt", 0.0)
		for puller: int in spec.rods:
			_add(out, world, puller, id, "rod", 0.0)
	return out


static func _add(out: Array[Dictionary], world: World, from: int, to: int, what: String, up: float) -> void:
	if world.part(from).is_empty() or world.part(to).is_empty():
		return
	out.append({"from": from, "to": to, "what": what, "a": world.pose(from).origin + Vector3.UP * up, "b": world.pose(to).origin + Vector3.UP * up})


## The run that the crosshair is on, if nothing solid is in front of it, or {}.
static func aimed(world: World, eye: Vector3, way: Vector3, reach: float) -> Dictionary:
	var best := {}
	var least := reach
	for run: Dictionary in runs(world):
		var pair := Geometry3D.get_closest_points_between_segments(eye, eye + way * reach, run.a, run.b)
		var far := eye.distance_to(pair[0])
		if pair[0].distance_to(pair[1]) < NEAR + far * 0.015 and far < least:
			least = far
			best = run
	return best


## The run as a solid bar, to be drawn over the real one.
static func bar(run: Dictionary) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	var along: Vector3 = run.b - run.a
	box.size = Vector3(0.34, 0.34, maxf(along.length(), 0.05))
	node.mesh = box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if along.length() > 0.05:
		var up := Vector3.UP if absf(along.normalized().y) < 0.99 else Vector3.RIGHT
		node.transform = Transform3D(Basis.looking_at(along, up), (run.a + run.b) / 2.0)
	else:
		node.position = run.a
	return node
