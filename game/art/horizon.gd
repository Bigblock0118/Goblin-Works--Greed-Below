class_name Horizon
## What is seen beyond the land that can be walked: snow peaks past the valley walls and pine
## forest on their slopes. Only for looks, with nothing to bump into. World metres.

const MIDDLE := Vector3(256, 0, 0)  # About the middle of the valley.

static var _peaks: ArrayMesh
static var _forest: MultiMesh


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


## Wooded foothills behind the valley's walls, then one range of snow peaks behind another.
static func _mountains() -> ArrayMesh:
	var ridges := FastNoiseLite.new()
	ridges.seed = 29
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves = 6
	ridges.fractal_gain = 0.46
	ridges.frequency = 0.00115
	ridges.domain_warp_enabled = true
	ridges.domain_warp_amplitude = 90.0
	ridges.domain_warp_frequency = 0.003
	var swell := FastNoiseLite.new()
	swell.seed = 7
	swell.frequency = 0.0021
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 420
	var rings := 52
	for i in around + 1:
		var turn := TAU * (i % around) / around
		var way := Vector3(cos(turn), 0, sin(turn))
		for j in rings + 1:
			var f := float(j) / rings
			var far := lerpf(620.0, 2100.0, pow(f, 1.25))
			var at := way * far
			var ridge := ridges.get_noise_2d(at.x, at.z) * 0.5 + 0.5
			var broad := swell.get_noise_2d(at.x, at.z) * 0.5 + 0.5
			var hills := smoothstep(620.0, 760.0, far) * (45.0 + broad * 105.0 + ridge * 40.0)
			var range_one := smoothstep(820.0, 1220.0, far) * (70.0 + pow(ridge, 1.5) * 400.0 * (0.45 + broad * 0.8))
			var range_two := smoothstep(1450.0, 1900.0, far) * (120.0 + ridge * 260.0)
			tool.add_vertex(at + Vector3.UP * (hills + range_one + range_two - 15.0))
	for i in around:
		for j in rings:
			var a := i * (rings + 1) + j
			var b := a + rings + 1
			for index: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(index)
	tool.generate_normals()
	var mesh := tool.commit()
	var look := ShaderMaterial.new()
	look.shader = load("res://art/mountain.gdshader")
	look.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
	look.set_shader_parameter("rock_normal", load("res://art/textures/quarry_rock_normal.jpg"))
	look.set_shader_parameter("rock_albedo", load("res://art/textures/quarry_rock_albedo.jpg"))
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
		if at.y < 20.0 or normals[i].y < 0.13 or stand < -0.55 or luck.randf() > 0.42:
			continue
		if _near_road(at):  # Real pines stand there.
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


static func _near_road(at: Vector3) -> bool:
	for road in Land.cart_roads():
		var near := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z))
		if near.distance_squared_to(Vector2(at.x, at.z)) < 70.0 * 70.0:
			return true
	return false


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
	look.albedo_color = Color(0.050, 0.068, 0.046)
	look.roughness = 1.0
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, look)
	return mesh
