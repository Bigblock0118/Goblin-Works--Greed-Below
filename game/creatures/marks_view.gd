extends Node3D
## What creatures leave behind on things players built: silk over machines, and oak knocked loose.

const World := preload("res://world.gd")
const Habits := preload("res://creatures/habits.gd")

const SPOKES := 13

static var _silk: StandardMaterial3D

var _webs: Dictionary = {}  # Machine id -> its silk
var _loose: Dictionary = {}  # Part id -> [its node, where its children were]


## `bodies` are the nodes that show parts, by id.
func show_marks(world: World, webbed: Array, bodies: Dictionary) -> void:
	for id: int in webbed:
		if not _webs.has(id) and not world.part(id).is_empty():
			var web := MeshInstance3D.new()
			web.mesh = cocoon(World.size_of(world.part(id)) + Vector3.ONE * 0.12, id)
			web.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(web)
			_webs[id] = web
	for id: int in _webs.keys():
		if id in webbed and not world.part(id).is_empty():
			_webs[id].transform = world.pose(id)
		else:
			_webs[id].queue_free()
			_webs.erase(id)
	var loose: Array = world.data.get("jammed", [])
	for id: int in loose:
		if bodies.has(id) and (not _loose.has(id) or _loose[id][0] != bodies[id]) and world.part(id).get("k", "") in Habits.OAK:
			_knock(world, id, bodies[id])
	for id: int in _loose.keys():
		if id in loose and bodies.has(id):
			continue
		var held: Array = _loose[id]
		if is_instance_valid(held[0]):
			for child: Node3D in held[1]:
				if is_instance_valid(child):
					child.transform = held[1][child]
		_loose.erase(id)


## Lays a standing part on the floor, and leaves a lying one askew. Its solid shape goes with it.
func _knock(world: World, id: int, body: Node3D) -> void:
	var pose: Transform3D = body.global_transform
	var size: Vector3 = World.size_of(world.part(id))
	var half := Vector3.ZERO  # How far it reaches along each axis of the world.
	for axis in 3:
		half += (pose.basis[axis].normalized() * size[axis] * 0.5).abs()
	var thin := Vector3.RIGHT if half.x < half.z else Vector3.BACK
	var falls := half.y > maxf(0.5, minf(half.x, half.z) * 1.5)
	var side := Vector3.UP.cross(thin)
	var pivot := pose.origin + Vector3.DOWN * half.y + thin * half.dot(thin)
	if not falls:
		pivot = pose.origin
	var turn := Basis(side, 1.5 if falls else 0.16)
	var move := Transform3D(turn, pivot - turn * pivot)
	var were := {}
	for child in body.get_children():
		if child is Node3D and not child is SignalArm:
			were[child] = child.transform
			child.transform = pose.affine_inverse() * move * pose * child.transform
	_loose[id] = [body, were]


## A cobweb over each side of a box but the bottom one, joined round its edges.
static func cocoon(size: Vector3, salt: int) -> ArrayMesh:
	var chance := RandomNumberGenerator.new()
	chance.seed = salt * 7919
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size * 0.5
	for side: Vector3 in [Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var across := Vector3.RIGHT if absf(side.x) < 0.5 else Vector3.BACK
		var along := side.cross(across)
		var out := side * half.dot(side.abs())
		var wide := half.dot(across.abs())
		var high := half.dot(along.abs())
		var hub := out + across * wide * chance.randf_range(-0.4, 0.4) + along * high * chance.randf_range(-0.3, 0.3)
		var ends: Array[Vector3] = []
		for i in SPOKES:
			var turn := TAU * (i + chance.randf_range(-0.25, 0.25)) / SPOKES
			var to := Vector2(cos(turn), sin(turn))
			to /= maxf(absf(to.x), absf(to.y))  # Out to the edge.
			ends.append(out * 0.97 + across * to.x * wide + along * to.y * high)
			_strand(tool, hub, ends[i], 0.007)
		var ring := 0.12
		while ring < 1.0:
			var last := Vector3.INF
			for i in SPOKES + 1:
				var at := hub.lerp(ends[i % SPOKES], minf(ring + (i % 3) * 0.012, 1.0))
				if last != Vector3.INF and chance.randf() < 0.92:  # A few are torn.
					var sag := (last + at) * 0.5
					sag = sag.lerp(hub, 0.07)
					_strand(tool, last, sag, 0.0045)
					_strand(tool, sag, at, 0.0045)
				last = at
			ring += 0.13
	tool.generate_normals()
	if _silk == null:
		_silk = StandardMaterial3D.new()
		_silk.albedo_color = Color(0.86, 0.85, 0.79, 0.85)
		_silk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_silk.cull_mode = BaseMaterial3D.CULL_DISABLED
		_silk.roughness = 0.6
	tool.set_material(_silk)
	return tool.commit()


static func _strand(tool: SurfaceTool, from: Vector3, to: Vector3, wide: float) -> void:
	var way := (to - from).normalized()
	var across := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	for side: Vector3 in [across, way.cross(across)]:
		var off := side * wide * 0.5
		for at: Vector3 in [from - off, from + off, to + off, from - off, to + off, to - off]:
			tool.add_vertex(at)
