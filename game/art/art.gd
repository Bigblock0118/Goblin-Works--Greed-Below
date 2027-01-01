class_name Art
## Which material everything in the game wears, and the shapes that wear it.
## The style is described in docs/art-style.md.

const FOLDER := "res://art/materials/%s.tres"

## Every buildable part. `face` covers it, `ends` is the cut across the grain,
## and `frame` is a raised strap along every edge. A test fails if a part is missing here.
const PARTS := {
	"beam": {"face": "oak_beam", "ends": "oak_end"},
	"deck": {"face": "oak_planks", "ends": "oak_end"},
	"hinge": {"face": "iron_plate"},
	"ram": {"face": "copper_plate", "frame": "iron_bar"},
	"winch": {"face": "oak_planks", "frame": "iron_bar"},
	"wheel": {"face": "oak_planks", "frame": "copper_plate"},
	"miner": {"face": "iron_plate", "frame": "copper_plate"},
	"crusher": {"face": "cut_stone", "frame": "iron_bar"},
	"smelter": {"face": "furnace_brick", "frame": "copper_plate"},
	"chest": {"face": "oak_planks", "frame": "brass"},
	"bin": {"face": "oak_beam", "frame": "iron_bar"},
}
## The fixed map, by the first word of a box's tag.
const PLACES := {
	"ground": {"face": "grass"},
	"ledge": {"face": "cut_stone"},
	"steps": {"face": "cut_stone"},
	"cliff": {"face": "quarry_rock"},
	"ramp": {"face": "gravel"},
	"cell": {"face": "earth"},
	"bench": {"face": "oak_planks", "ends": "oak_end", "frame": "iron_bar"},
	"web": {"face": "spider_silk"},
}
const SILK := "spider_silk"
const BEVEL := 0.015
const STRAP := 0.07
const STRAP_RISE := 0.012

static var _materials: Dictionary = {}
static var _meshes: Dictionary = {}


## A material by name. A name with no material shows as bright pink and reports an error.
static func material(name: String) -> Material:
	if not _materials.has(name):
		if ResourceLoader.exists(FOLDER % name):
			_materials[name] = load(FOLDER % name)
		else:
			push_error("No material called '%s' in res://art/materials." % name)
			var missing := StandardMaterial3D.new()
			missing.albedo_color = Color.MAGENTA
			missing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_materials[name] = missing
	return _materials[name]


static func part(kind: String, size: Vector3, silk := false) -> ArrayMesh:
	var look: Dictionary = PARTS.get(kind, {"face": kind})
	if silk:
		look = look.merged({"face": SILK, "ends": SILK}, true)
	return box(size, look)


## `at` is where the box stands, so that neighbouring blocks of ground line up.
static func place(tag: String, size: Vector3, at: Vector3) -> ArrayMesh:
	var name := tag.get_slice(":", 0)
	return box(size, PLACES.get(name, {"face": name}), at, 0.0 if name in ["ground", "cell", "cliff"] else BEVEL)


## A box whose textures keep their real size however large it is. Grain runs along x.
static func box(size: Vector3, look: Dictionary, at := Vector3.ZERO, bevel := BEVEL) -> ArrayMesh:
	# Every texture repeats within 4 m, so blocks that far apart can share a mesh.
	var shift := at.posmod(4.0)
	var key := [size, look, shift, bevel]
	if _meshes.has(key):
		return _meshes[key]
	var mesh := ArrayMesh.new()
	var half := size / 2.0
	bevel = minf(bevel, half[half.min_axis_index()] * 0.5)
	var faces := _start()
	var ends := _start()
	var has_ends: bool = look.has("ends")
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var is_end := has_ends and axis == 0
			_face(ends if is_end else faces, half, axis, side, bevel, shift, is_end)
	if bevel > 0.0:
		_bevels(faces, half, bevel, shift)
	_finish(mesh, faces, look.face)
	if has_ends:
		_finish(mesh, ends, look.ends)
	if look.has("frame"):
		var frame := _start()
		for axis in 3:
			var bar := Vector3.ONE * STRAP / 2.0
			bar[axis] = half[axis] + STRAP_RISE
			for i in 4:
				var middle := Vector3.ZERO
				middle[(axis + 1) % 3] = (half[(axis + 1) % 3] + STRAP_RISE - STRAP / 2.0) * (1.0 if i & 1 else -1.0)
				middle[(axis + 2) % 3] = (half[(axis + 2) % 3] + STRAP_RISE - STRAP / 2.0) * (1.0 if i & 2 else -1.0)
				for face in 3:
					for side: float in [-1.0, 1.0]:
						_face(frame, bar, face, side, 0.0, middle, false, middle)
		_finish(mesh, frame, look.frame)
	_meshes[key] = mesh
	return mesh


