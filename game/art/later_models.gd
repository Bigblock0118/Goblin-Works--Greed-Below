class_name LaterModels
extends RefCounted
## The machines that come after the first quarry: sawmill, hammers, steam engine, blast furnace and so on.
## models.gd calls these, and machine_motion.gd turns the pieces named in MOVING while a machine works.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

## kind -> the pieces that move on their own, as [piece, where its pivot is].
const MOVING := {
	"sawmill": [["blade", Vector3(0, 0.08, 0.05)]],
	"trip_hammer": [["helve", Vector3(0.1, 0.14, 0)], ["drum", Vector3(0.47, -0.2, 0)]],
	"steam_engine": [["flywheel", Vector3(0.43, -0.1, 0.44)]],
	"cam_hammer": [["stamps", Vector3.ZERO], ["camshaft", Vector3(0, 0.3, -0.24)]],
	"crushing_rollers": [["front", Vector3(0, -0.06, 0.2)], ["back", Vector3(0, -0.06, -0.2)]],
	"pump": [["beam", Vector3(0.14, 0.34, 0)]],
	"bellows": [["leaf", Vector3(0.3, 0.02, 0)], ["folds", Vector3(0, -0.055, 0)]],
	"miner": [["drill", Vector3.ZERO]],
}
## The way the miner's drill points.
const DRILL := Vector3.DOWN
## What the miner's spout turns about. miner_view.gd points it at whatever takes the ore.
const SPOUT := Vector3(0, 0.34, 0)


static func draws(kind: String) -> bool:
	return kind in ["anvil", "sawmill", "trip_hammer", "joining_bench", "steam_engine", "cam_hammer", "crushing_rollers", "pump", "bellows", "blast_furnace", "runic_relay", "windmill", "hopper", "miner"]


## The whole machine at rest, as it is shown before it is placed.
static func whole(kit: Worn, kind: String, size: Vector3) -> void:
	still(kit, kind, size)
	if kind == "windmill":
		sails(kit, Vector3(0.0, 0.52, 0.48))
	for each: Array in MOVING.get(kind, []):
		kit.here.origin = each[1]
		moving(kit, kind, each[0])
	if kind == "miner":
		kit.here.origin = SPOUT
		moving(kit, kind, "spout")
	kit.here = Transform3D.IDENTITY


static func still(kit: Worn, kind: String, size: Vector3) -> void:
	match kind:
		"anvil": _anvil(kit, size)
		"sawmill": _sawmill(kit, size)
		"trip_hammer": _trip_hammer(kit, size)
		"joining_bench": _joining_bench(kit, size)
		"steam_engine": _steam_engine(kit, size)
		"cam_hammer": _cam_hammer(kit, size)
		"crushing_rollers": _crushing_rollers(kit, size)
		"pump": _pump(kit, size)
		"bellows": _bellows(kit, size)
		"blast_furnace": _blast_furnace(kit, size)
		"runic_relay": _runic_relay(kit, size)
		"windmill": _windmill(kit, size)
		"hopper": _hopper(kit, size)
		"miner": _miner(kit)


## One moving piece, about its own pivot.
static func moving(kit: Worn, kind: String, piece: String) -> void:
	match piece:
		"blade": _blade(kit)
		"helve": _helve(kit)
		"drum": _drum(kit)
		"flywheel": _flywheel(kit)
		"stamps": _stamps(kit)
		"camshaft": _camshaft(kit)
		"front", "back": _roller(kit, piece == "back")
		"beam": _beam(kit)
		"leaf": _leaf(kit)
		"folds": _folds(kit)
		"drill": _drill(kit)
		"spout": _spout(kit)


# ------------------------------------------------------------ Shared pieces

## A bearing block with its cap nuts, for a shaft along `axis`.
static func _bearing(kit: Worn, at: Vector3, axis: Vector3, wide := 0.1) -> void:
	kit.grease = 0.8
	kit.bar(at - axis * 0.035, at + axis * 0.035, wide, wide * 0.9, Y, "brass", 0.001)
	kit.grease = 0.0
	var side := axis.cross(Y)
	for way: float in [-1.0, 1.0]:
		kit.nut(at + side * way * wide * 0.37 + Y * wide * 0.45, Y, 0.009)


## Four sides of boards that spread upwards, strapped, with corner irons. `low` and `high` are half widths.
static func _funnel(kit: Worn, middle: Vector3, low: float, high: float, tall: float, boards := 4) -> void:
	for side in 4:
		var turn := Basis(Y, side * PI / 2)
		var out := turn * Vector3(0, low - high, tall).normalized()
		for i in boards:
			var a := (i - (boards - 1) / 2.0) / (boards / 2.0)
			kit.bar(middle + turn * Vector3(a * low, 0, low), middle + turn * Vector3(a * high, tall - kit._luck.randf_range(0.0, 0.02), high), low * 2.0 / boards - 0.002, 0.03, out, "oak_board", 0.004, "oak_end", high / low)
		for f: float in [0.25, 0.72]:
			var at := lerpf(low, high, f)
			kit.strap(middle + turn * Vector3(-at, tall * f, at + 0.021), middle + turn * Vector3(at, tall * f, at + 0.021), 0.042, out, 4)
		kit.bar(middle + turn * Vector3(-high - 0.02, tall - 0.01, high + 0.005), middle + turn * Vector3(high + 0.02, tall - 0.01, high + 0.005), 0.055, 0.045, Y, "oak_beam", 0.006, "oak_end")
		kit.bar(middle + turn * Vector3(low + 0.004, 0, low + 0.004), middle + turn * Vector3(high, tall - 0.02, high), 0.048, 0.03, turn * Vector3(1, -0.6, 1), "iron_bar", 0.002)


## An oak post with an iron shoe at its foot.
static func _post(kit: Worn, foot: Vector3, top: Vector3, thick: float, face := X) -> void:
	kit.bar(foot, top, thick, thick, face, "oak_beam", 0.008, "oak_end")
	var along := (top - foot).normalized()
	kit.band(foot + along * 0.05, along, face, thick, thick, 0.05)


## Squared timber lying on the ground.
static func _sill(kit: Worn, from: Vector3, to: Vector3, wide := 0.13, thick := 0.12) -> void:
	kit.bar(from, to, wide, thick, Y, "oak_beam", 0.009, "oak_end")


# ------------------------------------------------------------ Workshop

