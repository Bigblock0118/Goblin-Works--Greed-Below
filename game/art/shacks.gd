class_name Shacks
## Goblin buildings in crooked oak: board walls on a frame, roofs of overlapping planks, and what
## stands inside. Each is drawn round its own middle with its floor at 0 and its front at +Z, and the
## door is a real gap. `made.solid` holds its collision as [middle, size, turn].

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

const STEP := 0.27  # How wide a wall board is.


## Four walls and a roof with its ridge along X. An opening is [side, middle, width, bottom, top]; sides
## are 0 front, 1 back, 2 right, 3 left, and one that starts at the floor is a door. `holes` is how much of
## the roof has gone. Sides in `open` have no wall.
static func shell(kit: Shapes, made: Dictionary, size: Vector3, rise: float, openings: Array, holes := 0.05, open: Array = [], lift := 0.0) -> void:
	var luck := kit._luck
	var half := size / 2.0
	for x: float in [-half.x, 0.0, half.x]:
		for z: float in [-half.z, half.z]:
			if x == 0.0 and (size.x < 5.0 or openings.any(func(o: Array) -> bool: return o[0] == (0 if z > 0 else 1) and absf(o[1]) < o[2] / 2.0 + 0.1)):
				continue
			var lean := Vector3(luck.randf_range(-0.05, 0.05), 0, luck.randf_range(-0.05, 0.05))
			kit.bar(Vector3(x, -lift - 0.9, z) - lean, Vector3(x, size.y + 0.05, z) + lean, 0.17, 0.17, Z, "oak_beam", 0.012, "oak_end")
			if lift == 0.0:
				kit.stone(Vector3(x, -0.45, z), Vector3(0.34, 0.5, 0.34), "quarry_rock", 0.7, 0.12, Basis(Y, luck.randf() * 3.0), 3)
	for z: float in [-half.z, half.z]:
		kit.bar(Vector3(-half.x - 0.25, size.y, z), Vector3(half.x + 0.25, size.y + luck.randf_range(-0.06, 0.06), z), 0.16, 0.16, Y, "oak_beam", 0.01, "oak_end")
		kit.bar(Vector3(-half.x - 0.1, -0.1, z), Vector3(half.x + 0.1, -0.1, z), 0.18, 0.18, Y, "oak_beam", 0.01, "oak_end")
	for x: float in [-half.x, half.x]:
		kit.bar(Vector3(x, size.y, -half.z - 0.15), Vector3(x, size.y, half.z + 0.15), 0.15, 0.15, Y, "oak_beam", 0.01, "oak_end")
		kit.bar(Vector3(x, -0.1, -half.z), Vector3(x, -0.1, half.z), 0.18, 0.18, Y, "oak_beam", 0.01, "oak_end")
	# The floor, with a gap here and there.
	var boards := int(size.z / 0.3)
	for i in boards:
		var z := -half.z + (i + 0.5) * size.z / boards
		kit.bar(Vector3(-half.x, -0.025, z), Vector3(half.x, -0.025, z), size.z / boards * 0.96, 0.05, Y, "oak_planks", 0.0, "oak_end")
	Ruins._block(made, Vector3(0, -0.15, 0), Vector3(size.x + 0.1, 0.3, size.z + 0.1))
	for side in 4:
		if side in open:
			_ramp(made, _on(side, size, 0.0, 0.0), [Z, -Z, X, -X][side], size.x if side < 2 else size.z)
		else:
			_boards(kit, made, side, size, rise, openings.filter(func(o: Array) -> bool: return o[0] == side), lift)
	_roof(kit, made, size, rise, holes)


## Ground to walk up, from a floor's edge down to wherever the land is.
static func _ramp(made: Dictionary, edge: Vector3, out: Vector3, wide: float) -> void:
	var down := (out * 1.9 - Y * 0.85).normalized()
	var side := out.cross(Y)
	var up := side.cross(down)
	Ruins._block(made, edge + down * 1.04 - up * 0.1, Vector3(wide, 0.2, 2.08), Basis(side, up, side.cross(up)))


## Turns a place along a wall, and how high, into a spot. Side 0 is the front.
static func _on(side: int, size: Vector3, along: float, high: float, out := 0.0) -> Vector3:
	match side:
		0: return Vector3(along, high, size.z / 2.0 + out)
		1: return Vector3(along, high, -size.z / 2.0 - out)
		2: return Vector3(size.x / 2.0 + out, high, along)
	return Vector3(-size.x / 2.0 - out, high, along)


