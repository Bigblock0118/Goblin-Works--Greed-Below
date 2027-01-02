extends RefCounted
## The sorting table, where a goblin takes what drops into the tray and throws it down one of two
## red-mouthed slides, and the troughs that lead on from those. It fits the 0.9 x 0.8 x 0.7 box of the
## rules. sorter_view.gd moves the goblin and what it throws.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const TRAY := Vector3(0, 0.17, 0)  # The middle of its floor.
const MOUTH := Vector3(0.43, 0.06, 0)  # The end of the slide on the right.
const SAMPLE := Vector3(0, 0.0, 0.37)  # Where the thing it picks out hangs, on the side away from the goblin.


static func frame(kit: Shapes) -> void:
	for z: float in [-0.27, 0.27]:
		for x: float in [-0.32, 0.32]:
			kit.bar(Vector3(x * 1.12, -0.4, z), Vector3(x, 0.12, z), 0.075, 0.075, X, "oak_beam", 0.006, "oak_end")
		kit.bar(Vector3(-0.35, -0.24, z), Vector3(0.35, -0.24, z), 0.06, 0.06, Y, "oak_beam", 0.005, "oak_end")
		# The long sides of the tray, worn low in the middle by elbows.
		kit.bar(Vector3(-0.43, 0.2, z * 1.1), Vector3(0.43, 0.2, z * 1.1), 0.035, 0.18, Y, "oak_board", 0.006, "oak_end")
		for x: float in [-0.2, 0.2]:
			kit.strap(Vector3(x, 0.12, z * 1.1 + signf(z) * 0.022), Vector3(x, 0.28, z * 1.1 + signf(z) * 0.022), 0.04, Z * signf(z), 2)
		# A hook on each side, for a sample of what is to be picked out.
		kit.pipe(Vector3(0, 0.22, z * 1.15), Vector3(0, 0.2, z * 1.42), 0.011, "iron_bar", 8)
	# A shelf below, with its odds and ends.
	for i in 3:
		kit.bar(Vector3(-0.36, -0.2, -0.18 + i * 0.18), Vector3(0.36, -0.2, -0.18 + i * 0.18), 0.17, 0.025, Y, "oak_board", 0.005, "oak_end")
	kit.turned(Vector3(0.18, -0.19, 0.06), Y, [Vector2(0, 0), Vector2(0, 0.09), Vector2(0.1, 0.105), Vector2(0.17, 0.09), Vector2(0.17, 0.075), Vector2(0.03, 0.07), Vector2(0.03, 0)], "oak_board", 12, 0.003)
	kit.hoop(Vector3(0.18, -0.1, 0.06), Y, 0.106, 0.025, 0.008, "iron_bar", 14)
	for i in 5:
		kit.stone(Vector3(-0.2 + kit._luck.randf_range(-0.1, 0.1), -0.165, kit._luck.randf_range(-0.14, 0.14)), Vector3(0.035, 0.026, 0.03), "loose_rock", 0.4, 0.2, Basis(Y, i * 1.3), 2)
	# The tray is lined with iron, and slopes off into a slide at either end.
	kit.bar(Vector3(-0.2, TRAY.y, 0), Vector3(0.2, TRAY.y, 0), 0.54, 0.02, Y, "iron_plate", 0.002)
	for side: float in [-1.0, 1.0]:
		var top := Vector3(side * 0.18, TRAY.y, 0)
		var lip := Vector3(side * MOUTH.x, MOUTH.y, 0)
		kit.bar(top, lip, 0.5, 0.02, Y, "iron_plate", 0.002)
		for z: float in [-0.26, 0.26]:
			kit.bar(top.lerp(lip, 0.3) + Vector3(0, 0.07, z), lip + Vector3(0, 0.07, z), 0.03, 0.14, Y, "goblin_red_wood", 0.003)
		kit.bar(lip + Vector3(0.0, -0.012, -0.28), lip + Vector3(0.0, -0.012, 0.28), 0.03, 0.03, Y, "goblin_red_wood", 0.003)


## One metre of wooden trough along z.
static func trough(kit: Shapes) -> void:
	kit.bar(Vector3(0, -0.03, 0), Vector3(0, -0.03, 1), 0.34, 0.03, Y, "oak_board", 0.003)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 0.18, 0.03, 0), Vector3(side * 0.18, 0.03, 1), 0.03, 0.13, Y, "oak_board", 0.004, "oak_end")
	kit.bar(Vector3(-0.2, -0.05, 0.5), Vector3(0.2, -0.05, 0.5), 0.05, 0.025, Y, "iron_bar", 0.0)


## Boards for a goblin to stand on where its machine stands over a drop. It looks along -z, at the machine.
static func stand(kit: Shapes) -> void:
	for i in 4:
		kit.bar(Vector3(-0.19 + i * 0.125, -0.02, -0.4), Vector3(-0.19 + i * 0.125, -0.02, 0.24 + 0.03 * (i % 2)), 0.12, 0.035, Y, "oak_board", 0.005, "oak_end")
	for x: float in [-0.2, 0.2]:
		kit.bar(Vector3(x, -0.065, -0.4), Vector3(x, -0.065, 0.22), 0.06, 0.055, Y, "oak_beam", 0.005, "oak_end")
		kit.bar(Vector3(x, -0.08, 0.14), Vector3(x, -0.42, -0.34), 0.055, 0.05, X, "oak_beam", 0.005, "oak_end")
	kit.bar(Vector3(-0.28, -0.11, 0.12), Vector3(0.28, -0.11, 0.12), 0.06, 0.05, Y, "oak_beam", 0.005, "oak_end")


## Long tongs with a glowing bar in their jaws, along z. The jaws are at -z.
static func tongs(kit: Shapes) -> void:
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 0.045, 0, 0.36), Vector3(-side * 0.012, 0, -0.1), 0.02, 0.016, Y, "iron_bar", 0.0)
		kit.bar(Vector3(-side * 0.012, 0, -0.1), Vector3(-side * 0.032, 0, -0.24), 0.024, 0.018, Y, "iron_bar", 0.0)
	kit.turned(Vector3(0, -0.02, -0.08), Y, [Vector2(0, 0), Vector2(0, 0.022), Vector2(0.04, 0.022), Vector2(0.04, 0)], "iron_plate", 12)
	kit.bar(Vector3(0, 0, -0.16), Vector3(0, 0, -0.36), 0.05, 0.035, Y, "embers", 0.002)