static func _anvil(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	# A section of trunk, bound so that it can't split.
	kit.turned(Vector3(0, low, 0), Y, [Vector2(0, 0.0), Vector2(0, 0.315), Vector2(0.05, 0.3), Vector2(0.2, 0.275), Vector2(0.42, 0.268), Vector2(0.44, 0.25)], "oak_bark", 18, 0.014)
	kit.turned(Vector3(0, low + 0.435, 0), Y, [Vector2(0, 0.258), Vector2(0.008, 0.25), Vector2(0.01, 0)], "oak_end", 18, 0.003)
	for high: float in [0.13, 0.36]:
		kit.hoop(Vector3(0, low + high, 0), Y, 0.29 if high < 0.2 else 0.277, 0.05, 0.016, "iron_bar", 20)
		for i in 5:
			var out := Vector3(sin(i * TAU / 5 + 0.4), 0, cos(i * TAU / 5 + 0.4))
			kit.rivet(Vector3(0, low + high, 0) + out * (0.298 if high < 0.2 else 0.285), out, "iron_bar", 0.012)
	# The anvil: feet and waist in one sweep, then the body, heel and horn.
	kit.forged([Vector3(0, -0.01, 0), Vector3(0, 0.035, 0), Vector3(0, 0.08, 0), Vector3(0, 0.15, 0), Vector3(0, 0.22, 0), Vector3(0, 0.27, 0)],
			[Vector2(0.2, 0.135), Vector2(0.19, 0.128), Vector2(0.125, 0.09), Vector2(0.105, 0.075), Vector2(0.13, 0.08), Vector2(0.18, 0.09)], Z, "iron_plate", 0.4)
	kit.forged([Vector3(-0.44, 0.365, 0), Vector3(-0.42, 0.36, 0), Vector3(-0.27, 0.345, 0), Vector3(-0.19, 0.33, 0), Vector3(0.17, 0.33, 0), Vector3(0.19, 0.325, 0)],
			[Vector2(0.07, 0.03), Vector2(0.08, 0.038), Vector2(0.09, 0.053), Vector2(0.096, 0.069), Vector2(0.096, 0.069), Vector2(0.088, 0.062)], Y, "iron_plate", 0.28, 0.0, 0.0, 0.9)
	kit.forged([Vector3(0.18, 0.318, 0), Vector3(0.26, 0.325, 0), Vector3(0.35, 0.34, 0), Vector3(0.43, 0.36, 0), Vector3(0.475, 0.373, 0)],
			[Vector2(0.078, 0.06), Vector2(0.068, 0.052), Vector2(0.048, 0.038), Vector2(0.024, 0.02), Vector2(0.006, 0.006)], Y, "iron_plate", 0.9, 0.0, 0.0, 0.9)
	# The face is worn bright, with a square hole for tools.
	kit.bar(Vector3(-0.3, 0.397, 0), Vector3(0.165, 0.397, 0), 0.165, 0.012, Y, "iron_ingot", 0.0)
	kit.soot = 1.0
	kit.bar(Vector3(-0.26, 0.404, 0), Vector3(-0.225, 0.404, 0), 0.035, 0.002, Y, "iron_plate", 0.0)
	kit.soot = 0.0
	for side: float in [-1.0, 1.0]:
		kit.strap(Vector3(side * 0.14, 0.045, 0.1), Vector3(side * 0.17, -0.01, 0.2), 0.03, Vector3(0, 1, 0.5), 2, "iron_bar", 0.008)
	# A hammer left on it, and tongs hung on the band.
	kit.forged([Vector3(-0.1, 0.43, -0.055), Vector3(-0.1, 0.43, 0.045)], [Vector2(0.024, 0.024), Vector2(0.022, 0.022)], Y, "iron_bar", 0.5, 0.0, 0.0, 1.0)
	kit.bar(Vector3(-0.1, 0.43, 0), Vector3(0.13, 0.415, 0.06), 0.022, 0.018, Y, "oak_board", 0.001, "oak_end")
	for side: float in [-1.0, 1.0]:
		kit.pipe(Vector3(side * 0.02, low + 0.02, 0.335), Vector3(-side * 0.012, low + 0.42, 0.295), 0.008, "iron_bar", 6)


static func _sawmill(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	for z: float in [-0.46, 0.46]:
		_sill(kit, Vector3(-0.76, low + 0.06, z), Vector3(0.76, low + 0.06, z))
		for x: float in [-0.62, 0.62]:
			_post(kit, Vector3(x, low + 0.11, z), Vector3(x, -0.1, z), 0.11)
			kit.bar(Vector3(x - signf(x) * 0.04, low + 0.14, z), Vector3(x - signf(x) * 0.3, -0.1, z), 0.06, 0.06, Z, "oak_beam", 0.005, "oak_end")
		# The bed, with an iron rail on top for the carriage.
		kit.bar(Vector3(-0.77, -0.05, z * 0.97), Vector3(0.77, -0.05, z * 0.97), 0.12, 0.12, Y, "oak_beam", 0.008, "oak_end")
		for x: float in [-0.62, 0.62]:
			kit.strap(Vector3(x, -0.18, z * 0.97 + signf(z) * 0.064), Vector3(x, 0.0, z * 0.97 + signf(z) * 0.064), 0.06, Z * signf(z))
	for z: float in [-0.42, -0.02]:
		kit.bar(Vector3(-0.75, 0.018, z if z < -0.1 else -0.06), Vector3(0.75, 0.018, z if z < -0.1 else -0.06), 0.03, 0.018, Y, "iron_bar", 0.0)
	for x: float in [-0.62, 0.62]:
		kit.bar(Vector3(x, -0.05, -0.42), Vector3(x, -0.05, 0.42), 0.09, 0.1, Y, "oak_beam", 0.006, "oak_end")
	# The carriage: bolsters on rollers, with iron dogs that bite the log.
	for x: float in [-0.5, 0.44]:
		kit.bar(Vector3(x, 0.07, -0.46), Vector3(x, 0.07, -0.0), 0.08, 0.055, Y, "oak_beam", 0.005, "oak_end")
		for z: float in [-0.42, -0.06]:
			kit.turned(Vector3(x - 0.05, 0.045, z), X, [Vector2(0, 0), Vector2(0, 0.028), Vector2(0.1, 0.028), Vector2(0.1, 0)], "iron_bar", 10)
		kit.forged([Vector3(x, 0.1, -0.43), Vector3(x, 0.3, -0.41), Vector3(x, 0.38, -0.35), Vector3(x, 0.36, -0.29)], [Vector2(0.018, 0.012), Vector2(0.016, 0.011), Vector2(0.014, 0.01), Vector2(0.005, 0.004)], Z, "iron_bar", 0.5, 0.0, 0.0, 1.0)
	# The log, with one side sawn flat where the blade has been.
	kit.turned(Vector3(-0.7, 0.245, -0.145), X, [Vector2(0, 0), Vector2(0, 0.145), Vector2(0.4, 0.152), Vector2(0.9, 0.146), Vector2(1.36, 0.15), Vector2(1.36, 0)], "oak_bark", 14, 0.012)
	for x: float in [-0.704, 0.664]:
		kit.turned(Vector3(x, 0.245, -0.145), X * signf(x), [Vector2(0, 0.137), Vector2(0.006, 0.13), Vector2(0.007, 0)], "oak_end", 14, 0.004)
	kit.bar(Vector3(-0.69, 0.245, -0.012), Vector3(0.05, 0.245, -0.012), 0.022, 0.19, Y, "oak_board", 0.003)
	# Sawn boards on the rack below, and the dust under the blade.
	for i in 5:
		var at := Vector3(0, low + 0.15 + (i / 2) * 0.036, -0.2 + (i % 2) * 0.2 + kit._luck.randf_range(-0.02, 0.02))
		kit.bar(at - X * 0.64, at + X * kit._luck.randf_range(0.58, 0.68), 0.17, 0.03, Y, "oak_board", 0.003, "oak_end")
	for i in 7:
		kit.stone(Vector3(kit._luck.randf_range(-0.16, 0.16), low + 0.05, 0.2 + kit._luck.randf_range(-0.08, 0.1)), Vector3(0.12, 0.05, 0.1), "oak_end", 0.2, 0.25, Basis(Y, i * 1.3), 2)
	# The saw's bearings, and the guard over its front.
	for z: float in [-0.5, 0.36]:
		_bearing(kit, Vector3(0, 0.08, z), Z, 0.12)
		kit.bar(Vector3(-0.15, 0.015, z), Vector3(0.15, 0.015, z), 0.09, 0.05, Y, "iron_plate", 0.002)
	kit.bar(Vector3(0.42, 0.0, 0.12), Vector3(0.42, 0.47, 0.12), 0.07, 0.06, Z, "oak_beam", 0.005, "oak_end")
	kit.bar(Vector3(0.45, 0.47, 0.06), Vector3(-0.1, 0.5, 0.06), 0.09, 0.035, Y, "oak_board", 0.003, "oak_end")


static func _blade(kit: Worn) -> void:
	kit.turned(Vector3(0, 0, -0.006), Z, [Vector2(0, 0), Vector2(0, 0.345), Vector2(0.012, 0.345), Vector2(0.012, 0)], "iron_ingot", 30)
	for i in 30:
		var way := Basis(Z, i * TAU / 30)
		kit.bar(way * Vector3(0, 0.335, 0), way * Vector3(0.026, 0.385, 0), 0.05, 0.012, Z, "iron_ingot", 0.0, "", 0.12)
	kit.turned(Vector3(0, 0, -0.03), Z, [Vector2(0, 0), Vector2(0, 0.09), Vector2(0.06, 0.09), Vector2(0.06, 0)], "iron_plate", 18)
	for i in 4:
		var out := Basis(Z, i * TAU / 4) * Vector3(0.06, 0, 0)
		kit.nut(out + Z * 0.03, Z, 0.012)
	kit.grease = 0.5
	kit.pipe(Vector3(0, 0, -0.6), Vector3(0, 0, 0.5), 0.03, "iron_bar", 12)
	kit.grease = 0.0
	# The pulley it is driven by.
	kit.turned(Vector3(0, 0, 0.38), Z, [Vector2(0, 0), Vector2(0, 0.13), Vector2(0.05, 0.136), Vector2(0.1, 0.13), Vector2(0.1, 0)], "oak_board", 20, 0.002)
	kit.hoop(Vector3(0, 0, 0.39), Z, 0.134, 0.016, 0.006, "iron_bar", 20)


static func _trip_hammer(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	for z: float in [-0.33, 0.33]:
		_sill(kit, Vector3(-0.66, low + 0.06, z), Vector3(0.66, low + 0.06, z), 0.13, 0.12)
		# Frames that carry the helve.
		_post(kit, Vector3(-0.1, low + 0.11, z), Vector3(0.07, 0.24, z), 0.1)
		_post(kit, Vector3(0.28, low + 0.11, z), Vector3(0.13, 0.24, z), 0.1)
		kit.bar(Vector3(-0.07, -0.22, z * 0.99), Vector3(0.27, -0.22, z * 0.99), 0.08, 0.06, Y, "oak_beam", 0.005, "oak_end")
		_bearing(kit, Vector3(0.1, 0.14, z * 0.8), Z, 0.1)
		kit.strap(Vector3(0.0, 0.2, z * 1.17), Vector3(0.2, 0.2, z * 1.17), 0.06, Z * signf(z), 4)
		# The cam drum's own trestles.
		_post(kit, Vector3(0.47, low + 0.11, z), Vector3(0.47, -0.24, z), 0.11)
		_bearing(kit, Vector3(0.47, -0.2, z), Z, 0.11)
	for x: float in [-0.14, 0.6]:
		kit.bar(Vector3(x, low + 0.15, -0.42), Vector3(x, low + 0.15, 0.42), 0.1, 0.08, Y, "oak_beam", 0.006, "oak_end")
	# The anvil: an iron block let into a bound stump.
	kit.turned(Vector3(-0.42, low, 0), Y, [Vector2(0, 0), Vector2(0, 0.24), Vector2(0.06, 0.225), Vector2(0.34, 0.21), Vector2(0.36, 0.19), Vector2(0.36, 0)], "oak_bark", 16, 0.012)
	for high: float in [0.1, 0.29]:
		kit.hoop(Vector3(-0.42, low + high, 0), Y, 0.226, 0.045, 0.016, "iron_bar", 18)
	kit.forged([Vector3(-0.42, low + 0.34, 0), Vector3(-0.42, low + 0.4, 0), Vector3(-0.42, low + 0.49, 0), Vector3(-0.42, low + 0.52, 0)], [Vector2(0.15, 0.15), Vector2(0.12, 0.12), Vector2(0.115, 0.115), Vector2(0.11, 0.11)], Z, "iron_plate", 0.3, 0.0, 0.0, 0.9)
	kit.bar(Vector3(-0.47, low + 0.542, 0.0), Vector3(-0.37, low + 0.542, 0.02), 0.08, 0.04, Y, "embers", 0.003)
	# Scale knocked off the work.
	for i in 12:
		var way := Basis(Y, i * 2.4) * Vector3(0.16 + 0.05 * kit._luck.randf(), 0, 0)
		kit.stone(Vector3(-0.42, low + 0.37, 0) + way, Vector3(0.014, 0.006, 0.011), "charcoal", 0.3, 0.2, Basis(Y, i), 1)


static func _helve(kit: Worn) -> void:
	kit.bar(Vector3(-0.62, 0.02, 0), Vector3(0.36, -0.02, 0), 0.12, 0.13, Y, "oak_beam", 0.008, "oak_end")
	for x: float in [-0.36, -0.1, 0.1, 0.27]:
		kit.band(Vector3(x, 0.02 - (x + 0.62) * 0.04, 0), X, Y, 0.12, 0.13, 0.04)
	kit.grease = 0.6
	kit.pipe(Vector3(0, 0, -0.31), Vector3(0, 0, 0.31), 0.035, "iron_bar", 12)
	kit.grease = 0.0
	# The head, wedged onto the end.
	kit.forged([Vector3(-0.52, -0.235, 0), Vector3(-0.52, -0.2, 0), Vector3(-0.52, -0.09, 0), Vector3(-0.52, 0.0, 0), Vector3(-0.52, 0.11, 0), Vector3(-0.52, 0.14, 0)],
			[Vector2(0.075, 0.085), Vector2(0.085, 0.095), Vector2(0.095, 0.11), Vector2(0.1, 0.12), Vector2(0.095, 0.115), Vector2(0.075, 0.095)], Z, "iron_plate", 0.3, 0.0, 0.0, 0.5)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-0.52 + side * 0.035, 0.1, 0), Vector3(-0.52 + side * 0.035, 0.17, 0), 0.03, 0.05, Z, "oak_board", 0.002, "oak_end")
	# An iron shoe where the cams strike.
	kit.bar(Vector3(0.27, 0.05, 0), Vector3(0.375, 0.046, 0), 0.13, 0.014, Y, "iron_ingot", 0.0)


static func _drum(kit: Worn) -> void:
	kit.turned(Vector3(0, 0, -0.24), Z, [Vector2(0, 0), Vector2(0, 0.13), Vector2(0.48, 0.13), Vector2(0.48, 0)], "oak_beam", 12, 0.004)
	for z: float in [-0.19, 0.19]:
		kit.hoop(Vector3(0, 0, z), Z, 0.138, 0.045, 0.014, "iron_bar", 18)
	kit.hoop(Vector3.ZERO, Z, 0.14, 0.13, 0.018, "iron_plate", 18)
	for i in 4:
		var way := Basis(Z, i * TAU / 4)
		kit.forged([way * Vector3(0, 0.12, 0), way * Vector3(0.01, 0.17, 0), way * Vector3(0.035, 0.205, 0)], [Vector2(0.05, 0.045), Vector2(0.048, 0.032), Vector2(0.045, 0.012)], way * X, "iron_bar", 0.5, 0.0, 0.0, 1.0)
	kit.grease = 0.5
	kit.pipe(Vector3(0, 0, -0.46), Vector3(0, 0, 0.46), 0.04, "iron_bar", 12)
	kit.grease = 0.0


## A goblin stands on the duckboard at the back (machine_hands.gd) and nails things together on the block
## in the middle. What it takes comes in over the two trays, and what it makes goes down the red lip.
static func _joining_bench(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	for x: float in [-0.74, 0.74]:
		_sill(kit, Vector3(x, low + 0.06, -0.7), Vector3(x, low + 0.06, 0.7), 0.13, 0.11)
		for z: float in [0.04, 0.6]:
			_post(kit, Vector3(x, low + 0.1, z), Vector3(x, -0.03, z), 0.11)
		kit.bar(Vector3(x, low + 0.15, 0.1), Vector3(x, -0.08, 0.54), 0.06, 0.06, X, "oak_beam", 0.005, "oak_end")
	kit.bar(Vector3(-0.78, low + 0.2, 0.32), Vector3(0.78, low + 0.2, 0.32), 0.1, 0.09, Y, "oak_beam", 0.007, "oak_end")
	# Thick boards, worn in the middle and not quite the same length.
	for i in 4:
		kit.bar(Vector3(-0.87 - kit._luck.randf_range(0.0, 0.025), 0.01, 0.065 + i * 0.172), Vector3(0.87 + kit._luck.randf_range(0.0, 0.025), 0.01, 0.065 + i * 0.172), 0.166, 0.075, Y, "oak_beam", 0.006, "oak_end")
	for x: float in [-0.74, 0.74]:
		kit.strap(Vector3(x, 0.052, 0.0), Vector3(x, 0.052, 0.66), 0.05, Y, 4)
	# The duckboard it stands on.
	for i in 3:
		kit.bar(Vector3(-0.7, low + 0.03, -0.56 + i * 0.2), Vector3(0.7, low + 0.03, -0.56 + i * 0.2), 0.17, 0.045, Y, "oak_board", 0.005, "oak_end")
	# A tray at each end, open at the top, with iron corners.
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(side * 0.62, 0.06, 0.33)
		kit.bar(middle + Vector3(-0.23, 0.035, 0), middle + Vector3(0.23, 0.035, 0), 0.6, 0.03, Y, "oak_board", 0.003, "oak_end")
		for z: float in [-0.3, 0.3]:
			for row in 2:
				kit.bar(middle + Vector3(-0.25, 0.07 + row * 0.085, z), middle + Vector3(0.25, 0.07 + row * 0.085, z), 0.026, 0.08, Y, "oak_board", 0.004, "oak_end")
			for x: float in [-0.235, 0.235]:
				kit.bar(middle + Vector3(x, 0.02, z + signf(z) * 0.016), middle + Vector3(x, 0.2, z + signf(z) * 0.016), 0.05, 0.01, Z * signf(z), "iron_bar", 0.0)
				kit.rivet(middle + Vector3(x, 0.15, z + signf(z) * 0.02), Z * signf(z), "iron_bar", 0.011)
		for x: float in [-0.24, 0.24]:
			kit.bar(middle + Vector3(x, 0.07, -0.3), middle + Vector3(x, 0.07, 0.3), 0.026, 0.08, Y, "oak_board", 0.004, "oak_end")
	# The block it works on, with pegs that hold the rails square.
	kit.bar(Vector3(-0.25, 0.073, 0.3), Vector3(0.25, 0.073, 0.3), 0.4, 0.055, Y, "oak_end", 0.004, "oak_end")
	for x: float in [-0.235, 0.235]:
		for z: float in [0.13, 0.47]:
			kit.turned(Vector3(x, 0.09, z), Y, [Vector2(0, 0.018), Vector2(0.05, 0.016), Vector2(0.055, 0.01), Vector2(0.055, 0)], "iron_bar", 10)
	# The way out, painted red like the mouth of everything that lets goods go.
	var top := Vector3(0, 0.03, 0.55)
	var lip := Vector3(0, -0.07, 0.755)
	kit.bar(top, lip, 0.46, 0.022, Y, "iron_plate", 0.001)
	for side: float in [-1.0, 1.0]:
		kit.bar(top + X * side * 0.24 + Y * 0.03, lip + X * side * 0.24 + Y * 0.03, 0.03, 0.1, Y, "goblin_red_wood", 0.003)
	kit.bar(lip + Vector3(-0.255, -0.01, 0), lip + Vector3(0.255, -0.01, 0), 0.03, 0.04, Y, "goblin_red_wood", 0.002)
	# What a joiner keeps in reach: a saw hung on the front, and a pot of nails.
	kit.bar(Vector3(-0.62, -0.16, 0.668), Vector3(-0.3, -0.19, 0.668), 0.07, 0.006, Y, "iron_ingot", 0.0, "", 0.5)
	kit.bar(Vector3(-0.72, -0.15, 0.668), Vector3(-0.62, -0.16, 0.668), 0.03, 0.075, Y, "oak_board", 0.003, "oak_end")
	kit.turned(Vector3(0.31, 0.048, 0.1), Y, [Vector2(0, 0), Vector2(0, 0.045), Vector2(0.08, 0.052), Vector2(0.08, 0.044), Vector2(0.05, 0.04), Vector2(0.05, 0)], "iron_plate", 14, 0.002)
	for i in 7:
		var way := Basis(Y, i * 2.4) * Vector3(0.02, 0, 0)
		kit.pipe(Vector3(0.31, 0.09, 0.1) + way, Vector3(0.31, 0.155, 0.1) + way * 2.0, 0.004, "iron_bar", 5)
	# Shavings and sawn ends under it.
	for i in 8:
		kit.stone(Vector3(kit._luck.randf_range(-0.55, 0.55), low + 0.03, kit._luck.randf_range(0.1, 0.6)), Vector3(0.05, 0.025, 0.035), "oak_end", 0.8, 0.1, Basis(Y, i * 1.7), 2)


static func _bellows(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	for z: float in [-0.33, 0.33]:
		_sill(kit, Vector3(-0.5, low + 0.05, z), Vector3(0.46, low + 0.05, z), 0.1, 0.1)
		for x: float in [-0.38, 0.28]:
			_post(kit, Vector3(x, low + 0.09, z), Vector3(x, -0.13, z), 0.08)
		kit.bar(Vector3(-0.46, -0.16, z), Vector3(0.4, -0.16, z), 0.08, 0.07, Y, "oak_beam", 0.006, "oak_end")
	for x: float in [-0.34, 0.26]:
		kit.bar(Vector3(x, -0.15, -0.38), Vector3(x, -0.15, 0.38), 0.07, 0.07, Y, "oak_beam", 0.005, "oak_end")
	_leaf_board(kit, Vector3(0, -0.09, 0), 0.02)
	# The nose and its copper nozzle.
	kit.bar(Vector3(0.24, -0.035, 0), Vector3(0.37, -0.035, 0), 0.2, 0.15, Y, "oak_beam", 0.005, "oak_end")
	kit.band(Vector3(0.31, -0.035, 0), X, Y, 0.2, 0.15, 0.04)
	kit.turned(Vector3(0.36, -0.035, 0), X, [Vector2(0, 0.065), Vector2(0.02, 0.06), Vector2(0.15, 0.034), Vector2(0.18, 0.04), Vector2(0.185, 0.026), Vector2(0.06, 0.024)], "copper_plate", 16)
	# A post behind, with a hook to haul the leaf up by.
	kit.bar(Vector3(-0.48, low + 0.08, -0.28), Vector3(-0.48, 0.44, -0.28), 0.08, 0.08, X, "oak_beam", 0.006, "oak_end")
	kit.bar(Vector3(-0.48, 0.41, -0.33), Vector3(-0.48, 0.41, 0.12), 0.07, 0.07, Y, "oak_beam", 0.006, "oak_end")
	kit.coil(Vector3(-0.48, 0.41, 0.0), Vector3(-0.48, 0.41, 0.05), 0.045, 0.008, "rope", 12)


## The leather, folded like a fan from the nose to the back. It is squeezed towards y = 0.
static func _folds(kit: Worn) -> void:
	for i in 5:
		var f := i / 4.0
		var back := lerpf(0.0, 0.255, f)
		var nose := lerpf(0.0, 0.055, f)
		kit.grease = 0.15
		var bulge := 0.0 if i % 2 == 0 else -0.03
		kit.forged([Vector3(-0.44 - bulge, back, 0), Vector3(-0.38, lerpf(back, nose, 0.08), 0), Vector3(-0.2, lerpf(back, nose, 0.32), 0), Vector3(0.05, lerpf(back, nose, 0.66), 0), Vector3(0.28, nose, 0)],
				[Vector2(0.17 + bulge, 0.03), Vector2(0.28 + bulge, 0.036), Vector2(0.325 + bulge, 0.036), Vector2(0.23 + bulge, 0.026), Vector2(0.085, 0.014)], Y, "leather", 0.7)
	kit.grease = 0.0


## A pear-shaped board, nose to the front, `at` its middle.
static func _leaf_board(kit: Worn, at: Vector3, thick: float) -> void:
	kit.forged([at + X * -0.45, at + X * -0.4, at + X * -0.2, at + X * 0.05, at + X * 0.3], [Vector2(0.2, thick), Vector2(0.3, thick), Vector2(0.345, thick), Vector2(0.25, thick), Vector2(0.1, thick)], Y, "oak_board", 0.25)


static func _leaf(kit: Worn) -> void:
	kit.here = kit.here * Transform3D(Basis(Z, -0.33), Vector3.ZERO)
	_leaf_board(kit, Vector3(-0.3, 0.05, 0), 0.02)
	for x: float in [-0.62, -0.38, -0.14]:
		var wide := 0.27 if x < -0.2 else 0.17
		kit.bar(Vector3(x, 0.085, -wide), Vector3(x, 0.085, wide), 0.05, 0.035, Y, "oak_beam", 0.004, "oak_end")
		for side: float in [-1.0, 1.0]:
			kit.rivet(Vector3(x, 0.104, side * wide * 0.8), Y, "iron_bar", 0.012)
	# A stone that presses it down again.
	kit.stone(Vector3(-0.5, 0.15, 0), Vector3(0.1, 0.055, 0.12), "loose_rock", 0.5, 0.1, Basis(Y, 0.4), 3)
	kit.hoop(Vector3(-0.72, 0.09, 0), Z, 0.03, 0.014, 0.008, "iron_bar", 12)


# ------------------------------------------------------------ Crushing

static func _cam_hammer(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	# A footing of two courses of squared stone.
	for course in 2:
		for i in 4:
			var x := -0.51 + i * 0.34 + (0.0 if course == 0 else 0.04 * (1 if i % 2 == 0 else -1))
			for z: float in [-0.29, 0.29]:
				kit.stone(Vector3(x, low + 0.08 + course * 0.14, z * (1.0 - course * 0.06)), Vector3(0.168, 0.076, 0.27), "cut_stone", 0.82, 0.03, Basis(Y, kit._luck.randf_range(-0.03, 0.03)), 3)
	for x: float in [-0.5, 0.5]:
		_post(kit, Vector3(x, low + 0.28, 0.02), Vector3(x, 0.64, 0.02), 0.13)
		kit.bar(Vector3(x, low + 0.3, -0.5), Vector3(x, 0.24, -0.06), 0.09, 0.09, X, "oak_beam", 0.007, "oak_end")
		kit.bar(Vector3(x, 0.24, -0.34), Vector3(x, 0.24, 0.0), 0.1, 0.09, Y, "oak_beam", 0.006, "oak_end")
		_bearing(kit, Vector3(x, 0.3, -0.24), X, 0.11)
	# The cap, and two guides the stems slide through.
	kit.bar(Vector3(-0.66, 0.67, 0.02), Vector3(0.66, 0.67, 0.02), 0.16, 0.13, Y, "oak_beam", 0.009, "oak_end")
	for x: float in [-0.58, 0.58]:
		kit.band(Vector3(x, 0.67, 0.02), X, Y, 0.16, 0.13, 0.05)
	for z: float in [-0.055, 0.095]:
		kit.bar(Vector3(-0.56, 0.44, z), Vector3(0.56, 0.44, z), 0.05, 0.1, Y, "oak_board", 0.004, "oak_end")
		kit.bar(Vector3(-0.56, 0.0, z), Vector3(0.56, 0.0, z), 0.05, 0.1, Y, "oak_board", 0.004, "oak_end")
		for x: float in [-0.5, 0.5]:
			for y: float in [0.0, 0.44]:
				kit.nut(Vector3(x, y, z + signf(z) * 0.026), Z * signf(z), 0.014)
	# The mortar box: iron-lined boards with ore in it, and a lip at the front.
	kit.bar(Vector3(-0.42, low + 0.33, 0.02), Vector3(0.42, low + 0.33, 0.02), 0.36, 0.07, Y, "iron_plate", 0.002)
	for z: float in [-0.17, 0.21]:
		kit.bar(Vector3(-0.43, low + (0.44 if z < 0 else 0.4), z), Vector3(0.43, low + (0.44 if z < 0 else 0.4), z), 0.035, 0.24 if z < 0 else 0.15, Y, "oak_board", 0.004, "oak_end")
	kit.strap(Vector3(-0.42, low + 0.42, 0.232), Vector3(0.42, low + 0.42, 0.232), 0.045, Z, 5)
	kit.bar(Vector3(-0.3, low + 0.33, 0.24), Vector3(0.3, low + 0.33, 0.24), 0.02, 0.06, Y, "iron_plate", 0.0)
	kit.bar(Vector3(0, low + 0.34, 0.22), Vector3(0, low + 0.2, 0.55), 0.5, 0.025, Vector3(0, 1, 0.4), "iron_plate", 0.002)
	for i in 34:
		var f := kit._luck.randf()
		var big := kit._luck.randf_range(0.016, 0.036)
		var inside := i < 22
		var at := Vector3(kit._luck.randf_range(-0.38, 0.38), low + 0.38, kit._luck.randf_range(-0.12, 0.17)) if inside else Vector3(kit._luck.randf_range(-0.21, 0.21), low + lerpf(0.35, 0.225, f), lerpf(0.25, 0.53, f))
		kit.stone(at, Vector3(big, big * 0.7, big * 0.85), "iron_ore" if i % 3 == 0 else "loose_rock", 0.35, 0.22, Basis.from_euler(Vector3(f * 9, f * 31, f * 17)), 2)


static func _stamps(kit: Worn) -> void:
	for i in 3:
		var at := Vector3((i - 1) * 0.26, 0, 0.02)
		kit.bar(at - Y * 0.16, at + Y * 0.56, 0.09, 0.085, Z, "oak_beam", 0.004, "oak_end")
		kit.forged([at - Y * 0.335, at - Y * 0.32, at - Y * 0.2, at - Y * 0.12], [Vector2(0.085, 0.085), Vector2(0.1, 0.1), Vector2(0.1, 0.1), Vector2(0.06, 0.06)], Z, "iron_plate", 0.6)
		kit.hoop(at - Y * 0.15, Y, 0.075, 0.04, 0.014, "iron_bar", 14)
		# The tappet that the cam lifts.
		kit.bar(at + Vector3(0, 0.24, -0.03), at + Vector3(0, 0.24, -0.17), 0.07, 0.05, Y, "iron_bar", 0.0)
		kit.band(at + Y * 0.24, Y, Z, 0.09, 0.085, 0.045)


static func _camshaft(kit: Worn) -> void:
	kit.turned(Vector3(-0.44, 0, 0), X, [Vector2(0, 0), Vector2(0, 0.06), Vector2(0.88, 0.06), Vector2(0.88, 0)], "oak_beam", 10, 0.002)
	for x: float in [-0.4, 0.4]:
		kit.hoop(Vector3(x, 0, 0), X, 0.066, 0.04, 0.012, "iron_bar", 14)
	for i in 3:
		for half in 2:
			var way := Basis(X, i * TAU / 6 + half * PI)
			var x := X * (i - 1) * 0.26
			kit.forged([x + way * Vector3(0, 0.05, 0), x + way * Vector3(0, 0.1, 0.01), x + way * Vector3(0, 0.135, 0.035)], [Vector2(0.03, 0.032), Vector2(0.028, 0.024), Vector2(0.025, 0.01)], way * Z, "iron_bar", 0.5, 0.0, 0.0, 1.0)
	kit.grease = 0.5
	kit.pipe(Vector3(-0.66, 0, 0), Vector3(0.66, 0, 0), 0.032, "iron_bar", 12)
	kit.grease = 0.0


static func _crushing_rollers(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	for x: float in [-0.5, 0.5]:
		_sill(kit, Vector3(x, low + 0.065, -0.57), Vector3(x, low + 0.065, 0.57), 0.14, 0.13)
		for z: float in [-0.5, 0.5]:
			kit.band(Vector3(x, low + 0.065, z), Z, Y, 0.14, 0.13, 0.05)
		for z: float in [-0.4, 0.4]:
			_post(kit, Vector3(x, low + 0.12, z), Vector3(x, 0.2, z * 0.94), 0.11)
		kit.bar(Vector3(x, 0.22, -0.46), Vector3(x, 0.22, 0.46), 0.12, 0.1, Y, "oak_beam", 0.007, "oak_end")
		kit.bar(Vector3(x, -0.16, -0.38), Vector3(x, -0.16, 0.38), 0.1, 0.08, Y, "oak_beam", 0.006, "oak_end")
		kit.bar(Vector3(x * 0.9, -0.03, -0.35), Vector3(x * 0.9, -0.03, 0.35), 0.3, 0.03, X, "iron_plate", 0.002)
		for z: float in [-0.2, 0.2]:
			_bearing(kit, Vector3(x, -0.06, z), X, 0.12)
			kit.nut(Vector3(x * 0.9 + signf(x) * 0.016, 0.08, z * 1.5), X * signf(x), 0.014)
	for z: float in [-0.37, 0.37]:
		kit.bar(Vector3(-0.6, 0.23, z), Vector3(0.6, 0.23, z), 0.09, 0.09, Y, "oak_beam", 0.007, "oak_end")
		kit.bar(Vector3(-0.58, low + 0.16, z * 1.2), Vector3(0.58, low + 0.16, z * 1.2), 0.1, 0.09, Y, "oak_beam", 0.007, "oak_end")
	_funnel(kit, Vector3(0, 0.2, 0), 0.31, 0.5, 0.33, 5)
	# The apron in front, with crushed ore on it.
	kit.bar(Vector3(0, -0.27, -0.25), Vector3(0, low + 0.14, 0.57), 0.76, 0.03, Vector3(0, 1, 0.3), "iron_plate", 0.002)
	for x: float in [-0.39, 0.39]:
		kit.bar(Vector3(x, -0.22, -0.25), Vector3(x, low + 0.19, 0.58), 0.13, 0.03, X, "oak_board", 0.004, "oak_end")
	for i in 36:
		var f := kit._luck.randf()
		var big := kit._luck.randf_range(0.014, 0.034)
		kit.stone(Vector3(kit._luck.randf_range(-0.33, 0.33), lerpf(-0.245, low + 0.165, f) + big * 0.4, lerpf(-0.22, 0.55, f)), Vector3(big, big * 0.7, big * 0.85), "iron_ore" if i % 3 == 0 else "loose_rock", 0.35, 0.22, Basis.from_euler(Vector3(f * 9, f * 31, f * 17)), 2)


static func _roller(kit: Worn, back: bool) -> void:
	kit.turned(Vector3(-0.39, 0, 0), X, [Vector2(0, 0), Vector2(0, 0.165), Vector2(0.78, 0.165), Vector2(0.78, 0)], "iron_plate", 24)
	# Bars that bite the ore, set between those of the other roller.
	for i in 12:
		var way := Basis(X, (i + (0.5 if back else 0.0)) * TAU / 12)
		kit.bar(way * Vector3(-0.38, 0.165, 0), way * Vector3(0.38, 0.165, 0), 0.032, 0.036, way * Y, "iron_bar", 0.003)
	for x: float in [-0.39, 0.39]:
		kit.hoop(Vector3(x * 0.96, 0, 0), X, 0.18, 0.035, 0.016, "iron_bar", 24)
	kit.grease = 0.6
	kit.pipe(Vector3(-0.58, 0, 0), Vector3(0.58, 0, 0), 0.036, "iron_bar", 12)
	kit.cog(Vector3(0.595, 0, 0), X, 0.2, 0.05, 20, "iron_bar", PI / 20 if back else 0.0)
	kit.grease = 0.0


static func _hopper(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	for x: float in [-0.35, 0.35]:
		for z: float in [-0.35, 0.35]:
			_post(kit, Vector3(x * 1.08, low, z * 1.08), Vector3(x * 0.96, 0.16, z * 0.96), 0.08)
		kit.bar(Vector3(x * 1.05, low + 0.14, -0.4), Vector3(x * 1.05, low + 0.14, 0.4), 0.06, 0.06, Y, "oak_beam", 0.005, "oak_end")
	for z: float in [-0.35, 0.35]:
		kit.bar(Vector3(-0.41, 0.1, z), Vector3(0.41, 0.1, z), 0.065, 0.075, Y, "oak_beam", 0.005, "oak_end")
		for x: float in [-0.35, 0.35]:
			kit.nut(Vector3(x, 0.1, z + signf(z) * 0.034), Z * signf(z), 0.014)
	_funnel(kit, Vector3(0, -0.16, 0), 0.13, 0.39, 0.54, 4)
	# The iron throat, with a slide to shut it.
	for side in 4:
		var turn := Basis(Y, side * PI / 2)
		kit.bar(turn * Vector3(-0.14, -0.22, 0.135), turn * Vector3(0.14, -0.22, 0.135), 0.014, 0.15, Y, "iron_plate", 0.0)
	kit.bar(Vector3(0, -0.24, -0.1), Vector3(0, -0.24, 0.3), 0.22, 0.012, Y, "iron_bar", 0.0)
	kit.pipe(Vector3(-0.07, -0.24, 0.3), Vector3(0.07, -0.24, 0.3), 0.014, "iron_bar", 8)


## Read from the ground up: the auger goes into the ore, a belt turns it by any of the four axle ends,
## it lifts the ore through the copper pipe, and the chute lets it out.
static func _miner(kit: Worn) -> void:
	for z: float in [-0.38, 0.38]:
		_sill(kit, Vector3(-0.49, -0.44, z), Vector3(0.49, -0.44, z), 0.12, 0.115)
		for x: float in [-0.44, 0.44]:
			kit.band(Vector3(x, -0.44, z), X, Y, 0.12, 0.115, 0.045)
		for x: float in [-0.37, 0.37]:
			_post(kit, Vector3(x, -0.38, z), Vector3(x * 0.94, -0.06, z * 0.94), 0.09)
			kit.strap(Vector3(x * 0.96, -0.2, z * 0.96 + signf(z) * 0.05), Vector3(x * 0.94, -0.03, z * 0.94 + signf(z) * 0.052), 0.055, Z * signf(z))
			# A stay from each corner keeps the pipe upright.
			kit.bar(Vector3(x * 0.9, -0.03, z * 0.9), Vector3(x * 0.27, 0.2, z * 0.27), 0.05, 0.05, Y, "oak_beam", 0.005, "oak_end")
		# The rails that carry the bearings.
		kit.bar(Vector3(-0.44, -0.08, z * 0.94), Vector3(0.44, -0.08, z * 0.94), 0.09, 0.08, Y, "oak_beam", 0.008, "oak_end")
	for x: float in [-0.37, 0.37]:
		kit.bar(Vector3(x, -0.36, -0.44), Vector3(x, -0.36, 0.44), 0.09, 0.07, Y, "oak_beam", 0.007, "oak_end")
		kit.bar(Vector3(x * 0.94, -0.08, -0.36), Vector3(x * 0.94, -0.08, 0.36), 0.09, 0.08, Y, "oak_beam", 0.006, "oak_end")
	# The iron gear case, and an axle end on each side for a belt to turn.
	kit.grease = 0.5
	kit.turned(Vector3(0, -0.1, 0), Y, [Vector2(0, 0.06), Vector2(0, 0.17), Vector2(0.03, 0.19), Vector2(0.15, 0.19), Vector2(0.18, 0.17), Vector2(0.18, 0.1)], "iron_plate", 24, 0.002)
	kit.grease = 0.0
	for side in 4:
		var way := Basis(Y, side * PI / 2) * X
		kit.pipe(way * 0.17, way * 0.495, 0.026, "iron_ingot", 14)
		kit.turned(way * 0.17, way, [Vector2(0, 0.07), Vector2(0.03, 0.07), Vector2(0.035, 0.045), Vector2(0.06, 0.04), Vector2(0.06, 0)], "iron_bar", 16)
		_bearing(kit, way * 0.355, way, 0.09)
		# A wooden wheel on the end: this is where a belt goes.
		kit.turned(way * 0.43, way, [Vector2(0, 0.03), Vector2(0, 0.085), Vector2(0.05, 0.085), Vector2(0.05, 0.03)], "oak_beam", 18, 0.001)
		for i in 2:
			var out := Basis(Y, side * PI / 2 + 0.5 + i * 0.57) * X
			kit.rivet(Vector3(0, -0.01, 0) + out * 0.19, out, "iron_bar", 0.012)
	# The pipe that the ore comes up, and the ring that the chute turns on.
	kit.turned(Vector3(0, 0.1, 0), Y, [Vector2(0, 0.1), Vector2(0, 0.135), Vector2(0.02, 0.14), Vector2(0.04, 0.115), Vector2(0.17, 0.115), Vector2(0.18, 0.14), Vector2(0.2, 0.14), Vector2(0.2, 0.09)], "copper_plate", 26, 0.002)
	kit.hoop(Vector3(0, 0.19, 0), Y, 0.122, 0.035, 0.012, "iron_bar", 24)
	# What it has thrown up round the hole.
	for i in 11:
		var angle := i * TAU / 11 + kit._luck.randf_range(-0.2, 0.2)
		var big := kit._luck.randf_range(0.022, 0.05)
		kit.stone(Vector3(cos(angle), 0, sin(angle)) * kit._luck.randf_range(0.19, 0.27) + Vector3(0, -0.5 + big * 0.75, 0), Vector3(big, big * 0.7, big * 0.85), "iron_ore" if i % 2 == 0 else "loose_rock", 0.5, 0.15, Basis(Y, angle), 3)


static func _drill(kit: Worn) -> void:
	# An auger: a core with a cutting thread wound down it to the point, and the wheel that turns it.
	kit.turned(Vector3(0, -0.06, 0), DRILL, [Vector2(0, 0.055), Vector2(0.3, 0.045), Vector2(0.4, 0.025), Vector2(0.43, 0)], "iron_ingot", 14)
	kit.grease = 0.6
	kit.cog(Vector3(0, 0.115, 0), Y, 0.25, 0.035, 22, "iron_bar", 0.0, 5)
	kit.grease = 0.0
	var side := Z
	var ahead := DRILL.cross(side)
	var steps := 66
	for i in steps:
		var f := i / float(steps)
		var g := (i + 1) / float(steps)
		var a := f * TAU * 3.5
		var b := g * TAU * 3.5
		var far_a := lerpf(0.17, 0.05, smoothstep(0.55, 1.0, f))
		var far_b := lerpf(0.17, 0.05, smoothstep(0.55, 1.0, g))
		var from := (side * cos(a) + ahead * sin(a)) * far_a * 0.68 + DRILL * (0.13 + f * 0.33)
		var to := (side * cos(b) + ahead * sin(b)) * far_b * 0.68 + DRILL * (0.13 + g * 0.33)
		kit.bar(from, to, far_a * 0.62, 0.014, DRILL, "iron_bar", 0.0)


## The hood on top of the pipe and the chute that ore slides down, along -z. Goblins paint the mouth of
## whatever lets things out red, so that the way out of a machine shows from far off.
static func _spout(kit: Worn) -> void:
	# An open-fronted hood throws what comes up the pipe into the chute.
	for x: float in [-1.0, 1.0]:
		kit.bar(Vector3(x * 0.135, 0.04, 0.13), Vector3(x * 0.135, 0.04, -0.1), 0.014, 0.2, Y, "iron_plate", 0.001)
		for z: float in [-0.06, 0.1]:
			kit.rivet(Vector3(x * 0.142, 0.1, z), X * x, "iron_bar", 0.011)
	kit.bar(Vector3(-0.14, 0.04, 0.135), Vector3(0.14, 0.04, 0.135), 0.014, 0.2, Y, "iron_plate", 0.001)
	kit.bar(Vector3(0, 0.145, 0.15), Vector3(0, 0.118, -0.14), 0.31, 0.016, Y, "copper_plate", 0.001)
	kit.turned(Vector3(0, -0.085, 0), Y, [Vector2(0, 0.1), Vector2(0, 0.15), Vector2(0.03, 0.155), Vector2(0.04, 0.1)], "iron_plate", 22, 0.002)
	# The chute.
	var back := Vector3(0, -0.02, 0.0)
	var lip := Vector3(0, -0.19, -0.475)
	kit.bar(back, lip, 0.28, 0.018, Y, "iron_plate", 0.001)
	for x: float in [-1.0, 1.0]:
		var aside := X * x * 0.15
		kit.bar(back + aside + Y * 0.045 - Z * 0.08, lip + aside + Y * 0.045, 0.026, 0.12, Y, "oak_board", 0.003, "oak_end")
		kit.bar(back.lerp(lip, 0.66) + aside * 1.01 + Y * 0.047, lip + aside * 1.01 + Y * 0.047 - Z * 0.004, 0.032, 0.126, Y, "goblin_red_wood", 0.002)
		for f: float in [0.3, 0.6]:
			kit.nut(back.lerp(lip, f) + aside + X * x * 0.014 + Y * 0.045, X * x, 0.012)
	kit.bar(Vector3(-0.155, -0.2, -0.47), Vector3(0.155, -0.2, -0.47), 0.022, 0.03, Y, "goblin_red_wood", 0.002)


# ------------------------------------------------------------ Power and heat

static func _steam_engine(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	kit.bar(Vector3(-0.77, low + 0.04, 0), Vector3(0.77, low + 0.04, 0), 1.0, 0.08, Y, "cut_stone", 0.008)
	# The firebox: courses of brick round a core.
	kit.soot = 0.2
	kit.bar(Vector3(-0.66, low + 0.27, 0), Vector3(0.12, low + 0.27, 0), 0.8, 0.38, Y, "furnace_brick", 0.0)
	for course in 5:
		for i in 5:
			var x := -0.61 + i * 0.172 + (0.03 if course % 2 == 0 else -0.03)
			for z: float in [-0.415, 0.415]:
				if z > 0 and absf(x + 0.28) < 0.17 and course < 4:
					continue
				kit.soot = 0.15 + 0.3 * kit._luck.randf()
				kit.bar(Vector3(x - 0.082, low + 0.118 + course * 0.078, z), Vector3(x + 0.082, low + 0.118 + course * 0.078, z), 0.07, 0.072, Y, "furnace_brick", 0.004)
	kit.soot = 0.1
	for x: float in [-0.68, 0.13]:
		for z: float in [-0.44, 0.44]:
			kit.bar(Vector3(x, low + 0.08, z), Vector3(x, low + 0.49, z), 0.05, 0.05, X, "iron_bar", 0.001)
	kit.bar(Vector3(-0.7, low + 0.49, 0), Vector3(0.15, low + 0.49, 0), 0.94, 0.035, Y, "iron_plate", 0.002)
	# Its mouth, with a fire behind the grate and the door swung open.
	kit.soot = 0.9
	kit.bar(Vector3(-0.42, low + 0.24, 0.402), Vector3(-0.14, low + 0.24, 0.402), 0.01, 0.26, Y, "iron_plate", 0.0)
	kit.soot = 0.4
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-0.28 + side * 0.15, low + 0.1, 0.45), Vector3(-0.28 + side * 0.15, low + 0.39, 0.45), 0.04, 0.035, X, "iron_bar", 0.001)
	kit.bar(Vector3(-0.45, low + 0.4, 0.45), Vector3(-0.11, low + 0.4, 0.45), 0.035, 0.04, Y, "iron_bar", 0.001)
	kit.bar(Vector3(-0.46, low + 0.095, 0.47), Vector3(-0.1, low + 0.095, 0.47), 0.12, 0.03, Y, "iron_plate", 0.001)
	for i in 14:
		kit.stone(Vector3(-0.28 + kit._luck.randf_range(-0.11, 0.11), low + 0.14 + (i % 3) * 0.045, 0.425), Vector3(0.042, 0.032, 0.026), "embers" if i % 5 else "charcoal", 0.35, 0.2, Basis(Y, i * 1.3), 2)
	for i in 5:
		kit.pipe(Vector3(-0.38 + i * 0.05, low + 0.11, 0.455), Vector3(-0.38 + i * 0.05, low + 0.24, 0.455), 0.007, "iron_bar", 6)
	kit.bar(Vector3(-0.46, low + 0.25, 0.46), Vector3(-0.54, low + 0.25, 0.58), 0.25, 0.018, Vector3(0.8, 0, 0.55), "iron_plate", 0.001)
	kit.soot = 0.0
	# The boiler, dull with smoke.
	kit.soot = 0.38
	kit.turned(Vector3(-0.72, 0.12, 0), X, [Vector2(0, 0), Vector2(0.01, 0.16), Vector2(0.04, 0.28), Vector2(0.09, 0.345), Vector2(0.14, 0.36), Vector2(0.8, 0.36), Vector2(0.85, 0.345), Vector2(0.9, 0.28), Vector2(0.93, 0.16), Vector2(0.94, 0)], "copper_plate", 32, 0.002)
	for x: float in [-0.56, -0.32, -0.04, 0.08]:
		kit.hoop(Vector3(x, 0.12, 0), X, 0.37, 0.042, 0.014, "iron_bar", 32)
		for i in 16:
			var out := Vector3(0, cos(i * TAU / 16), sin(i * TAU / 16))
			kit.rivet(Vector3(x, 0.12, 0) + out * 0.37, out, "iron_bar", 0.01)
	kit.soot = 0.2
	# Steam dome, safety valve with its weight, and the stack.
	kit.turned(Vector3(-0.15, 0.46, 0), Y, [Vector2(0, 0.15), Vector2(0.02, 0.15), Vector2(0.025, 0.115), Vector2(0.13, 0.11), Vector2(0.19, 0.08), Vector2(0.22, 0.035), Vector2(0.225, 0)], "brass", 20)
	kit.bar(Vector3(-0.15, 0.69, 0), Vector3(0.14, 0.68, 0), 0.016, 0.016, Y, "iron_bar", 0.0)
	kit.turned(Vector3(0.12, 0.62, 0), Y, [Vector2(0, 0), Vector2(0, 0.03), Vector2(0.06, 0.03), Vector2(0.06, 0)], "iron_bar", 12)
	kit.soot = 0.75
	kit.turned(Vector3(-0.5, 0.42, 0), Y, [Vector2(0, 0.15), Vector2(0.03, 0.14), Vector2(0.05, 0.095), Vector2(0.24, 0.085), Vector2(0.25, 0.115), Vector2(0.315, 0.12), Vector2(0.32, 0.085), Vector2(0.1, 0.07)], "iron_plate", 20)
	kit.soot = 0.0
	# The cylinder on its bed, the steam pipe to it, and the flywheel's bearings.
	kit.bar(Vector3(0.2, low + 0.14, 0), Vector3(0.74, low + 0.14, 0), 0.82, 0.12, Y, "oak_beam", 0.008, "oak_end")
	for z: float in [-0.3, 0.3]:
		kit.strap(Vector3(0.22, low + 0.206, z), Vector3(0.73, low + 0.206, z), 0.07, Y, 5)
	for z: float in [0.3, -0.34]:
		kit.bar(Vector3(0.43, low + 0.2, z), Vector3(0.43, -0.13, z), 0.15, 0.08, X, "iron_plate", 0.002, "", 0.7)
		_bearing(kit, Vector3(0.43, -0.1, z), Z, 0.12)
	kit.turned(Vector3(0.43, -0.42, -0.08), Y, [Vector2(0, 0), Vector2(0, 0.13), Vector2(0.03, 0.13), Vector2(0.035, 0.1), Vector2(0.24, 0.1), Vector2(0.245, 0.13), Vector2(0.275, 0.13), Vector2(0.28, 0)], "iron_plate", 20)
	for y: float in [-0.34, -0.25]:
		kit.hoop(Vector3(0.43, y, -0.08), Y, 0.105, 0.022, 0.008, "brass", 20)
	kit.pipe(Vector3(0.1, 0.38, -0.2), Vector3(0.43, 0.3, -0.24), 0.026, "copper_plate", 12)
	kit.pipe(Vector3(0.43, 0.31, -0.24), Vector3(0.43, -0.2, -0.2), 0.026, "copper_plate", 12)
	kit.turned(Vector3(0.43, 0.27, -0.24), Y, [Vector2(0, 0), Vector2(0, 0.038), Vector2(0.06, 0.038), Vector2(0.06, 0)], "brass", 12)


static func _flywheel(kit: Worn) -> void:
	kit.turned(Vector3(0, 0, -0.045), Z, [Vector2(0, 0.265), Vector2(0, 0.325), Vector2(0.008, 0.333), Vector2(0.082, 0.333), Vector2(0.09, 0.325), Vector2(0.09, 0.265), Vector2(0, 0.265)], "iron_plate", 36)
	for i in 6:
		var way := Basis(Z, i * TAU / 6)
		kit.forged([way * Vector3(0, 0.05, 0), way * Vector3(0, 0.15, 0), way * Vector3(0, 0.275, 0)], [Vector2(0.026, 0.022), Vector2(0.018, 0.016), Vector2(0.024, 0.022)], Z, "iron_plate", 0.8)
	kit.turned(Vector3(0, 0, -0.06), Z, [Vector2(0, 0), Vector2(0, 0.07), Vector2(0.12, 0.07), Vector2(0.125, 0.06), Vector2(0.125, 0)], "iron_bar", 18)
	kit.grease = 0.5
	kit.pipe(Vector3(0, 0, -0.9), Vector3(0, 0, 0.11), 0.034, "iron_bar", 12)
	kit.grease = 0.0
	# The crank on the front, with its brass pin.
	kit.forged([Vector3(0, -0.03, 0.09), Vector3(0, 0.05, 0.09), Vector3(0, 0.13, 0.09), Vector3(0, 0.16, 0.09)], [Vector2(0.03, 0.014), Vector2(0.032, 0.016), Vector2(0.024, 0.014), Vector2(0.016, 0.012)], Z, "iron_bar", 0.7)
	kit.turned(Vector3(0, 0.13, 0.095), Z, [Vector2(0, 0.018), Vector2(0.045, 0.018), Vector2(0.045, 0)], "brass", 12)


static func _blast_furnace(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	# A core of clay, and a battered stone tower round it.
	kit.soot = 0.8
	kit.turned(Vector3(0, low + 0.02, 0), Y, [Vector2(0, 0.56), Vector2(0.9, 0.44), Vector2(1.55, 0.35), Vector2(1.72, 0.33), Vector2(1.72, 0.25), Vector2(1.3, 0.2), Vector2(1.3, 0)], "earth", 20, 0.004)
	var courses := 11
	for c in courses:
		var f := c / float(courses - 1)
		var half := lerpf(0.655, 0.4, f)
		var y := low + 0.08 + c * 0.155
		for side in 4:
			var turn := Basis(Y, side * PI / 2)
			var x := -half + (0.0 if c % 2 == side % 2 else 0.13)
			while x < half - 0.02:
				var long := minf(kit._luck.randf_range(0.2, 0.34), half - x)
				if half - x - long < 0.1:
					long = half - x
				var middle := x + long / 2
				x += long
				if side == 0 and y < low + 0.62 and absf(middle) < 0.3 - maxf(0.0, y - low - 0.4) * 0.5:
					continue  # The arch.
				kit.soot = clampf(f * f * 0.5 + kit._luck.randf_range(-0.12, 0.08), 0.0, 0.6)
				kit.bar(turn * Vector3(middle - long / 2 + 0.004, y, half - 0.05 + kit._luck.randf_range(-0.01, 0.012)), turn * Vector3(middle + long / 2 - 0.004, y, half - 0.05 + kit._luck.randf_range(-0.01, 0.012)), 0.17, 0.148, Y, "cut_stone", 0.011)
	# Iron ties right round, bolted at the corners.
	kit.soot = 0.25
	for f: float in [0.46, 0.72, 0.95]:
		var half := lerpf(0.655, 0.4, f) + 0.05
		var y := low + 0.08 + f * 1.55
		for side in 4:
			var turn := Basis(Y, side * PI / 2)
			kit.bar(turn * Vector3(-half - 0.03, y, half), turn * Vector3(half + 0.03, y, half), 0.016, 0.06, Y, "iron_bar", 0.002)
			for way: float in [-1.0, 1.0]:
				kit.nut(turn * Vector3(way * (half - 0.05), y, half + 0.008), turn * Z, 0.017)
	# The rim, burnt brick.
	for i in 16:
		var angle := i * TAU / 16
		kit.soot = 0.75
		var out := Vector3(sin(angle), 0, cos(angle))
		kit.bar(out * 0.235 + Y * (low + 1.748), out * 0.4 + Y * (low + 1.748), 0.125, 0.09, Y, "furnace_brick", 0.006)
	# The tapping arch: a ring of brick, a clay breast with the fire showing, and a sand channel.
	for side: float in [-1.0, 1.0]:
		for i in 4:
			kit.soot = 0.3
			kit.bar(Vector3(side * 0.28, low + 0.06 + i * 0.085, 0.5), Vector3(side * 0.28, low + 0.06 + i * 0.085, 0.715), 0.1, 0.078, Y, "furnace_brick", 0.005)
	for i in 11:
		var angle := PI * i / 10.0
		var out := Vector3(cos(angle), sin(angle), 0)
		kit.soot = 0.3 + 0.4 * sin(angle)
		kit.bar(Vector3(0, low + 0.36, 0.5) + out * 0.28, Vector3(0, low + 0.36, 0.72) + out * 0.28, 0.1, 0.08, out.cross(Z), "furnace_brick", 0.005)
	kit.soot = 1.0
	kit.bar(Vector3(-0.26, low + 0.3, 0.53), Vector3(0.26, low + 0.3, 0.53), 0.02, 0.58, Y, "earth", 0.0)
	kit.soot = 0.5
	for i in 20:
		kit.stone(Vector3(kit._luck.randf_range(-0.15, 0.15), low + 0.08 + (i % 5) * 0.05, 0.575), Vector3(0.05, 0.04, 0.04), "embers" if i % 5 else "charcoal", 0.35, 0.2, Basis(Y, i * 1.3), 2)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 0.1, low + 0.05, 0.56), Vector3(side * 0.13, low + 0.03, 0.74), 0.06, 0.07, Y, "cut_stone", 0.008)
	kit.bar(Vector3(0, low + 0.045, 0.57), Vector3(0, low + 0.02, 0.735), 0.13, 0.02, Y, "embers", 0.002)
	kit.soot = 0.2
	# The pipes that the blast comes in by.
	for side: float in [-1.0, 1.0]:
		kit.turned(Vector3(side * 0.56, low + 0.4, 0.0), X * side, [Vector2(0, 0.05), Vector2(0.05, 0.055), Vector2(0.13, 0.085), Vector2(0.17, 0.09), Vector2(0.175, 0.07), Vector2(0.06, 0.04)], "copper_plate", 16)
	kit.soot = 0.0


static func _runic_relay(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	for i in 4:
		var turn := Basis(Y, i * PI / 2 + 0.05)
		kit.stone(turn * Vector3(0.125, low + 0.065, 0.125), Vector3(0.135, 0.068, 0.135), "cut_stone", 0.8, 0.04, turn, 3)
	kit.stone(Vector3(0, low + 0.17, 0), Vector3(0.2, 0.055, 0.2), "cut_stone", 0.8, 0.04, Basis(Y, 0.1), 4)
	# The marked stone, held by iron straps.
	kit.forged([Vector3(0, low + 0.2, 0), Vector3(0.004, low + 0.34, 0), Vector3(-0.004, low + 0.5, 0.003), Vector3(0, low + 0.56, 0)], [Vector2(0.13, 0.13), Vector2(0.115, 0.118), Vector2(0.105, 0.1), Vector2(0.075, 0.075)], Z, "rune_stone", 0.45)
	for y: float in [0.25, 0.47]:
		kit.band(Vector3(0, low + y, 0), Y, Z, 0.25 if y < 0.3 else 0.22, 0.25 if y < 0.3 else 0.22, 0.03)
	# Claws round the crystal.
	kit.turned(Vector3(0, low + 0.55, 0), Y, [Vector2(0, 0.0), Vector2(0.02, 0.07), Vector2(0.13, 0.095), Vector2(0.24, 0.05), Vector2(0.31, 0)], "crystal_raw", 6, 0.006)
	for i in 4:
		var out := Basis(Y, i * PI / 2 + PI / 4) * X
		kit.forged([out * 0.07 + Y * (low + 0.53), out * 0.125 + Y * (low + 0.6), out * 0.13 + Y * (low + 0.7), out * 0.085 + Y * (low + 0.785)], [Vector2(0.014, 0.012), Vector2(0.013, 0.011), Vector2(0.01, 0.008), Vector2(0.003, 0.003)], out.cross(Y), "iron_bar", 0.7, 0.0, 0.0, 1.0)
	kit.coil(Vector3(0, low + 0.52, 0), Vector3(0, low + 0.55, 0), 0.085, 0.007, "brass", 16)


static func _pump(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	for z: float in [-0.3, 0.3]:
		_sill(kit, Vector3(-0.47, low + 0.055, z), Vector3(0.47, low + 0.055, z), 0.12, 0.11)
	for i in 5:
		kit.bar(Vector3(-0.38 + i * 0.19, low + 0.13, -0.42), Vector3(-0.38 + i * 0.19, low + 0.13, 0.42), 0.18, 0.04, Y, "oak_board", 0.005, "oak_end")
		for z: float in [-0.3, 0.3]:
			kit.rivet(Vector3(-0.38 + i * 0.19, low + 0.15, z), Y, "iron_bar", 0.011)
	kit.soot = 0.25
	# The barrel: copper, flanged and hooped, with a brass gland on top.
	kit.turned(Vector3(-0.2, low + 0.15, 0), Y, [Vector2(0, 0.0), Vector2(0, 0.215), Vector2(0.03, 0.215), Vector2(0.035, 0.165), Vector2(0.45, 0.16), Vector2(0.455, 0.2), Vector2(0.485, 0.2), Vector2(0.49, 0.1), Vector2(0.53, 0.065), Vector2(0.57, 0.06), Vector2(0.57, 0)], "copper_plate", 26, 0.001)
	for y: float in [0.3, 0.45]:
		kit.hoop(Vector3(-0.2, low + y, 0), Y, 0.17, 0.035, 0.012, "iron_bar", 24)
	for i in 8:
		var out := Vector3(cos(i * TAU / 8), 0, sin(i * TAU / 8))
		kit.nut(Vector3(-0.2, low + 0.182, 0) + out * 0.19, Y, 0.013)
		kit.nut(Vector3(-0.2, low + 0.638, 0) + out * 0.18, Y, 0.012)
	# In at the back, out at the front.
	kit.pipe(Vector3(-0.2, low + 0.26, -0.14), Vector3(-0.2, low + 0.26, -0.47), 0.06, "iron_plate", 14)
	kit.hoop(Vector3(-0.2, low + 0.26, -0.455), Z, 0.085, 0.03, 0.03, "iron_bar", 16)
	kit.pipe(Vector3(-0.2, low + 0.5, 0.13), Vector3(-0.2, low + 0.48, 0.38), 0.055, "copper_plate", 14)
	kit.turned(Vector3(-0.2, low + 0.475, 0.36), Vector3(0, -0.45, 1).normalized(), [Vector2(0, 0.058), Vector2(0.06, 0.062), Vector2(0.1, 0.085), Vector2(0.105, 0.07), Vector2(0.02, 0.045)], "brass", 16)
	kit.soot = 0.0
	# The post that carries the beam.
	for z: float in [-0.085, 0.085]:
		_post(kit, Vector3(0.14, low + 0.15, z), Vector3(0.14, 0.42, z), 0.08)
		kit.bar(Vector3(0.38, low + 0.16, z), Vector3(0.17, 0.12, z), 0.06, 0.06, Z, "oak_beam", 0.005, "oak_end")
	for side: float in [-1.0, 1.0]:
		kit.strap(Vector3(0.14, 0.27, side * 0.13), Vector3(0.14, 0.41, side * 0.13), 0.06, Z * side)


static func _beam(kit: Worn) -> void:
	kit.bar(Vector3(-0.42, 0.01, 0), Vector3(0.33, -0.01, 0), 0.07, 0.09, Y, "oak_beam", 0.006, "oak_end")
	for x: float in [-0.38, 0.28]:
		kit.band(Vector3(x, -x * 0.026, 0), X, Y, 0.07, 0.09, 0.04)
	kit.grease = 0.6
	kit.pipe(Vector3(0, 0, -0.14), Vector3(0, 0, 0.14), 0.02, "iron_bar", 10)
	kit.grease = 0.0
	# The pump rod on one end and a weight on the other.
	kit.pipe(Vector3(-0.34, -0.03, 0), Vector3(-0.34, -0.2, 0), 0.017, "iron_ingot", 10)
	kit.forged([Vector3(0.28, -0.05, 0), Vector3(0.28, -0.09, 0), Vector3(0.28, -0.19, 0), Vector3(0.28, -0.22, 0)], [Vector2(0.03, 0.03), Vector2(0.07, 0.07), Vector2(0.075, 0.075), Vector2(0.06, 0.06)], Z, "iron_plate", 0.6)


static func _windmill(kit: Worn, size: Vector3) -> void:
	var low := -size.y * 0.5
	for i in 12:
		var side := i / 3
		var turn := Basis(Y, side * PI / 2)
		kit.stone(turn * Vector3((i % 3 - 1) * 0.42 + 0.1, low + 0.1, 0.62), Vector3(0.2, 0.11, 0.13), "cut_stone", 0.7, 0.06, turn * Basis(Y, kit._luck.randf_range(-0.06, 0.06)), 3)
	var foot := 0.58
	var head := 0.27
	var tall := 1.62
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_post(kit, Vector3(sx * foot, low + 0.18, sz * foot), Vector3(sx * head, low + tall, sz * head), 0.11)
	# Girts and crossed braces on every side.
	for side in 4:
		var turn := Basis(Y, side * PI / 2)
		for f: float in [0.3, 0.68]:
			var half := lerpf(foot, head, f)
			var y := low + lerpf(0.18, tall, f)
			kit.bar(turn * Vector3(-half - 0.05, y, half), turn * Vector3(half + 0.05, y, half), 0.075, 0.08, Y, "oak_beam", 0.006, "oak_end")
			for way: float in [-1.0, 1.0]:
				kit.nut(turn * Vector3(way * half, y, half + 0.04), turn * Z, 0.015)
		for way: float in [-1.0, 1.0]:
			var a := lerpf(foot, head, 0.32)
			var b := lerpf(foot, head, 0.66)
			kit.bar(turn * Vector3(-way * a, low + lerpf(0.18, tall, 0.32), a - 0.02 - way * 0.015), turn * Vector3(way * b, low + lerpf(0.18, tall, 0.66), b - 0.02 - way * 0.015), 0.055, 0.04, turn * Z, "oak_board", 0.005, "oak_end")
	# The shaft down the middle.
	kit.turned(Vector3(0, low + 0.1, 0), Y, [Vector2(0, 0), Vector2(0, 0.06), Vector2(1.55, 0.055), Vector2(1.55, 0)], "oak_beam", 10, 0.003)
	for y: float in [0.3, 0.9, 1.4]:
		kit.hoop(Vector3(0, low + y, 0), Y, 0.064, 0.04, 0.012, "iron_bar", 14)
	# The cap: a floor, boarded walls and a steep roof of overlapped boards.
	var floor_y := low + tall
	for z: float in [-0.3, 0.3]:
		kit.bar(Vector3(-0.42, floor_y, z), Vector3(0.42, floor_y, z), 0.09, 0.09, Y, "oak_beam", 0.006, "oak_end")
	for side in 4:
		var turn := Basis(Y, side * PI / 2)
		for i in 5:
			var x := (i - 2) * 0.135
			kit.bar(turn * Vector3(x, floor_y + 0.03, 0.335), turn * Vector3(x, floor_y + (0.5 if side % 2 else 0.91 - (absf(x) + 0.065) * 1.02), 0.335), 0.13, 0.028, turn * Z, "oak_board", 0.005, "oak_end")
	for side: float in [-1.0, 1.0]:
		for row in 4:
			var f := row / 4.0
			var g := f + 0.33
			for i in 4:
				var z := -0.32 + i * 0.213
				kit.bar(Vector3(side * lerpf(0.5, 0.02, f), floor_y + lerpf(0.42, 0.93, f) + row * 0.004, z), Vector3(side * maxf(lerpf(0.5, 0.02, g), 0.0), floor_y + minf(lerpf(0.42, 0.93, g), 0.95) + row * 0.004, z), 0.208, 0.022, Vector3(side, 1, 0), "oak_planks", 0.006, "oak_end")
	kit.bar(Vector3(0, floor_y + 0.96, -0.44), Vector3(0, floor_y + 0.96, 0.44), 0.09, 0.05, Y, "oak_beam", 0.006, "oak_end")
	# Where the sails' axle comes out.
	kit.bar(Vector3(-0.16, 0.52, 0.36), Vector3(0.16, 0.52, 0.36), 0.05, 0.2, Y, "iron_plate", 0.002)
	_bearing(kit, Vector3(0, 0.52, 0.4), Z, 0.15)
	kit.pipe(Vector3(0, 0.52, -0.2), Vector3(0, 0.52, 0.47), 0.05, "iron_bar", 12)


## Four sails about `hub`, turning about z.
static func sails(kit: Worn, hub: Vector3) -> void:
	kit.turned(hub - Z * 0.06, Z, [Vector2(0, 0), Vector2(0, 0.11), Vector2(0.09, 0.115), Vector2(0.11, 0.09), Vector2(0.15, 0.05), Vector2(0.16, 0)], "iron_plate", 18)
	for i in 4:
		var turn := Basis(Z, i * PI / 2)
		var at := func(x: float, y: float, z := 0.0) -> Vector3: return hub + turn * Vector3(x, y, z)
		kit.bar(at.call(0, 0.04), at.call(0, 0.77), 0.055, 0.045, turn * Z, "oak_beam", 0.004, "oak_end", 0.65)
		kit.strap(at.call(0, 0.06, 0.03), at.call(0, 0.24, 0.028), 0.04, turn * Z, 3)
		# A light frame on one side, with canvas laced over it.
		kit.bar(at.call(0.2, 0.17, -0.03), at.call(0.2, 0.755, -0.03), 0.022, 0.02, turn * Z, "oak_board", 0.003, "oak_end")
		for k in 6:
			var y := 0.18 + k * 0.113
			kit.bar(at.call(-0.045, y, 0.0), at.call(0.215, y, -0.032), 0.022, 0.018, turn * Z, "oak_board", 0.002, "oak_end")
		kit.soot = 0.45
		kit.forged([at.call(0.115, 0.17, 0.012), at.call(0.117, 0.35, 0.006), at.call(0.113, 0.55, 0.008), at.call(0.115, 0.76, 0.004)], [Vector2(0.088, 0.004), Vector2(0.094, 0.004), Vector2(0.09, 0.004), Vector2(0.085, 0.004)], turn * Z, "canvas", 0.3, 0.0, -0.016)
		kit.soot = 0.0
		for k in 4:
			var y := 0.2 + k * 0.17
			kit.coil(at.call(0, y, 0), at.call(0, y + 0.02, 0), 0.036, 0.005, "rope", 10)
