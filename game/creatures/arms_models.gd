extends RefCounted
## The looks of the goblins' weapons, built from the same pieces as parts and tools.
## Held ones stand along Y like the tools in models.gd, and point forward along -Z.

const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK

static var _made: Dictionary = {}


static func has(kind: String) -> bool:
	return kind in ["skillet", "boot", "kettle", "jar", "keg", "lid", "worn_boot", "slime"]


static func mesh(kind: String) -> Mesh:
	if not _made.has(kind):
		var kit := Shapes.new(41 + hash(kind))
		match kind:
			"skillet": _skillet(kit)
			"lid": _lid(kit)
			"boot": _launcher(kit)
			"worn_boot": _boot(kit, Transform3D.IDENTITY)
			"kettle": _kettle(kit)
			"jar": _jar(kit)
			"keg": _keg(kit)
			"slime": _slime(kit)
		_made[kind] = kit.build()
	return _made[kind]


static func _skillet(kit: Shapes) -> void:
	kit.bar(Vector3(0, -0.26, 0), Vector3(0, 0.16, 0), 0.046, 0.026, Z, "iron_bar", 0.002)
	kit.hoop(Vector3(0, -0.12, 0), Y, 0.029, 0.17, 0.008, "leather", 12)
	kit.hoop(Vector3(0, -0.285, 0), Z, 0.026, 0.016, 0.010, "iron_bar", 12)
	# A deep pan, its floor to the front, with a fat rim.
	kit.turned(Vector3(0, 0.33, -0.035), Z, [Vector2(0, 0.0), Vector2(0, 0.15), Vector2(0.055, 0.185), Vector2(0.062, 0.185), Vector2(0.062, 0.174), Vector2(0.014, 0.142), Vector2(0.014, 0.0)], "iron_plate", 28, 0.001)
	for x: float in [-0.022, 0.022]:
		kit.rivet(Vector3(x, 0.165, 0.016), Z, "iron_bar", 0.009)
	# One side was hit by something large.
	kit.stone(Vector3(0.07, 0.36, -0.036), Vector3(0.045, 0.05, 0.006), "iron_bar", 0.1, 0.2, Basis.IDENTITY, 3)


static func _lid(kit: Shapes) -> void:
	kit.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(0, 0.27), Vector2(0.014, 0.28), Vector2(0.028, 0.265), Vector2(0.06, 0.18), Vector2(0.082, 0.07), Vector2(0.085, 0.0)], "copper_plate", 32, 0.003)
	# The inside, which its holder sees.
	kit.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(0.077, 0.0), Vector2(0.074, 0.07), Vector2(0.052, 0.176), Vector2(0.020, 0.258), Vector2(0.0, 0.27)], "copper_plate", 32, 0.003)
	kit.hoop(Vector3(0, 0, 0.0), Z, 0.283, 0.024, 0.016, "iron_bar", 32)
	kit.turned(Vector3(0, 0, -0.082), Vector3.FORWARD, [Vector2(0, 0.018), Vector2(0.022, 0.016), Vector2(0.03, 0.034), Vector2(0.052, 0.030), Vector2(0.058, 0.0)], "brass", 14)
	kit.bar(Vector3(-0.07, 0, 0.035), Vector3(0.07, 0, 0.035), 0.05, 0.018, Z, "leather", 0.003)
	for i in 6:
		var way := Vector3(cos(i * TAU / 6.0), sin(i * TAU / 6.0), 0)
		kit.rivet(way * 0.232 + Vector3(0, 0, -0.046), Vector3.FORWARD, "iron_bar", 0.011)


