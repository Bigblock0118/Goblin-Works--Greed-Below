extends RefCounted
## The flap gate: an open oak box with a flap that leans to one side or the other, and the
## troughs that lead from it to what it fills. It fits the 0.9 x 0.8 x 0.7 box of the rules.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const LEAN := 0.6  # Radians.
const PIVOT := Vector3(0, -0.1, 0)
const SAMPLE := Vector3(0, 0.12, 0.36)  # Where the thing it sorts out hangs.


static func frame(kit: Shapes) -> void:
	for z: float in [-0.29, 0.29]:
		for x: float in [-0.38, 0.38]:
			kit.bar(Vector3(x, -0.4, z), Vector3(x, 0.38, z), 0.075, 0.075, X, "oak_beam", 0.006, "oak_end")
		# The two long sides. Both ends are open, for what falls through.
		kit.bar(Vector3(-0.42, 0.24, z), Vector3(0.42, 0.24, z), 0.04, 0.2, Y, "oak_board", 0.004, "oak_end")
		kit.bar(Vector3(-0.4, 0.02, z), Vector3(0.4, 0.02, z), 0.04, 0.19, Y, "oak_board", 0.005, "oak_end")
		kit.bar(Vector3(-0.4, -0.17, z), Vector3(0.4, -0.17, z), 0.04, 0.16, Y, "oak_board", 0.004, "oak_end")
		kit.pipe(PIVOT + Z * (z - signf(z) * 0.03), PIVOT + Z * (z + signf(z) * 0.05), 0.045, "iron_bar", 12)
	for x: float in [-0.38, 0.38]:
		kit.bar(Vector3(x, 0.35, -0.3), Vector3(x, 0.35, 0.3), 0.06, 0.06, Y, "oak_beam", 0.004, "oak_end")
	# A roof-shaped floor, so that things slide out on either side.
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 0.01, -0.16, 0), Vector3(side * 0.43, -0.29, 0), 0.52, 0.03, Y, "iron_plate", 0.003)
	# The peg that a sample hangs from.
	kit.pipe(Vector3(0, 0.3, 0.3), Vector3(0, 0.33, 0.37), 0.012, "iron_bar", 8)


## The flap, from its own pivot. view.gd leans it about z.
static func flap(kit: Shapes) -> void:
	kit.bar(Vector3(0, 0.0, 0), Vector3(0, 0.4, 0), 0.5, 0.035, X, "oak_planks", 0.003, "oak_end")
	for y: float in [0.1, 0.32]:
		kit.bar(Vector3(0, y, -0.24), Vector3(0, y, 0.24), 0.05, 0.05, Y, "iron_bar", 0.0)
	kit.pipe(Vector3(0, 0, -0.33), Vector3(0, 0, 0.33), 0.025, "iron_bar", 10)
	# A hand lever outside, which shows which way the flap leans.
	kit.bar(Vector3(0, 0, -0.335), Vector3(0, 0.44, -0.335), 0.035, 0.02, Z, "iron_bar", 0.0)
	kit.turned(Vector3(0, 0.4, -0.335), Y, [Vector2(0, 0.0), Vector2(0.01, 0.03), Vector2(0.06, 0.034), Vector2(0.09, 0)], "brass", 12)


## One metre of wooden trough along z.
static func trough(kit: Shapes) -> void:
	kit.bar(Vector3(0, -0.03, 0), Vector3(0, -0.03, 1), 0.34, 0.03, Y, "oak_board", 0.003)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 0.18, 0.03, 0), Vector3(side * 0.18, 0.03, 1), 0.03, 0.13, Y, "oak_board", 0.004, "oak_end")
	kit.bar(Vector3(-0.2, -0.05, 0.5), Vector3(0.2, -0.05, 0.5), 0.05, 0.025, Y, "iron_bar", 0.0)
