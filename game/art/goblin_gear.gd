class_name GoblinGear
## Hats, eyewear and beards, built from the same pieces as the machines.
## Everything is placed on the plain goblin's head, in metres, facing -Z like the goblin.
## To add something, name it in SLOTS and give it a function below.

const SLOTS := {
	"hat": {"none": "No hat", "miner_cap": "Miner's cap", "pot": "Cooking pot", "pointy": "Pointy hat", "helmet": "Riveted helmet", "top_hat": "Top hat"},
	"eyewear": {"none": "Nothing", "goggles": "Goggles", "monocle": "Monocle", "patch": "Eye patch"},
	"beard": {"none": "Clean chin", "goatee": "Goatee", "long": "Long beard", "moustache": "Moustache"},
}
const HAIRY: Array[String] = ["goatee", "long", "moustache"]
const Y := Vector3.UP
## Where hats sit, and how they lean back.
const CROWN := Vector3(0, 1.235, 0.055)
const LEAN := Vector3(0, 1, 0.22)


static func model(kind: String) -> ArrayMesh:
	var kit := Shapes.new(hash(kind))
	match kind:
		"miner_cap": _miner_cap(kit)
		"pot": _pot(kit)
		"pointy": _pointy(kit)
		"helmet": _helmet(kit)
		"top_hat": _top_hat(kit)
		"goggles": _goggles(kit)
		"monocle": _monocle(kit)
		"patch": _patch(kit)
		"goatee": _beard(kit, 26, 0.09)
		"long": _beard(kit, 60, 0.24)
		"moustache": _moustache(kit)
	return kit.build()


static func _miner_cap(kit: Shapes) -> void:
	kit.turned(CROWN, LEAN, [Vector2(-0.012, 0.215), Vector2(0.0, 0.21), Vector2(0.006, 0.155), Vector2(0.05, 0.148), Vector2(0.085, 0.12), Vector2(0.108, 0.07), Vector2(0.116, 0)], "leather", 28, 0.002)
	kit.turned(CROWN, -LEAN, [Vector2(0.012, 0.215), Vector2(0.004, 0.15)], "leather", 28)
	kit.hoop(CROWN + LEAN * 0.02, LEAN, 0.16, 0.022, 0.012, "iron_bar", 28)
	# A candle stuck on the front.
	var holder := CROWN + Vector3(0, 0.045, -0.155)
	kit.turned(holder, Y, [Vector2(0, 0), Vector2(0, 0.03), Vector2(0.012, 0.032), Vector2(0.012, 0.02)], "brass", 14)
	kit.turned(holder + Y * 0.005, Y, [Vector2(0, 0.015), Vector2(0.055, 0.013), Vector2(0.06, 0.006), Vector2(0.058, 0)], "canvas", 12, 0.0015)
	kit.turned(holder + Y * 0.062, Y, [Vector2(0, 0), Vector2(0.008, 0.008), Vector2(0.03, 0)], "embers", 8)


static func _pot(kit: Shapes) -> void:
	var axis := Vector3(0.1, 1, 0.15)
	kit.turned(CROWN - axis * 0.02, axis, [Vector2(0, 0.152), Vector2(0, 0.168), Vector2(0.012, 0.17), Vector2(0.016, 0.16), Vector2(0.11, 0.163), Vector2(0.135, 0.15), Vector2(0.145, 0.12), Vector2(0.147, 0)], "copper_plate", 30, 0.0025)
	for side: float in [-1.0, 1.0]:
		kit.rivet(CROWN + Vector3(side * 0.03, 0.06, 0.16), Vector3(0, 0, 1), "iron_bar", 0.01)
	kit.bar(CROWN + Vector3(0, 0.055, 0.155), CROWN + Vector3(0.03, 0.085, 0.4), 0.032, 0.014, Y, "iron_bar", 0.003)
	kit.stone(CROWN + Vector3(0.09, 0.1, -0.13), Vector3(0.02, 0.018, 0.008), "charcoal", 0.3, 0.2)


