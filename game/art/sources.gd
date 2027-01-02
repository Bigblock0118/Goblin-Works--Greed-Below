class_name Sources
## Where loose materials come from: dead roots and boughs for sticks, flint set in a rock face, reeds
## by the water, and pitch that bleeds from a pine. Each is two meshes: what a goblin takes, on the
## body that is aimed at, and what is left behind, which was there all along.

const World := preload("res://world.gd")
const STICKS := 0  # The kinds of scrap, as the rules number them.
const FLINT := 1
const REEDS := 2
const PITCH := 3
enum Form { BUSH, BOUGH, ROOTS }  # What sticks come from: a dead bush, a bough on the ground, or roots on a wall.


## Puts one of these in the scenery and returns the body to aim at. `out` faces away from the wall or trunk
## it is on. Anything on a wall is laid on the rock as it really is there, piece by piece.
static func add(scenery: Node3D, world: World, kind: int, sids: Array, at: Vector3, out := Vector3.BACK, form := Form.BUSH) -> StaticBody3D:
	var turn := Basis.looking_at(-out, Vector3.UP)
	var taken := Shapes.new(int(sids[0]) * 13 + 5)
	var left := Shapes.new(int(sids[0]) * 13 + 6)
	var on_wall := func(x: float, y: float) -> Vector3: return turn.inverse() * (_wall(world, at + turn * Vector3(x, y, 0), out) - at)
	var full := Node3D.new()
	var bare := Node3D.new()
	var box := AABB(Vector3(-0.5, 0, -0.5), Vector3(1.0, 1.1, 1.0))
	match kind:
		FLINT:
			box = AABB(Vector3(-0.8, -0.6, -0.55), Vector3(1.6, 1.2, 1.1))
			_flint(taken, left, on_wall)
		REEDS:
			box = AABB(Vector3(-0.75, 0, -0.45), Vector3(1.5, 1.2, 0.9))
			_reeds(full, bare, sids.size(), int(sids[0]))
		PITCH:
			box = AABB(Vector3(-0.3, -0.65, -0.3), Vector3(0.6, 1.1, 0.6))
			_pitch(taken, left)
		STICKS when form == Form.ROOTS:
			box = AABB(Vector3(-0.8, -0.9, -0.5), Vector3(1.6, 2.2, 1.0))
			_roots(taken, left, on_wall)
		STICKS when form == Form.BOUGH:
			box = AABB(Vector3(-0.9, 0, -0.55), Vector3(1.8, 0.9, 1.1))
			_dead_wood(taken, left, true)
		_:
			_dead_wood(taken, left, false)
	_show(full, taken)
	_show(bare, left)
	return place(scenery, kind, sids, Transform3D(turn, at), full, bare, box)


## The same for a source made elsewhere. `full` is what is taken and `bare` is what stays, both with z
## facing whoever takes it, and `box` is where to aim, in the same space.
static func place(scenery: Node3D, kind: int, sids: Array, pose: Transform3D, full: Node3D, bare: Node3D, box: AABB) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.transform = pose
	body.collision_layer = 2  # Aimed at, but never walked into.
	body.set_meta("sids", sids)
	body.set_meta("source", true)
	body.set_meta("tag", "scrap:%d:%d" % [kind, sids[0]])
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = box.size
	shape.position = box.get_center()
	body.add_child(shape)  # First, because the view turns it off once everything is taken.
	body.add_child(full)
	scenery.add_child(body)
	bare.name = "Left%d" % sids[0]
	bare.transform = pose
	scenery.add_child(bare)
	return body


static func _show(under: Node3D, kit: Shapes) -> void:
	var mesh := kit.build()
	if mesh.get_surface_count() == 0:
		return
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.visibility_range_end = 70.0
	under.add_child(shown)


## The rock straight behind a place, or in front of it if the place is inside.
static func _wall(world: World, at: Vector3, out: Vector3) -> Vector3:
	var on := at + out * 1.6
	for i in 90:
		if world.land_distance(on) <= 0.0:
			break
		on -= out * 0.04
	return on


