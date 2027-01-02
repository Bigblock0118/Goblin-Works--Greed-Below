class_name Rocks
## Boulders, from a scan of six real rocks (art/rocks/make_boulders.py), in the stone of the cliffs.

const COUNT := 6
const STONES := 4  # Loose stones, 1 m wide, with few triangles.
## How wide each variant is, in meters, biggest first.
const WIDE := [5.0, 4.2, 3.4, 2.7, 2.1, 1.6]

static var _meshes: Array[Mesh] = []
static var _shapes: Array[Shape3D] = []
static var _stones: Array[Mesh] = []
static var _material: ShaderMaterial


## A boulder to bump into. Its middle is at its foot, and it is already a little sunk. It may be
## turned and scaled evenly, but don't scale it past 1.3, or the scan looks soft.
static func boulder(variant: int, size := 1.0) -> StaticBody3D:
	variant = posmod(variant, COUNT)
	var body := StaticBody3D.new()
	var look := MeshInstance3D.new()
	look.mesh = mesh(variant)
	look.scale = Vector3.ONE * size
	body.add_child(look)
	var bulk := CollisionShape3D.new()
	bulk.shape = shape(variant, size)
	body.add_child(bulk)
	return body


static func mesh(variant: int) -> Mesh:
	if _meshes.is_empty():
		var scene: Node = load("res://art/boulders.glb").instantiate()
		for i in COUNT:
			var made: Mesh = scene.get_node("boulder_%d" % i).mesh
			made.surface_set_material(0, material())
			_meshes.append(made)
			_shapes.append(made.create_convex_shape(true, true))
		for i in STONES:
			var small: Mesh = scene.get_node("stone_%d" % i).mesh
			small.surface_set_material(0, material())
			_stones.append(small)
		scene.free()
	return _meshes[variant]


## A stone to strew about in numbers, with nothing to bump into.
static func stone(variant: int) -> Mesh:
	mesh(0)
	return _stones[posmod(variant, STONES)]


static func shape(variant: int, size := 1.0) -> Shape3D:
	mesh(variant)
	if size == 1.0:
		return _shapes[variant]
	var points: PackedVector3Array = _shapes[variant].points
	for i in points.size():
		points[i] *= size
	var out := ConvexPolygonShape3D.new()
	out.points = points
	return out


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://art/boulder.gdshader")
		for map: String in ["albedo", "normal"]:
			_material.set_shader_parameter("crag_" + map, load("res://art/textures/crags_%s.jpg" % map))
			_material.set_shader_parameter("grain_" + map, load("res://art/textures/quarry_rock_%s.jpg" % map))
		_material.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
	return _material
