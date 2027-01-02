class_name Land
## What the ground looks like, and what lies around and on it. Its shape is worked out in
## Rust, in ../factory/land, and ground.gd draws it.

const Geo := preload("res://geo.gd")
const REACH := 95.0

static var _made: Dictionary = {}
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
			# In the shader's own light-linear terms, as the plain material does it.
			var tint := source.albedo_color.srgb_to_linear()
			_material.set_shader_parameter(slot + "_tint", Vector3(tint.r, tint.g, tint.b))
			if i < 4:
				metres[i] = 1.0 / source.uv1_scale.x
		_material.set_shader_parameter("metres", metres)
		var ore := Geo.ORE_ZONE.get_center() + Vector2(Geo.origin("quarry").x, Geo.origin("quarry").z)
		_material.set_shader_parameter("ore_zone", Vector4(ore.x, ore.y, Geo.ORE_ZONE.size.x / 2, Geo.ORE_ZONE.size.y / 2))
		_material.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
	return _material


## The site's distant hills.
static func hills(name: String) -> Mesh:
	if not _made.has(name):
		_made[name] = _hills(name)
	return _made[name]


## Grass and loose stones around the site's origin, as [mesh, places, middle, how far it shows].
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
			for i in 950:
				var at := Vector3(luck.randf_range(-5, 5), 0, luck.randf_range(-5, 5))
				var middle := Vector3(gx * 10 - 25, 0, gz * 10 - 25)
				var patchy := noise_at(at + middle + origin)
				if patchy > -0.25 and luck.randf() < _sward(name, at + middle) and clear.call(at + middle, 0.05):
					var size := luck.randf_range(0.5, 0.85) * (0.8 + patchy)
					spots.append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3(1, size, 1)), at - Vector3.UP * 0.06))
			if not spots.is_empty():
				out.append([_tuft(), spots, Vector3(gx * 10 - 25, 0, gz * 10 - 25), 32.0])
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
	kit.stone(Vector3.ZERO, Vector3(0.5, 0.5, 0.42), "quarry_rock", 0.35, 0.18, Basis.IDENTITY, 5)
	out.append([kit.build(), stones, Vector3.ZERO, 70.0])
	return out


## How much of the grass grows at a spot. The quarry pit is trodden nearly bare.
static func _sward(site: String, at: Vector3) -> float:
	if site != "quarry":
		return 1.0
	var out_of_pit := maxf(absf(at.x + 1.0) - 14.0, absf(at.z - 3.0) - 14.0) + noise_at(at * 2.0) * 5.0
	return lerpf(0.06, 1.0, smoothstep(0.0, 5.0, out_of_pit))


static func noise_at(at: Vector3) -> float:
	return sin(at.x * 0.31 + sin(at.z * 0.23) * 2.0) * 0.3 + sin(at.z * 0.47 + at.x * 0.19) * 0.25 + sin(at.x * 1.1 - at.z * 0.9) * 0.12


static func _tuft() -> Mesh:
	if _made.has("tuft"):
		return _made["tuft"]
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
		for corner: Array in [[root - side, 0.0], [middle - side * 0.7, 0.6], [root + side, 0.0], [root + side, 0.0], [middle - side * 0.7, 0.6], [middle + side * 0.7, 0.6], [middle - side * 0.7, 0.6], [tip, 1.0], [middle + side * 0.7, 0.6]]:
			tool.set_normal((Vector3.UP * 2.0 + lean * 4.0).normalized())
			tool.set_color(Color(corner[1], shade, 0))
			tool.add_vertex(corner[0])
	var mesh := tool.commit()
	var look := ShaderMaterial.new()
	look.shader = load("res://art/grass.gdshader")
	mesh.surface_set_material(0, look)
	_made["tuft"] = mesh
	return mesh


## Rising ground beyond the edge of the site. It is out of reach.
static func _hills(name: String) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = hash(name) % 1000
	noise.frequency = 0.022
	noise.fractal_octaves = 4
	var step := 2.5
	var across := int(REACH * 2.0 / step)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in across + 1:
		for x in across + 1:
			var at := Vector3(x * step - REACH, 0, z * step - REACH)
			var far := maxf(absf(at.x), absf(at.z))
			var crag: float = noise.get_noise_2d(at.x, at.z)
			at.y = -0.7 + smoothstep(27.0, 33.0, far) * (8.5 + maxf(0.0, crag) * 6.0) + smoothstep(33.0, 82.0, far) * (15.5 + crag * 24.0)
			if name == "quarry":  # The land behind the cliff is as high as its rim.
				var behind := smoothstep(-25.0, -29.0, at.z) * smoothstep(50.0, 15.0, absf(at.x))
				at.y = maxf(at.y, lerpf(-0.7, 11.7 + maxf(0.0, far - 40.0) * 0.14, behind))
			var rock := clampf(noise.get_noise_2d(at.x * 2.0 + 500.0, at.z * 2.0) * 2.0 + 0.35, 0.0, 1.0) * smoothstep(29.0, 46.0, far)
			tool.set_color(Color(1.0 - rock, rock, 0, 0))
			tool.add_vertex(at)
	for z in across:
		for x in across:
			# Leave out what would show inside deep holes.
			if maxf(absf((x + 0.5) * step - REACH), absf((z + 0.5) * step - REACH)) < 27.0:
				continue
			var i := z * (across + 1) + x
			for j: int in [i, i + 1, i + across + 1, i + 1, i + across + 2, i + across + 1]:
				tool.add_index(j)
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.surface_set_material(0, material())
	return mesh
