class_name LumberModels
extends RefCounted
## The lumberjack camp: a crooked lean-to of round poles with the tree trunks stacked under it, a stump
## to split them on, and the slide that the cut timber leaves by. camp_view.gd grows its trees, walks its
## goblins and lays the waiting timber on the slide.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

## The camp is 2 m high with its middle at the origin, and its front is +Z.
const LOW := -1.0
## The top of the stump that logs are split on, and where whoever does it stands.
const BLOCK := Vector3(-0.82, -0.52, 0.5)
const BY_BLOCK := Vector3(-0.82, -1.0, 1.28)
## Where waiting timber lies on the slide, first to leave first.
const WAITING := [Vector3(0.5, -0.5, 0.66), Vector3(0.5, -0.42, 0.3), Vector3(0.5, -0.34, -0.06)]


static func camp(kit: Worn) -> void:
	# Four poles with the bark still on, the front pair taller, and a fork at the top of each.
	for side: float in [-1.0, 1.0]:
		for back: bool in [false, true]:
			var foot := Vector3(side * 1.17, LOW - 0.25, -0.74 if back else 0.42)
			var top := Vector3(side * (1.1 if back else 1.14), 0.24 if back else 0.76, -0.78 if back else 0.46)
			_pole(kit, foot, top, 0.075)
			kit.bar(top - Y * 0.16, top + Vector3(side * 0.1, 0.06, 0.0), 0.06, 0.06, Z, "oak_bark", 0.006, "oak_end")
			kit.stone(Vector3(foot.x + side * 0.04, LOW + 0.02, foot.z), Vector3(0.24, 0.14, 0.22), "quarry_rock", 0.7, 0.12, Basis(Y, side + float(back)), 3)
		# A brace on each side, pegged.
		kit.bar(Vector3(side * 1.13, -0.15, 0.4), Vector3(side * 1.12, 0.42, -0.12), 0.07, 0.06, X, "oak_beam", 0.008, "oak_end")
		kit.coil(Vector3(side * 1.14, 0.64, 0.45), Vector3(side * 1.14, 0.78, 0.46), 0.084, 0.016, "rope", 3)
		kit.coil(Vector3(side * 1.1, 0.12, -0.78), Vector3(side * 1.1, 0.26, -0.78), 0.084, 0.016, "rope", 3)
	_pole(kit, Vector3(-1.27, 0.78, 0.47), Vector3(1.27, 0.75, 0.45), 0.068)
	_pole(kit, Vector3(-1.27, 0.26, -0.78), Vector3(1.27, 0.24, -0.79), 0.068)
	for x: float in [-1.02, -0.36, 0.33, 1.0]:
		_pole(kit, Vector3(x, 0.13, -0.88), Vector3(x + 0.03, 0.9, 0.84), 0.045)
	_roof(kit)
	_stack(kit)
	_block(kit)
	_slide(kit)
	_clutter(kit)


## A round pole that bends a little.
static func _pole(kit: Worn, from: Vector3, to: Vector3, thick: float) -> void:
	var way := (to - from).normalized()
	var aside := way.cross(Y if absf(way.y) < 0.9 else X)
	var bend := aside * kit._luck.randf_range(-0.035, 0.035)
	var mid := from.lerp(to, 0.5) + bend
	kit.forged([from, from.lerp(to, 0.25) + bend * 0.7, mid, from.lerp(to, 0.75) + bend * 0.7, to],
			[Vector2(thick * 1.1, thick * 1.1), Vector2(thick * 1.03, thick), Vector2(thick, thick), Vector2(thick * 0.95, thick * 0.95), Vector2(thick * 0.9, thick * 0.9)], aside, "pine_bark", 0.95)


