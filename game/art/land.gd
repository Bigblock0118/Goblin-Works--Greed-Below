class_name Land
## What the ground looks like, and what lies around and on it. Its shape is worked out in
## Rust, in ../factory/land, and ground.gd draws it.

const Geo := preload("res://geo.gd")

## Where carts run inside the quarry. They only mark the ground.
const CART_TRACKS: Array[Dictionary] = [
	{"from": Vector3(205, 0, 33), "to": Vector3(199, 0, 18), "width": 5.0},
	{"from": Vector3(199, 0, 18), "to": Vector3(194, 0, -6), "width": 4.5},
	{"from": Vector3(199, 0, 18), "to": Vector3(213, 0, 11), "width": 3.5},
]

const NEAR_TUFT := 22.0  # Farther off than this, the grass of a site has fewer and wider blades.

static var _made: Dictionary = {}
static var _roads: Array[Dictionary] = []
static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://art/land.gdshader")
		var metres := Vector4.ONE
		var layers := {"grass": "grass", "rock": "quarry_rock", "gravel": "gravel", "earth": "earth", "ore": "ore_ground"}
		for i in layers.size():
			var slot: String = layers.keys()[i]
			var source: BaseMaterial3D = Art.material(layers[slot])
			for map: String in ["albedo", "normal", "orm"]:
				_material.set_shader_parameter("%s_%s" % [slot, map], source.get(map + "_texture"))
			if slot != "rock":  # The same with the height in its blue, for where two kinds of ground meet.
				_material.set_shader_parameter(slot + "_orm", load("res://art/textures/%s_ground.jpg" % ("turf" if slot == "grass" else layers[slot])))
			# In the shader's own light-linear terms, as the plain material does it.
			var tint := source.albedo_color.srgb_to_linear()
			_material.set_shader_parameter(slot + "_tint", Vector3(tint.r, tint.g, tint.b))
			if i < 4:
				metres[i] = 1.0 / source.uv1_scale.x
		_material.set_shader_parameter("metres", metres)
		var ore := Geo.ORE_ZONE.get_center() + Vector2(Geo.origin("quarry").x, Geo.origin("quarry").z)
		_material.set_shader_parameter("ore_zone", Vector4(ore.x, ore.y, Geo.ORE_ZONE.size.x / 2, Geo.ORE_ZONE.size.y / 2))
		# The quarry's walls, and the brook that falls down them.
		var quarry := Geo.origin("quarry")
		_material.set_shader_parameter("worked_zone", Vector4(quarry.x, quarry.z, 44.0, 32.0))
		_material.set_shader_parameter("worked_fall", Vector4(quarry.x - 20.2, quarry.z - 11.0, 5.5, 11.0))
		var seams := Geo.seams()
		assert(seams.size() <= 16, "land.gdshader has room for 16 seams.")
		var zones: PackedVector4Array = []
		var depths: PackedVector2Array = []
		var tints: PackedVector3Array = []
		for seam in seams:
			var middle: Vector3 = (seam.from + seam.to) / 2.0
			zones.append(Vector4(middle.x, middle.z, seam.to.x - middle.x, seam.to.z - middle.z))
			depths.append(Vector2(seam.from.y, seam.to.y))
			for kind: Dictionary in Geo.ORES.values():
				if kind.cargo == seam.cargo:
					tints.append(kind.tint)
		_material.set_shader_parameter("seam_count", seams.size())
		zones.resize(16)
		depths.resize(16)
		tints.resize(16)
		_material.set_shader_parameter("seam_zones", zones)
		_material.set_shader_parameter("seam_depths", depths)
		_material.set_shader_parameter("seam_tints", tints)
		_material.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
		_material.set_shader_parameter("biomes", Biomes.tints())
		_material.set_shader_parameter("biome_sheet", Vector4(Biomes.LOW.x - Biomes.STEP / 2.0, Biomes.LOW.y - Biomes.STEP / 2.0, Biomes.WIDE * Biomes.STEP, Biomes.ROWS * Biomes.STEP))
		ForestFloor.dress(_material)
		show_roads(Vector3.ZERO)
		for map: String in ["albedo", "normal", "orm"]:
			_material.set_shader_parameter("crag_" + map, load("res://art/textures/crags_%s.jpg" % map))
	return _material


