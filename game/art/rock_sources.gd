class_name RockSources
## Where the other loose materials come from: ore, coal, limestone and crystal still held in a ledge that
## breaks the ground, clay in a cut bank, slime on a rotten log, oil that seeps between stones. What is
## left after they are taken stays, with the holes they came out of. See sources.gd for the rest.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const World := preload("res://world.gd")
const SLIME := 4  # The kinds of scrap, as the rules number them.
const CLAY := 5
const COPPER := 6
const OIL := 7
const COAL := 8
const LIMESTONE := 9
const CRYSTAL := 10
const SILVER := 11
const BOX := AABB(Vector3(-0.65, 0.0, -0.45), Vector3(1.3, 0.85, 1.1))


## Puts a source of any kind in the scenery, standing on the ground at `at` and seen from `out`.
static func add(scenery: Node3D, world: World, kind: int, sids: Array, at: Vector3, out := Vector3.BACK) -> StaticBody3D:
	match kind:
		Sources.STICKS:
			return Sources.add(scenery, world, kind, sids, at, out, Sources.Form.BOUGH if int(sids[0]) % 2 else Sources.Form.BUSH)
		Sources.REEDS:
			var pool := Sources.pool(0.7, int(sids[0]))
			pool.position = at + Y * 0.02 - out * 0.75
			scenery.add_child(pool)
			return Sources.add(scenery, world, kind, sids, at, out)
		Sources.PITCH:
			var pine := Shapes.new(int(sids[0]))
			pine.turned(at - Y * 0.3, Y + X * 0.04, [Vector2(0, 0.42), Vector2(0.35, 0.29), Vector2(1.3, 0.25), Vector2(2.1, 0.22), Vector2(2.5, 0.1), Vector2(2.3, 0.0)], "pine_bark", 14, 0.03)
			_show(scenery, pine)
			_solid(scenery, at + Y * 0.9, Vector3(0.5, 2.0, 0.5))
			return Sources.add(scenery, world, kind, sids, at + Y * 1.15 + out * 0.27 + X * 0.05, out)
	var full := Shapes.new(int(sids[0]) * 17 + 1)
	var bare := Shapes.new(int(sids[0]) * 17 + 2)
	match kind:
		SLIME: _slime(full, bare)
		CLAY: _clay(full, bare)
		OIL: _oil(full, bare)
		LIMESTONE: _limestone(full, bare)
		CRYSTAL: _crystal(full, bare)
		Sources.FLINT: _ledge(full, bare, "flint", "limestone", 0.065)
		COPPER: _ledge(full, bare, "copper_ore", "", 0.085)
		SILVER: _ledge(full, bare, "silver", "", 0.05)
		COAL: _ledge(full, bare, "coal_lump", "coal_seam", 0.085)
	var taken := Node3D.new()
	var left := Node3D.new()
	_show(taken, full)
	_show(left, bare)
	var turn := Basis.looking_at(-out, Y)
	if kind != OIL:
		_solid(scenery, at + turn * Vector3(0, 0.22, -0.2), Vector3(1.1, 0.5, 0.55), turn)
	return Sources.place(scenery, kind, sids, Transform3D(turn, at), taken, left, BOX)


static func _show(under: Node3D, kit: Shapes) -> void:
	var look := MeshInstance3D.new()
	look.mesh = kit.build()
	look.visibility_range_end = 90.0
	under.add_child(look)