static func _boards(kit: Shapes, made: Dictionary, side: int, size: Vector3, rise: float, openings: Array, lift: float) -> void:
	var luck := kit._luck
	var long := size.x if side < 2 else size.z
	var face: Vector3 = [Z, -Z, X, -X][side]
	var count := int(long / STEP)
	var step := long / count
	for i in count:
		var s := -long / 2.0 + (i + 0.5) * step
		var top := size.y + (rise * (1.0 - absf(s) / (long / 2.0)) if side >= 2 else 0.0)
		var pieces: Array = [[0.0, top]]
		for hole: Array in openings:
			if absf(s - hole[1]) < hole[2] / 2.0:
				pieces = [[0.0, hole[3]], [hole[4], top]]
		if luck.randf() < 0.035:  # Somebody needed this one for the fire.
			continue
		for piece: Array in pieces:
			if piece[1] - piece[0] < 0.08:
				continue
			var ragged := luck.randf_range(-0.05, 0.03)
			var off := luck.randf_range(0.0, 0.025)
			kit.bar(_on(side, size, s, piece[0] - 0.05, off), _on(side, size, s + luck.randf_range(-0.02, 0.02), piece[1] + (ragged if piece[1] == size.y else 0.0), off),
				step * 0.97, 0.035, face, "oak_board" if luck.randf() < 0.75 else "oak_planks", 0.0, "oak_end")
	for hole: Array in openings:
		for end: float in [-1.0, 1.0]:
			kit.bar(_on(side, size, hole[1] + end * (hole[2] / 2.0 + 0.04), hole[3], 0.05), _on(side, size, hole[1] + end * (hole[2] / 2.0 + 0.04), hole[4] + 0.08, 0.05), 0.11, 0.09, face, "oak_beam", 0.008, "oak_end")
		kit.bar(_on(side, size, hole[1] - hole[2] / 2.0 - 0.2, hole[4] + 0.06, 0.06), _on(side, size, hole[1] + hole[2] / 2.0 + 0.2, hole[4] + 0.06, 0.06), 0.13, 0.1, face, "oak_beam", 0.01, "oak_end")
		if hole[3] > 0.1:
			kit.bar(_on(side, size, hole[1] - hole[2] / 2.0 - 0.1, hole[3], 0.06), _on(side, size, hole[1] + hole[2] / 2.0 + 0.1, hole[3], 0.06), 0.08, 0.14, face, "oak_beam", 0.008, "oak_end")
			# One shutter, hanging.
			var hinge := _on(side, size, hole[1] + hole[2] / 2.0 + 0.1, (hole[3] + hole[4]) / 2.0, 0.09)
			var along := (_on(side, size, 1.0, 0.0) - _on(side, size, 0.0, 0.0)) * 0.9 + face * 0.25 - Y * 0.12
			kit.bar(hinge, hinge + along.normalized() * hole[2] * 0.8, hole[4] - hole[3], 0.035, face, "oak_planks", 0.006, "oak_end")
		else:
			# A plank door that somebody left open.
			var hinge := _on(side, size, hole[1] - hole[2] / 2.0, 0.0, 0.08)
			var along := (_on(side, size, 0.0, 0.0) - _on(side, size, 1.0, 0.0)) * 0.55 + face * 0.8
			for k in 4:
				var at: Vector3 = hinge + along.normalized() * (0.14 + k * hole[2] * 0.235)
				kit.bar(at + Y * 0.05, at + Y * (hole[4] - luck.randf_range(0.02, 0.08)), hole[2] * 0.23, 0.04, along.cross(Y), "oak_planks", 0.0, "oak_end")
			for high: float in [0.4, hole[4] - 0.4]:
				kit.bar(hinge + Y * high + along.normalized() * 0.02, hinge + Y * high + along.normalized() * hole[2] * 0.9, 0.05, 0.06, along.cross(Y), "iron_plate", 0.0)
			if lift == 0.0 and not made.has("porch"):
				kit.stone(_on(side, size, hole[1], -0.26, 0.5), Vector3(0.62, 0.17, 0.4) if side < 2 else Vector3(0.4, 0.17, 0.62), "quarry_rock", 0.8, 0.08, Basis.IDENTITY, 3)
				_ramp(made, _on(side, size, hole[1], 0.0), face, 1.3)
	# Collision, with a gap for each door.
	var cuts: Array = [-long / 2.0]
	var doors := openings.filter(func(o: Array) -> bool: return o[3] <= 0.1)
	doors.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	for door: Array in doors:
		cuts += [door[1] - door[2] / 2.0, door[1] + door[2] / 2.0]
	cuts.append(long / 2.0)
	for i in range(0, cuts.size(), 2):
		var wide: float = cuts[i + 1] - cuts[i]
		if wide > 0.05:
			Ruins._block(made, _on(side, size, (cuts[i] + cuts[i + 1]) / 2.0, size.y / 2.0), Vector3(wide, size.y, 0.14) if side < 2 else Vector3(0.14, size.y, wide))


