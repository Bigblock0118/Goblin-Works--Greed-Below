class_name ButtonCart
extends RefCounted
## Old Tolliver's handcart: a patched awning over two shelves of odds and ends, and a jar for buttons.
## He is never in. What he takes and sells is in factory/rules/src/tips.rs and unlocks.rs.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SOLID := [Vector3(2.0, 1.5, 1.15), Vector3(0, 0.75, 0)]  # Size and middle.
const SIGN := [["Tolliver", Vector3(0.3, 0.77, 0.475), 0.15, 1.2], ["buttons only", Vector3(0.3, 0.61, 0.475), 0.1, 1.2]]

static var _made: Dictionary = {}


static func mesh() -> Mesh:
	if not _made.has("cart"):
		var kit := Shapes.new(23)
		_bed(kit)
		_shelves(kit)
		_awning(kit)
		_made.cart = kit.build()
	return _made.cart


## A handful of buttons, for its picture in the menus.
static func buttons() -> Mesh:
	if not _made.has("buttons"):
		var kit := Shapes.new(5)
		# They face the way that the menus picture things from.
		_button(kit, Vector3(0.05, 0.02, 0.03), Vector3(0.45, 0.45, 0.77), 0.1, "brass")
		_button(kit, Vector3(-0.07, 0.06, -0.04), Vector3(0.3, 0.55, 0.78), 0.075, "oak_end")
		_made.buttons = kit.build()
	return _made.buttons


static func _button(kit: Shapes, at: Vector3, up: Vector3, wide: float, name: String, holes := true) -> void:
	kit.turned(at, up, [Vector2(0, 0), Vector2(0, wide * 0.9), Vector2(wide * 0.14, wide), Vector2(wide * 0.26, wide * 0.93), Vector2(wide * 0.2, wide * 0.7), Vector2(wide * 0.2, 0)], name, 16 if holes else 9)
	if not holes:
		return
	var side := up.cross(Z if absf(up.dot(Z)) < 0.8 else X).normalized()
	var along := up.cross(side)
	for hole: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		kit.turned(at + up * wide * 0.19 + (side * hole.x + along * hole.y) * wide * 0.24, up, [Vector2(0, 0), Vector2(0, wide * 0.11), Vector2(wide * 0.02, wide * 0.1), Vector2(wide * 0.02, 0)], "iron_bar", 7)


static func _bed(kit: Shapes) -> void:
	for z: float in [-0.36, 0.36]:
		kit.bar(Vector3(-0.95, 0.52, z), Vector3(0.95, 0.52, z), 0.08, 0.1, Y, "oak_beam", 0.006, "oak_end")
		# The handles carry on past the bed, and sag to one side.
		kit.bar(Vector3(0.9, 0.52, z), Vector3(1.5, 0.44, z * 0.82), 0.055, 0.06, Y, "oak_beam", 0.008, "oak_end")
	for i in 7:
		kit.bar(Vector3(-0.84 + i * 0.28, 0.585, -0.45), Vector3(-0.84 + i * 0.28 + 0.01 * sin(i * 2.0), 0.585, 0.45), 0.25, 0.035, Y, "oak_planks", 0.008, "oak_end")
	for side: float in [-1.0, 1.0]:
		var hub := Vector3(-0.25, 0.4, side * 0.56)
		kit.hoop(hub, Z, 0.37, 0.065, 0.06, "oak_beam", 22)
		kit.hoop(hub, Z, 0.4, 0.06, 0.014, "iron_plate", 22)
		for i in 8:
			var out := X.rotated(Z, i * TAU / 8.0 + 0.2)
			kit.bar(hub + out * 0.05, hub + out * 0.35, 0.045, 0.035, Z, "oak_board", 0.003)
		kit.turned(hub - Z * 0.075, Z, [Vector2(0, 0), Vector2(0, 0.06), Vector2(0.03, 0.08), Vector2(0.12, 0.08), Vector2(0.15, 0.055), Vector2(0.15, 0)], "oak_beam", 12)
	kit.pipe(Vector3(-0.25, 0.4, -0.6), Vector3(-0.25, 0.4, 0.6), 0.025, "iron_bar", 8)
	# A prop keeps the front up.
	kit.bar(Vector3(0.72, 0.0, 0.2), Vector3(0.68, 0.5, 0.18), 0.07, 0.07, Z, "oak_beam", 0.01, "oak_end")
	# The board that says whose it is.
	kit.bar(Vector3(-0.8, 0.7, 0.45), Vector3(0.8, 0.7, 0.45), 0.035, 0.4, Y, "oak_planks", 0.01, "oak_end")