## Split boards laid like shingles from the back up, with a patch of canvas where some blew away.
static func _roof(kit: Worn) -> void:
	var low := Vector3(0, 0.2, -0.9)
	var high := Vector3(0, 0.97, 0.88)
	var up := (high - low).normalized()
	var out := X.cross(up) * -1.0
	if out.y < 0.0:
		out = -out
	for row in 4:
		var from := low + up * (row * 0.47)
		var x := -1.3
		while x < 1.24:
			var wide := kit._luck.randf_range(0.16, 0.25)
			wide = minf(wide, 1.3 - x)
			var long := 0.56 + kit._luck.randf_range(-0.04, 0.03)
			var tilt := X * kit._luck.randf_range(-0.014, 0.014)
			var at := from + X * (x + wide / 2.0)
			if not (row == 2 and x > 0.1 and x < 0.62):
				kit.bar(at + out * (0.035 + kit._luck.randf_range(0.0, 0.008)), at + up * long + tilt + out * 0.012, wide - 0.008, 0.024, out, "oak_board", 0.004, "oak_end")
			x += wide
	var hole := low + up * 1.18 + X * 0.38
	kit.bar(hole - up * 0.33 + out * 0.052, hole + up * 0.33 + out * 0.046, 0.72, 0.014, out, "canvas", 0.008)
	for corner: Vector2 in [Vector2(-0.32, -0.29), Vector2(0.32, -0.29), Vector2(-0.32, 0.29), Vector2(0.32, 0.29)]:
		kit.rivet(hole + X * corner.x + up * corner.y + out * 0.06, out, "iron_bar", 0.014)
	# Two poles tied down over it, against the wind.
	for f: float in [0.3, 1.5]:
		_pole(kit, low + up * f + out * 0.085 - X * 1.3, low + up * f + out * 0.08 + X * 1.3, 0.032)


## Whole logs, chocked between stakes at the back.
static func _stack(kit: Worn) -> void:
	for x: float in [-0.92, 0.92]:
		_pole(kit, Vector3(x, LOW - 0.1, -0.12), Vector3(x * 1.02, -0.12, -0.1), 0.04)
	kit.bar(Vector3(-0.7, LOW + 0.05, -0.8), Vector3(-0.7, LOW + 0.05, -0.1), 0.12, 0.1, Y, "oak_beam", 0.008, "oak_end")
	kit.bar(Vector3(0.7, LOW + 0.05, -0.8), Vector3(0.7, LOW + 0.05, -0.1), 0.12, 0.1, Y, "oak_beam", 0.008, "oak_end")
	for spot: Vector3 in [Vector3(0.02, 0.215, -0.68), Vector3(-0.05, 0.21, -0.45), Vector3(0.06, 0.215, -0.22), Vector3(-0.03, 0.41, -0.57), Vector3(0.05, 0.405, -0.34), Vector3(0.0, 0.6, -0.46)]:
		_log(kit, Vector3(spot.x, LOW + spot.y, spot.z), 2.06 + kit._luck.randf_range(-0.14, 0.08), 0.112 + kit._luck.randf_range(-0.01, 0.008))


static func _log(kit: Worn, middle: Vector3, long: float, thick: float, way := X) -> void:
	kit.turned(middle - way * long / 2.0, way, [Vector2(0, thick * 0.97), Vector2(long * 0.3, thick), Vector2(long * 0.7, thick * 0.96), Vector2(long, thick * 0.9)], "pine_bark", 12, 0.007)
	for side: float in [-1.0, 1.0]:
		kit.turned(middle + way * side * (long / 2.0 - 0.002), way * side, [Vector2(0, thick * (0.97 if side < 0 else 0.9)), Vector2(0.007, thick * 0.84), Vector2(0.008, 0)], "oak_end", 12, 0.002)


## The splitting stump, hacked about on top, with split wood and chips round its foot.
static func _block(kit: Worn) -> void:
	var foot := Vector3(BLOCK.x, LOW, BLOCK.z)
	var high := BLOCK.y - LOW
	kit.turned(foot, Y, [Vector2(0, 0), Vector2(0, 0.3), Vector2(0.06, 0.27), Vector2(high * 0.5, 0.245), Vector2(high - 0.02, 0.25), Vector2(high, 0.235)], "oak_bark", 18, 0.014)
	kit.turned(BLOCK - Y * 0.004, Y, [Vector2(0, 0.24), Vector2(0.006, 0.225), Vector2(0.008, 0)], "oak_end", 18, 0.004)
	for cut: Array in [[0.03, 0.4], [-0.07, 1.3], [0.09, 2.2]]:
		var way := Basis(Y, cut[1]) * X
		kit.bar(BLOCK + Z * cut[0] - way * 0.07 + Y * 0.005, BLOCK + Z * cut[0] + way * 0.07 + Y * 0.005, 0.012, 0.004, Y, "oak_bark", 0.0)
	for i in 7:
		var turn := i * 0.83 + 2.4
		var at := foot + Basis(Y, turn) * X * kit._luck.randf_range(0.33, 0.43) + Y * 0.035
		kit.bar(at, at + Basis(Y, turn + 1.2) * Vector3(0.2, 0.02, 0), 0.07, 0.06, Y, "oak_board", 0.008, "oak_end")
	for i in 26:
		var turn := i * 2.4
		var at := foot + Basis(Y, turn) * X * kit._luck.randf_range(0.26, 0.5)
		kit.stone(at + Y * 0.012, Vector3(0.05, 0.012, 0.03), "oak_end", 0.15, 0.2, Basis(Y, turn), 1)