static func _roof(kit: Shapes, made: Dictionary, size: Vector3, rise: float, holes: float) -> void:
	var luck := kit._luck
	var long := size.x / 2.0 + 0.4
	var sag := luck.randf_range(0.05, 0.14)
	var ridge := size.y + rise + 0.1
	kit.bar(Vector3(-long - 0.1, ridge, 0), Vector3(0, ridge - sag, 0), 0.14, 0.14, Y, "oak_beam", 0.01, "oak_end")
	kit.bar(Vector3(0, ridge - sag, 0), Vector3(long + 0.1, ridge, 0), 0.14, 0.14, Y, "oak_beam", 0.01, "oak_end")
	for side: float in [-1.0, 1.0]:
		var fall := Vector3(0, -rise, side * size.z / 2.0)
		var slope := fall.length() + 0.45
		fall = fall.normalized()
		var out := X.cross(fall) * -side
		if out.y < 0:
			out = -out
		var spars := ceili(size.x / 1.2)
		for i in spars + 1:
			var x := lerpf(-size.x / 2.0, size.x / 2.0, float(i) / spars)
			kit.bar(Vector3(x, ridge - 0.08, 0), Vector3(x, ridge - 0.08, 0) + fall * (slope - 0.1), 0.1, 0.1, out, "oak_beam", 0.0, "oak_end")
		var rows := ceili(slope / 0.3)
		for row in rows:
			var x := -long + luck.randf_range(-0.1, 0.1)
			while x < long - 0.15:
				var wide := minf(luck.randf_range(0.9, 2.1), long - x + luck.randf_range(-0.05, 0.1))
				if luck.randf() > holes:
					var droop := sag * (1.0 - absf(x + wide / 2.0) / long) * (1.0 - float(row) / rows)
					var at := Vector3(x, ridge + 0.02 - droop, 0) + fall * (row + 0.5) * slope / rows + out * (0.02 + luck.randf_range(0.0, 0.02))
					var tilt := out + fall * 0.09
					var skew := Vector3(0, 0, 0) if luck.randf() > 0.06 else fall * luck.randf_range(0.05, 0.25)
					kit.bar(at, at + X * (wide - 0.02) + skew, slope / rows * 1.22, 0.035, tilt, "oak_board" if luck.randf() < 0.8 else "oak_planks", 0.0, "oak_end")
				x += wide
		Ruins._block(made, Vector3(0, ridge, 0) + fall * slope / 2.0, Vector3(long * 2.0, 0.12, slope), Basis(X, out, X.cross(out)))


## A lean-to roof on posts along the front.
static func porch(kit: Shapes, made: Dictionary, size: Vector3, from: float, to: float, deep := 1.7) -> void:
	var z := size.z / 2.0
	for x: float in [from + 0.1, (from + to) / 2.0, to - 0.1]:
		Works._beam(kit, Vector3(x, -0.9, z + deep), Vector3(x, 1.85, z + deep), 0.14)
		Works._beam(kit, Vector3(x, 1.85, z + deep), Vector3(x, 2.25, z), 0.1)
		Ruins._block(made, Vector3(x, 0.7, z + deep), Vector3(0.18, 2.4, 0.18))
	Works._beam(kit, Vector3(from - 0.15, 1.85, z + deep), Vector3(to + 0.15, 1.88, z + deep), 0.13)
	var rows := 6
	for row in rows:
		var t := (row + 0.5) / rows
		var x := from - 0.2
		while x < to + 0.1:
			var wide := minf(kit._luck.randf_range(0.8, 1.8), to + 0.2 - x)
			if kit._luck.randf() > 0.1:
				kit.bar(Vector3(x, lerpf(2.34, 1.9, t), z + deep * 1.1 * t), Vector3(x + wide - 0.02, lerpf(2.34, 1.9, t), z + deep * 1.1 * t), deep * 1.1 / rows * 1.25, 0.035, Vector3(0, 1, 0.34), "oak_board", 0.0, "oak_end")
			x += wide
	var boards := 6
	for i in boards:
		kit.bar(Vector3(from, -0.04, z + (i + 0.5) * deep / boards), Vector3(to, -0.04, z + (i + 0.5) * deep / boards), deep / boards * 0.95, 0.05, Y, "oak_planks", 0.0, "oak_end")
	Ruins._block(made, Vector3((from + to) / 2.0, -0.17, z + deep / 2.0), Vector3(to - from, 0.3, deep))
	_ramp(made, Vector3((from + to) / 2.0, -0.02, z + deep), Z, to - from)
	kit.bar(Vector3(from, -0.3, z + deep + 0.3), Vector3(to, -0.3, z + deep + 0.3), 0.55, 0.07, Y, "oak_planks", 0.01, "oak_end")


# --- The buildings --------------------------------------------------------------------------------