## An old work boot with an iron toe, its sole down and its toe to the front.
static func _boot(kit: Shapes, at: Transform3D) -> void:
	var p := func(v: Vector3) -> Vector3: return at * v
	kit.stone(p.call(Vector3(0, 0.03, -0.05)), Vector3(0.055, 0.045, 0.12), "leather", 0.45, 0.06, at.basis, 4)
	kit.stone(p.call(Vector3(0, 0.035, -0.135)), Vector3(0.058, 0.046, 0.058), "iron_plate", 0.3, 0.05, at.basis, 4)
	kit.bar(p.call(Vector3(0, -0.018, -0.18)), p.call(Vector3(0, -0.018, 0.075)), 0.108, 0.022, at.basis * Y, "oak_beam", 0.003)
	kit.bar(p.call(Vector3(0, -0.032, 0.02)), p.call(Vector3(0, -0.032, 0.078)), 0.10, 0.028, at.basis * Y, "iron_bar", 0.002)
	kit.turned(p.call(Vector3(0, 0.03, 0.03)), at.basis * Y, [Vector2(0, 0.055), Vector2(0.10, 0.052), Vector2(0.15, 0.062), Vector2(0.155, 0.050), Vector2(0.10, 0.040)], "leather", 16, 0.004)
	for i in 3:
		kit.bar(p.call(Vector3(-0.034, 0.072 + i * 0.03, -0.045 + i * 0.016)), p.call(Vector3(0.034, 0.078 + i * 0.03, -0.045 + i * 0.016)), 0.010, 0.010, at.basis * Y, "rope", 0.002)


static func _launcher(kit: Shapes) -> void:
	# A stock to hold, and over it a cradle with a fat coil behind the boot.
	kit.bar(Vector3(0, -0.24, 0.07), Vector3(0, 0.12, 0.0), 0.055, 0.075, Z, "oak_beam", 0.006, "oak_end")
	kit.hoop(Vector3(0, -0.08, 0.04), Y, 0.044, 0.13, 0.008, "leather", 12)
	kit.bar(Vector3(0, 0.15, 0.26), Vector3(0, 0.15, -0.30), 0.085, 0.06, Y, "oak_beam", 0.006, "oak_end")
	for x: float in [-0.062, 0.062]:
		kit.bar(Vector3(x, 0.20, 0.20), Vector3(x, 0.20, -0.24), 0.022, 0.05, Y, "iron_bar", 0.002)
	for i in 9:
		kit.hoop(Vector3(0, 0.235, 0.19 - i * 0.026), Z, 0.048, 0.011, 0.011, "iron_bar", 14)
	kit.turned(Vector3(0, 0.235, 0.20), Z, [Vector2(0, 0.0), Vector2(0, 0.062), Vector2(0.025, 0.062), Vector2(0.025, 0.0)], "iron_plate", 14)
	_boot(kit, Transform3D(Basis.IDENTITY, Vector3(0, 0.215, -0.14)))
	# The winding crank at the side.
	kit.pipe(Vector3(0.05, 0.16, 0.13), Vector3(0.13, 0.16, 0.13), 0.011, "iron_bar")
	kit.bar(Vector3(0.13, 0.16, 0.13), Vector3(0.13, 0.085, 0.10), 0.018, 0.014, X, "iron_bar", 0.001)
	kit.pipe(Vector3(0.125, 0.085, 0.10), Vector3(0.18, 0.085, 0.10), 0.014, "oak_beam")
	kit.hoop(Vector3(0, 0.15, -0.25), Z, 0.062, 0.035, 0.012, "rope", 12)


static func _kettle(kit: Shapes) -> void:
	kit.bar(Vector3(0, -0.26, 0.0), Vector3(0, 0.12, 0.0), 0.046, 0.046, Z, "oak_beam", 0.006, "oak_end")
	kit.hoop(Vector3(0, -0.10, 0), Y, 0.034, 0.14, 0.008, "leather", 12)
	# A round copper belly with a lid, a long spout and a whistle.
	kit.turned(Vector3(0, 0.12, 0.03), Y, [Vector2(0, 0.0), Vector2(0, 0.075), Vector2(0.04, 0.115), Vector2(0.10, 0.125), Vector2(0.16, 0.095), Vector2(0.185, 0.055), Vector2(0.19, 0.0)], "copper_plate", 24, 0.003)
	kit.hoop(Vector3(0, 0.215, 0.03), Y, 0.130, 0.022, 0.010, "iron_bar", 24)
	kit.turned(Vector3(0, 0.305, 0.03), Y, [Vector2(0, 0.058), Vector2(0.012, 0.058), Vector2(0.022, 0.02), Vector2(0.05, 0.022), Vector2(0.055, 0.0)], "brass", 16)
	kit.pipe(Vector3(0, 0.22, -0.08), Vector3(0, 0.27, -0.24), 0.026, "copper_plate")
	kit.pipe(Vector3(0, 0.27, -0.235), Vector3(0, 0.27, -0.42), 0.018, "copper_plate")
	kit.turned(Vector3(0, 0.27, -0.40), Vector3.FORWARD, [Vector2(0, 0.022), Vector2(0.02, 0.026), Vector2(0.06, 0.036), Vector2(0.06, 0.026), Vector2(0.02, 0.014)], "brass", 16)
	kit.pipe(Vector3(0.05, 0.28, 0.0), Vector3(0.07, 0.36, 0.0), 0.011, "brass")
	kit.turned(Vector3(0.07, 0.355, 0.0), Y, [Vector2(0, 0.0), Vector2(0, 0.018), Vector2(0.035, 0.02), Vector2(0.045, 0.0)], "brass", 12)
	# Coals in a little pan underneath.
	kit.turned(Vector3(0, 0.055, 0.03), Y, [Vector2(0, 0.0), Vector2(0, 0.06), Vector2(0.04, 0.085), Vector2(0.046, 0.078), Vector2(0.02, 0.0)], "iron_plate", 16)
	for i in 5:
		kit.stone(Vector3(cos(i * 1.3) * 0.05, 0.095, 0.03 + sin(i * 1.3) * 0.05), Vector3.ONE * 0.018, "embers", 0.3, 0.3, Basis.IDENTITY, 2)