static func _pointy(kit: Shapes) -> void:
	kit.turned(CROWN - LEAN * 0.005, LEAN, [Vector2(-0.02, 0.27), Vector2(-0.016, 0.27), Vector2(0.004, 0.158), Vector2(0.03, 0.15), Vector2(0.09, 0.118)], "canvas", 26, 0.007)
	kit.turned(CROWN - LEAN * 0.005, -LEAN, [Vector2(0.02, 0.27), Vector2(-0.002, 0.15)], "canvas", 26)
	kit.hoop(CROWN + LEAN * 0.018, LEAN, 0.163, 0.026, 0.012, "rope", 26)
	# The top has flopped over, one bend at a time.
	var at := CROWN + LEAN.normalized() * 0.075
	var way := LEAN.normalized()
	var wide := 0.124
	for i in 6:
		var next := wide * 0.74 - 0.004
		kit.turned(at, way, [Vector2(0, wide), Vector2(0.045, (wide + next) * 0.52), Vector2(0.07, next), Vector2(0.078, 0)], "canvas", 20, 0.003)
		at += way * 0.05
		way = (way + Vector3(0.28, -0.1, 0.22)).normalized()
		wide = next
	kit.stone(at + way * 0.03, Vector3.ONE * 0.02, "brass", 0.0, 0.03)


static func _helmet(kit: Shapes) -> void:
	kit.turned(CROWN, LEAN, [Vector2(-0.03, 0.15), Vector2(-0.03, 0.162), Vector2(0.03, 0.16), Vector2(0.07, 0.135), Vector2(0.1, 0.085), Vector2(0.115, 0.03), Vector2(0.116, 0)], "iron_plate", 28, 0.002)
	kit.hoop(CROWN - LEAN * 0.012, LEAN, 0.172, 0.036, 0.016, "iron_bar", 28)
	var up := LEAN.normalized()
	for i in 14:
		var out := Vector3(cos(TAU * i / 14), 0, sin(TAU * i / 14))
		out = (out - up * out.dot(up)).normalized()
		kit.rivet(CROWN - LEAN * 0.012 + out * 0.17, out, "brass", 0.009)
	# Two mismatched horns, one of them broken.
	for side: float in [-1.0, 1.0]:
		var at := CROWN + Vector3(side * 0.13, 0.035, 0.0)
		var way := Vector3(side, 0.35, 0).normalized()
		var wide := 0.034
		for i in (7 if side > 0 else 3):
			kit.turned(at, way, [Vector2(-0.006, 0), Vector2(0, wide), Vector2(0.028, wide * 0.86), Vector2(0.032, 0)], "cut_stone", 12, 0.001)
			at += way * 0.026
			way = (way + Vector3(-side * 0.08, 0.24, 0)).normalized()
			wide *= 0.84


static func _top_hat(kit: Shapes) -> void:
	var axis := Vector3(-0.14, 1, 0.16)
	kit.turned(CROWN, axis, [Vector2(-0.006, 0.225), Vector2(0.004, 0.222), Vector2(0.01, 0.15), Vector2(0.1, 0.136), Vector2(0.2, 0.15), Vector2(0.208, 0.14), Vector2(0.2, 0)], "charcoal", 28, 0.004)
	kit.turned(CROWN, -axis, [Vector2(0.006, 0.225), Vector2(0.0, 0.14)], "charcoal", 28)
	kit.hoop(CROWN + axis * 0.032, axis, 0.155, 0.036, 0.012, "leather", 28)
	kit.bar(CROWN + Vector3(-0.045, 0.005, -0.158), CROWN + Vector3(-0.045, 0.055, -0.152), 0.05, 0.008, Vector3(0, 0, -1), "brass", 0.0)


## The eyes bulge forward at about this point on each side.
const EYE := Vector3(0.068, 1.172, -0.07)


static func _goggles(kit: Shapes) -> void:
	for side: float in [-1.0, 1.0]:
		var at := Vector3(EYE.x * side, EYE.y, EYE.z)
		_rim(kit, at, Vector3(side * 0.25, 0, -1), 0.05 if side < 0 else 0.046, "brass" if side < 0 else "copper_plate")
	kit.bar(Vector3(-0.02, 1.185, -0.1), Vector3(0.02, 1.185, -0.1), 0.014, 0.01, Y, "iron_bar", 0.0)
	_strap(kit, 1.172, 1.19)