## Where twelve slept, two to a bunk.
static func bunkhouse(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	var size := Vector3(10.0, 2.25, 5.0)
	made.porch = true
	shell(kit, made, size, 1.6, [[0, -2.6, 1.1, 0.0, 1.75], [0, 0.4, 0.9, 0.95, 1.6], [0, 3.2, 0.9, 0.95, 1.6], [1, -3.0, 0.8, 1.0, 1.6], [1, 2.0, 0.8, 1.0, 1.6], [2, 0.0, 0.7, 2.3, 2.9]], 0.06)
	porch(kit, made, size, -4.6, 4.6)
	for i in 4:
		var x := -3.9 + i * 2.35
		_bunk(fine, Vector3(x, 0, -1.85), i)
		Ruins._block(made, Vector3(x, 0.75, -1.85), Vector3(1.9, 1.5, 0.95))
	_table(fine, Vector3(1.6, 0, 1.0), 1.7)
	Ruins._block(made, Vector3(1.6, 0.35, 1.0), Vector3(1.7, 0.7, 0.8))
	for stool: Vector3 in [Vector3(0.9, 0, 1.8), Vector3(2.1, 0, 0.2), Vector3(3.1, 0, 1.2)]:
		_stool(fine, stool)
	_stool(fine, Vector3(-0.6, 0.16, 0.9), Basis(X, 1.5))
	# Boots by the door, and not in pairs.
	for i in 5:
		_boot(fine, Vector3(-4.5 + i * 0.27, 0, 2.15), fine._luck.randf_range(-0.5, 0.5))


## Smoke-black, with the biggest chimney in the valley.
static func cookhouse(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	var size := Vector3(6.4, 2.3, 5.0)
	shell(kit, made, size, 1.7, [[0, 1.4, 1.2, 0.0, 1.75], [0, -1.4, 1.3, 0.9, 1.65], [1, 1.0, 0.8, 1.0, 1.6], [2, 0.6, 0.8, 1.0, 1.6]], 0.05)
	# Chimney and hearth, built through the left wall.
	var luck := kit._luck
	for course in 21:
		var high := -0.5 + course * 0.3
		var wide := 0.95 if course < 8 else lerpf(0.95, 0.48, clampf((course - 8) / 3.0, 0, 1))
		for i in 4:
			var out := [Z, X, -Z, -X][i] as Vector3
			if i == 1 and course > 1 and course < 5:
				continue
			var run := out.cross(Y)
			var at := Vector3(-3.75, high, 0) + out * (wide * 0.8 if i % 2 == 0 else wide * 0.62)
			if course > 18 and luck.randf() < 0.4:
				continue
			for k in 2:
				var mid := at + run * (k - 0.5) * wide * 0.9 + run * (0.1 if course % 2 else -0.1)
				kit.stone(mid, (run * wide * 0.44 + out * 0.17).abs() + Y * 0.145, "quarry_rock", 0.86, 0.05, Basis(Y, luck.randf_range(-0.05, 0.05)), 1)
	Ruins._block(made, Vector3(-3.75, 2.6, 0), Vector3(1.3, 6.2, 1.9))
	kit.turned(Vector3(-2.7, 0.25, 0), Y, [Vector2(0, 0), Vector2(0.02, 0.3), Vector2(0.14, 0.4), Vector2(0.42, 0.42), Vector2(0.46, 0.45), Vector2(0.46, 0.39), Vector2(0.1, 0.3)], "iron_plate", 16)
	for i in 3:
		Works._beam(kit, Vector3(-2.7, 1.5, 0), Vector3(-2.7, 0, 0) + X.rotated(Y, i * TAU / 3.0) * 0.62, 0.05)
	kit.pipe(Vector3(-2.7, 1.45, 0), Vector3(-2.7, 0.65, 0), 0.012, "iron_bar", 5)
	Ruins._block(made, Vector3(-2.7, 0.4, 0), Vector3(0.9, 0.9, 0.9))
	_table(fine, Vector3(1.0, 0, -1.3), 2.4)
	Ruins._block(made, Vector3(1.0, 0.35, -1.3), Vector3(2.4, 0.7, 0.8))
	_shelf(fine, Vector3(-0.8, 1.15, -2.36), 1.7)
	_shelf(fine, Vector3(-0.8, 1.65, -2.36), 1.5)
	# A serving hatch, and a bench to eat at.
	kit.bar(Vector3(-2.1, 0.9, 2.75), Vector3(-0.7, 0.9, 2.75), 0.45, 0.05, Y, "oak_planks", 0.01, "oak_end")
	for z: float in [4.4, 5.3]:
		kit.bar(Vector3(-2.6, 0.36 if z > 5 else 0.66, z), Vector3(0.0, 0.34 if z > 5 else 0.64, z), 0.34 if z > 5 else 0.75, 0.06, Y, "oak_planks", 0.01, "oak_end")
		for x: float in [-2.3, -0.3]:
			Works._beam(kit, Vector3(x, -0.5, z), Vector3(x, 0.32 if z > 5 else 0.62, z), 0.12)
	Ruins._block(made, Vector3(-1.3, 0.3, 4.4), Vector3(2.6, 0.8, 0.75))
	_barrel(kit, made, Vector3(2.8, -0.2, 3.1))
	_barrel(kit, made, Vector3(3.5, -0.2, 3.0))


## Three walls round a cold forge.
static func smithy(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	var size := Vector3(6.2, 2.5, 4.6)
	shell(kit, made, size, 1.5, [[3, 0.0, 0.9, 1.0, 1.7]], 0.14, [0])
	for i in 4:
		for k in 3:
			kit.stone(Vector3(-1.9 + k * 0.52 + (i % 2) * 0.12, 0.12 + i * 0.2, -1.35), Vector3(0.25, 0.095, 0.55), "furnace_brick", 0.9, 0.04, Basis.IDENTITY, 2)
	for i in 9:
		kit.stone(Vector3(-1.9 + fine._luck.randf() * 1.1, 0.86, -1.35 + fine._luck.randf_range(-0.35, 0.35)), Vector3.ONE * 0.12, "charcoal", 0.5, 0.2, Basis.IDENTITY, 2)
	Ruins._block(made, Vector3(-1.4, 0.42, -1.35), Vector3(1.8, 0.84, 1.1))
	# A hood that leads the smoke nearly to the hole in the roof.
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-1.4 + side * 0.85, 1.55, -1.35), Vector3(-1.4 + side * 0.22, 2.6, -1.35), 1.2, 0.04, X * side + Y * 0.5, "iron_plate", 0.01)
	kit.pipe(Vector3(-1.4, 2.5, -1.35), Vector3(-1.35, 4.6, -1.3), 0.23, "iron_plate", 12)
	# Anvil on its block.
	kit.turned(Vector3(0.6, 0, -0.2), Y, [Vector2(0, 0), Vector2(0, 0.28), Vector2(0.45, 0.25), Vector2(0.45, 0)], "oak_bark", 10, 0.01)
	kit.bar(Vector3(0.3, 0.63, -0.2), Vector3(0.9, 0.63, -0.2), 0.17, 0.12, Y, "iron_bar", 0.006)
	kit.turned(Vector3(0.9, 0.64, -0.2), X, [Vector2(0, 0.065), Vector2(0.22, 0.0)], "iron_bar", 8)
	kit.bar(Vector3(0.45, 0.5, -0.2), Vector3(0.75, 0.5, -0.2), 0.12, 0.16, Y, "iron_bar", 0.006)
	Ruins._block(made, Vector3(0.65, 0.35, -0.2), Vector3(0.7, 0.7, 0.5))
	_barrel(kit, made, Vector3(2.3, 0, -1.4))
	# Tools on the back wall, one place empty.
	kit.bar(Vector3(0.1, 1.6, -2.22), Vector3(2.0, 1.6, -2.22), 0.1, 0.05, Z, "oak_beam", 0.006, "oak_end")
	for i in 6:
		if i == 3:
			continue
		var x := 0.25 + i * 0.31
		fine.bar(Vector3(x, 1.62, -2.17), Vector3(x + 0.02, 0.95 + (i % 3) * 0.14, -2.17), 0.03, 0.03, Z, "oak_board" if i % 2 else "iron_bar", 0.0)
		fine.bar(Vector3(x - 0.09, 1.0 + (i % 3) * 0.14, -2.15), Vector3(x + 0.1, 1.0 + (i % 3) * 0.14, -2.15), 0.06, 0.05, Z, "iron_bar", 0.004)
	# A cart wheel that was nearly mended.
	Ruins._cog(kit, Vector3(3.3, 0.45, 1.9), (X + Y * 0.3).normalized(), 0.62, 0.09, 0, 8, "oak_beam")


## The tower every load went through. Its room stands on legs over the scales, beside the tramway.
const LOFT := 3.4
static func weigh_house(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	var size := Vector3(4.2, 2.3, 4.2)
	shell(kit, made, size, 1.9, [[0, 0.0, 1.3, 0.0, 1.8], [1, -1.1, 1.0, 0.0, 1.8], [2, 0.0, 0.9, 0.9, 1.6], [3, 0.0, 1.4, 0.8, 1.7]], 0.04, [], LOFT)
	# Bracing between the legs.
	for side in 4:
		var turn := Basis(Y, side * PI / 2.0)
		Works._beam(kit, turn * Vector3(-2.1, -LOFT + 0.1, 2.1), turn * Vector3(2.1, -0.4, 2.1), 0.13)
		Works._beam(kit, turn * Vector3(-2.1, -1.6, 2.1), turn * Vector3(2.1, -1.5, 2.1), 0.13)
		Ruins._block(made, turn * Vector3(2.1, -LOFT / 2.0 - 0.3, 2.1), Vector3(0.24, LOFT, 0.24))
		kit.stone(turn * Vector3(2.1, -LOFT - 0.45, 2.1), Vector3(0.42, 0.6, 0.42), "quarry_rock", 0.7, 0.12, Basis(Y, side * 0.7), 3)
	# Stairs along the back, up to a landing at the back door.
	var foot := Vector3(4.6, -LOFT - 0.1, -2.95)
	var head := Vector3(-0.4, 0.0, -2.95)
	for z: float in [-0.5, 0.5]:
		Works._beam(kit, foot + Z * z - Y * 0.2, head + Z * z - Y * 0.12, 0.14)
	for i in 15:
		var at := foot.lerp(head, (i + 0.7) / 15.0)
		kit.bar(at - Z * 0.56, at + Z * 0.56, 0.3, 0.05, Y, "oak_planks", 0.008, "oak_end")
	var along := (head - foot).normalized()
	var up := along.cross(Z)
	if up.y < 0:
		up = -up
	Ruins._block(made, (foot + head) / 2.0 - along * 0.15 - up * 0.06, Vector3(foot.distance_to(head) + 0.3, 0.16, 1.1), Basis(along, up, along.cross(up)))
	for i in 5:
		kit.bar(Vector3(-2.1 + i * 0.36, -0.03, -3.5), Vector3(-2.1 + i * 0.36, -0.03, -2.1), 0.35, 0.05, Y, "oak_planks", 0.0, "oak_end")
	Ruins._block(made, Vector3(-1.33, -0.1, -2.85), Vector3(1.78, 0.2, 1.4))
	for post: Vector3 in [Vector3(-2.1, 0, -3.5), Vector3(-0.4, 0, -3.5)]:
		Works._beam(kit, post - Y * (LOFT + 0.5), post + Y * 1.0, 0.13)
	kit.bar(Vector3(-2.2, 0.9, -3.5), Vector3(-0.3, 0.92, -3.5), 0.07, 0.07, Y, "oak_beam", 0.008)
	Works._beam(kit, head + Vector3(0, 0.92, -0.55), foot + Vector3(0, 1.0, -0.55), 0.07)
	for t: float in [0.35, 0.7, 1.0]:
		Works._beam(kit, head.lerp(foot, t) - Z * 0.55, head.lerp(foot, t) + Vector3(0, 0.95, -0.55), 0.08)
	# The great scale: a beam out over the road, one pan of weights, one empty and hanging low.
	var arm := Vector3(-3.5, 1.9, 0)
	Works._beam(kit, Vector3(0.5, 2.5, 0), Vector3(-4.1, 2.6, 0), 0.2)
	Works._beam(kit, Vector3(-2.1, 1.2, 0), Vector3(-3.6, 2.5, 0), 0.13)
	kit.pipe(arm + Y * 0.6, arm, 0.02, "iron_bar", 6)
	var tip := Vector3(0, 0.18, 1).normalized()
	Works._beam(kit, arm - tip * 1.5, arm + tip * 1.5, 0.12)
	for side: float in [-1.0, 1.0]:
		var end: Vector3 = arm + tip * 1.42 * side
		var pan := end - Y * 2.5
		for i in 3:
			kit.pipe(end, pan + X.rotated(Y, i * TAU / 3.0) * 0.5, 0.012, "rope", 5)
		kit.turned(pan, Y, [Vector2(-0.12, 0), Vector2(-0.1, 0.3), Vector2(0.03, 0.56), Vector2(0.05, 0.54), Vector2(-0.06, 0.28), Vector2(-0.08, 0)], "iron_plate", 16, 0.006)
		if side < 0:
			for i in 3:
				kit.turned(pan + Vector3(0.18 * (i - 1), -0.07, 0.12 * (i % 2)), Y, [Vector2(0, 0), Vector2(0, 0.12), Vector2(0.2 + i * 0.05, 0.11), Vector2(0.24 + i * 0.05, 0.04), Vector2(0.28 + i * 0.05, 0.0)], "iron_bar", 10)
	# Ledgers, and the desk they were cooked at.
	_table(fine, Vector3(1.0, 0, -1.2), 1.4)
	Ruins._block(made, Vector3(1.0, 0.35, -1.2), Vector3(1.4, 0.7, 0.8))
	_stool(fine, Vector3(1.0, 0, -0.4))
	_shelf(fine, Vector3(1.93, 1.9, 0.9), 1.0, PI / 2.0)
	# The crew's colors, torn.
	Works._beam(kit, Vector3(0, 4.0, 0), Vector3(0.1, 6.3, 0.05), 0.1)
	Ruins._rag(kit, Vector3(0.12, 6.2, 0.05), Vector3(1.5, -0.1, 0.5), Vector3(0.05, -1.1, 0), "red_cloth")


## Stores, with the roof half down since nobody was left to mend it.
static func store(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	var size := Vector3(4.8, 2.1, 4.0)
	shell(kit, made, size, 1.3, [[0, 0.6, 1.3, 0.0, 1.7], [3, 0.0, 0.7, 1.0, 1.5]], 0.38)
	for spot: Vector3 in [Vector3(-1.8, 0, -1.3), Vector3(-1.1, 0, -1.4), Vector3(-1.45, 0.72, -1.35)]:
		_barrel(kit, made, spot)
	_crate(kit, made, Vector3(1.5, 0, -1.2), 0.3)
	_crate(kit, made, Vector3(1.55, 0.6, -1.25), 0.7)
	_crate(kit, made, Vector3(-3.1, -0.2, 1.0), 0.2)
	_shelf(fine, Vector3(0.2, 1.3, -1.86), 1.6)
	for i in 9:
		var at := Vector3(fine._luck.randf_range(-1.5, 1.8), 0.05, fine._luck.randf_range(-0.4, 1.3))
		var way := X.rotated(Y, fine._luck.randf() * TAU)
		kit.bar(at, at + way * fine._luck.randf_range(0.6, 1.4) + Y * 0.1 * (i % 3), 0.27, 0.035, Y, "oak_board", 0.0, "oak_end")


## One hole, no waiting. It leans more every year.
static func privy(kit: Shapes, _fine: Shapes, made: Dictionary) -> void:
	shell(kit, made, Vector3(1.4, 1.9, 1.4), 0.5, [[0, 0.0, 0.8, 0.0, 1.6]], 0.0)
	kit.bar(Vector3(-0.66, 0.42, -0.35), Vector3(0.66, 0.42, -0.35), 0.55, 0.05, Y, "oak_planks", 0.006, "oak_end")
	kit.bar(Vector3(-0.66, 0.2, -0.08), Vector3(0.66, 0.2, -0.08), 0.42, 0.03, Z, "oak_board", 0.0)


static func well(kit: Shapes, _fine: Shapes, made: Dictionary) -> void:
	for course in 5:
		for i in 9:
			var angle := TAU * (i + course * 0.5) / 9.0
			kit.stone(Vector3(cos(angle) * 0.95, -0.55 + course * 0.29, sin(angle) * 0.95), Vector3(0.18, 0.145, 0.33), "quarry_rock", 0.82, 0.07, Basis(Y, -angle), 2)
	kit.turned(Vector3(0, 0.1, 0), Y, [Vector2(0, 0.8), Vector2(0.01, 0)], "charcoal", 14)
	for x: float in [-1.0, 1.0]:
		Works._beam(kit, Vector3(x, -0.6, 0), Vector3(x * 0.95, 2.0, 0), 0.14)
	kit.pipe(Vector3(-1.1, 1.3, 0), Vector3(1.35, 1.3, 0), 0.09, "oak_bark", 9)
	kit.pipe(Vector3(-0.25, 1.3, 0), Vector3(0.25, 1.3, 0), 0.13, "rope", 9)
	kit.pipe(Vector3(0, 1.2, 0.1), Vector3(0, 0.2, 0.1), 0.014, "rope", 5)
	for side: float in [-1.0, 1.0]:
		for row in 3:
			kit.bar(Vector3(-1.4, 2.28 - row * 0.16, side * (0.14 + row * 0.24)), Vector3(1.4, 2.26 - row * 0.16, side * (0.14 + row * 0.24)), 0.3, 0.035, Vector3(0, 1, side * 0.6), "oak_board", 0.006, "oak_end")
	Ruins._block(made, Vector3(0, 0.1, 0), Vector3(2.0, 1.4, 2.0))


# --- Furniture ------------------------------------------------------------------------------------

static func _bunk(kit: Shapes, at: Vector3, which: int) -> void:
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.42, 0.42]:
			kit.bar(at + Vector3(x, 0, z), at + Vector3(x, 1.55, z), 0.09, 0.09, Z, "oak_beam", 0.006, "oak_end")
	for high: float in [0.32, 1.1]:
		for i in 4:
			kit.bar(at + Vector3(-0.9, high, -0.33 + i * 0.22), at + Vector3(0.9, high, -0.33 + i * 0.22), 0.2, 0.03, Y, "oak_board", 0.0, "oak_end")
		if which == 2 and high > 1.0:
			continue
		kit.stone(at + Vector3(-0.05, high + 0.08, 0), Vector3(0.8, 0.07, 0.38), "canvas", 0.55, 0.12, Basis.IDENTITY, 3)
		kit.stone(at + Vector3(0.66, high + 0.16, 0), Vector3(0.16, 0.08, 0.27), "canvas", 0.4, 0.2, Basis.IDENTITY, 3)
		kit.stone(at + Vector3(-0.35, high + 0.13, 0.04), Vector3(0.48, 0.07, 0.43), "red_cloth" if which % 2 else "leather", 0.45, 0.22, Basis(Y, 0.1), 3)


static func _table(kit: Shapes, at: Vector3, long: float) -> void:
	for i in 3:
		kit.bar(at + Vector3(-long / 2.0, 0.68, -0.27 + i * 0.27), at + Vector3(long / 2.0, 0.68, -0.27 + i * 0.27), 0.26, 0.05, Y, "oak_planks", 0.006, "oak_end")
	for x: float in [-long / 2.0 + 0.15, long / 2.0 - 0.15]:
		for z: float in [-0.28, 0.28]:
			kit.bar(at + Vector3(x, 0, z * 1.2), at + Vector3(x, 0.66, z), 0.08, 0.08, Z, "oak_beam", 0.006)
	for i in 4:
		var spot := at + Vector3(kit._luck.randf_range(-long * 0.42, long * 0.42), 0.71, kit._luck.randf_range(-0.25, 0.25))
		var mug: Array[Vector2] = [Vector2(0, 0), Vector2(0, 0.06), Vector2(0.1, 0.055), Vector2(0.1, 0.045), Vector2(0.015, 0.05), Vector2(0.015, 0)]
		var dish: Array[Vector2] = [Vector2(0, 0), Vector2(0, 0.08), Vector2(0.045, 0.13), Vector2(0.045, 0.12), Vector2(0.01, 0.07), Vector2(0.01, 0)]
		kit.turned(spot, Y, mug if i % 2 else dish, "clay_ground" if i % 2 else "iron_plate", 10)


static func _stool(kit: Shapes, at: Vector3, turn := Basis.IDENTITY) -> void:
	kit.turned(at + turn * (Y * 0.38), turn * Y, [Vector2(0, 0), Vector2(0, 0.19), Vector2(0.05, 0.18), Vector2(0.05, 0)], "oak_end", 10)
	for i in 3:
		var out := X.rotated(Y, i * TAU / 3.0)
		kit.bar(at + turn * (out * 0.19), at + turn * (out * 0.11 + Y * 0.39), 0.05, 0.05, turn * Z, "oak_beam", 0.0)


static func _boot(kit: Shapes, at: Vector3, yaw: float) -> void:
	var turn := Basis(Y, yaw)
	kit.stone(at + turn * Vector3(0, 0.05, 0.05), Vector3(0.055, 0.055, 0.13), "leather", 0.5, 0.1, turn, 3)
	kit.turned(at + turn * Vector3(0, 0.06, -0.03), Y, [Vector2(0, 0.055), Vector2(0.17, 0.065), Vector2(0.17, 0.05), Vector2(0.03, 0.04)], "leather", 9, 0.006)


static func _shelf(kit: Shapes, at: Vector3, long: float, yaw := 0.0) -> void:
	var turn := Basis(Y, yaw)
	kit.bar(at - turn.x * long / 2.0, at + turn.x * long / 2.0, 0.24, 0.035, Y, "oak_planks", 0.006, "oak_end")
	var x := -long / 2.0 + 0.15
	while x < long / 2.0 - 0.1:
		var tall := kit._luck.randf_range(0.12, 0.24)
		var fat := kit._luck.randf_range(0.05, 0.09)
		if kit._luck.randf() < 0.75:
			kit.turned(at + turn.x * x + Y * 0.02, Y, [Vector2(0, 0), Vector2(0, fat * 0.8), Vector2(tall * 0.5, fat), Vector2(tall * 0.8, fat * 0.5), Vector2(tall, fat * 0.6), Vector2(tall, 0)], ["clay_ground", "iron_plate", "copper_plate"][kit._luck.randi() % 3], 9)
		x += fat * 2.0 + kit._luck.randf_range(0.03, 0.2)


static func _barrel(kit: Shapes, made: Dictionary, at: Vector3) -> void:
	kit.turned(at, Y, [Vector2(0, 0), Vector2(0, 0.25), Vector2(0.2, 0.3), Vector2(0.36, 0.315), Vector2(0.52, 0.3), Vector2(0.72, 0.25), Vector2(0.72, 0.22), Vector2(0.67, 0.22), Vector2(0.67, 0)], "oak_board", 14, 0.004)
	for high: float in [0.14, 0.58]:
		kit.hoop(at + Y * high, Y, 0.287, 0.05, 0.012, "iron_plate", 14)
	Ruins._block(made, at + Y * 0.36, Vector3(0.56, 0.72, 0.56))


static func _crate(kit: Shapes, made: Dictionary, at: Vector3, yaw: float) -> void:
	var turn := Basis(Y, yaw)
	for side in 4:
		var face := turn * Basis(Y, side * PI / 2.0)
		for row in 3:
			kit.bar(at + face * Vector3(-0.35, 0.11 + row * 0.2, 0.33), at + face * Vector3(0.35, 0.11 + row * 0.2, 0.33), 0.19, 0.03, face.z, "oak_planks", 0.0, "oak_end")
		kit.bar(at + face * Vector3(-0.32, 0.0, 0.355), at + face * Vector3(-0.32, 0.6, 0.355), 0.08, 0.03, face.z, "oak_board", 0.0)
	for row in 4:
		kit.bar(at + turn * Vector3(-0.36, 0.61, -0.27 + row * 0.18), at + turn * Vector3(0.36, 0.61, -0.27 + row * 0.18), 0.17, 0.03, Y, "oak_planks", 0.0, "oak_end")
	Ruins._block(made, at + Y * 0.31, Vector3(0.72, 0.62, 0.72), turn)
