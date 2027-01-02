class_name Undergrowth
## What grows and lies on the open ground near the player: turf, ferns, seed heads, scrub and broken
## rock. It is strewn over each chunk of land as the chunk is made, so digging clears it away.
## Only for looks, with nothing to bump into.

const Geo := preload("res://geo.gd")
enum Kind { TURF, FERN, REEDS, SCRUB, ROCK, PEBBLES }
## How far off each kind is still drawn, in metres.
const SEEN := [34.0, 44.0, 40.0, 46.0, 46.0, 24.0]

static var thick := 1.0  # Share of it that is drawn. The graphics setting changes this.
static var _meshes: Array[Mesh] = []


## Strews a chunk from its own surface. `arrays` is what the chunk's mesh was made from.
static func strew(body: Node3D, arrays: Array, chunk: Vector3i) -> void:
	for old in body.get_children():
		if old is MultiMeshInstance3D:
			old.queue_free()
	if thick <= 0.0:
		return
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var soils: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var spots: Array[PackedFloat32Array] = []
	for kind in Kind.size():
		spots.append(PackedFloat32Array())
	var middle := (Vector3(chunk) + Vector3.ONE * 0.5) * Ground.SIDE
	var kept := _kept_clear(middle)
	var growth: float = Biomes.GROWTH[Biomes.quick(middle.x, middle.z, chunk.x * 977 + chunk.z)]
	for i in points.size():
		var at := points[i]
		var up := normals[i].y
		if up < 0.45 or soils[i].g + soils[i].r < 0.35:
			continue
		# The same place always gets the same growth, whoever makes the chunk.
		var luck := _hash(at)
		if luck > 0.62 and luck < 0.77 or _bare(at, kept):
			continue
		if growth < 1.0 and (luck < 0.77 or luck > 0.845) and _hash(at * 11.0) > growth:
			continue
		var stand := Land.noise_at(at * 1.7)
		var grassy := soils[i].r
		if grassy > 0.4 and up > 0.78:
			if luck < 0.62 * thick:
				_put(spots[Kind.TURF], at - middle, luck, 0.75 + stand * 0.55)
			if thick > 1.0:  # More blades between those, for the High setting.
				for more in 3:
					_put(spots[Kind.TURF], at - middle, _hash(at * (2.0 + more)), 0.6 + stand * 0.5)
			if luck > 0.935 and stand > 0.02:
				_put(spots[Kind.FERN], at - middle, luck, 0.55 + _hash(at * 7.0) * 0.45)
			elif luck > 0.88 and luck < 0.935 and stand < 0.05:
				_put(spots[Kind.REEDS], at - middle, luck, 0.8 + stand)
			elif luck > 0.845 and luck < 0.853 and stand > -0.05:
				_put(spots[Kind.SCRUB], at - middle, luck, 0.45 + _hash(at * 3.0) * 0.6)
		elif soils[i].g > 0.4 and luck < 0.16 and up > 0.55:
			_put(spots[Kind.FERN if luck < 0.05 else Kind.TURF], at - middle, luck, 0.7)
		if luck > 0.835 and luck < 0.845:
			_put(spots[Kind.ROCK], at - middle, luck, 0.35 + pow(_hash(at * 5.0), 3.0) * 1.1)
		elif luck > 0.77 and luck < 0.79:
			_put(spots[Kind.PEBBLES], at - middle, luck, 0.7 + _hash(at * 5.0) * 0.6)
	for kind in Kind.size():
		if spots[kind].is_empty():
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _mesh(kind)
		many.instance_count = spots[kind].size() / 12
		many.buffer = spots[kind]
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.position = middle
		node.visibility_range_end = SEEN[kind]
		node.visibility_range_end_margin = 7.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in [Kind.ROCK, Kind.SCRUB, Kind.FERN] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(node)


## The roads that pass near a chunk, so that each blade need not look at them all.
static func _kept_clear(middle: Vector3) -> Array[Dictionary]:
	var at := Vector2(middle.x, middle.z)
	var out: Array[Dictionary] = []
	for road in Land.cart_roads():
		if Geometry2D.get_closest_point_to_segment(at, Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z)).distance_to(at) < road.width * 0.5 + Ground.SIDE * 0.75:
			out.append(road)
	return out


## Nothing grows where carts and boots go, or where people work.
static func _bare(at: Vector3, roads: Array[Dictionary]) -> bool:
	for road in roads:
		var near := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z))
		if near.distance_squared_to(Vector2(at.x, at.z)) < pow(road.width * 0.5 - 0.1, 2.0):
			return true
	for site: Rect2 in Land.trodden():
		if site.has_point(Vector2(at.x, at.z)):
			return true
	return false


static func _hash(at: Vector3) -> float:
	var value := sin(at.x * 127.1 + at.z * 311.7 + at.y * 17.3) * 43758.5453
	return value - floorf(value)


