class_name Trees
## The trees: bent trunks and limbs with real bark, hung with sprays of scanned needles and leaves.
## art/trees/make_sprays.py lays out the sprays. Every variant always grows the same way.

const PINES := 4  # How many different pines there are.
const OAKS := 3
## Past this distance a pine is a few flat pictures of itself.
const FAR := 62.0
const SWAP := 6.0  # Metres of walking over which one turns into the other.
const STUMP_HIGH := 0.52

static var _made: Dictionary = {}


## The pine nearby, its far-off stand-in, or both on one node.
static func pine_node(variant: int, size := 1.0) -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = pine(variant)
	node.scale = Vector3.ONE * size
	swapped(node, FAR, false)
	var far := MeshInstance3D.new()
	far.mesh = far_pine(variant)
	swapped(far, FAR, true)
	far.visibility_range_begin = FAR - SWAP - 8.0
	node.add_child(far)
	return node


## Lets a tree and its flat picture change places grain by grain, `far` from the eye, so that neither
## snaps in.
static func swapped(node: GeometryInstance3D, far: float, is_picture: bool) -> void:
	if is_picture:
		node.material_override = _swapping((node as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) if node is MultiMeshInstance3D else (node as MeshInstance3D).mesh.surface_get_material(0), far, true)
		return
	var tree: MeshInstance3D = node
	for i in tree.mesh.get_surface_count():
		tree.set_surface_override_material(i, _swapping(tree.mesh.surface_get_material(i), far, false))
	tree.visibility_range_end = far + 8.0  # Measured from the middle of the tree, not from its foot.


static func _swapping(look: Material, far: float, is_picture: bool) -> ShaderMaterial:
	var key := "swap:%d:%d:%s" % [look.get_instance_id(), int(far), is_picture]
	if not _made.has(key):
		var own: ShaderMaterial
		if look is ShaderMaterial:
			own = look.duplicate()
		else:
			var bark: ORMMaterial3D = look
			own = ShaderMaterial.new()
			own.shader = load("res://art/bark.gdshader")
			own.set_shader_parameter("tint", bark.albedo_color)
			own.set_shader_parameter("scale", Vector2(bark.uv1_scale.x, bark.uv1_scale.y))
			own.set_shader_parameter("albedo", bark.albedo_texture)
			own.set_shader_parameter("bumps", bark.normal_texture)
			own.set_shader_parameter("orm", bark.orm_texture)
		own.set_shader_parameter("swap", Vector2(far - SWAP, far))
		own.set_shader_parameter("is_picture", is_picture)
		_made[key] = own
	return _made[key]


