class_name Undergrowth
## What grows and lies on the open ground near the player: turf, tall grass, seed heads, ferns,
## docks, scrub and broken rock. It is strewn over each chunk of land as the chunk is made, so digging clears it away.
## Only for looks, apart from the bigger stones, which can be bumped into.

const Geo := preload("res://geo.gd")
enum Kind { TURF, TALL, SEEDS, FERN, SMALL_FERN, DOCK, SCRUB, ROCK, FLAT_ROCK, BLOCK, PEBBLES, HEATHER, REEDS, THORN, TOADSTOOL, FAR_HEATHER }
## Metres at which the last of each kind is gone. Land is only made `Ground.REACH` chunks off, so
## nothing may be seen farther than that, or it would appear together with the land it stands on.
const SEEN := [36.0, 43.0, 43.0, 43.0, 36.0, 28.0, 43.0, 43.0, 43.0, 43.0, 27.0, 23.0, 43.0, 43.0, 25.0, 43.0]

static var thick := 1.0  # Share of it that is drawn. The graphics setting changes this.
static var _meshes: Array[Mesh] = []
static var _looks: Array[ShaderMaterial] = []  # For each kind, or null where its patch fades as a whole.


## Strews a chunk from its own surface. `arrays` is what the chunk's mesh was made from.
static func strew(body: Node3D, arrays: Array, chunk: Vector3i, covered := PackedByteArray()) -> void:
	grow(begin(body, arrays, chunk, covered))


## The same in steps, for land that is made while somebody walks: call `grow` with this until it is done.
static func begin(body: Node3D, arrays: Array, chunk: Vector3i, covered := PackedByteArray()) -> Dictionary:
	for old in body.get_children():
		if old is MultiMeshInstance3D:
			old.queue_free()
	var spots: Array[PackedFloat32Array] = []
	for kind in Kind.size():
		spots.append(PackedFloat32Array())
	return {"body": body, "arrays": arrays, "chunk": chunk, "covered": covered, "spots": spots, "next": 0}