## A weathered band across the rock with dark nodules bedded in it. What is left is the band and the
## sockets they sat in.
static func _flint(taken: Shapes, left: Shapes, on_wall: Callable) -> void:
	var luck := left._luck
	var band := func(x: float) -> float: return 0.1 * sin(x * 2.3) + 0.09 * x
	for i in 17:  # It swells and thins, and dies out at both ends.
		var x := lerpf(-1.2, 1.2, i / 16.0) + luck.randf_range(-0.04, 0.04)
		var thick := 0.05 + 0.11 * (1.0 - absf(x) / 1.2) * luck.randf_range(0.7, 1.2)
		var at: Vector3 = on_wall.call(x, band.call(x))
		left.stone(at - Vector3(0, 0, 0.01), Vector3(0.2, thick, 0.085), "quarry_rock", 0.25, 0.3, Basis(Vector3.BACK, 0.12 + luck.randf_range(-0.2, 0.2)), 5)
	for i in 11:
		var x := lerpf(-0.85, 0.85, i / 10.0) + luck.randf_range(-0.05, 0.05)
		var at: Vector3 = on_wall.call(x, band.call(x) + luck.randf_range(-0.07, 0.07))
		var wide := luck.randf_range(0.065, 0.12)
		var lean := Basis(Vector3.BACK, luck.randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, luck.randf_range(-0.4, 0.4))
		# Knobbly, and two thirds of it still in the rock.
		taken.stone(at + Vector3(0, 0, 0.065), Vector3(wide * 1.5, wide, wide), "flint", 0.25, 0.22, lean, 5)
		taken.stone(at + lean * Vector3(wide * 1.1, wide * 0.3, 0.06), Vector3(wide * 0.7, wide * 0.6, wide * 0.8), "flint", 0.25, 0.22, lean, 4)
		left.stone(at + Vector3(0, 0, 0.055), Vector3(wide * 1.25, wide * 0.85, 0.045), "charcoal", 0.1, 0.25, lean, 3)


## Roots that came through the wall, crept down it and died. The thin ones snap off.
static func _roots(taken: Shapes, left: Shapes, on_wall: Callable) -> void:
	var luck := left._luck
	for i in 14:
		var thick := i % 4 == 0
		var x := lerpf(-0.75, 0.75, i / 13.0) + luck.randf_range(-0.07, 0.07)
		var y := luck.randf_range(1.0, 1.75)
		var long := luck.randf_range(1.3, 2.1) if thick else luck.randf_range(0.8, 1.6)
		var drift := luck.randf_range(-0.35, 0.35)
		var spine := PackedVector3Array()
		var wide := PackedFloat32Array()
		for k in 7:
			var gone := k / 6.0
			var on: Vector3 = on_wall.call(x + drift * gone + 0.07 * sin(gone * 7.0 + i), y - long * gone)
			# It comes out of the rock, clings to it, and hangs clear at the end.
			spine.append(on + Vector3(0, 0, lerpf(-0.06, 0.05, minf(gone * 3.0, 1.0)) + (0.0 if thick else 0.14 * gone * gone)))
			wide.append((0.055 if thick else 0.021) * (1.0 - gone * 0.72))
		Trees._limb(left if thick else taken, "oak_bark", spine, wide, 8 if thick else 5, 0.0, 0)
		if not thick:
			Trees._limb(left, "oak_bark", spine.slice(0, 2), wide.slice(0, 2), 5, 0.0, 0)  # The stub it snaps off from.
			for side: float in [-1.0, 1.0]:
				var from := spine[3 if side < 0.0 else 4]
				Trees._limb(taken, "oak_bark", PackedVector3Array([from, from + Vector3(side * 0.09, -0.08, 0.04), from + Vector3(side * 0.13, -0.24, 0.05)]), PackedFloat32Array([0.011, 0.008, 0.003]), 4, 0.0, 0)