## A mountain spruce: a straight tapering trunk, dead stubs low down, and boughs that sag and
## lift again at their tips, long below and short above.
static func pine(variant := 0) -> ArrayMesh:
	variant %= PINES
	var key := "pine:%d" % variant
	if _made.has(key):
		return _made[key]
	var luck := RandomNumberGenerator.new()
	luck.seed = 701 + variant * 29
	var kit := Shapes.new(701 + variant * 29)
	var tall: float = [9.4, 10.8, 8.3, 11.6][variant]
	var bare: float = [1.5, 2.3, 1.1, 2.8][variant]  # Where the boughs begin.
	var reach: float = [2.25, 2.05, 2.1, 2.2][variant]
	var girth := 0.20 + tall * 0.009
	var sway := Vector3(luck.randf_range(-0.2, 0.2), 0, luck.randf_range(-0.2, 0.2))
	var spine := PackedVector3Array()
	var wide := PackedFloat32Array()
	for i in 11:
		var f := pow(i / 10.0, 1.5)
		spine.append(Vector3(0, -0.2 + f * (tall + 0.2), 0) + sway * sin(f * PI) + Vector3(sway.z, 0, -sway.x) * f * 0.8)
		wide.append(lerpf(girth, 0.018, pow(f, 0.85)))
	_limb(kit, "pine_bark", spine, wide, 10, 0.55, 5)
	var on_trunk := func(y: float) -> Vector3: return _along(spine, y)
	for i in 9:  # Dead boughs, broken off short.
		var y := luck.randf_range(0.9, bare + 0.9)
		var turn := i * 2.4 + luck.randf_range(-0.5, 0.5)
		var root: Vector3 = on_trunk.call(y)
		var out := Vector3(cos(turn), luck.randf_range(-0.35, 0.05), sin(turn))
		var long := luck.randf_range(0.35, 1.1)
		_limb(kit, "pine_bark", PackedVector3Array([root, root + out * long * 0.5, root + out * long + Vector3.DOWN * long * 0.18]), PackedFloat32Array([0.032, 0.022, 0.006]), 4, 0.0, 0)
	var mesh := kit.build()
	var needles := SurfaceTool.new()
	needles.begin(Mesh.PRIMITIVE_TRIANGLES)
	var boughs := roundi(tall * 10.0)
	for i in boughs:
		var f := pow((i + 0.5) / boughs, 1.12)
		var turn := i * 2.39996 + luck.randf_range(-0.3, 0.3)
		var y := lerpf(bare, tall - 0.35, f)
		# Longest a little way up, and never quite even.
		var long := (reach * pow(1.0 - f, 0.82) * lerpf(0.72, 1.0, smoothstep(0.0, 0.14, f)) + 0.38) * luck.randf_range(0.74, 1.14)
		if f < 0.7 and luck.randf() < 0.07:
			continue
		var pitch := lerpf(-0.42, 0.55, pow(f, 1.5)) + luck.randf_range(-0.10, 0.10)
		var out := Vector3(cos(turn) * cos(pitch), sin(pitch), sin(turn) * cos(pitch))
		var tone := luck.randf()
		_bough(needles, on_trunk.call(y), out, long, long * lerpf(0.62, 0.50, f), long * lerpf(0.20, 0.03, f), luck.randf_range(-0.25, 0.25), lerpf(0.55, 1.0, f), tone)
		if f < 0.72:  # Hanging growth under the long boughs, so that the crown has an inside.
			_bough(needles, on_trunk.call(y - 0.12), out.rotated(Vector3.UP, 0.5), long * 0.66, long * 0.44, long * 0.26, luck.randf_range(-0.7, 0.7), 0.4, tone * 0.5)
	for i in 3:  # The leading shoot.
		_bough(needles, on_trunk.call(tall - 0.75), (Vector3.UP * 3.0 + Vector3(cos(i * 2.1), 0, sin(i * 2.1))).normalized(), 1.0, 0.34, 0.0, i * 1.05, 1.0, 0.8)
	needles.generate_tangents()
	needles.index()
	mesh.shadow_mesh = null  # It has one surface fewer than the finished pine.
	needles.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, leaves("pine"))
	mesh.shadow_mesh = Shapes.shadow_of(mesh)
	_made[key] = mesh
	return mesh


## Three upright pictures of a pine, set crosswise. `variant` picks the picture.
static func far_pine(variant := 0) -> ArrayMesh:
	variant %= PINES
	var key := "far_pine:%d" % variant
	if _made.has(key):
		return _made[key]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var side := Vector3(cos(i * PI / 3.0), 0, sin(i * PI / 3.0)) * 3.0
		var corners: Array[Vector3] = [-side, side, side + Vector3.UP * 12.0, -side + Vector3.UP * 12.0]
		var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			tool.set_normal((corners[k] * Vector3(1, 0, 1) / 3.0 + Vector3.UP * 0.6).normalized())
			tool.set_color(Color(0, 0.5, 0))
			tool.set_uv((uvs[k] + Vector2(variant, 0)) * Vector2(1.0 / PINES, 1))
			tool.add_vertex(corners[k])
	var mesh := tool.commit()
	mesh.surface_set_material(0, leaves("far_pine"))
	_made[key] = mesh
	return mesh