## Goes on with what `begin` started, for about `usec` microseconds. True once it all stands there.
static func grow(job: Dictionary, usec := -1) -> bool:
	if thick <= 0.0:
		return true
	var from := Time.get_ticks_usec()
	var body: Node3D = job.body
	var arrays: Array = job.arrays
	var chunk: Vector3i = job.chunk
	var covered: PackedByteArray = job.covered
	var spots: Array[PackedFloat32Array] = job.spots
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var soils: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var middle := (Vector3(chunk) + Vector3.ONE * 0.5) * Ground.SIDE
	var kept := _kept_clear(middle)
	var biome := Biomes.quick(middle.x, middle.z, chunk.x * 977 + chunk.z)
	var growth: float = Biomes.GROWTH[biome]
	# Where the land is too steep to stand on, by square metre, so that fallen rock can gather beside it.
	if not job.has("steep"):
		var cliffs: Dictionary = {}
		for i in points.size():
			if normals[i].y < 0.4 and soils[i].g > 0.3:
				cliffs[Vector2i(floori(points[i].x), floori(points[i].z))] = true
		job.steep = cliffs
	var steep: Dictionary = job.steep
	var first: int = job.next
	for i in range(first, points.size()):
		if usec >= 0 and i % 8 == 7 and i > first and Time.get_ticks_usec() - from > usec:
			job.next = i
			return false
		var at := points[i]
		var up := normals[i].y
		if up < 0.45 or soils[i].g + soils[i].r < 0.35:
			continue
		if not covered.is_empty() and covered[i] == 1:  # cave.gd says what lies where no daylight comes.
			continue
		# The same place always gets the same growth, whoever makes the chunk.
		var luck := _hash(at)
		if not steep.is_empty() and up > 0.6 and _beside(steep, at):
			var fell := _hash(at * 1.7)
			if fell < 0.42 and not _bare(at, kept):
				# Mostly rubble, and now and then a real block. Half sunk, and none alike.
				var big := 0.18 + pow(_hash(at * 2.9), 4.0) * 1.0
				_put(spots[[Kind.ROCK, Kind.FLAT_ROCK, Kind.BLOCK][int(fell * 1000.0) % 3]], at - middle, fell, big, big * (0.7 + _hash(at * 4.1) * 0.5))
		if luck > 0.62 and luck < 0.77 or _bare(at, kept):
			continue
		var own := BiomePlants.pick(biome, at, up, soils[i].r)
		if own >= 0:
			_put(spots[own], at - middle, luck, BiomePlants.size_of(own, _hash(at * 3.7)))
			continue
		if growth < 1.0 and (luck < 0.77 or luck > 0.845) and _hash(at * 11.0) > growth:
			continue
		var stand := Land.noise_at(at * 1.7)
		var grassy := soils[i].r
		if grassy > 0.4 and up > 0.78:
			# Grass grows in drifts: lush and tall in the middle, short and thin at the edges.
			var lush := Land.noise_at(at * 0.9 + Vector3(40, 0, 17)) + stand * 0.35
			var tall := smoothstep(0.0, 0.38, lush)
			var full := smoothstep(-0.5, 0.05, lush)
			# Little grows in the shade of trees, under their leaves.
			var open := 1.0 - 0.85 * ForestFloor.at(at.x, at.z)
			tall *= open
			full *= open
			if luck < 0.62 * minf(thick, 1.0) * lerpf(0.45, 1.0, full) * open:
				_put(spots[Kind.TURF], at - middle, luck, 0.8 + full * 0.35, 0.65 + full * 0.5 + _hash(at * 9.0) * 0.25)
			if thick > 1.0:  # More blades between those, for the High setting.
				for more in 3:
					if _hash(at * (5.0 + more)) < lerpf(0.3, 1.0, full) * open:
						_put(spots[Kind.TURF], at - middle, _hash(at * (2.0 + more)), 0.75 + full * 0.3, 0.55 + full * 0.5)
			for more in 2 if thick > 1.0 else 1:
				if _hash(at * (11.0 + more)) < tall * 0.75 * minf(thick, 1.0):
					_put(spots[Kind.TALL], at - middle, _hash(at * (13.0 + more)), 0.8 + tall * 0.3, 0.55 + tall * 0.55)
			if tall > 0.35 and luck > 0.87 and luck < 0.935:
				_put(spots[Kind.SEEDS], at - middle, luck, 0.9, 0.75 + tall * 0.4)
			elif luck > 0.945 and stand > 0.02:
				_put(spots[Kind.FERN if luck < 0.975 else Kind.SMALL_FERN], at - middle, luck, 0.7 + _hash(at * 7.0) * 0.5)
			elif luck > 0.80 and luck < 0.832 and lush < 0.2:
				_put(spots[Kind.DOCK], at - middle, luck, 0.6 + _hash(at * 7.0) * 0.6)
			elif luck > 0.845 and luck < 0.853 and stand > -0.05:
				_put(spots[Kind.SCRUB], at - middle, luck, 0.45 + _hash(at * 3.0) * 0.6)
		elif soils[i].g > 0.4 and luck < 0.16 and up > 0.55:
			_put(spots[Kind.SMALL_FERN if luck < 0.05 else Kind.TURF], at - middle, luck, 0.8)
		if luck > 0.835 and luck < 0.845:
			_put(spots[Kind.ROCK if luck < 0.84 else Kind.FLAT_ROCK], at - middle, luck, 0.3 + pow(_hash(at * 5.0), 3.0) * 1.1)
		elif luck > 0.77 and luck < 0.79:
			_put(spots[Kind.PEBBLES], at - middle, luck, 0.7 + _hash(at * 5.0) * 0.6)
	job.next = points.size()
	if usec >= 0 and first < points.size() and Time.get_ticks_usec() - from > usec / 2:
		return false  # What follows takes a while too.
	spots[Kind.FAR_HEATHER] = spots[Kind.HEATHER]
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
		if _looks[kind] != null:
			node.material_override = _looks[kind]
			node.visibility_range_end = SEEN[kind] + 5.0  # From the middle of the patch.
		else:
			softly(node, SEEN[kind] - 7.0, 7.0)
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in [Kind.ROCK, Kind.FLAT_ROCK, Kind.BLOCK, Kind.SCRUB, Kind.FERN, Kind.SMALL_FERN] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(node)
		if kind in [Kind.ROCK, Kind.FLAT_ROCK, Kind.BLOCK]:
			_harden(node, spots[kind], _mesh(kind))
	return true