static func _start() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _finish(mesh: ArrayMesh, tool: SurfaceTool, material_name: String) -> void:
	tool.generate_tangents()
	tool.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material(material_name))


## Texture position in metres for a point seen along `axis`.
static func _uv(point: Vector3, axis: int) -> Vector2:
	match axis:
		0: return Vector2(point.z, -point.y)
		1: return Vector2(point.x, point.z)
	return Vector2(point.x, -point.y)


static func _vertex(tool: SurfaceTool, point: Vector3, normal: Vector3, uv: Vector2) -> void:
	tool.set_normal(normal)
	tool.set_uv(uv)
	tool.add_vertex(point)


static func _face(tool: SurfaceTool, half: Vector3, axis: int, side: float, bevel: float, shift: Vector3, fit: bool, middle := Vector3.ZERO) -> void:
	var a := (axis + 1) % 3
	var b := (axis + 2) % 3
	var normal := Vector3.ZERO
	normal[axis] = side
	var points: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var point := Vector3.ZERO
		point[axis] = half[axis] * side
		point[a] = (half[a] - bevel) * corner.x
		point[b] = (half[b] - bevel) * corner.y
		points.append(point)
	# Ends show whole rings: as many squares side by side as fit.
	var across := Vector2(maxf(1.0, roundf(half.z / half.y)), maxf(1.0, roundf(half.y / half.z)))
	for i: int in ([0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]):
		var uv := _uv(points[i] + shift, axis)
		if fit:
			uv = (Vector2(points[i].z / half.z, -points[i].y / half.y) * 0.5 + Vector2(0.5, 0.5)) * across
		_vertex(tool, points[i] + middle, normal, uv)


## Rounds every edge and corner. Each vertex keeps the normal of the face it touches.
static func _bevels(tool: SurfaceTool, half: Vector3, bevel: float, shift: Vector3) -> void:
	for axis in 3:  # Edges between the faces along `a` and `b`, running along `axis`.
		var a := (axis + 1) % 3
		var b := (axis + 2) % 3
		for i in 4:
			var sa := 1.0 if i & 1 else -1.0
			var sb := 1.0 if i & 2 else -1.0
			var on_a := Vector3.ZERO
			on_a[a] = half[a] * sa
			on_a[b] = (half[b] - bevel) * sb
			var on_b := Vector3.ZERO
			on_b[a] = (half[a] - bevel) * sa
			on_b[b] = half[b] * sb
			var along := Vector3.ZERO
			along[axis] = half[axis] - bevel
			var na := Vector3.ZERO
			na[a] = sa
			var nb := Vector3.ZERO
			nb[b] = sb
			var quad := [[on_a - along, na], [on_b - along, nb], [on_b + along, nb], [on_a + along, na]]
			for j: int in ([0, 2, 1, 0, 3, 2] if sa * sb > 0.0 else [0, 1, 2, 0, 2, 3]):
				_vertex(tool, quad[j][0], quad[j][1], _uv(quad[j][0] + shift, a))
	for i in 8:
		var sign := Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)
		var inner := half - Vector3.ONE * bevel
		for axis: int in ([0, 2, 1] if sign.x * sign.y * sign.z > 0.0 else [0, 1, 2]):
			var point := inner
			point[axis] = half[axis]
			var normal := Vector3.ZERO
			normal[axis] = sign[axis]
			_vertex(tool, point * sign, normal, _uv(point * sign + shift, 1))


## Late-afternoon quarry light: a warm low sun, cool shade and a little haze.
static func light(parent: Node) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	parent.add_child(sun)
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = Color(0.25, 0.43, 0.63)
	sky_look.sky_horizon_color = Color(0.78, 0.76, 0.68)
	sky_look.ground_horizon_color = Color(0.62, 0.58, 0.5)
	sky_look.ground_bottom_color = Color(0.4, 0.36, 0.31)
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = sky_look
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.7, 0.64)
	env.fog_density = 0.002
	env.fog_sky_affect = 0.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