static func _shelves(kit: Shapes) -> void:
	for x: float in [-0.9, 0.9]:
		kit.bar(Vector3(x, 0.55, -0.4), Vector3(x * 1.02, 2.05, -0.42), 0.075, 0.075, Z, "oak_beam", 0.012, "oak_end")
		kit.bar(Vector3(x, 0.55, 0.38), Vector3(x * 1.01, 1.8, 0.46), 0.065, 0.065, Z, "oak_beam", 0.012, "oak_end")
	for high: float in [1.02, 1.42]:
		kit.bar(Vector3(-0.93, high, -0.27), Vector3(0.93, high + 0.015, -0.27), 0.28, 0.035, Y, "oak_planks", 0.008, "oak_end")
	# Along the back, boards that don't quite meet.
	for i in 6:
		kit.bar(Vector3(-0.77 + i * 0.31, 0.6, -0.42), Vector3(-0.76 + i * 0.31, 1.82 + 0.05 * sin(i * 3.0), -0.43), 0.28, 0.025, Z, "oak_board", 0.01, "oak_end")
	# The jar of buttons, and a few that missed it.
	kit.turned(Vector3(0.55, 0.6, 0.22), Y, [Vector2(0, 0), Vector2(0, 0.1), Vector2(0.06, 0.125), Vector2(0.2, 0.12), Vector2(0.25, 0.09), Vector2(0.28, 0.1), Vector2(0.28, 0.08), Vector2(0.2, 0.0)], "clay_ground", 14, 0.004)
	for spot: Vector3 in [Vector3(0.52, 0.875, 0.2), Vector3(0.6, 0.87, 0.25), Vector3(0.56, 0.885, 0.27), Vector3(0.34, 0.605, 0.3), Vector3(0.24, 0.605, 0.18), Vector3(0.78, 0.605, 0.14)]:
		_button(kit, spot, Y.rotated(X, spot.x * 0.4 - 0.1), 0.036, ["brass", "copper_plate", "oak_end"][int(spot.x * 100) % 3])
	# Pots, tins and jars, and one cooking pot upside down, to be worn.
	for spot: Array in [[-0.72, 1.04, 0.09, 0.2, "clay_ground"], [-0.5, 1.04, 0.07, 0.15, "copper_plate"], [-0.3, 1.04, 0.08, 0.22, "clay_ground"], [0.4, 1.05, 0.075, 0.17, "iron_plate"], [0.62, 1.05, 0.09, 0.14, "clay_ground"], [-0.6, 1.44, 0.07, 0.18, "iron_plate"], [0.1, 1.45, 0.08, 0.2, "clay_ground"], [0.7, 1.45, 0.065, 0.16, "copper_plate"]]:
		var fat: float = spot[2]
		var tall: float = spot[3]
		kit.turned(Vector3(spot[0], spot[1], -0.25), Y, [Vector2(0, 0), Vector2(0, fat * 0.8), Vector2(tall * 0.45, fat), Vector2(tall * 0.8, fat * 0.6), Vector2(tall, fat * 0.7), Vector2(tall, 0)], spot[4], 11, 0.004)
	kit.turned(Vector3(0.05, 1.04, -0.24), Y, [Vector2(0, 0.14), Vector2(0.02, 0.15), Vector2(0.1, 0.135), Vector2(0.16, 0.08), Vector2(0.175, 0)], "iron_plate", 14)
	# Rolled cloth and a folded pile.
	kit.pipe(Vector3(-0.38, 1.5, -0.24), Vector3(-0.08, 1.5, -0.22), 0.055, "canvas", 10)
	kit.pipe(Vector3(0.3, 1.5, -0.24), Vector3(0.58, 1.5, -0.27), 0.05, "leather", 10)
	for i in 3:
		kit.bar(Vector3(-0.7, 0.62 + i * 0.04, 0.05), Vector3(-0.38, 0.625 + i * 0.04, 0.08), 0.26, 0.035, Y, ["canvas", "leather", "canvas"][i], 0.008)
	# Strings of buttons hang from the front rail.
	kit.bar(Vector3(-0.95, 1.78, 0.46), Vector3(0.95, 1.76, 0.46), 0.05, 0.05, Z, "oak_beam", 0.01, "oak_end")
	for string: Array in [[-0.72, 5], [-0.56, 3], [0.66, 4], [0.8, 6]]:
		var x: float = string[0]
		var long: float = 0.06 + string[1] * 0.075
		kit.pipe(Vector3(x, 1.76, 0.47), Vector3(x + 0.01, 1.76 - long, 0.475), 0.004, "rope", 4)
		for i: int in string[1]:
			_button(kit, Vector3(x + 0.005, 1.67 - i * 0.075, 0.47), Z.rotated(Y, 0.5 * sin(i * 2.3 + x * 9.0)), 0.03, ["brass", "oak_end", "copper_plate"][i % 3], false)


## Patched canvas that bellies between its rails, and hangs in tatters at the front.
static func _awning(kit: Shapes) -> void:
	kit.bar(Vector3(-1.0, 2.05, -0.43), Vector3(1.0, 2.03, -0.43), 0.055, 0.055, Z, "oak_beam", 0.01, "oak_end")
	var rows := 5
	for column in 8:
		var x := -0.91 + column * 0.26
		var last := Vector3(x, 2.09, -0.5)
		for row in range(1, rows + 1):
			var far := float(row) / rows
			var dip := sin(far * PI) * 0.07 + 0.02 * sin(column * 2.1 + row)
			var next := Vector3(x + 0.008 * sin(row * 3.0 + column), lerpf(2.09, 1.82, far) - dip, lerpf(-0.5, 0.62, far))
			kit.bar(last, next, 0.268, 0.012, Y, "leather" if (column * 5 + row * 3) % 13 == 0 else "canvas", 0.0)
			last = next
		kit.bar(last, last + Vector3(0.01, -0.12 - 0.05 * absf(sin(column * 1.7)), 0.02), 0.235, 0.01, Z, "canvas", 0.008)