static func _put(into: PackedFloat32Array, at: Vector3, luck: float, size: float) -> void:
	var turn := luck * 997.0
	var c := cos(turn) * size
	var s := sin(turn) * size
	var x := at.x + (fposmod(luck * 73.0, 1.0) - 0.5) * 0.5
	var z := at.z + (fposmod(luck * 191.0, 1.0) - 0.5) * 0.5
	into.append_array([c, 0.0, s, x, 0.0, size, 0.0, at.y - 0.05, -s, 0.0, c, z])


static func _mesh(kind: int) -> Mesh:
	if _meshes.is_empty():
		_meshes = [_blades(1, 20, 0.17, 0.12, 0.30, 0.007, Color(0.085, 0.100, 0.045), Color(0.245, 0.265, 0.120)), _fern(),
				_blades(2, 9, 0.10, 0.35, 0.62, 0.006, Color(0.15, 0.13, 0.07), Color(0.42, 0.36, 0.21)), _scrub(), _rock(), _pebbles()]
	return _meshes[kind]


static func _look(root: Color, tip: Color) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load("res://art/grass.gdshader")
	look.set_shader_parameter("root", root)
	look.set_shader_parameter("tip", tip)
	return look


static func _blades(seed_by: int, count: int, spread: float, low: float, high: float, wide: float, root: Color, tip: Color) -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = seed_by
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var foot := Vector3(luck.randf_range(-spread, spread), 0, luck.randf_range(-spread, spread))
		var side := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU) * wide * luck.randf_range(0.7, 1.3)
		var tall := luck.randf_range(low, high)
		var lean := Vector3(luck.randf_range(-0.5, 0.5), 0, luck.randf_range(-0.5, 0.5)) * tall
		var half := foot + lean * 0.3 + Vector3.UP * tall * 0.6
		_face(tool, [foot - side, half - side * 0.7, foot + side], [0.0, 0.6, 0.0], luck.randf(), lean)
		_face(tool, [foot + side, half - side * 0.7, half + side * 0.7], [0.0, 0.6, 0.6], luck.randf(), lean)
		_face(tool, [half - side * 0.7, foot + lean + Vector3.UP * tall * 0.92, half + side * 0.7], [0.6, 1.0, 0.6], luck.randf(), lean)
	var mesh := tool.commit()
	mesh.surface_set_material(0, _look(root, tip))
	return mesh


static func _face(tool: SurfaceTool, corners: Array, heights: Array, shade: float, lean: Vector3) -> void:
	for i in 3:
		tool.set_normal((Vector3.UP * 1.5 + lean * 3.0).normalized())
		tool.set_color(Color(heights[i], shade, 0))
		tool.add_vertex(corners[i])


## Arching fronds, each a spine with leaflets to both sides.
static func _fern() -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 8
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for frond in 7:
		var way := Vector3.RIGHT.rotated(Vector3.UP, (frond + luck.randf() * 0.6) * TAU / 7.0)
		var side := way.cross(Vector3.UP)
		var long := luck.randf_range(0.32, 0.52)
		var shade := luck.randf()
		for i in 9:
			var f := 0.15 + i / 10.0
			var at := way * long * f + Vector3.UP * long * (f * 1.5 - f * f * 1.25)
			var leaf := long * 0.34 * sin(minf(f * 1.1, 1.0) * PI * 0.85 + 0.35)
			for turn: float in [-1.0, 1.0]:
				_face(tool, [at - way * 0.018, at + side * turn * leaf + way * leaf * 0.35 - Vector3.UP * leaf * 0.2, at + way * 0.03], [f * 0.6, 0.35 + f * 0.6, f * 0.6], shade, way * 0.3)
	var mesh := tool.commit()
	mesh.surface_set_material(0, _look(Color(0.055, 0.085, 0.035), Color(0.185, 0.255, 0.090)))
	return mesh


## A knee-high bush of leaf cards.
static func _scrub() -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 12
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 22:
		var out := Vector3(luck.randf_range(-1, 1), luck.randf_range(0.0, 1.0), luck.randf_range(-1, 1)).normalized()
		Trees._leaf_card(tool, out * Vector3(0.42, 0.45, 0.42) + Vector3.UP * 0.12, Vector3.ZERO, 0.28, 0.6, luck)
	tool.generate_tangents()
	var mesh := tool.commit()
	mesh.surface_set_material(0, Trees.leaves("oak"))
	return mesh


static func _rock() -> Mesh:
	var kit := Shapes.new(7)
	kit.stone(Vector3(0, 0.08, 0), Vector3(0.42, 0.30, 0.36), "loose_rock", 0.3, 0.28, Basis.IDENTITY, 5)
	return kit.build()


static func _pebbles() -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	var kit := Shapes.new(9)
	for i in 5:
		var size := luck.randf_range(0.03, 0.08)
		kit.stone(Vector3(luck.randf_range(-0.3, 0.3), 0.05, luck.randf_range(-0.3, 0.3)), Vector3(size, size * 0.7, size * 0.9), "loose_rock", 0.3, 0.15, Basis.IDENTITY, 2)
	return kit.build()