## A dead bush, or a bough that came down: a few thick limbs that stay, and the dry wood that snaps off them.
static func _dead_wood(taken: Shapes, left: Shapes, fallen: bool) -> void:
	var luck := left._luck
	var limbs := 2 if fallen else 5
	for i in limbs:
		var way := Vector3(1.0 if i == 0 else 0.75, 0.13 + i * 0.12, 0.15 if i == 0 else -0.6).normalized() if fallen else Vector3(cos(i * 2.4) * 0.45, 1.0, sin(i * 2.4) * 0.45).normalized()
		var foot := Vector3(-0.95 + i * 0.6, 0.07, 0.0) if fallen else Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.07 - Vector3(0, 0.06, 0)
		var long := (1.9 if i == 0 else 1.1) if fallen else luck.randf_range(0.5, 0.75)
		var bend := Vector3(luck.randf_range(-0.1, 0.1), luck.randf_range(0.0, 0.08), luck.randf_range(-0.1, 0.1))
		var girth := (0.085 - i * 0.025) if fallen else luck.randf_range(0.034, 0.05)
		var tip := foot + way * long
		Trees._limb(left, "oak_bark", PackedVector3Array([foot, foot.lerp(tip, 0.5) + bend, tip]), PackedFloat32Array([girth, girth * 0.75, girth * 0.5]), 9, 0.0, 0)
		Trees._cut(left, tip, way, girth * 0.5, 9)
		if fallen:
			Trees._cut(left, foot, -way, girth, 9)
		for k in 7 if fallen else 4:
			var along := lerpf(0.3, 1.0, k / (6.0 if fallen else 3.0))
			var from := foot.lerp(tip, along) + bend * sin(along * PI)
			var turn := k * 2.4 + i
			var side := way.cross(Vector3.UP if absf(way.y) < 0.8 else Vector3.RIGHT).normalized().rotated(way, turn)
			if fallen:
				side.y = absf(side.y) + 0.15  # None of them grow into the ground.
			var reach := (side * 0.8 + way * 0.75 + Vector3.UP * (0.0 if fallen else 0.45)).normalized()
			var size := luck.randf_range(0.45, 0.8)
			var elbow := from + reach * size * 0.5 + Vector3(0, luck.randf_range(-0.04, 0.05), 0)
			var end := from + reach * size
			Trees._limb(taken, "oak_bark", PackedVector3Array([from, elbow, end]), PackedFloat32Array([0.019, 0.013, 0.004]), 5, 0.0, 0)
			Trees._limb(left, "oak_bark", PackedVector3Array([from, from + reach * 0.07]), PackedFloat32Array([0.02, 0.017]), 5, 0.0, 0)
			for twig in 3:
				var at := from.lerp(elbow, 0.5 + twig * 0.2) if twig < 2 else elbow.lerp(end, 0.45)
				var off := reach.rotated(side.cross(reach).normalized() if side.cross(reach).length() > 0.01 else Vector3.UP, 0.8 if twig % 2 else -0.8)
				Trees._limb(taken, "oak_bark", PackedVector3Array([at, at + off * 0.13, at + off * 0.25 + Vector3(0, 0.03, 0)]), PackedFloat32Array([0.009, 0.006, 0.002]), 4, 0.0, 0)


## Clumps along one side of a shallow pool. Cut, they leave a stubble.
static func _reeds(full: Node3D, bare: Node3D, count: int, salt: int) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = salt * 7 + 3
	var stubble := Undergrowth._blades(salt + 41, 26, 0.3, 0.07, 0.17, 0.008, 0.02, Color(0.070, 0.082, 0.040), Color(0.230, 0.235, 0.120))
	for i in count + 3:
		var at := Vector3(lerpf(-0.75, 0.75, float(i) / (count + 2)), 0.0, luck.randf_range(-0.22, 0.22))
		for under: Array in [[full, BiomePlants.reeds()], [bare, stubble]]:
			var clump := MeshInstance3D.new()
			clump.mesh = under[1]
			clump.position = at
			clump.rotation.y = luck.randf() * TAU
			clump.scale = Vector3.ONE * luck.randf_range(0.75, 1.1)
			clump.visibility_range_end = 70.0
			(under[0] as Node3D).add_child(clump)


