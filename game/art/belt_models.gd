class_name BeltModels
## The pieces of a slat belt: a frame of oak rails on trestles, and a loop of slats that runs over
## rollers and round a drum at each end. belt_view.gd puts them together between two machines.
## z is the way the belt runs, and the top of the slats is at y 0.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SLATS := 10  # To a metre.
const DRUM := 0.095  # To the face of the slats that go round it. Six slats to a turn.
const RAIL := 0.245  # How far each rail is from the middle.


static func build(kit: Worn, kind: String) -> void:
	match kind:
		"belt_frame": _frame(kit)
		"belt_slats": _slats(kit)
		"belt_drum": _drum(kit)
		"belt_end": _end(kit)
		"belt_leg": _leg(kit)
		"belt_trough": _trough(kit)


## One metre of the frame.
static func _frame(kit: Worn) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * RAIL
		kit.bar(Vector3(x, -0.045, 0), Vector3(x, -0.045, 1), 0.052, 0.17, Y, "oak_beam", 0.005)
		# An iron plate over the joint, and the ends of the two rollers.
		kit.strap(Vector3(x + side * 0.03, -0.045, -0.09), Vector3(x + side * 0.03, -0.045, 0.09), 0.07, X * side, 4)
		for z: float in [0.3, 0.7]:
			kit.nut(Vector3(x + side * 0.026, -0.05, z), X * side, 0.013)
	for z: float in [0.3, 0.7]:
		kit.turned(Vector3(-0.215, -0.053, z), X, [Vector2(0, 0), Vector2(0, 0.026), Vector2(0.43, 0.026), Vector2(0.43, 0)], "oak_board", 8)
	kit.bar(Vector3(-0.29, -0.15, 0.5), Vector3(0.29, -0.15, 0.5), 0.07, 0.05, Y, "oak_beam", 0.005, "oak_end")
	# The slats on their way back, hanging a little.
	for x: float in [-0.12, 0.12]:
		kit.bar(Vector3(x, -0.196, 0), Vector3(x, -0.196, 1), 0.04, 0.008, Y, "leather", 0.0)
	for i in 5:
		kit.bar(Vector3(-0.2, -0.205, 0.1 + i * 0.2), Vector3(0.2, -0.205, 0.1 + i * 0.2), 0.08, 0.016, Y, "oak_board", 0.0)


## One metre of the slats that carry. One in five stands up, to push loads uphill.
static func _slats(kit: Worn) -> void:
	for x: float in [-0.12, 0.12]:
		kit.bar(Vector3(x, -0.024, 0), Vector3(x, -0.024, 1), 0.045, 0.008, Y, "leather", 0.0)
	for i in SLATS:
		var z := (i + 0.5) / SLATS
		var skew := kit._luck.randf_range(-0.004, 0.004)
		var long := 0.203 - kit._luck.randf_range(0.0, 0.008)
		kit.bar(Vector3(-long, -0.01, z + skew), Vector3(long, -0.01, z - skew), 0.091, 0.02, Y, "oak_board", 0.0, "oak_end")
		if i % 5 == 2:
			kit.bar(Vector3(-0.19, 0.008, z), Vector3(0.19, 0.008, z), 0.035, 0.024, Y, "oak_beam", 0.0, "oak_end")
		for x: float in [-0.12, 0.12]:
			kit.turned(Vector3(x, -0.002, z), Y, [Vector2(0, 0.011), Vector2(0.005, 0.008), Vector2(0.007, 0)], "iron_bar", 6)


## The drum at an end, turning about x, with the slats that are on their way round it.
static func _drum(kit: Worn) -> void:
	kit.pipe(-X * 0.33, X * 0.37, 0.022, "iron_bar", 10)
	kit.turned(-X * 0.205, X, [Vector2(0, 0.02), Vector2(0, DRUM - 0.03), Vector2(0.41, DRUM - 0.03), Vector2(0.41, 0.02)], "oak_beam", 12)
	for i in 6:
		var out := Basis(X, (i + 0.5) * TAU / 6) * Y
		kit.bar(out * (DRUM - 0.011) - X * 0.2, out * (DRUM - 0.011) + X * 0.2, 0.083, 0.02, out, "oak_board", 0.0, "oak_end")
		for x: float in [-0.12, 0.12]:
			kit.rivet(out * (DRUM - 0.002) + X * x, out, "iron_bar", 0.01)
	kit.grease = 0.5
	kit.cog(X * 0.335, X, 0.1, 0.03, 12, "iron_bar", 0.0, 4)
	kit.grease = 0.0


## What holds that drum: the rails carried on to an iron plate and a brass bearing on each side. The
## belt ends at the origin, and the rest of it is towards -z.
static func _end(kit: Worn) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * RAIL
		kit.bar(Vector3(x, -0.07, -0.12), Vector3(x, -0.07, 0.075), 0.056, 0.2, Y, "oak_beam", 0.005, "oak_end")
		kit.bar(Vector3(x + side * 0.032, -0.08, -0.1), Vector3(x + side * 0.032, -0.08, 0.07), 0.19, 0.012, X, "iron_plate", 0.002)
		for z: float in [-0.08, 0.05]:
			for y: float in [-0.15, -0.01]:
				kit.rivet(Vector3(x + side * 0.038, y, z), X * side, "iron_bar", 0.012)
		kit.grease = 0.7
		kit.bar(Vector3(x + side * 0.036, -DRUM, 0), Vector3(x + side * 0.062, -DRUM, 0), 0.075, 0.075, Y, "brass", 0.001)
		kit.grease = 0.0


## A trestle one metre tall, hanging from the origin. It is stretched to reach the ground.
static func _leg(kit: Worn) -> void:
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 0.235, 0.02, 0), Vector3(side * 0.33, -1, 0), 0.075, 0.07, Z, "oak_beam", 0.005, "oak_end")
		kit.rivet(Vector3(side * 0.25, -0.1, 0.036), Z, "iron_bar", 0.016)
		kit.rivet(Vector3(side * 0.25, -0.1, -0.036), -Z, "iron_bar", 0.016)
	kit.bar(Vector3(-0.3, -0.02, 0), Vector3(0.3, -0.02, 0), 0.085, 0.06, Y, "oak_beam", 0.005, "oak_end")
	kit.bar(Vector3(-0.27, -0.3, 0.05), Vector3(0.31, -0.76, 0.05), 0.055, 0.03, Z, "oak_board", 0.004, "oak_end")


## One metre of an open trough, for loads that slide down by themselves.
static func _trough(kit: Worn) -> void:
	for i in 3:
		kit.bar(Vector3((i - 1) * 0.135, -0.018, 0), Vector3((i - 1) * 0.135, -0.018, 1), 0.131, 0.026, Y, "oak_board", 0.003, "oak_end")
	kit.bar(Vector3(0, -0.003, 0), Vector3(0, -0.003, 1), 0.3, 0.006, Y, "iron_plate", 0.001)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 0.225, 0.045, 0), Vector3(side * 0.225, 0.045, 1), 0.035, 0.17, Y, "oak_board", 0.004, "oak_end")
		for z: float in [0.12, 0.88]:
			kit.strap(Vector3(side * 0.248, -0.05, z), Vector3(side * 0.248, 0.13, z), 0.045, X * side, 2)
	for z: float in [0.12, 0.88]:
		kit.bar(Vector3(-0.27, -0.05, z), Vector3(0.27, -0.05, z), 0.06, 0.04, Y, "oak_beam", 0.004, "oak_end")
