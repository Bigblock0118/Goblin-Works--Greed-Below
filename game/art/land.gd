class_name Land
## The natural ground of each site. It follows the map's blocks closely, and the blocks
## still do the colliding. The shape is worked out in Rust, in ../factory/land.

const Geo := preload("res://geo.gd")
const KINDS := {"ground": 0, "cliff": 1, "cell": 3}
const ROUGH := {"ground": 0.9, "cliff": 1.0, "cell": 1.3}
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
		_material.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
	return _material


## The site's ground, cliffs, distant hills, grass and loose stones, around the site's origin.
static func site(name: String) -> Node3D:
	if not _made.has(name):
		_made[name] = _site_meshes(name)
	var node := Node3D.new()
	for entry: Array in _made[name]:
		if entry[0] is MultiMesh:
			var many := MultiMeshInstance3D.new()
			many.multimesh = entry[0]
			many.position = entry[1]
			many.visibility_range_end = entry[2]
			many.visibility_range_end_margin = 4.0
			many.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(many)
		else:
			var one := MeshInstance3D.new()
			one.mesh = entry[0]
			node.add_child(one)
	node.position = Geo.origin(name)
	return node


static func _blocks(boxes: Array[Dictionary], shift: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for box in boxes:
		var tag: String = box.tag.get_slice(":", 0)
		if KINDS.has(tag):
			out.append({"xf": box.xf.translated(-shift), "half": box.half, "kind": KINDS[tag], "rough": ROUGH[tag], "grid": tag == "cell"})
	return out


static func _mesh(arrays: Array, look: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not arrays.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, look)
	return mesh


## Diggable soil, as one lumpy mound. `boxes` are its solid cells.
static func soil(boxes: Array[Dictionary]) -> ArrayMesh:
	if boxes.is_empty():
		return ArrayMesh.new()
	var key := [boxes.map(func(box: Dictionary) -> String: return box.tag), boxes[0].xf.origin.snappedf(200.0)]
	if not _made.has(key):
		var bounds := AABB(boxes[0].xf.origin, Vector3.ZERO)
		for box in boxes:
			bounds = bounds.expand(box.xf.origin)
		bounds = bounds.grow(1.1)
		# The bottom layer carries on underground.
		var blocks := _blocks(boxes, Vector3.ZERO)
		for block: Dictionary in blocks.duplicate():
			if block.xf.origin.y < 1.0:
				blocks.append(block.merged({"xf": block.xf.translated(Vector3.DOWN)}, true))
		_made[key] = _mesh(GoblinLand.surface(blocks, bounds.position, bounds.end, 0.2), material())
	return _made[key]


static func _site_meshes(name: String) -> Array:
	var origin := Geo.origin(name)
	var boxes := Geo.static_boxes(name)
	var top := 1.0
	for box in boxes:
		if box.tag == "cliff":
			top = 13.0
	var look := material()
	if name == "quarry":
		look = look.duplicate()
		var middle := Geo.ORE_ZONE.get_center()
		look.set_shader_parameter("ore_zone", Vector4(middle.x, middle.y, Geo.ORE_ZONE.size.x / 2, Geo.ORE_ZONE.size.y / 2))
	var out: Array = [[_mesh(GoblinLand.surface(_blocks(boxes, origin), Vector3(-31, -1.6, -31), Vector3(31, top, 31), 0.25), look)], [_hills(name)]]
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(name)
	var busy: Array = boxes.filter(func(box: Dictionary) -> bool: return box.tag != "ground" and not box.tag.begins_with("web"))
	var clear := func(at: Vector3, room: float) -> bool:
		if name == "quarry" and Geo.ORE_ZONE.grow(-0.3).has_point(Vector2(at.x, at.z)):
			return false
		if Geo.PATCHES.has(name):
			var patch: Dictionary = Geo.PATCHES[name]
			if Rect2(patch.origin.x, patch.origin.z, patch.size.x, patch.size.z).grow(0.1).has_point(Vector2(at.x, at.z)):
				return false
		for box: Dictionary in busy:
			if box.tag == "ramp":
				continue
			var local: Vector3 = box.xf.affine_inverse() * (at + origin)
			if absf(local.x) < box.half.x + room and absf(local.z) < box.half.z + room:
				return false
		return true
	# Grass in squares, so far ones can be left out.
	for gx in 6:
		for gz in 6:
			var spots: Array[Transform3D] = []
			for i in 1500:
				var at := Vector3(luck.randf_range(-5, 5), 0, luck.randf_range(-5, 5))
				var middle := Vector3(gx * 10 - 25, 0, gz * 10 - 25)
				var patchy := noise_at(at + middle + origin)
				if patchy > -0.25 and clear.call(at + middle, 0.05):
					var size := luck.randf_range(0.6, 1.0) * (0.8 + patchy)
					spots.append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3(1, size, 1)), at - Vector3.UP * 0.06))
			if not spots.is_empty():
				out.append([_many(_tuft(), spots), Vector3(gx * 10 - 25, 0, gz * 10 - 25), 32.0])
	var stones: Array[Transform3D] = []
	for i in 260 if name == "quarry" else 90:
		var at := Vector3(luck.randf_range(-29, 29), 0, luck.randf_range(-29, 29))
		if clear.call(at, 0.1):
			var size := luck.randf_range(0.15, 0.5) * luck.randf_range(0.4, 1.0)
			stones.append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3(size, size * 0.6, size)), at - Vector3.UP * 0.07))
	var kit := Shapes.new(5)
	kit.stone(Vector3.ZERO, Vector3(0.5, 0.5, 0.42), "quarry_rock", 0.35, 0.18, Basis.IDENTITY, 5)
	out.append([_many(kit.build(), stones), Vector3.ZERO, 70.0])
	return out


static func noise_at(at: Vector3) -> float:
	return sin(at.x * 0.31 + sin(at.z * 0.23) * 2.0) * 0.3 + sin(at.z * 0.47 + at.x * 0.19) * 0.25 + sin(at.x * 1.1 - at.z * 0.9) * 0.12


static func _many(mesh: Mesh, spots: Array[Transform3D]) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	return many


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
			at.y = -0.7 + smoothstep(27.0, 31.0, far) * 0.75 + smoothstep(31.0, 80.0, far) * (13.0 + noise.get_noise_2d(at.x, at.z) * 22.0)
			if name == "quarry":  # The land behind the cliff is as high as its rim.
				var behind := smoothstep(-25.0, -29.0, at.z) * smoothstep(50.0, 15.0, absf(at.x))
				at.y = maxf(at.y, lerpf(-0.7, 11.7 + maxf(0.0, far - 40.0) * 0.1, behind))
			var rock := clampf(noise.get_noise_2d(at.x * 2.0 + 500.0, at.z * 2.0) * 2.0 + 0.2, 0.0, 1.0) * smoothstep(33.0, 50.0, far)
			tool.set_color(Color(1.0 - rock, rock, 0, 0))
			tool.add_vertex(at)
	for z in across:
		for x in across:
			var i := z * (across + 1) + x
			for j: int in [i, i + 1, i + across + 1, i + 1, i + across + 2, i + across + 1]:
				tool.add_index(j)
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.surface_set_material(0, material())
	return mesh