static func _monocle(kit: Shapes) -> void:
	_rim(kit, Vector3(EYE.x, EYE.y, EYE.z), Vector3(0.2, 0, -1), 0.046, "brass")
	var at := Vector3(0.105, 1.14, -0.085)
	for i in 9:
		var next := at + Vector3(0.006, -0.024, 0.004)
		kit.hoop((at + next) / 2, Vector3(1, 0, 0) if i % 2 else Vector3(0, 0, 1), 0.009, 0.004, 0.004, "brass", 8)
		at = next


static func _patch(kit: Shapes) -> void:
	kit.turned(Vector3(-EYE.x, EYE.y, EYE.z), Vector3(-0.25, 0.05, -1), [Vector2(-0.004, 0.05), Vector2(0.012, 0.046), Vector2(0.028, 0.03), Vector2(0.034, 0)], "leather", 18, 0.003)
	_strap(kit, 1.18, 1.22)


static func _rim(kit: Shapes, at: Vector3, out: Vector3, radius: float, name: String) -> void:
	kit.turned(at, out, [Vector2(-0.03, radius + 0.004), Vector2(0.02, radius + 0.004), Vector2(0.03, radius), Vector2(0.03, radius - 0.01), Vector2(-0.01, radius - 0.01)], name, 24, 0.0006)
	for i in 5:
		var turn := TAU * i / 5 + 0.5
		kit.rivet(at + out.normalized() * 0.028 + Vector3(cos(turn), sin(turn), 0) * (radius - 0.004), out, "iron_bar", 0.0045)


## A band round the back of the head, from one temple to the other.
static func _strap(kit: Shapes, front: float, back: float) -> void:
	var last := Vector3.ZERO
	for i in 19:
		var turn := lerpf(-0.18, PI + 0.18, i / 18.0)
		var at := Vector3(cos(turn) * 0.152, lerpf(front, back, maxf(0.0, sin(turn))), 0.05 + sin(turn) * (0.158 if sin(turn) > 0 else 0.5))
		if i > 0:
			kit.bar(last, at, 0.022, 0.006, (at + last) / 2 - Vector3(0, at.y, 0.05), "leather", 0.0)
		last = at


static func _beard(kit: Shapes, count: int, long: float) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = count
	for i in count:
		var across := luck.randf_range(-1, 1)
		var root := Vector3(across * (0.035 if count < 40 else 0.075), 1.0 + absf(across) * 0.02, luck.randf_range(-0.1, -0.05) + absf(across) * 0.03)
		var tip := Vector3(across * 0.02, -1, luck.randf_range(-0.25, 0.1)) * long * luck.randf_range(0.7, 1.05) * (1.0 - absf(across) * 0.45)
		_lock(kit, root, tip, 0.011, luck)


static func _moustache(kit: Shapes) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	for side: float in [-1.0, 1.0]:
		for i in 12:
			var root := Vector3(side * luck.randf_range(0.012, 0.03), 1.088 + luck.randf_range(-0.008, 0.008), -0.128)
			var tip := Vector3(side * luck.randf_range(0.1, 0.15), luck.randf_range(-0.035, 0.0), 0.05)
			_lock(kit, root, tip, 0.009, luck, Vector3(0, 0.05, -0.02))


## A tapering, slightly curved lock of hair.
static func _lock(kit: Shapes, root: Vector3, reach: Vector3, wide: float, luck: RandomNumberGenerator, curl := Vector3.ZERO) -> void:
	var bend := Vector3(luck.randf_range(-0.01, 0.01), 0, luck.randf_range(-0.012, 0.004))
	var last := root
	for i in range(1, 5):
		var t := i / 4.0
		var at := root + reach * t + bend * sin(t * PI) + curl * t * t
		var from := wide * (1.0 - (t - 0.25) * 0.85)
		var to := wide * (1.0 - t * 0.85)
		kit.turned(last, at - last, [Vector2(-0.002, 0), Vector2(0, from), Vector2(last.distance_to(at), to), Vector2(last.distance_to(at) + 0.003, 0)], "goblin_hair", 6)
		last = at