static func _solid(scenery: Node3D, at: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var body := StaticBody3D.new()
	body.set_meta("tag", "scenery")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.transform = Transform3D(turn, at)
	body.add_child(shape)
	scenery.add_child(body)


## Rock that shows through the soil, with a seam of something across its face. The lumps come out, and
## the dark sockets stay.
static func _ledge(full: Shapes, bare: Shapes, lump: String, band: String, size: float) -> void:
	var luck := bare._luck
	for stone: Array in [[Vector3(-0.34, 0.16, -0.16), Vector3(0.38, 0.34, 0.3)], [Vector3(0.28, 0.2, -0.2), Vector3(0.4, 0.42, 0.32)], [Vector3(-0.02, 0.44, -0.34), Vector3(0.42, 0.26, 0.28)], [Vector3(0.68, 0.03, 0.02), Vector3(0.2, 0.17, 0.2)], [Vector3(-0.72, 0.02, 0.06), Vector3(0.18, 0.14, 0.17)]]:
		bare.stone(stone[0], stone[1], "quarry_rock", 0.5, 0.11, Basis(Y, luck.randf_range(-0.35, 0.35)) * Basis(Z, luck.randf_range(-0.12, 0.12)), 5)
	for i in 9:
		var x := lerpf(-0.62, 0.62, i / 8.0)
		var high := 0.27 + 0.07 * sin(i * 1.3) + x * 0.14
		var deep := 0.10 + 0.045 * cos(x * 9.0)
		if band != "":
			bare.stone(Vector3(x, high, deep - 0.05), Vector3(0.1, 0.06, 0.06), band, 0.5, 0.2, Basis(Y, luck.randf()), 2)
		else:
			# Stained rock about the vein, which says what it holds even when it is empty.
			bare.stone(Vector3(x, high, deep - 0.055), Vector3(0.09, 0.035, 0.055), lump, 0.4, 0.25, Basis(Y, luck.randf()), 2)
		if i % 2 == 0 or i == 3:
			bare.stone(Vector3(x, high, deep - 0.012), Vector3(size, size * 0.85, 0.03), "earth", 0.2, 0.2, Basis.IDENTITY, 2)
			full.stone(Vector3(x, high, deep + 0.015), Vector3(size * 1.15, size, size * 0.9) * full._luck.randf_range(0.85, 1.25), lump, 0.35, 0.2, Basis(Y, full._luck.randf() * 3.0), 4)
	for i in 3:
		full.stone(Vector3(-0.3 + i * 0.27, 0.05, 0.27 + 0.06 * (i % 2)), Vector3.ONE * size * full._luck.randf_range(0.8, 1.2), lump, 0.35, 0.2, Basis(Y, i * 1.7), 4)


## Beds of pale stone, split along the grain by frost. The loose top slabs lift off.
static func _limestone(full: Shapes, bare: Shapes) -> void:
	for course in 4:
		for i in 3:
			var at := Vector3((i - 1) * 0.42 + course * 0.03, 0.06 + course * 0.115, -0.16 - course * 0.05)
			bare.stone(at, Vector3(0.23, 0.06, 0.34 - course * 0.03), "limestone", 0.82, 0.07, Basis(Y, bare._luck.randf_range(-0.09, 0.09)), 4)
	for i in 3:
		full.stone(Vector3(-0.38 + i * 0.37, 0.53 + 0.045 * (i % 2), -0.3), Vector3(0.2, 0.05, 0.22), "limestone", 0.85, 0.06, Basis(Y, 0.25 * i - 0.2) * Basis(Z, 0.05 * i), 4)
	for i in 2:
		full.stone(Vector3(-0.25 + i * 0.55, 0.17, 0.27), Vector3(0.19, 0.045, 0.2), "limestone", 0.85, 0.06, Basis(Y, 0.4 - i) * Basis(X, 0.75), 4)


## Crystal grows out of a split rock, every point from the one root.
static func _crystal(full: Shapes, bare: Shapes) -> void:
	for side: float in [-1.0, 1.0]:
		bare.stone(Vector3(side * 0.4, 0.14, -0.1), Vector3(0.34, 0.36, 0.36), "quarry_rock", 0.5, 0.12, Basis(Z, side * -0.22) * Basis(Y, side), 5)
	bare.stone(Vector3(0, 0.1, -0.35), Vector3(0.4, 0.34, 0.25), "quarry_rock", 0.5, 0.12, Basis.IDENTITY, 5)
	for i in 11:
		var lean := Vector3(full._luck.randf_range(-0.55, 0.55), 1.0, full._luck.randf_range(-0.25, 0.6)).normalized()
		var long := full._luck.randf_range(0.22, 0.62) * (1.0 - absf(lean.x) * 0.5)
		var thick := long * 0.13 + 0.015
		var root := Vector3(lean.x * 0.25, 0.08, lean.z * 0.2 - 0.02)
		full.turned(root, lean, [Vector2(0, thick * 0.8), Vector2(long * 0.75, thick), Vector2(long, 0.0)], "crystal_raw", 6)
		bare.turned(root, lean, [Vector2(0, thick * 0.9), Vector2(0.07 + 0.03 * (i % 3), thick * 0.85), Vector2(0.05, 0.0)], "crystal_raw", 6)


## A bank somebody cut back with a spade. The next few spits stand ready, wet side out.
static func _clay(full: Shapes, bare: Shapes) -> void:
	bare.stone(Vector3(0, 0.1, -0.28), Vector3(0.78, 0.4, 0.42), "earth", 0.35, 0.1, Basis.IDENTITY, 7)
	bare.stone(Vector3(0, 0.13, -0.05), Vector3(0.6, 0.27, 0.24), "clay_wet", 0.75, 0.07, Basis.IDENTITY, 6)
	bare.stone(Vector3(0.05, -0.03, 0.3), Vector3(0.55, 0.07, 0.3), "clay_wet", 0.4, 0.14, Basis.IDENTITY, 5)
	for i in 5:
		full.stone(Vector3(-0.42 + i * 0.21, 0.17 + 0.02 * (i % 2), 0.19), Vector3(0.095, 0.16, 0.08), "clay_wet", 0.8, 0.07, Basis(Y, 0.1 * (i - 2)) * Basis(X, -0.14), 4)
	full.stone(Vector3(0.2, 0.08, 0.42), Vector3(0.13, 0.08, 0.1), "clay_wet", 0.5, 0.12, Basis(Y, 0.6), 4)


## Slime likes a log that has lain in the wet. It sags off it in curtains.
static func _slime(full: Shapes, bare: Shapes) -> void:
	bare.turned(Vector3(-0.85, 0.17, -0.1), Vector3(1, 0.05, 0.06), [Vector2(0.1, 0.0), Vector2(0, 0.17), Vector2(0.5, 0.2), Vector2(1.2, 0.18), Vector2(1.7, 0.15), Vector2(1.62, 0.0)], "oak_bark", 14, 0.03)
	bare.turned(Vector3(0.2, 0.3, -0.1), Vector3(0.25, 1, 0.2), [Vector2(0, 0.06), Vector2(0.3, 0.035), Vector2(0.33, 0.0)], "oak_bark", 8, 0.01)
	for i in 6:
		var x := -0.62 + i * 0.25
		full.stone(Vector3(x, 0.35, -0.06), Vector3(0.15, 0.05, 0.13), "marsh_slime", 0.25, 0.2, Basis(Y, i * 0.8), 5)
		full.stone(Vector3(x + 0.03, 0.22 - 0.03 * (i % 3), 0.1), Vector3(0.06, 0.15, 0.05), "marsh_slime", 0.2, 0.2, Basis.IDENTITY, 5)
		bare.stone(Vector3(x, 0.345, -0.06), Vector3(0.07, 0.015, 0.06), "marsh_slime", 0.2, 0.2, Basis(Y, i * 0.8), 3)
	full.stone(Vector3(-0.1, 0.02, 0.27), Vector3(0.42, 0.035, 0.17), "marsh_slime", 0.2, 0.18, Basis.IDENTITY, 6)


## Oil that comes up by itself and lies black between the stones it has stained.
static func _oil(full: Shapes, bare: Shapes) -> void:
	for i in 9:
		var out := X.rotated(Y, TAU * i / 9.0 + bare._luck.randf() * 0.25)
		bare.stone(out * bare._luck.randf_range(0.5, 0.62) * Vector3(1, 1, 0.8) + Y * 0.03, Vector3(0.15, 0.1, 0.12) * bare._luck.randf_range(0.75, 1.4), "loose_rock", 0.4, 0.17, Basis(Y, bare._luck.randf() * 3.0), 4)
	bare.stone(Vector3(0, -0.03, 0), Vector3(0.52, 0.05, 0.42), "earth", 0.3, 0.1, Basis.IDENTITY, 6)
	full.turned(Vector3(0, 0.0, 0), Y, [Vector2(0, 0.47), Vector2(0.03, 0.43), Vector2(0.036, 0.2), Vector2(0.036, 0.0)], "pitch", 26, 0.02)
	for i in 3:
		full.stone(Vector3(-0.15 + i * 0.16, 0.035, 0.1 * (i % 2)), Vector3(0.05, 0.03, 0.05), "pitch", 0.1, 0.05, Basis.IDENTITY, 5)
