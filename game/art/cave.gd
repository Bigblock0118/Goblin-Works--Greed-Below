class_name Cave
extends Node3D
## What makes the underground look like it: bare wet rock where no daylight reaches, dripstone,
## rubble and dim fungus in the natural caves, and the shaft of daylight in the great cavern.

const Geo := preload("res://geo.gd")
enum Kind { SPIKE, HANG, RUBBLE, FUNGUS }
const SEEN := [40.0, 42.0, 34.0, 42.0]  # No farther than land is made around the player, or they snap in with it.
const ROOF := 3.0  # Land this far above a place keeps the daylight and the rain off it.
const DARK := Color(0.085, 0.100, 0.120)  # What the cavern fades to.
const DARK_THICK := 0.020  # How much of that there is in a metre.
const BOUNCE := 0.28  # Daylight from the shaft that reaches the rest of the cavern.
const MIDDLE := Vector3(360, -42, 88)  # Of the cavern.
const STEP := 2.0  # Cover is looked up on a grid this wide.

static var _meshes: Array[Mesh] = []
static var _hollows: Array[AABB] = []

var _shaft: SpotLight3D
var _dark: MeshInstance3D
var _deep := 0.0  # 1 once the eye has been in the cavern for a moment.


## The daylight that falls down the Roaring Sink into the cavern.
func _init() -> void:
	name = "Cave"
	_shaft = SpotLight3D.new()
	_shaft.position = Vector3(363, 12, 91)
	_shaft.spot_range = 78.0
	_shaft.spot_angle = 15.0
	_shaft.spot_angle_attenuation = 0.6
	_shaft.spot_attenuation = 0.35
	_shaft.light_color = Color(0.70, 0.80, 0.92)
	_shaft.light_volumetric_fog_energy = 5.0
	_shaft.light_specular = 0.3
	_shaft.shadow_enabled = false
	_shaft.visible = false
	add_child(_shaft)
	# Land is only made near the player. Past that is plain dark, not sky: walls and a lid that face
	# inwards, so nobody sees them from the tunnels, with a hole for the shaft.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := 43.0
	var hole := 17.0
	for turn in 4:
		var way := Basis(Vector3.UP, turn * PI / 2.0)
		for corner: Vector3 in [Vector3(-far, -12, -far), Vector3(far, 15, -far), Vector3(far, -12, -far), Vector3(-far, -12, -far), Vector3(-far, 15, -far), Vector3(far, 15, -far),
				Vector3(-far, 15, -far), Vector3(hole, 15, -hole), Vector3(far, 15, -far), Vector3(-far, 15, -far), Vector3(-hole, 15, -hole), Vector3(hole, 15, -hole)]:
			tool.add_vertex(way * corner)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.disable_fog = true
	black.albedo_color = DARK
	_dark = MeshInstance3D.new()
	_dark.mesh = tool.commit()
	_dark.material_override = black
	_dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dark.position = MIDDLE
	_dark.visible = false
	add_child(_dark)
	_shaft.look_at_from_position(_shaft.position, Vector3(358, -46, 86), Vector3.FORWARD)


## `under` is whether the player is in the dark. Call it after Daylight.show_time().
func show_light(eye: Vector3, under: bool, time: float, sky: Daylight, delta: float) -> void:
	_shaft.visible = under and eye.distance_squared_to(MIDDLE) < 90.0 * 90.0
	_shaft.light_energy = 9.0 * lerpf(0.12, 1.0, Daylight.parts(time).z)
	var inside := in_cavern(eye)
	_dark.visible = inside
	_deep = move_toward(_deep, float(inside), delta * 0.8)
	if _deep > 0.0:
		# The dark closes in with distance, as haze does outside. The open shaft lifts it by day.
		var day := lerpf(0.3, 1.0, Daylight.parts(time).z)
		var air := DARK.srgb_to_linear() * day
		_dark.material_override.albedo_color = air.linear_to_srgb()
		sky.env.ambient_light_energy += BOUNCE * day * _deep
		RenderingServer.global_shader_parameter_set("haze_air", Vector4(air.r, air.g, air.b, DARK_THICK * _deep))
		RenderingServer.global_shader_parameter_set("haze_mist", Vector4.ZERO)
		RenderingServer.global_shader_parameter_set("haze_sun", Vector4.ZERO)
		sky.show_air()