## An old quarry oak without its stump: a leaning trunk that forks into crooked limbs under a
## broad, broken crown.
static func oak(variant := 0) -> ArrayMesh:
	variant %= OAKS
	var key := "oak:%d" % variant
	if _made.has(key):
		return _made[key]
	var luck := RandomNumberGenerator.new()
	luck.seed = 501 + variant * 31
	var kit := Shapes.new(501 + variant * 31)
	var fork := Vector3(luck.randf_range(-0.3, 0.3), luck.randf_range(2.3, 2.7), luck.randf_range(-0.3, 0.3))
	var spine := PackedVector3Array([Vector3(0, STUMP_HIGH - 0.06, 0), Vector3(0, 0.9, 0), Vector3(fork.x * 0.1 + 0.05, 1.5, fork.z * 0.1 - 0.04), Vector3(fork.x * 0.6, 2.05, fork.z * 0.6), fork])
	_limb(kit, "oak_bark", spine, PackedFloat32Array([0.335, 0.31, 0.28, 0.27, 0.25]), 12, 0.30, 5)
	var ends: Array[Vector3] = []
	var limbs := 5
	for i in limbs + 1:
		var turn := i * TAU / limbs + luck.randf_range(-0.35, 0.35)
		var up := luck.randf_range(0.22, 0.95) if i < limbs else 2.6
		var way := Vector3(cos(turn), up, sin(turn)).normalized()
		_fork(kit, luck, fork - Vector3(0, 0.12, 0), way, luck.randf_range(1.6, 2.3), 0.15, 0, ends)
	var mesh := kit.build()
	var heart := Vector3.ZERO
	for at in ends:
		heart += at / ends.size()
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	for at in ends:
		for i in 12:
			var off := Vector3(luck.randfn(0, 0.40), luck.randfn(0.02, 0.27), luck.randfn(0, 0.40))
			_leaf_card(crown, at + off, heart, 0.46, 2.5, luck)
	crown.generate_tangents()
	crown.index()
	mesh.shadow_mesh = null
	crown.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, leaves("oak"))
	mesh.shadow_mesh = Shapes.shadow_of(mesh)
	_made[key] = mesh
	return mesh


## What is left when an oak is felled. The standing trunk grows out of the same shape.
static func stump(variant := 0) -> ArrayMesh:
	var key := "stump:%d" % variant
	if _made.has(key):
		return _made[key]
	var kit := Shapes.new(301 + variant * 17)
	var spine := PackedVector3Array()
	var wide := PackedFloat32Array()
	for y: float in [-0.15, 0.0, 0.12, 0.28, STUMP_HIGH]:
		spine.append(Vector3(0, y, 0))
		wide.append(0.33 if y < STUMP_HIGH else 0.30)  # Inside the trunk, until it falls.
	_limb(kit, "oak_bark", spine, wide, 16, 0.75, 5)
	_cut(kit, Vector3(0, STUMP_HIGH, 0), Vector3.UP, 0.30, 16)
	for i in 5:  # Roots that run out into the ground.
		var turn := i * TAU / 5.0 + kit._luck.randf_range(-0.3, 0.3)
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := Vector3(-out.z, 0, out.x) * kit._luck.randf_range(-0.16, 0.16)
		_limb(kit, "oak_bark", PackedVector3Array([out * 0.24 + Vector3(0, 0.16, 0), out * 0.48 + Vector3(0, 0.02, 0), out * 0.78 + side + Vector3(0, -0.04, 0), out * 1.02 + side * 2.0 + Vector3(0, -0.10, 0)]), PackedFloat32Array([0.13, 0.095, 0.06, 0.03]), 7, 0.0, 0)
	_made[key] = kit.build()
	return _made[key]


