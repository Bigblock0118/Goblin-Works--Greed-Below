class_name Horizon
## What is seen beyond the land that can be walked: snow peaks past the valley walls and pine
## forest on their slopes. Only for looks, with nothing to bump into. World metres.

const MIDDLE := Vector3(256, 0, 0)  # About the middle of the valley.

static var _peaks: ArrayMesh
static var _forest: MultiMesh


## The mountains shine without the fog that dims everything else at night, so they are told.
static func set_daylight(day: float) -> void:
	if _peaks != null:
		(_peaks.surface_get_material(0) as ShaderMaterial).set_shader_parameter("daylight", day)


## `land` is the coarse surface of the whole valley, which says where the slopes are.
static func make(land: ArrayMesh) -> Node3D:
	var node := Node3D.new()
	node.name = "Horizon"
	if _peaks == null:
		_peaks = _mountains()
		_forest = _woods(land)
	var peaks := MeshInstance3D.new()
	peaks.mesh = _peaks
	peaks.position = MIDDLE
	peaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(peaks)
	var woods := MultiMeshInstance3D.new()
	woods.multimesh = _forest
	woods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(woods)
	return node


## Two ranges, one behind the other, each a ring of rock with ridges and gullies.
static func _mountains() -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 29
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 5
	noise.frequency = 0.0022
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 360
	var up := 14
	var first := 0
	for ring: Array in [[900.0, 370.0, 260.0], [1350.0, 640.0, 360.0]]:  # Foot radius, height, depth.
		for i in around + 1:
			var turn := TAU * (i % around) / around
			var way := Vector3(cos(turn), 0, sin(turn))
			var along: Vector3 = way * float(ring[0])
			var peak: float = ring[1] * clampf(0.78 + noise.get_noise_2d(along.x, along.z) * 0.45, 0.55, 1.05)
			for j in up + 1:
				var f := float(j) / up
				var at: Vector3 = way * (float(ring[0]) + f * float(ring[2]))
				var rough := noise.get_noise_2d(at.x * 3.1 + 500.0, at.z * 3.1)
				var tall := peak * pow(f, 1.1) * (1.0 + rough * 0.35 * sin(f * PI * 0.9))
				tool.set_color(Color(tall / 640.0, rough * 0.5 + 0.5, 0.0))
				tool.add_vertex(at + way * rough * 45.0 + Vector3.UP * (tall - 10.0))
		for i in around:
			for j in up:
				var a := first + i * (up + 1) + j
				var b := a + up + 1
				for index: int in [a, b, a + 1, a + 1, b, b + 1]:
					tool.add_index(index)
		first += (around + 1) * (up + 1)
	tool.generate_normals()
	var mesh := tool.commit()
	var look := ShaderMaterial.new()
	look.shader = load("res://art/mountain.gdshader")
	look.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
	mesh.surface_set_material(0, look)
	return mesh


## Small plain pines on the high slopes, where nobody gets close enough to see how plain.
static func _woods(land: ArrayMesh) -> MultiMesh:
	var arrays := land.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var luck := RandomNumberGenerator.new()
	luck.seed = 53
	var spots: Array[Transform3D] = []
	for i in points.size():
		var at := points[i]
		# Stands of trees with bare rock between them.
		var stand := sin(at.x * 0.043 + sin(at.z * 0.031) * 2.0) + sin(at.z * 0.057 - at.x * 0.019)
		if at.y < 24.0 or normals[i].y < 0.3 or stand < -0.3 or luck.randf() > 0.3:
			continue
		var size := luck.randf_range(0.65, 1.35)
		var shift := Vector3(luck.randf_range(-1.5, 1.5), -0.8, luck.randf_range(-1.5, 1.5))
		spots.append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3.ONE * size), at + shift))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _far_pine()
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	return many


static func _far_pine() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier: Array in [[1.0, 2.1, 3.6], [2.8, 1.6, 3.2], [4.6, 1.05, 3.0]]:  # Base, radius, height.
		for i in 7:
			var a := TAU * i / 7.0
			var b := TAU * (i + 1) / 7.0
			var low := float(tier[0]) + (0.35 if i % 2 == 0 else 0.0)
			for corner: Vector3 in [Vector3(cos(a) * tier[1], low, sin(a) * tier[1]), Vector3(0, float(tier[0]) + float(tier[2]), 0), Vector3(cos(b) * tier[1], low, sin(b) * tier[1])]:
				tool.add_vertex(corner)
	tool.generate_normals()
	var mesh := tool.commit()
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.085, 0.12, 0.085)
	look.roughness = 1.0
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, look)
	return mesh