## Tells the ground which roads are near, as it has room for only so many at once.
static func show_roads(at: Vector3) -> void:
	var here := Vector2(at.x, at.z)
	var near: Array = []
	for road in cart_roads():
		var on := Geometry2D.get_closest_point_to_segment(here, Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z))
		near.append([on.distance_squared_to(here), road])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var roads := PackedVector4Array()
	var wide := PackedFloat32Array()
	var starts := PackedFloat32Array()
	for entry: Array in near.slice(0, 48):
		var road: Dictionary = entry[1]
		roads.append(Vector4(road.from.x, road.from.z, road.to.x, road.to.z))
		wide.append(road.width)
		starts.append(road.start)
	_material.set_shader_parameter("road_count", roads.size())
	_material.set_shader_parameter("roads", roads)
	_material.set_shader_parameter("road_wide", wide)
	_material.set_shader_parameter("road_start", starts)


## Every stretch that wheels have marked: the roads and the tracks inside the quarry.
static func cart_roads() -> Array[Dictionary]:
	if _roads.is_empty():
		_roads.assign(Geo.trails().filter(func(t: Dictionary) -> bool: return t.way == Geo.Way.PATH) + CART_TRACKS.map(func(t: Dictionary) -> Dictionary: return t.duplicate()))
		# How far along its road each stretch starts, so that ruts run on round the bends.
		var far := 0.0
		for i in _roads.size():
			far = far if i > 0 and _roads[i - 1].to.is_equal_approx(_roads[i].from) else far + 37.0
			_roads[i].start = far
			far += Vector2(_roads[i].to.x - _roads[i].from.x, _roads[i].to.z - _roads[i].from.z).length()
	return _roads


## Ground kept clear of growth, in world x and z: the ore floor, and the yard's test field.
static func trodden() -> Array[Rect2]:
	var quarry := Geo.origin("quarry")
	var out: Array[Rect2] = [Rect2(Geo.ORE_ZONE.position + Vector2(quarry.x, quarry.z), Geo.ORE_ZONE.size)]
	return out + Crossing.bare()


## The same ground for the valley seen from far off. It leaves room for the near ground.
static func far_material() -> ShaderMaterial:
	var far: ShaderMaterial = material().duplicate()
	far.set_shader_parameter("ore_zone", Vector4.ZERO)
	far.set_shader_parameter("seam_count", 0)
	far.set_shader_parameter("worked_zone", Vector4.ZERO)
	far.set_shader_parameter("close_up", 0.0)
	far.set_shader_parameter("crag_metres", 26.0)
	return far


## Grass and loose stones around the site's origin, as [mesh, places, middle, how far it shows, and for
## a plainer stand-in how far what it takes over from shows].
static func litter(name: String) -> Array[Array]:
	var origin := Geo.origin(name)
	var boxes := Geo.static_boxes(name)
	var heaps := Geo.land(name).slice(1)
	var out: Array[Array] = []
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(name)
	var busy: Array = boxes.filter(func(box: Dictionary) -> bool: return box.tag != "ramp" and not box.tag.begins_with("web"))
	var clear := func(at: Vector3, room: float) -> bool:
		if name == "quarry" and Geo.ORE_ZONE.grow(-0.3).has_point(Vector2(at.x, at.z)):
			return false
		for heap: Dictionary in heaps:
			var off: Vector3 = (at + origin - heap.at).abs()
			if off.x < heap.half.x + room and off.z < heap.half.z + room:
				return false
		for box: Dictionary in busy:
			var local: Vector3 = box.xf.affine_inverse() * (at + origin)
			if absf(local.x) < box.half.x + room and absf(local.z) < box.half.z + room:
				return false
		return true
	# Grass in squares, so far ones can be left out.
	for gx in 6:
		for gz in 6:
			var spots: Array[Transform3D] = []
			var middle := Vector3(gx * 10 - 25, 0, gz * 10 - 25)
			for i in 950:
				var at := Vector3(luck.randf_range(-5, 5), 0, luck.randf_range(-5, 5))
				var patchy := noise_at(at + middle + origin)
				if patchy > -0.25 and luck.randf() < _sward(name, at + middle) and clear.call(at + middle, 0.05):
					var size := luck.randf_range(0.5, 0.85) * (0.8 + patchy)
					spots.append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3(1, size, 1)), at - Vector3.UP * 0.06))
			if not spots.is_empty():
				out.append([_tuft(), spots, middle, NEAR_TUFT, 0.0])
				out.append([_tuft(true), spots, middle, 32.0, NEAR_TUFT])
	var stones: Array[Transform3D] = []
	for i in 260 if name == "quarry" else 90:
		var at := Vector3(luck.randf_range(-29, 29), 0, luck.randf_range(-29, 29))
		if clear.call(at, 0.1):
			var size := luck.randf_range(0.15, 0.5) * luck.randf_range(0.4, 1.0)
			stones.append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3(size, size * 0.6, size)), at - Vector3.UP * 0.07))
	if name == "quarry":  # Fallen rock heaped along the foot of the face. Small enough to walk through.
		for i in 420:
			var at := Vector3(luck.randf_range(-15.5, 12.0), 0, -10.0 + pow(luck.randf(), 2.2) * 1.9)
			if absf(at.x + 3.4) < 1.2:  # Where the lift comes down.
				continue
			var size := luck.randf_range(0.2, 0.75) * luck.randf_range(0.45, 1.0) * clampf(1.0 + noise_at(at * 3.0), 0.5, 1.5)
			var turn := Basis.from_euler(Vector3(luck.randf_range(-0.5, 0.5), luck.randf() * TAU, luck.randf_range(-0.5, 0.5)))
			stones.append(Transform3D(turn.scaled(Vector3(size, size * 0.7, size)), at - Vector3.UP * 0.06))
	var kit := Shapes.new(5)
	kit.stone(Vector3.ZERO, Vector3(0.5, 0.5, 0.42), "loose_rock", 0.35, 0.18, Basis.IDENTITY, 5)
	out.append([kit.build(), stones, Vector3.ZERO, 70.0, 0.0])
	return out