## A length of felled oak, 1.5 m long, lying along x.
static func log_piece(variant := 0) -> ArrayMesh:
	var key := "log:%d" % variant
	if _made.has(key):
		return _made[key]
	var kit := Shapes.new(951 + variant * 19)
	var bow := kit._luck.randf_range(-0.03, 0.03)
	var spine := PackedVector3Array([Vector3(-0.76, 0.23, 0), Vector3(-0.3, 0.235, bow), Vector3(0.25, 0.23, bow), Vector3(0.76, 0.225, 0)])
	_limb(kit, "oak_bark", spine, PackedFloat32Array([0.235, 0.225, 0.22, 0.21]), 14, 0.0, 0)
	_cut(kit, spine[0], Vector3.LEFT, 0.235, 14)
	_cut(kit, spine[3], Vector3.RIGHT, 0.21, 14)
	for i in 1 + variant % 2:  # Sawn-off limbs.
		var from := Vector3(-0.25 + i * 0.55, 0.32, 0.06 - i * 0.14)
		var way := Vector3(0.3 - i * 0.6, 0.8, 0.5 - i * 1.1).normalized()
		_limb(kit, "oak_bark", PackedVector3Array([from, from + way * 0.24]), PackedFloat32Array([0.085, 0.06]), 8, 0.0, 0)
		_cut(kit, from + way * 0.24, way, 0.06, 8)
	_made[key] = kit.build()
	return _made[key]


## A length of a great fallen oak, 2.25 m long: the root end, the middle, or where the boughs begin.
static func great_log(seg: int) -> ArrayMesh:
	var key := "great:%d" % seg
	if _made.has(key):
		return _made[key]
	var kit := Shapes.new(4127 + seg * 31)
	const WIDE := [0.86, 0.74, 0.67, 0.56]
	const HIGH := [0.72, 0.66, 0.64, 0.58]
	const SIDEWAYS := [0.06, -0.05, 0.05, -0.08]
	var spine := PackedVector3Array()
	var wide := PackedFloat32Array()
	for i in 10:  # It bends a little between the cuts, and each cut meets the next length's.
		var gone := i / 9.0
		var bend := sin(gone * PI) * 0.05
		spine.append(Vector3(lerpf(-1.125, 1.125, gone), lerpf(HIGH[seg - 1], HIGH[seg], gone) + bend, lerpf(SIDEWAYS[seg - 1], SIDEWAYS[seg], gone) - bend))
		wide.append(lerpf(WIDE[seg - 1], WIDE[seg], gone) * (1.0 + kit._luck.randf_range(-0.07, 0.07) * sin(gone * PI)))
	_limb(kit, "oak_bark", spine, wide, 22, 0.0, 0)
	_cut(kit, spine[0], Vector3.LEFT, wide[0], 22)
	_cut(kit, spine[9], Vector3.RIGHT, wide[9], 22)
	# What grows out of each length: torn roots, a stub or two, or boughs that stand up and prop it.
	var arms: Array = []  # [how far along, turn about the trunk, length, width, how far it leans along]
	match seg:
		1:
			for i in 9:
				arms.append([-0.98 + 0.05 * sin(i * 2.0), i * TAU / 9.0 + 0.2, 0.75 + 0.3 * absf(sin(i * 1.7)), 0.19, -0.35])
		2: arms = [[-0.3, 0.5, 0.75, 0.13, 0.5], [0.55, -0.7, 0.5, 0.15, 0.6]]
		3: arms = [[-0.4, -0.35, 1.25, 0.17, 0.7], [0.15, 0.75, 1.5, 0.2, 0.7], [0.6, -0.9, 1.0, 0.15, 0.9], [0.8, 0.1, 1.3, 0.16, 0.8]]
	for arm: Array in arms:
		var out := Vector3(0, cos(arm[1]), sin(arm[1]))
		var from := Vector3(arm[0], 0.64, 0) + out * 0.45
		var way: Vector3 = (out + Vector3.RIGHT * float(arm[4])).normalized()
		var tip: Vector3 = from + way * (float(arm[2]) + 0.25) + Vector3(0, 0.14, 0)
		var elbow := from.lerp(tip, 0.55) + Vector3(0.1, -0.06, 0.07) * kit._luck.randf_range(-1.0, 1.0)
		_limb(kit, "oak_bark", PackedVector3Array([from, elbow, tip]), PackedFloat32Array([arm[3], arm[3] * 0.72, arm[3] * 0.3]), 9, 0.0, 0)
		_cut(kit, tip, (tip - elbow).normalized(), arm[3] * 0.3, 9)
	_made[key] = kit.build()
	return _made[key]