## Which points of a chunk have a roof of land over them: 1 for each that does. Nothing if none do.
## It also takes the grass off those points, and marks them in UV for land.gdshader.
static func shelter(world: RefCounted, arrays: Array, chunk: Vector3i) -> PackedByteArray:
	var low := Vector3(chunk) * Ground.SIDE
	var tops: Dictionary = {}
	var any := false
	for x in range(0, int(Ground.SIDE / STEP) + 1):
		for z in range(0, int(Ground.SIDE / STEP) + 1):
			var top: float = world.land_top(low.x + x * STEP, low.z + z * STEP)
			tops[Vector2i(x, z)] = top
			any = any or top > low.y + ROOF
	var out := PackedByteArray()
	if not any:
		return out
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var soils: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var marks := PackedVector2Array()
	marks.resize(points.size())
	out.resize(points.size())
	var found := false
	for i in points.size():
		var at := points[i]
		# All round it, so that the foot of a cliff doesn't count.
		var x := clampi(floori((at.x - low.x) / STEP), 0, int(Ground.SIDE / STEP) - 1)
		var z := clampi(floori((at.z - low.z) / STEP), 0, int(Ground.SIDE / STEP) - 1)
		if at.y + ROOF >= minf(minf(tops[Vector2i(x, z)], tops[Vector2i(x + 1, z)]), minf(tops[Vector2i(x, z + 1)], tops[Vector2i(x + 1, z + 1)])):
			continue
		found = true
		out[i] = 1
		marks[i] = Vector2(1, 0)
		var soil := soils[i]
		soils[i] = Color(0.0, soil.g + soil.r * 0.55, soil.b, soil.a + soil.r * 0.45)
	if not found:
		return PackedByteArray()
	arrays[Mesh.ARRAY_COLOR] = soils
	arrays[Mesh.ARRAY_TEX_UV] = marks
	return out