static func _jar(kit: Shapes) -> void:
	kit.turned(Vector3(0, 0.02, 0), Y, [Vector2(0, 0.0), Vector2(0, 0.055), Vector2(0.05, 0.088), Vector2(0.12, 0.092), Vector2(0.17, 0.062), Vector2(0.20, 0.058), Vector2(0.215, 0.068), Vector2(0.215, 0.0)], "furnace_brick", 20, 0.003)
	# A rag tied over the top, and slime getting out anyway.
	kit.turned(Vector3(0, 0.225, 0), Y, [Vector2(-0.03, 0.078), Vector2(0.0, 0.072), Vector2(0.02, 0.05), Vector2(0.028, 0.0)], "canvas", 14, 0.008)
	kit.hoop(Vector3(0, 0.205, 0), Y, 0.072, 0.018, 0.012, "rope", 14)
	for i in 4:
		var way := Vector3(cos(i * 1.7 + 0.4), 0, sin(i * 1.7 + 0.4))
		kit.stone(way * 0.082 + Vector3(0, 0.165 - i * 0.022, 0), Vector3(0.018, 0.045 + i * 0.008, 0.014), "marsh_slime", 0.05, 0.12, Basis.IDENTITY, 3)


static func _keg(kit: Shapes) -> void:
	kit.turned(Vector3(0, 0.0, 0), Y, [Vector2(0, 0.0), Vector2(0, 0.098), Vector2(0.07, 0.122), Vector2(0.14, 0.128), Vector2(0.21, 0.122), Vector2(0.28, 0.098), Vector2(0.28, 0.0)], "oak_board", 18, 0.003)
	for y: float in [0.035, 0.095, 0.185, 0.245]:
		kit.hoop(Vector3(0, y, 0), Y, 0.118 if y in [0.035, 0.245] else 0.132, 0.022, 0.010, "iron_bar", 22)
	kit.hoop(Vector3(0, 0.285, 0), Y, 0.024, 0.02, 0.012, "iron_bar", 10)
	kit.pipe(Vector3(0, 0.28, 0), Vector3(0.02, 0.36, 0), 0.007, "rope", 8)
	kit.pipe(Vector3(0.02, 0.355, 0), Vector3(0.055, 0.40, 0.01), 0.007, "rope", 8)
	kit.stone(Vector3(0.058, 0.405, 0.01), Vector3.ONE * 0.013, "embers", 0.1, 0.3, Basis.IDENTITY, 2)
	# Its warning, painted over and nailed on crooked.
	kit.bar(Vector3(-0.07, 0.13, -0.132), Vector3(0.07, 0.15, -0.132), 0.07, 0.012, Vector3.FORWARD, "goblin_red_wood", 0.003)


static func _slime(kit: Shapes) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	for i in 11:
		var turn := i * 2.4
		var far := 0.0 if i == 0 else luck.randf_range(0.5, 1.25)
		var size := 0.95 if i == 0 else luck.randf_range(0.28, 0.6)
		kit.stone(Vector3(cos(turn) * far, 0.0, sin(turn) * far), Vector3(size, 0.05, size * luck.randf_range(0.7, 1.0)), "marsh_slime", 0.02, 0.10, Basis.IDENTITY, 4)