static func leaves(kind: String) -> ShaderMaterial:
	var key := "leaves:" + kind
	if not _made.has(key):
		var look := ShaderMaterial.new()
		look.shader = load("res://art/foliage.gdshader")
		if kind == "far_pine":
			look.set_shader_parameter("spray", load("res://art/textures/far_pine_color.png"))
			look.set_shader_parameter("sway", 0.0)
			look.set_shader_parameter("tint", Color(1.0, 1.0, 1.0))
		else:
			look.set_shader_parameter("spray", load("res://art/textures/%s_spray_color.png" % kind))
			look.set_shader_parameter("bumps", load("res://art/textures/%s_spray_normal.png" % kind))
			look.set_shader_parameter("tint", Color(0.66, 0.66, 0.66) if kind == "pine" else Color(0.44, 0.41, 0.36))
		_made[key] = look
	return _made[key]


# ------------------------------------------------------------ How things grow

## The point on a trunk at a height.
static func _along(spine: PackedVector3Array, y: float) -> Vector3:
	for i in spine.size() - 1:
		if spine[i + 1].y >= y:
			return spine[i].lerp(spine[i + 1], clampf(inverse_lerp(spine[i].y, spine[i + 1].y, y), 0.0, 1.0))
	return spine[-1]


## Bark around a bent line. `flare` spreads the foot of a trunk into `lobes` root swellings.
static func _limb(kit: Shapes, bark: String, spine: PackedVector3Array, wide: PackedFloat32Array, sides: int, flare: float, lobes: int) -> void:
	var tool := kit._tool(bark)
	var around := maxi(1, roundi(wide[0] * TAU / 0.8))  # Whole tiles, so that the seam closes.
	var metres: float = 1.0 / (Art.material(bark) as BaseMaterial3D).uv1_scale.x
	var rings: Array[Array] = []
	var gone := 0.0
	var side := Vector3.ZERO
	for i in spine.size():
		var way := (spine[mini(i + 1, spine.size() - 1)] - spine[maxi(i - 1, 0)]).normalized()
		if i == 0:
			side = way.cross(Vector3.FORWARD if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
		else:
			gone += spine[i].distance_to(spine[i - 1])
			side = (side - way * side.dot(way)).normalized()
		var up := way.cross(side)
		var ring: Array = []
		for k in sides + 1:
			var turn := k * TAU / sides
			var round := side * cos(turn) + up * sin(turn)
			var swell := 1.0
			if flare > 0.0:
				swell += flare * exp(-maxf(spine[i].y, 0.0) / 0.24) * (0.55 + 0.45 * cos(turn * lobes)) + 0.05 * cos(turn * 3.0 + spine[i].y * 1.3)
			ring.append([spine[i] + round * wide[i] * swell, round, Vector2(float(k) / sides * around * metres, gone)])
		rings.append(ring)
	for i in rings.size() - 1:
		for k in sides:
			kit._quad(tool, rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k])


