class_name Horizon
## What is seen beyond the land that can be walked: snow peaks past the valley walls and pine
## forest on their slopes. Only for looks, with nothing to bump into. World metres.

const MIDDLE := Vector3(228, 0, 0)  # About the middle of the valley.

const AROUND := 420  # Steps round the ring of mountains.
const RINGS := 52

static var _peaks: Array[ArrayMesh] = []  # In pieces, so that those behind you are not drawn.
static var _forest: Array[MultiMesh] = []


## `land` is the coarse surface of the whole valley, which says where the slopes are.
static func make(land: ArrayMesh) -> Node3D:
	var node := Node3D.new()
	node.name = "Horizon"
	if _peaks.is_empty():
		_peaks = _mountains()
		_forest = _woods(land)
	for piece in _peaks:
		var peaks := MeshInstance3D.new()
		peaks.mesh = piece
		peaks.position = MIDDLE
		peaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(peaks)
	for stand in _forest:
		var woods := MultiMeshInstance3D.new()
		woods.multimesh = stand
		woods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(woods)
	return node


## Wooded foothills behind the valley's walls, then one range of snow peaks behind another.
static func _mountains() -> Array[ArrayMesh]:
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
	for i in AROUND + 1:
		var turn := TAU * (i % AROUND) / AROUND
		var way := Vector3(cos(turn), 0, sin(turn))
		for j in RINGS + 1:
			var f := float(j) / RINGS
			var far := lerpf(880.0, 2500.0, pow(f, 1.25))
			var at := way * far
			var ridge := ridges.get_noise_2d(at.x, at.z) * 0.5 + 0.5
			var broad := swell.get_noise_2d(at.x, at.z) * 0.5 + 0.5
			var hills := smoothstep(880.0, 1020.0, far) * (45.0 + broad * 105.0 + ridge * 40.0)
			var range_one := smoothstep(1080.0, 1500.0, far) * (70.0 + pow(ridge, 1.5) * 400.0 * (0.45 + broad * 0.8))
			var range_two := smoothstep(1800.0, 2260.0, far) * (120.0 + ridge * 260.0)
			tool.add_vertex(at + Vector3.UP * (hills + range_one + range_two - 15.0))
	var order := PackedInt32Array()
	for i in AROUND:
		for j in RINGS:
			var a := i * (RINGS + 1) + j
			var b := a + RINGS + 1
			for index: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(index)
				order.append(index)
	tool.generate_normals()
	# That puts the points in another order, so lay them out in rings again.
	var mixed := tool.commit_to_arrays()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	points.resize((AROUND + 1) * (RINGS + 1))
	normals.resize(points.size())
	for k in order.size():
		var from: int = mixed[Mesh.ARRAY_INDEX][k]
		points[order[k]] = mixed[Mesh.ARRAY_VERTEX][from]
		normals[order[k]] = mixed[Mesh.ARRAY_NORMAL][from]
	var land: Array = []
	land.resize(Mesh.ARRAY_MAX)
	land[Mesh.ARRAY_VERTEX] = points
	land[Mesh.ARRAY_NORMAL] = normals
	land[Mesh.ARRAY_INDEX] = order
	var look := ShaderMaterial.new()
	look.shader = load("res://art/mountain.gdshader")
	look.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
	look.set_shader_parameter("rock_normal", load("res://art/textures/quarry_rock_normal.jpg"))
	look.set_shader_parameter("rock_albedo", load("res://art/textures/quarry_rock_albedo.jpg"))
	return Slices.grid(land, RINGS + 1, Vector2i(RINGS, 30), look)


## Pictures of pines on the high slopes, where nobody gets close enough to see that they are flat.
static func _woods(land: ArrayMesh) -> Array[MultiMesh]:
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
	return Slices.scatter(Trees.far_pine(1), spots, 200.0)


static func _near_road(at: Vector3) -> bool:
	for road in Land.cart_roads():
		var near := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z))
		if near.distance_squared_to(Vector2(at.x, at.z)) < 70.0 * 70.0:
			return true
	return false
