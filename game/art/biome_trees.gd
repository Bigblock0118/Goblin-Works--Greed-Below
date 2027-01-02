class_name BiomeTrees
## Trees for the biomes: snowy and charred pines, dead trunks and great oaks. Each kind has a near
## mesh and a flat or plain one for far off. Kinds 0 to 3 are the common pines.

const PINE := 0
const SNOWY := 4
const CHARRED := 8
const DEAD := 12
const OAK := 16
const KINDS := 19

static var _made: Dictionary = {}


static func near(kind: int) -> Mesh:
	if kind < SNOWY:
		return Trees.pine(kind)
	if kind >= OAK:
		return Trees.oak(kind - OAK)
	var key := "near:%d" % kind
	if not _made.has(key):
		_made[key] = _snowy(Trees.pine(kind - SNOWY), "pine") if kind < CHARRED else _bare(kind % 4, "charcoal" if kind < DEAD else "oak_bark", true)
	return _made[key]


static func far(kind: int) -> Mesh:
	if kind < SNOWY:
		return Trees.far_pine(kind)
	var key := "far:%d" % kind
	if not _made.has(key):
		if kind < CHARRED:
			_made[key] = _snowy(Trees.far_pine(kind - SNOWY), "far_pine")
		elif kind < OAK:
			_made[key] = _bare(kind % 4, "charcoal" if kind < DEAD else "oak_bark", false)
		else:
			_made[key] = _cards(kind - OAK)
	return _made[key]


## How many times its usual size a kind grows.
static func scale_of(kind: int) -> float:
	return 2.3 if kind >= OAK else 1.0


static func _snowy(mesh: ArrayMesh, leaves: String) -> ArrayMesh:
	var out: ArrayMesh = mesh.duplicate()
	var look: ShaderMaterial = Trees.leaves(leaves).duplicate()
	look.set_shader_parameter("frost", 0.9)
	out.surface_set_material(out.get_surface_count() - 1, look)
	return out


## A trunk with its needles gone: a few broken boughs, and a top that snapped off in some.
static func _bare(variant: int, bark: String, close: bool) -> ArrayMesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 1201 + variant * 37
	var kit := Shapes.new(1201 + variant * 37)
	var tall: float = [8.6, 5.2, 9.8, 3.4][variant]
	var lean := Vector3(luck.randf_range(-0.9, 0.9), 0, luck.randf_range(-0.9, 0.9))
	var snapped: bool = variant % 2 == 1
	var spine := PackedVector3Array()
	var wide := PackedFloat32Array()
	var rings := 7 if close else 3
	for i in rings:
		var f := float(i) / (rings - 1)
		spine.append(Vector3(0, -0.25 + f * (tall + 0.25), 0) + lean * f * f)
		wide.append(lerpf(0.27, 0.13 if snapped else 0.02, pow(f, 0.8)))
	if snapped:  # Splintered, and not sawn flat.
		spine.append(spine[-1] + Vector3(0.10, 0.45, 0.05))
		wide.append(0.01)
	Trees._limb(kit, bark, spine, wide, 8 if close else 4, 0.5 if close else 0.0, 4)
	for i in (16 if close else 5):
		var f := luck.randf_range(0.22, 0.95)
		var root: Vector3 = Trees._along(spine, f * tall)
		var turn := i * 2.4 + luck.randf_range(-0.4, 0.4)
		var out := Vector3(cos(turn), luck.randf_range(-0.35, 0.30), sin(turn))
		var long := (1.0 - f * 0.75) * luck.randf_range(0.5, 1.9)
		Trees._limb(kit, bark, PackedVector3Array([root, root + out * long * 0.55, root + out * long + Vector3.DOWN * long * 0.22]), PackedFloat32Array([0.05, 0.03, 0.006]), 4 if close else 3, 0.0, 0)
	return kit.build()


## Three crossed pictures of an oak.
static func _cards(variant: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var side := Vector3(cos(i * PI / 3.0), 0, sin(i * PI / 3.0)) * 4.0
		var corners: Array[Vector3] = [-side, side, side + Vector3.UP * 8.0, -side + Vector3.UP * 8.0]
		var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			tool.set_normal((corners[k] * Vector3(1, 0, 1) / 4.0 + Vector3.UP * 0.7).normalized())
			tool.set_color(Color(0, 0.5, 0))
			tool.set_uv((uvs[k] + Vector2(variant, 0)) * Vector2(1.0 / Trees.OAKS, 1))
			tool.add_vertex(corners[k])
	var mesh := tool.commit()
	var look := ShaderMaterial.new()
	look.shader = load("res://art/foliage.gdshader")
	look.set_shader_parameter("spray", load("res://art/textures/far_oak_color.png"))
	look.set_shader_parameter("sway", 0.0)
	mesh.surface_set_material(0, look)
	return mesh