## The sawn face of a log, with its rings.
static func _cut(kit: Shapes, at: Vector3, way: Vector3, radius: float, sides: int) -> void:
	var tool := kit._tool("oak_end")
	var side := way.cross(Vector3.FORWARD if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var up := way.cross(side)
	for k in sides:
		for corner: Vector2 in [Vector2.ZERO, Vector2.from_angle((k + 1) * TAU / sides), Vector2.from_angle(k * TAU / sides)]:
			kit._put(tool, at + (side * corner.x + up * corner.y) * radius, way, Vector2(0.5, 0.5) + corner * 0.48)


## An oak limb that bends, reaches up again and splits. Notes where leaves grow in `ends`.
static func _fork(kit: Shapes, luck: RandomNumberGenerator, from: Vector3, way: Vector3, long: float, thick: float, depth: int, ends: Array[Vector3]) -> void:
	var spine := PackedVector3Array([from])
	var wide := PackedFloat32Array([thick])
	var at := from
	for i in 3:
		way = (way + Vector3(luck.randfn(0, 0.24), luck.randfn(0.06, 0.16), luck.randfn(0, 0.24))).normalized()
		at += way * long / 3.0
		spine.append(at)
		wide.append(thick * lerpf(1.0, 0.52, (i + 1) / 3.0))
	_limb(kit, "oak_bark", spine, wide, 8 - depth * 2, 0.0, 0)
	if depth == 1:
		ends.append(at)
		return
	ends.append(at + Vector3(0, 0.3, 0))
	for i in 3:
		var turn := Vector3(luck.randfn(0, 0.75), luck.randf_range(-0.35, 0.55), luck.randfn(0, 0.75))
		_fork(kit, luck, spine[3 - i % 2], (way + turn).normalized(), long * luck.randf_range(0.5, 0.72), thick * 0.5, depth + 1, ends)


## One bough: a spray along a bent rib, folded so that its sides hang like a roof.
static func _bough(tool: SurfaceTool, root: Vector3, out: Vector3, long: float, wide: float, sag: float, roll: float, flex: float, tone: float) -> void:
	var side := out.cross(Vector3.UP if absf(out.y) < 0.95 else Vector3.RIGHT).normalized().rotated(out, roll)
	var up := side.cross(out).normalized()
	var flat := Vector3(out.x, 0, out.z).normalized()
	var rows: Array[Array] = []
	for i in 4:
		var u := i / 3.0
		var rib := root + out * long * u + Vector3.DOWN * sag * sin(u * 2.6) * 1.2
		var half := side * wide * 0.5
		var hang := up * wide * -0.17 * sin(clampf(u + 0.25, 0.0, 1.0) * PI)
		# Lit as part of a round crown, not as a flat card.
		var normal := (flat * 0.55 + Vector3.UP * 0.55 + up * 0.35).normalized()
		var color := Color(u * flex, tone, clampf(1.0 - u * 1.35, 0.0, 1.0) * 0.8)
		rows.append([
			[rib - half + hang, (normal - side * 0.35).normalized(), color, Vector2(u, 0)],
			[rib, normal, color, Vector2(u, 0.5)],
			[rib + half + hang, (normal + side * 0.35).normalized(), color, Vector2(u, 1)]])
	for i in 3:
		for j in 2:
			for corner: Array in [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]:
				tool.set_normal(corner[1])
				tool.set_color(corner[2])
				tool.set_uv(corner[3])
				tool.add_vertex(corner[0])


## A spray of oak leaves somewhere in the crown, bent down the middle.
static func _leaf_card(tool: SurfaceTool, at: Vector3, heart: Vector3, half: float, crown: float, luck: RandomNumberGenerator) -> void:
	var from := (at - heart) * Vector3(1.0, 1.3, 1.0)
	var out := from.normalized()
	var face := (out + Vector3(luck.randfn(0, 0.45), luck.randfn(0.25, 0.45), luck.randfn(0, 0.45))).normalized()
	var side := face.cross(Vector3.UP if absf(face.y) < 0.9 else Vector3.RIGHT).normalized().rotated(face, luck.randf() * TAU)
	var along := face.cross(side)
	half *= luck.randf_range(0.8, 1.2)
	var bend := face * half * -0.28
	# Dark inside the crown and under it.
	var color := Color(0.5 + luck.randf() * 0.3, luck.randf(), clampf(1.05 - from.length() / crown - out.y * 0.25, 0.0, 1.0))
	var rows: Array[Array] = []
	for i in 3:
		var u := i - 1.0
		for v: float in [-1.0, 1.0]:
			var spot := at + side * half * u + along * half * v + bend * absf(u)
			rows.append([spot, ((spot - heart).normalized() + face * 0.35).normalized(), Vector2(u * 0.5 + 0.5, v * 0.5 + 0.5)])
	for k: int in [0, 1, 3, 0, 3, 2, 2, 3, 5, 2, 5, 4]:
		tool.set_normal(rows[k][1])
		tool.set_color(color)
		tool.set_uv(rows[k][2])
		tool.add_vertex(rows[k][0])