## How much of the grass grows at a spot. The quarry pit is trodden nearly bare.
static func _sward(site: String, at: Vector3) -> float:
	if site != "quarry":
		return 1.0
	var out_of_pit := maxf(absf(at.x + 1.0) - 14.0, absf(at.z - 3.0) - 14.0) + noise_at(at * 2.0) * 5.0
	return lerpf(0.06, 1.0, smoothstep(0.0, 5.0, out_of_pit))


static func noise_at(at: Vector3) -> float:
	return sin(at.x * 0.31 + sin(at.z * 0.23) * 2.0) * 0.3 + sin(at.z * 0.47 + at.x * 0.19) * 0.25 + sin(at.x * 1.1 - at.z * 0.9) * 0.12


static func _tuft(far_off := false) -> Mesh:
	var key := "far_tuft" if far_off else "tuft"
	if _made.has(key):
		return _made[key]
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var root := Vector3(luck.randf_range(-0.13, 0.13), 0, luck.randf_range(-0.13, 0.13))
		var side := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU) * luck.randf_range(0.004, 0.008)
		var lean := Vector3(luck.randf_range(-0.07, 0.07), 0, luck.randf_range(-0.07, 0.07))
		var tall := luck.randf_range(0.1, 0.22)
		var middle := root + lean * 0.35 + Vector3.UP * tall * 0.6
		var tip := root + lean + Vector3.UP * tall
		var shade := luck.randf()
		if far_off:  # Half the blades, each a single triangle.
			if i % 2 == 0:
				for corner: Array in [[root - side * 2.8, 0.0], [tip, 1.0], [root + side * 2.8, 0.0]]:
					tool.set_normal((Vector3.UP * 2.0 + lean * 4.0).normalized())
					tool.set_color(Color(corner[1], shade, 0))
					tool.add_vertex(corner[0])
			continue
		for corner: Array in [[root - side, 0.0], [middle - side * 0.7, 0.6], [root + side, 0.0], [root + side, 0.0], [middle - side * 0.7, 0.6], [middle + side * 0.7, 0.6], [middle - side * 0.7, 0.6], [tip, 1.0], [middle + side * 0.7, 0.6]]:
			tool.set_normal((Vector3.UP * 2.0 + lean * 4.0).normalized())
			tool.set_color(Color(corner[1], shade, 0))
			tool.add_vertex(corner[0])
	tool.index()
	var mesh := tool.commit()
	var look := ShaderMaterial.new()
	look.shader = load("res://art/grass.gdshader")
	mesh.surface_set_material(0, look)
	_made[key] = mesh
	return mesh