## The bigger stones of one kind are in the way. Their bodies go when the picture of them does.
static func _harden(node: Node3D, t: PackedFloat32Array, drawn: Mesh) -> void:
	var hard: StaticBody3D = null
	for i in range(0, t.size(), 12):
		var wide := Vector2(t[i], t[i + 2]).length()  # The mesh is a metre wide.
		if wide < Solid.SMALL or Solid.on_a_way(node.position + Vector3(t[i + 3], t[i + 7], t[i + 11]), wide / 2.0):
			continue
		if hard == null:
			hard = Solid.body(node)
		var turn := Basis(Vector3(t[i], t[i + 4], t[i + 8]), Vector3(t[i + 1], t[i + 5], t[i + 9]), Vector3(t[i + 2], t[i + 6], t[i + 10]))
		Solid.stone(hard, drawn, Transform3D(turn, Vector3(t[i + 3], t[i + 7], t[i + 11])))


## Whether a cliff rises or drops right beside this spot.
static func _beside(steep: Dictionary, at: Vector3) -> bool:
	for way: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if steep.has(Vector2i(floori(at.x + way.x), floori(at.z + way.y))):
			return true
	return false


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


static func _put(into: PackedFloat32Array, at: Vector3, luck: float, size: float, high := 0.0) -> void:
	var turn := luck * 997.0
	var c := cos(turn) * size
	var s := sin(turn) * size
	var x := at.x + (fposmod(luck * 73.0, 1.0) - 0.5) * 0.5
	var z := at.z + (fposmod(luck * 191.0, 1.0) - 0.5) * 0.5
	into.append_array([c, 0.0, s, x, 0.0, size if high == 0.0 else high, 0.0, at.y - 0.05, -s, 0.0, c, z])


static func _mesh(kind: int) -> Mesh:
	if _meshes.is_empty():
		_meshes = [
				_blades(1, 20, 0.24, 0.10, 0.26, 0.0055, 0.07, Color(0.110, 0.125, 0.060), Color(0.290, 0.315, 0.150)),
				_blades(4, 15, 0.20, 0.34, 0.62, 0.0060, 0.20, Color(0.105, 0.118, 0.055), Color(0.315, 0.325, 0.165)),
				_seeds(), _plant("fern_0", "fern"), _plant("fern_1", "fern"), _plant("dock", "dock"), _scrub(), Rocks.stone(0), Rocks.stone(1), Rocks.stone(2), _pebbles(),
				BiomePlants.heather(), BiomePlants.reeds(), BiomePlants.thorn(), BiomePlants.toadstool(), BiomePlants.heather(true)]
		for each in _meshes.size():
			_looks.append(growing(_meshes[each].surface_get_material(0), SEEN[each], SEEN[Kind.HEATHER] if each == Kind.FAR_HEATHER else 0.0))
	return _meshes[kind]


## The same look for things that grow in one by one as the player nears. Null if its shader can't.
static func growing(look: Material, to: float, from := 0.0) -> ShaderMaterial:
	if not look is ShaderMaterial:
		return null
	var out: ShaderMaterial = look.duplicate()
	out.set_shader_parameter("seen_to", to)
	out.set_shader_parameter("seen_from", from)
	return out


## Lets something fade out around `far` metres, over as much on either side as `margin`. Without it, it snaps.
static func softly(node: GeometryInstance3D, far: float, margin: float) -> void:
	node.visibility_range_end = far
	node.visibility_range_end_margin = margin
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


static func _look(root: Color, tip: Color, bend: float) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load("res://art/grass.gdshader")
	look.set_shader_parameter("root", root)
	look.set_shader_parameter("tip", tip)
	look.set_shader_parameter("bend", bend)
	look.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
	return look


## A tuft of curved, tapering blades that fan out from its middle.
static func _blades(seed_by: int, count: int, spread: float, low: float, high: float, wide: float, bend: float, root: Color, tip: Color) -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = seed_by
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var out := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU)
		var far := sqrt(luck.randf())
		var tall := lerpf(low, high, luck.randf()) * (1.15 - far * 0.4)
		var lean := out.rotated(Vector3.UP, luck.randf_range(-0.9, 0.9)) * tall * luck.randf_range(0.12, 0.35 + far * 0.45)
		_blade(tool, out * far * spread, lean, tall, wide * luck.randf_range(0.7, 1.35), luck.randf(), 0.0)
	tool.index()
	var mesh := tool.commit()
	mesh.surface_set_material(0, _look(root, tip, bend))
	return mesh


