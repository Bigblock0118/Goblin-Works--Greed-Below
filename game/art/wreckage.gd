class_name Wreckage
## Broken works left lying: a great gear, a run of conveyor and a collapsed drive. Built from the
## same timber and iron as the machines players make. Each stands on flat ground with its origin at
## its feet, sunk a little. Nothing places them yet: add `Wreckage.piece(name)` where a ruin wants one.

const NAMES: PackedStringArray = ["gear", "conveyor", "drive"]

static var _made: Dictionary = {}


## One piece with its collision.
static func piece(piece_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Wreckage"
	body.set_meta("tag", "scenery")
	var look := MeshInstance3D.new()
	look.mesh = mesh(piece_name)
	look.visibility_range_end = 120.0
	body.add_child(look)
	for box: Array in _solid(piece_name):
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box[1]
		shape.position = box[0]
		body.add_child(shape)
	return body


static func mesh(piece_name: String) -> Mesh:
	if not _made.has(piece_name):
		var kit := Worn.new(hash(piece_name) % 1000)
		match piece_name:
			"gear": _gear(kit)
			"conveyor": _conveyor(kit)
			"drive": _drive(kit)
		_made[piece_name] = kit.build()
	return _made[piece_name]


## As [middle, size]. Only what a goblin could not step over.
static func _solid(piece_name: String) -> Array:
	match piece_name:
		"gear":
			return [[Vector3(0, 0.55, -0.05), Vector3(1.4, 1.1, 0.45)]]
		"conveyor":
			return [[Vector3(-0.35, 0.25, 0), Vector3(2.1, 0.5, 0.75)]]
		"drive":
			return [[Vector3(-0.75, 0.65, 0), Vector3(0.3, 1.3, 0.9)], [Vector3(0.2, 0.35, 0), Vector3(1.3, 0.7, 0.8)]]
	return []


## A great cog sunk on its edge, leaning back, with a smaller one fallen flat beside it.
static func _gear(kit: Worn) -> void:
	var lean := Vector3(0.12, 0.3, 1.0).normalized()
	kit.cog(Vector3(0, 0.47, 0), lean, 0.68, 0.12, 20, "iron_bar", 0.13, 6)
	kit.pipe(Vector3(0, 0.47, 0) - lean * 0.16, Vector3(0, 0.47, 0) + lean * 0.3, 0.07, "iron_plate", 12)
	kit.cog(Vector3(0.82, 0.04, 0.38), Vector3(0.1, 1.0, -0.06), 0.3, 0.08, 11, "iron_bar", 0.4, 4)
	for spot: Vector3 in [Vector3(-0.62, 0.03, 0.34), Vector3(-0.8, 0.02, 0.12), Vector3(0.38, 0.02, 0.62)]:
		kit.bar(spot, spot + Vector3(0.12, 0.02, 0.07), 0.07, 0.06, Vector3.UP, "iron_bar", 0.01)
	for spot: Vector3 in [Vector3(-0.38, 0.03, 0.12), Vector3(0.44, 0.02, -0.14), Vector3(0.02, 0.01, 0.22)]:
		kit.stone(spot, Vector3(0.24, 0.1, 0.19), "gravel", 0.25, 0.2)


## Two timber sides with rollers between them, one end still on its legs and the other on the ground.
static func _conveyor(kit: Worn) -> void:
	var high := Vector3(-1.3, 0.48, 0)
	var low := Vector3(1.1, 0.07, 0)
	for z: float in [-0.3, 0.3]:
		var side := Vector3(0, 0, z)
		Works._beam(kit, high + side, low + side + Vector3(0, 0, z * 0.25), 0.11)
		kit.bar(high + side + Vector3(0, 0.075, 0), high.lerp(low, 0.7) + side + Vector3(0, 0.085, z * 0.15), 0.06, 0.015, Vector3.UP, "iron_bar", 0.006)
		Works._beam(kit, Vector3(-1.15, -0.06, z * 1.25), Vector3(-1.15, 0.5, z), 0.1)
	Works._beam(kit, Vector3(-1.15, 0.22, -0.4), Vector3(-1.15, 0.24, 0.4), 0.07)
	for i in [0, 1, 2, 4]:  # One roller is gone, and lies beside it.
		var at := high.lerp(low, (i + 0.6) / 6.0) + Vector3(0, 0.02, 0)
		kit.pipe(at + Vector3(0, 0, -0.33), at + Vector3(0, 0, 0.33), 0.055, "iron_plate", 10)
	kit.pipe(Vector3(0.35, 0.05, 0.52), Vector3(0.9, 0.05, 0.74), 0.055, "iron_plate", 10)
	kit.cog(Vector3(-1.3, 0.48, 0.39), Vector3(0, 0, 1), 0.17, 0.05, 10, "iron_bar", 0.2, 4)
	Works._planks(kit, Vector3(1.25, 0.03, -0.35), Vector3(0.5, 0.0, 0.12), Vector3(-0.15, 0.02, 0.6), 2)


## What is left of a waterwheel drive: one post, a fallen beam, and the drum off its bearings.
static func _drive(kit: Worn) -> void:
	Works._beam(kit, Vector3(-0.75, -0.1, -0.32), Vector3(-0.7, 1.3, -0.3), 0.18)
	Works._beam(kit, Vector3(-0.75, -0.1, 0.32), Vector3(-0.92, 0.85, 0.38), 0.18)
	Works._beam(kit, Vector3(-0.72, 1.0, -0.34), Vector3(0.85, 0.09, 0.42), 0.16)
	Works._beam(kit, Vector3(-1.05, 0.08, 0.55), Vector3(0.75, 0.07, -0.55), 0.14)
	# The drum, lying on its side with two iron bands.
	var from := Vector3(-0.1, 0.27, -0.42)
	var along := Vector3(0.85, -0.04, 0.35).normalized()
	kit.pipe(from, from + along * 0.75, 0.29, "oak_planks", 14)
	for part: float in [0.14, 0.6]:
		kit.hoop(from + along * part, along, 0.305, 0.07, 0.03, "iron_bar", 18)
	kit.pipe(from - along * 0.22, from + along * 1.0, 0.055, "iron_plate", 10)
	kit.cog(from - along * 0.14, along, 0.33, 0.07, 14, "iron_bar", 0.0, 5)
	kit.cog(Vector3(0.62, 0.035, 0.5), Vector3(-0.05, 1, 0.08), 0.24, 0.06, 10, "iron_bar", 0.9, 4)
	for at: Vector3 in [Vector3(-0.68, 1.0, -0.21), Vector3(-0.68, 0.82, -0.21)]:
		kit.rivet(at, Vector3(0, 0, 1), "iron_bar", 0.028)
	for spot: Vector3 in [Vector3(-0.8, 0.02, 0.02), Vector3(0.35, 0.02, -0.1)]:
		kit.stone(spot, Vector3(0.22, 0.09, 0.2), "gravel", 0.25, 0.2)