## Pitch runs down from a split in the bark, in a few long tears that have set.
static func _pitch(taken: Shapes, left: Shapes) -> void:
	left.stone(Vector3(0, 0.16, -0.03), Vector3(0.03, 0.17, 0.035), "oak_end", 0.2, 0.3, Basis.IDENTITY, 4)
	for run: Array in [[-0.035, 0.1, 0.52, 0.016], [0.0, 0.16, 0.78, 0.021], [0.03, 0.12, 0.36, 0.014], [0.05, 0.02, 0.5, 0.01]]:
		var spine := PackedVector3Array()
		var wide := PackedFloat32Array()
		for k in 10:
			var gone := k / 9.0
			spine.append(Vector3(run[0] * (1.0 + gone * 0.9) + 0.008 * sin(gone * 9.0 + run[0] * 90.0), run[1] - run[2] * gone, 0.004 - absf(run[0]) * 0.12))
			wide.append(run[3] * (0.75 + 0.3 * sin(gone * 11.0 + run[1] * 30.0) + (0.55 if k == 8 else 0.0)) * (0.3 if k == 9 else 1.0))
		Trees._limb(taken, "pitch", spine, wide, 8, 0.0, 0)
	for i in 3:
		taken.stone(Vector3(0.012 * (i - 1), 0.2 - i * 0.05, 0.004), Vector3(0.026, 0.035, 0.022), "pitch", 0.1, 0.3, Basis.IDENTITY, 4)


## A round, uneven pool a few centimetres deep, with stones about its rim.
static func pool(size := 1.45, salt := 0) -> Node3D:
	const AROUND := 28
	var out_of := Node3D.new()
	out_of.name = "Pool"
	var rim: Array[Vector3] = []
	for i in AROUND:
		var turn := TAU * i / AROUND
		var wide := size * (1.0 + 0.097 * sin(turn * 3.0 + 0.6 + salt) + 0.055 * sin(turn * 5.0 + 2.0 + salt))
		rim.append(Vector3(cos(turn) * wide, 0, sin(turn) * wide * 0.95))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 3:
		for i in AROUND:
			for corner: Array in [[i, 0], [i + 1, 1], [i, 1], [i, 0], [i + 1, 0], [i + 1, 1]]:
				var out := (ring + int(corner[1])) / 3.0
				var at := rim[int(corner[0]) % AROUND] * out
				st.set_normal(Vector3.UP)
				st.set_color(Color(lerpf(0.6, 0.15, out), 0, 0))
				st.set_uv(Vector2(at.x, at.z))
				st.set_uv2(Vector2(0.5, 3.0))
				st.add_vertex(at)
	st.generate_tangents()
	# It is so shallow that it has to be murky to show at all.
	var look: ShaderMaterial = Water.look().duplicate()
	look.set_shader_parameter("murk", 9.0)
	look.set_shader_parameter("speed", 0.5)
	out_of.add_child(Water.node(st.commit(), look))
	var kit := Shapes.new(hash("pool") + salt)
	for i in AROUND:
		if i % 7 == 3:
			continue
		var wide := 0.12 + 0.13 * absf(sin(i * 2.7))
		var at := rim[i] * (1.0 + 0.06 * sin(i * 1.9)) + Vector3.UP * (wide * 0.15 - 0.05)
		kit.stone(at, Vector3(wide * 1.3, wide * 0.7, wide), "loose_rock", 0.3, 0.22, Basis(Vector3.UP, i * 1.7), 3)
	var stones := MeshInstance3D.new()
	stones.mesh = kit.build()
	out_of.add_child(stones)
	return out_of