## Two rails and a bed that timber slides down to the front, painted red at the mouth like every machine's.
static func _slide(kit: Worn) -> void:
	var back := Vector3(0.5, -0.36, -0.14)
	var lip := Vector3(0.5, -0.62, 0.88)
	for i in 3:
		var x := (i - 1) * 0.15
		kit.bar(back + X * x, lip + X * x, 0.145, 0.03, Y, "oak_board", 0.004, "oak_end")
	for side: float in [-1.0, 1.0]:
		var aside := X * side * 0.25
		kit.bar(back + aside + Y * 0.05, lip + aside + Y * 0.05, 0.045, 0.15, Y, "oak_beam", 0.006, "oak_end")
		kit.bar(back.lerp(lip, 0.72) + aside * 1.01 + Y * 0.053, lip + aside * 1.01 + Y * 0.053 + Z * 0.004, 0.053, 0.16, Y, "goblin_red_wood", 0.003)
		for z: float in [0.06, 0.78]:
			var top := back.lerp(lip, (z + 0.14) / 1.02) + aside
			_pole(kit, Vector3(top.x + side * 0.04, LOW - 0.06, z), top + Vector3(side * 0.03, 0.02, 0), 0.04)
			kit.coil(top + Vector3(side * 0.03, -0.08, 0), top + Vector3(side * 0.03, 0.0, 0), 0.046, 0.014, "rope", 2)
	kit.bar(lip + Vector3(-0.27, -0.012, -0.008), lip + Vector3(0.27, -0.012, -0.008), 0.03, 0.045, Y, "goblin_red_wood", 0.003)


## What lumberjacks leave lying about: a saw and rope hung up, a whetstone, a jug.
static func _clutter(kit: Worn) -> void:
	# A bow saw on the left pole.
	var peg := Vector3(-1.2, 0.3, 0.2)
	kit.bar(peg + Vector3(0, 0, -0.34), peg + Vector3(0, -0.02, 0.3), 0.03, 0.03, X, "oak_board", 0.004, "oak_end")
	for z: float in [-0.33, 0.29]:
		kit.bar(peg + Vector3(0, 0.03, z), peg + Vector3(0, -0.3, z), 0.03, 0.026, X, "oak_board", 0.003, "oak_end")
	kit.bar(peg + Vector3(0, -0.28, -0.34), peg + Vector3(0, -0.28, 0.3), 0.05, 0.003, X, "iron_ingot", 0.0)
	# Rope on the right one.
	for i in 3:
		kit.hoop(Vector3(1.2 + i * 0.016, 0.24 - i * 0.02, 0.34), X, 0.13 - i * 0.006, 0.022, 0.02, "rope", 14)
	# A grindstone on a peg between two stakes, for the axes.
	var grind := Vector3(0.98, LOW + 0.3, 0.42)
	kit.turned(grind - X * 0.035, X, [Vector2(0, 0), Vector2(0, 0.15), Vector2(0.07, 0.15), Vector2(0.07, 0)], "quarry_rock", 20, 0.003)
	kit.pipe(grind - X * 0.12, grind + X * 0.18, 0.014, "iron_bar", 8)
	for side: float in [-1.0, 1.0]:
		_pole(kit, Vector3(grind.x + side * 0.09, LOW - 0.06, grind.z), grind + X * side * 0.085 + Y * 0.02, 0.028)
	# A jug in the shade.
	kit.turned(Vector3(-0.28, LOW, 0.16), Y, [Vector2(0, 0), Vector2(0, 0.07), Vector2(0.07, 0.1), Vector2(0.16, 0.085), Vector2(0.21, 0.04), Vector2(0.25, 0.045), Vector2(0.25, 0)], "furnace_brick", 14, 0.002)