## Dripstone and fungus for the natural caves. Mines that players dig stay bare.
static func strew(body: Node3D, arrays: Array, chunk: Vector3i, covered: PackedByteArray) -> void:
	for old in body.get_children():
		if old.has_meta("dripstone"):
			old.queue_free()
	var middle := (Vector3(chunk) + Vector3.ONE * 0.5) * Ground.SIDE
	if covered.is_empty() or not _natural(middle):
		return
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var spots: Array[PackedFloat32Array] = []
	for kind in Kind.size():
		spots.append(PackedFloat32Array())
	for i in points.size():
		if covered[i] == 0:
			continue
		var at := points[i]
		var up := normals[i].y
		var luck := Undergrowth._hash(at)
		var stand := Land.noise_at(at * 2.3)  # They grow in groups, with bare stretches between.
		if up < -0.55:
			if luck < 0.10 * smoothstep(0.02, 0.4, stand):
				_put(spots[Kind.HANG], at - middle, luck, 0.5 + pow(Undergrowth._hash(at * 3.0), 3.0) * 3.2, true)
		elif up > 0.75:
			if luck < 0.05 * smoothstep(0.1, 0.45, stand):
				_put(spots[Kind.SPIKE], at - middle, luck, 0.35 + pow(Undergrowth._hash(at * 3.0), 2.0) * 0.75, false)
			elif luck > 0.955:
				_put(spots[Kind.RUBBLE], at - middle, luck, 0.3 + pow(Undergrowth._hash(at * 5.0), 3.0) * 1.0, false)
			elif luck > 0.94 and stand < -0.25:
				_put(spots[Kind.FUNGUS], at - middle, luck, 0.6 + Undergrowth._hash(at * 7.0) * 0.8, false)
	for kind in Kind.size():
		if spots[kind].is_empty():
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _mesh(kind)
		many.instance_count = spots[kind].size() / 12
		many.buffer = spots[kind]
		var node := MultiMeshInstance3D.new()
		node.set_meta("dripstone", true)
		node.multimesh = many
		node.position = middle
		Undergrowth.softly(node, SEEN[kind], 7.0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind == Kind.FUNGUS else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		body.add_child(node)


## Whether a place is in the great cavern. That counts as underground even below its open shaft.
static func in_cavern(at: Vector3) -> bool:
	return at.y < -26.0 and absf(at.x - MIDDLE.x) < 40.0 and absf(at.z - MIDDLE.z) < 40.0


static func _natural(at: Vector3) -> bool:
	if _hollows.is_empty():
		for carve in Geo.carves():
			_hollows.append(AABB(carve.at - carve.half, carve.half * 2.0).grow(5.0))
	for hollow in _hollows:
		if hollow.has_point(at):
			return true
	return false


static func _put(into: PackedFloat32Array, at: Vector3, luck: float, size: float, hangs: bool) -> void:
	var turn := luck * 997.0
	var wide := size if not hangs else sqrt(size)
	var c := cos(turn) * wide
	var s := sin(turn) * wide
	into.append_array([c, 0.0, s, at.x, 0.0, size, 0.0, at.y + (0.12 if hangs else -0.06) , -s, 0.0, c, at.z])


static func _mesh(kind: int) -> Mesh:
	if _meshes.is_empty():
		_meshes = [_drips(21, 4, 1.0), _drips(22, 6, -1.0), _rubble(), _fungus()]
	return _meshes[kind]


## A cluster of dripstone, pointing up or down.
static func _drips(seed_by: int, count: int, way: float) -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = seed_by
	var kit := Shapes.new(seed_by)
	for i in count:
		var tall := luck.randf_range(0.25, 0.6) if i > 0 else 1.0
		var wide := tall * luck.randf_range(0.13, 0.19) + 0.03
		var foot := Vector3(luck.randf_range(-0.38, 0.38), 0, luck.randf_range(-0.38, 0.38)) * float(i > 0)
		var lean := Vector3(luck.randf_range(-0.05, 0.05), way, luck.randf_range(-0.05, 0.05))
		kit.turned(foot, lean, [Vector2(-0.1, wide * 1.5), Vector2(tall * 0.08, wide), Vector2(tall * 0.3, wide * 0.68), Vector2(tall * 0.55, wide * 0.46),
				Vector2(tall * 0.8, wide * 0.24), Vector2(tall, 0.004)], "loose_rock", 8, wide * 0.22)
	return kit.build()


static func _rubble() -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 24
	var kit := Shapes.new(24)
	for i in 4:
		var size := luck.randf_range(0.12, 0.42)
		kit.stone(Vector3(luck.randf_range(-0.5, 0.5), size * 0.3, luck.randf_range(-0.5, 0.5)), Vector3(size, size * 0.7, size * 0.85), "loose_rock", 0.35, 0.22,
				Basis.from_euler(Vector3(i * 0.4, i * 2.0, i * 0.3)), 4)
	return kit.build()


## Small pale caps, lit faintly from within. They hint at the floor without lighting it.
static func _fungus() -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 26
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var at := Vector3(luck.randf_range(-0.3, 0.3), 0, luck.randf_range(-0.3, 0.3))
		var tall := luck.randf_range(0.05, 0.22)
		var wide := tall * luck.randf_range(0.35, 0.6)
		var rings := [Vector2(0.008, 0.0), Vector2(0.006, tall), Vector2(wide, tall * 0.88), Vector2(wide * 0.75, tall * 1.12), Vector2(0.0, tall * 1.25)]
		for r in rings.size() - 1:
			for k in 7:
				var corners: Array[Vector3] = []
				for step: Array in [[r, k], [r + 1, k], [r + 1, k + 1], [r, k + 1]]:
					var turn: float = TAU * step[1] / 7.0
					corners.append(at + Vector3(cos(turn) * rings[step[0]].x, rings[step[0]].y, sin(turn) * rings[step[0]].x))
				for c: int in [0, 1, 2, 0, 2, 3]:
					tool.set_color(Color(1, 1, 1) if r >= 1 else Color(0.25, 0.25, 0.25))
					tool.add_vertex(corners[c])
	tool.generate_normals()
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(0.44, 0.45, 0.37)
	look.roughness = 0.45
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.emission_enabled = true
	look.emission = Color(0.20, 0.27, 0.19)
	look.emission_energy_multiplier = 0.55
	var mesh := tool.commit()
	mesh.surface_set_material(0, look)
	return mesh