static func _blade(tool: SurfaceTool, foot: Vector3, lean: Vector3, tall: float, wide: float, shade: float, dead: float) -> void:
	var side := lean.cross(Vector3.UP).normalized()
	var steps := [0.0, 0.38, 0.74, 1.0]
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for f: float in steps:
		var at := _up_blade(foot, lean, tall, f)
		var half := side * wide * (1.0 - pow(f, 2.2))
		left.append(at - half)
		right.append(at + half)
	for i in 3:
		var corners := [[left[i], i, -1], [left[i + 1], i + 1, -1], [right[i], i, 1]]
		if i < 2:
			corners.append_array([[right[i], i, 1], [left[i + 1], i + 1, -1], [right[i + 1], i + 1, 1]])
		for corner: Array in corners:
			# Mostly toward the sky, so that a field is lit as one, with a little of the blade's own curve.
			tool.set_normal((Vector3.UP * 1.3 - lean.normalized() * 0.35 + side * corner[2] * 0.35).normalized())
			tool.set_color(Color(steps[corner[1]], shade, dead))
			tool.add_vertex(corner[0])


static func _up_blade(foot: Vector3, lean: Vector3, tall: float, f: float) -> Vector3:
	return foot + lean * f * f + Vector3.UP * (tall * f - lean.length() * f * f * 0.35)


## Dry stalks with loose heads of seed.
static func _seeds() -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 2
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU)
		var foot := out * luck.randf() * 0.12
		var tall := luck.randf_range(0.5, 0.85)
		var lean := out * tall * luck.randf_range(0.12, 0.35)
		var shade := luck.randf()
		_blade(tool, foot, lean, tall, 0.0028, shade, 0.8)
		for k in 9:
			var f := 0.72 + k * 0.032
			var at := _up_blade(foot, lean, tall, f)
			var way := (out.rotated(Vector3.UP, k * 2.4) * 0.8 + Vector3.UP).normalized()
			var long := 0.036 * (1.25 - f * 0.5)
			var side := way.cross(out).normalized() * 0.0042
			var belly := at + way * long * 0.5
			for corner: Vector3 in [at, belly + side, belly - side, at + way * long, belly - side, belly + side]:
				tool.set_normal(Vector3.UP)
				tool.set_color(Color(f, shade, 1.0))
				tool.add_vertex(corner)
	tool.index()
	var mesh := tool.commit()
	mesh.surface_set_material(0, _look(Color(0.12, 0.115, 0.06), Color(0.36, 0.32, 0.19), 0.24))
	return mesh


## A scanned plant (art/plants/make_plants.py).
static func _plant(name: String, scan: String) -> Mesh:
	var scene: Node = load("res://art/plants.glb").instantiate()
	var mesh: Mesh = scene.get_node(name).mesh
	scene.free()
	var look := ShaderMaterial.new()
	look.shader = load("res://art/foliage.gdshader")
	look.set_shader_parameter("spray", load("res://art/textures/%s_albedo.png" % scan))
	look.set_shader_parameter("bumps", load("res://art/textures/%s_normal.jpg" % scan))
	look.set_shader_parameter("tint", Color(0.62, 0.62, 0.52) if scan == "fern" else Color(0.55, 0.56, 0.46))
	look.set_shader_parameter("sway", 0.6)
	mesh.surface_set_material(0, look)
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
	tool.index()
	var mesh := tool.commit()
	mesh.surface_set_material(0, Trees.leaves("oak"))
	return mesh


static func _pebbles() -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	var kit := Shapes.new(9)
	for i in 5:
		var size := luck.randf_range(0.03, 0.08)
		kit.stone(Vector3(luck.randf_range(-0.3, 0.3), 0.05, luck.randf_range(-0.3, 0.3)), Vector3(size, size * 0.7, size * 0.9), "loose_rock", 0.3, 0.15, Basis.IDENTITY, 2)
	return kit.build()
