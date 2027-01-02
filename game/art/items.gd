class_name Items
## Every good as one model. The same mesh lies on the ground, rides on a belt, is carried by a
## goblin and is pictured in the HUD, so what you pick up is what you see later.
##
## Each is about a third of a metre across, to fit a belt, and stands on y = 0. Keep them to a
## few hundred triangles: a long belt draws dozens.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

const ALL := ["sticks", "flint", "fiber", "pitch", "timber", "rope", "ore", "crushed_ore", "iron_ingot",
		"charcoal", "fittings", "mechanisms", "copper_ore", "copper_ingot", "coal", "clay", "limestone",
		"stone", "slime", "rock_oil", "raw_crystal", "crystal", "silver_ore", "silver_ingot", "steel_ingot",
		"brass", "slag", "brick", "cut_stone", "canvas", "cable", "silk", "planks", "frame"]
## The pile for each kind of scrap lying about, in the order the rules number them.
const SCRAPS := ["sticks", "flint", "fiber", "pitch", "slime", "clay", "copper_ore", "rock_oil", "coal",
		"limestone", "raw_crystal", "silver_ore"]

static var _made: Dictionary = {}


static func mesh(item: String) -> Mesh:
	if not _made.has(item):
		var kit := Shapes.new(31 + ALL.find(item))
		match item:
			"sticks": _sticks(kit)
			"flint": _flint(kit)
			"fiber": _fiber(kit)
			"pitch": _pitch(kit)
			"timber": _timber(kit)
			"rope": _coil(kit, "rope", 0.026)
			"cable": _coil(kit, "iron_bar", 0.017)
			"ore": _ore(kit, "iron_ore", "iron_plate")
			"crushed_ore": _crushed(kit)
			"copper_ore": _ore(kit, "copper_ore", "copper_plate")
			"silver_ore": _ore(kit, "charcoal", "silver")
			"iron_ingot": _ingots(kit, "iron_ingot", 1)
			"copper_ingot": _ingots(kit, "copper_plate", 1)
			"silver_ingot": _silver(kit)
			"steel_ingot": _ingots(kit, "steel_plate", 2)
			"brass": _ingots(kit, "brass", 3)
			"charcoal": _charcoal(kit)
			"coal": _coal(kit)
			"fittings": _fittings(kit)
			"mechanisms": _mechanisms(kit)
			"clay": _clay(kit)
			"limestone": _limestone(kit)
			"stone": _stone(kit)
			"cut_stone": _blocks(kit, "cut_stone", Vector3(0.095, 0.065, 0.08), 2)
			"brick": _blocks(kit, "furnace_brick", Vector3(0.09, 0.032, 0.043), 5)
			"slime": _slime(kit)
			"rock_oil": _rock_oil(kit)
			"raw_crystal": _raw_crystal(kit)
			"crystal": _crystal(kit)
			"slag": _slag(kit)
			"canvas": _canvas(kit)
			"silk": _silk(kit)
			"planks": _planks(kit)
			"frame": _frame(kit)
			_: push_error("No item called '%s'." % item)
		_made[item] = kit.build()
	return _made[item]


## The rock of each kind of seam, and what shows bright in it.
const VEINS := {"iron": ["iron_ore", "iron_plate"], "copper": ["copper_ore", "copper_plate"], "silver": ["charcoal", "silver"],
		"coal": ["coal_seam", "coal_lump"], "limestone": ["limestone", "limestone"]}


## An endless seam where it reaches the surface: a ledge of banded rock shot through with ore,
## so that nobody takes it for a loose rock that will run out.
static func outcrop(kind := "iron") -> Mesh:
	var key := "outcrop:" + kind
	if not _made.has(key):
		var kit := Shapes.new(97)
		var ore: String = VEINS.get(kind, VEINS.iron)[0]
		var bright: String = VEINS.get(kind, VEINS.iron)[1]
		for i in 4:
			var y := 0.05 + i * 0.085
			var thick := 0.026 if i % 2 == 1 else 0.06
			var band := ore if i % 2 == 1 else "loose_rock"
			var wide := 0.62 - i * 0.11
			kit.stone(Vector3(i * 0.05 - 0.06, y, -i * 0.035), Vector3(wide, thick, wide * 0.68), band, 0.45, 0.28,
					Basis(Z, 0.11) * Basis(Y, i * 0.35), 3)
		for p: Vector3 in [Vector3(0.44, 0.08, 0.28), Vector3(-0.5, 0.06, 0.18), Vector3(0.2, 0.05, 0.46),
				Vector3(-0.3, 0.07, -0.42), Vector3(0.52, 0.05, -0.18)]:
			_shard(kit, p, Vector3(0.11, 0.08, 0.09), ore, Basis(Y, p.x * 9.0))
		# What is worth having, catching the light.
		for p: Vector3 in [Vector3(0.05, 0.38, -0.1), Vector3(-0.22, 0.26, 0.1), Vector3(0.3, 0.2, 0.05),
				Vector3(0.1, 0.17, 0.3)]:
			_shard(kit, p, Vector3(0.07, 0.035, 0.045), bright, Basis(Vector3(1, 1, 0).normalized(), p.x * 5.0))
		_made[key] = kit.build()
	return _made[key]


static func _sticks(kit: Shapes) -> void:
	var lie := [[-0.17, -0.07, 0.17, -0.03, 0.022], [-0.16, 0.0, 0.16, 0.05, 0.022], [-0.17, 0.08, 0.15, 0.03, 0.022],
			[-0.14, -0.03, 0.16, 0.02, 0.062], [-0.13, 0.06, 0.15, -0.06, 0.07]]
	for s: Array in lie:
		var from := Vector3(s[0], s[4], s[1])
		var to := Vector3(s[2], s[4] + 0.008, s[3])
		var way := (to - from).normalized()
		kit.turned(from, to - from, [Vector2(0, 0.022), Vector2(from.distance_to(to), 0.017)], "oak_bark", 7, 0.004)
		for end: Array in [[from, -way, 0.022], [to, way, 0.017]]:
			kit.turned(end[0], end[1], [Vector2(0, end[2]), Vector2(0.002, 0)], "oak_end", 7)
		# A snapped side twig, so that they don't read as sawn dowels.
		var knot := from.lerp(to, 0.62)
		kit.turned(knot, Vector3(way.z, 0.9, -way.x), [Vector2(0, 0.01), Vector2(0.055, 0.005), Vector2(0.056, 0)], "oak_bark", 5)


static func _flint(kit: Shapes) -> void:
	_shard(kit, Vector3(-0.06, 0.07, 0.0), Vector3(0.13, 0.08, 0.08), "flint", Basis(Y, 0.4), 0.38)
	_shard(kit, Vector3(0.1, 0.055, 0.07), Vector3(0.08, 0.065, 0.055), "flint", Basis(Vector3(1, 1, 0).normalized(), 0.9), 0.4)
	_shard(kit, Vector3(0.07, 0.04, -0.09), Vector3(0.1, 0.04, 0.05), "flint", Basis(Y, -0.7), 0.35)
	_shard(kit, Vector3(-0.1, 0.03, 0.11), Vector3(0.07, 0.03, 0.04), "flint", Basis(Y, 2.0), 0.35)
	# The chalky skin a flint comes out of the ground in.
	kit.stone(Vector3(-0.12, 0.04, -0.09), Vector3(0.055, 0.04, 0.05), "limestone", 0.3, 0.2, Basis(Y, 1.0), 2)


static func _fiber(kit: Shapes) -> void:
	# A sheaf of reeds lying down, tied in two places.
	for i in 22:
		var ring := 0.018 + 0.03 * float(i % 3) / 2.0
		var at := i * 2.4
		var off := Vector3(0, 0.055 + sin(at) * ring, cos(at) * ring)
		var from := Vector3(-0.19, 0.0, 0.0) + off * Vector3(1, 1, 1.5) - Y * sin(at) * 0.004
		var to := Vector3(0.15 + 0.03 * sin(at * 1.7), 0.0, 0.0) + off * Vector3(1, 1.2, 2.1)
		kit.turned(from, to - from, [Vector2(0, 0.007), Vector2(from.distance_to(to), 0.004)], "rope" if i % 4 else "grass", 4)
		if i % 5 == 0:
			var way := (to - from).normalized()
			kit.turned(to, way, [Vector2(0, 0.004), Vector2(0.008, 0.015), Vector2(0.065, 0.014), Vector2(0.075, 0)], "leather", 7)
	for x: float in [-0.11, 0.05]:
		kit.hoop(Vector3(x, 0.058, 0), X, 0.062, 0.022, 0.012, "leather", 10)


static func _pitch(kit: Shapes) -> void:
	# A cup of folded bark, brim full, with lumps that have set beside it.
	var cup: Array[Vector2] = [Vector2(0, 0), Vector2(0, 0.085), Vector2(0.03, 0.11), Vector2(0.095, 0.12), Vector2(0.1, 0.108), Vector2(0.07, 0.096)]
	kit.turned(Vector3(-0.04, 0, 0), Y, cup, "pine_bark", 11, 0.007)
	kit.turned(Vector3(-0.04, 0.06, 0), Y, [Vector2(0, 0.102), Vector2(0.022, 0.085), Vector2(0.036, 0.04), Vector2(0.04, 0)], "pitch", 11, 0.004)
	kit.stone(Vector3(0.06, 0.09, 0.08), Vector3(0.022, 0.045, 0.022), "pitch", 0.1, 0.15, Basis.IDENTITY, 2)
	kit.stone(Vector3(0.12, 0.035, -0.05), Vector3(0.055, 0.04, 0.05), "pitch", 0.15, 0.2, Basis(Y, 0.5), 2)
	kit.stone(Vector3(0.1, 0.022, 0.07), Vector3(0.035, 0.025, 0.035), "pitch", 0.15, 0.2, Basis.IDENTITY, 2)


static func _timber(kit: Shapes) -> void:
	for log: Vector3 in [Vector3(0, 0.06, -0.065), Vector3(0, 0.06, 0.065), Vector3(0.01, 0.168, 0.0)]:
		kit.turned(log - X * 0.18, X, [Vector2(0, 0.06), Vector2(0.36, 0.058)], "pine_bark", 9, 0.004)
		for side: float in [-1.0, 1.0]:
			kit.turned(log + X * 0.18 * side, X * side, [Vector2(0, 0.06), Vector2(0.004, 0.048), Vector2(0.005, 0)], "oak_end", 9)


static func _coil(kit: Shapes, material: String, thick: float) -> void:
	for turn: Array in [[0.125, thick], [0.115, thick * 2.9], [0.085, thick]]:
		var ring: Array[Vector2] = []
		for i in 7:
			var a := -i * TAU / 6.0
			ring.append(Vector2(sin(a) * thick, turn[0] + cos(a) * thick))
		kit.turned(Vector3(0, turn[1], 0), Y, ring, material, 14, 0.003)
	# The loose end, and a tie.
	kit.pipe(Vector3(0.1, thick * 2.0, 0.07), Vector3(0.19, thick * 0.8, 0.13), thick * 0.85, material, 6)
	kit.bar(Vector3(-0.155, thick * 2.2, 0), Vector3(-0.055, thick * 2.2, 0), 0.028, thick * 4.4, Y, "leather", 0.0)


static func _ore(kit: Shapes, rock: String, metal: String) -> void:
	kit.stone(Vector3(-0.03, 0.095, 0), Vector3(0.13, 0.1, 0.11), rock, 0.35, 0.26, Basis(Y, 0.3), 3)
	kit.stone(Vector3(0.12, 0.05, 0.08), Vector3(0.065, 0.055, 0.06), rock, 0.35, 0.24, Basis(Y, 1.2), 2)
	_shard(kit, Vector3(0.09, 0.035, -0.11), Vector3(0.055, 0.045, 0.05), rock)
	# Veins and knots of the metal standing out of the rock.
	for p: Vector3 in [Vector3(-0.05, 0.18, 0.02), Vector3(0.075, 0.11, 0.035), Vector3(-0.13, 0.1, 0.055), Vector3(0.0, 0.1, 0.115), Vector3(0.13, 0.09, 0.08)]:
		_shard(kit, p, Vector3(0.038, 0.018, 0.026), metal, Basis(Vector3(p.z, 1, p.x).normalized(), p.x * 20.0), 0.4)


static func _crushed(kit: Shapes) -> void:
	# A low heap of chips of the same stone as the ore.
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	for i in 16:
		var far := 0.15 * sqrt((i + 0.5) / 16.0)
		var at := Vector3(cos(i * 2.4) * far, 0.025 + (0.15 - far) * 0.5, sin(i * 2.4) * far)
		var size := luck.randf_range(0.032, 0.052)
		_shard(kit, at, Vector3(size, size * 0.75, size * 0.9), "iron_plate" if i % 7 == 3 else "iron_ore",
				Basis(Vector3(luck.randf(), 1, luck.randf()).normalized(), i * 1.3), 0.35)


## One pig of metal, two stacked side by side, or three in a pyramid.
static func _ingots(kit: Shapes, metal: String, count: int) -> void:
	var spots: Array = [Vector3.ZERO] if count == 1 else ([Vector3(0, 0, -0.06), Vector3(0, 0, 0.06)] if count == 2 else
			[Vector3(0, 0, -0.06), Vector3(0, 0, 0.06), Vector3(0, 0.075, 0)])
	var long := 0.17 if count == 1 else 0.15
	var wide := 0.085 if count == 1 else 0.052
	for at: Vector3 in spots:
		_frustum(kit, at, Vector2(long, wide), Vector2(long - 0.035, wide - 0.027), 0.075, metal)
		# The maker's bar cast into the top.
		_frustum(kit, at + Y * 0.075, Vector2(0.06, 0.018), Vector2(0.052, 0.012), 0.008, metal)


## Small bright bars, laid across each other.
static func _silver(kit: Shapes) -> void:
	for s: Array in [[Vector3(0, 0, -0.045), 0.0], [Vector3(0, 0, 0.045), 0.0], [Vector3(-0.045, 0.042, 0), PI / 2.0], [Vector3(0.045, 0.042, 0), PI / 2.0]]:
		_frustum(kit, s[0], Vector2(0.1, 0.028), Vector2(0.085, 0.018), 0.042, "silver", Basis(Y, s[1]))


static func _charcoal(kit: Shapes) -> void:
	# Burnt billets that still look like the wood they were.
	for s: Array in [[Vector3(-0.15, 0.04, -0.06), Vector3(0.08, 0.04, -0.08), 0.04], [Vector3(-0.1, 0.035, 0.06), Vector3(0.14, 0.035, 0.03), 0.035],
			[Vector3(-0.07, 0.1, -0.05), Vector3(0.05, 0.095, 0.08), 0.033], [Vector3(0.1, 0.03, -0.04), Vector3(0.16, 0.03, 0.1), 0.028]]:
		var from: Vector3 = s[0]
		var to: Vector3 = s[1]
		var r: float = s[2]
		kit.turned(from, to - from, [Vector2(0, 0), Vector2(0.018, r), Vector2(from.distance_to(to) - 0.01, r * 0.92), Vector2(from.distance_to(to), 0)], "charcoal", 6, 0.008)
	for p: Vector3 in [Vector3(0.02, 0.02, 0.12), Vector3(-0.14, 0.018, 0.02), Vector3(0.14, 0.015, -0.11)]:
		_shard(kit, p, Vector3(0.028, 0.018, 0.022), "charcoal")


static func _coal(kit: Shapes) -> void:
	# Blocky, bright-faced lumps.
	for s: Array in [[Vector3(-0.06, 0.07, -0.01), Vector3(0.085, 0.07, 0.075), 0.3], [Vector3(0.09, 0.055, 0.05), Vector3(0.065, 0.055, 0.06), 1.1],
			[Vector3(0.05, 0.035, -0.1), Vector3(0.05, 0.036, 0.045), 2.0], [Vector3(0.01, 0.15, 0.03), Vector3(0.055, 0.045, 0.05), 0.8]]:
		var turn := Basis(Y, s[2]) * Basis(X, s[2] * 0.2)
		_frustum(kit, s[0] - Y * s[1].y, Vector2(s[1].x, s[1].z), Vector2(s[1].x * 0.72, s[1].z * 0.85), s[1].y * 2.0, "coal_lump", turn)
	_shard(kit, Vector3(-0.1, 0.025, 0.11), Vector3(0.04, 0.028, 0.035), "coal_lump")


static func _fittings(kit: Shapes) -> void:
	# Angle brackets, a strap and loose nails.
	for s: Array in [[Vector3(-0.08, 0.012, -0.04), 0.3], [Vector3(0.07, 0.036, 0.02), 2.2]]:
		var at: Vector3 = s[0]
		var turn := Basis(Y, s[1])
		kit.bar(at - turn.x * 0.075, at + turn.x * 0.075, 0.046, 0.02, Y, "iron_bar", 0.0)
		kit.bar(at - turn.x * 0.065, at - turn.x * 0.065 + Y * 0.1, 0.046, 0.02, turn.x, "iron_bar", 0.0)
		for i in 2:
			kit.rivet(at + turn.x * (i * 0.06) + Y * 0.012, Y, "brass", 0.012)
	kit.bar(Vector3(-0.15, 0.012, 0.08), Vector3(0.12, 0.012, 0.11), 0.038, 0.016, Y, "iron_plate", 0.0)
	for x: float in [-0.11, -0.02, 0.08]:
		kit.rivet(Vector3(x, 0.022, 0.088 + (x + 0.15) * 0.11), Y, "iron_bar", 0.015)
	for s: Array in [[Vector3(0.03, 0.012, -0.11), Vector3(0.14, 0.012, -0.07)], [Vector3(0.05, 0.012, -0.13), Vector3(0.16, 0.012, -0.12)]]:
		kit.pipe(s[0], s[1], 0.009, "iron_bar", 6)
		kit.turned(s[0], s[0] - s[1], [Vector2(0, 0.02), Vector2(0.012, 0.016), Vector2(0.013, 0)], "iron_bar", 6)


static func _cog(kit: Shapes, at: Vector3, radius: float, teeth: int, metal: String) -> void:
	kit.turned(at, Y, [Vector2(0, 0.02), Vector2(0, radius), Vector2(0.035, radius), Vector2(0.035, radius * 0.55), Vector2(0.025, radius * 0.5),
			Vector2(0.025, 0.035), Vector2(0.05, 0.03), Vector2(0.05, 0)], metal, 14)
	for i in teeth:
		var out := Basis(Y, i * TAU / teeth) * X
		_frustum(kit, at + out * (radius + 0.012), Vector2(0.018, 0.017), Vector2(0.018, 0.017), 0.035, metal, Basis(Y, i * TAU / teeth))


static func _mechanisms(kit: Shapes) -> void:
	_cog(kit, Vector3(-0.055, 0.0, 0.01), 0.095, 9, "brass")
	_cog(kit, Vector3(0.095, 0.0, -0.065), 0.052, 7, "iron_plate")
	# A short shaft with its collars, and a coiled spring.
	kit.pipe(Vector3(-0.07, 0.062, 0.1), Vector3(0.17, 0.062, 0.05), 0.014, "iron_bar", 8)
	for t: float in [0.15, 0.85]:
		var p := Vector3(-0.07, 0.062, 0.1).lerp(Vector3(0.17, 0.062, 0.05), t)
		kit.hoop(p, Vector3(0.24, 0, -0.05), 0.028, 0.022, 0.016, "brass", 10)
	for i in 5:
		kit.hoop(Vector3(0.1, 0.035, 0.03 + i * 0.022), Z, 0.035, 0.009, 0.009, "iron_plate", 9)


static func _clay(kit: Shapes) -> void:
	# Smooth dug lumps that keep the mark of the spade.
	kit.stone(Vector3(-0.05, 0.07, 0), Vector3(0.12, 0.072, 0.095), "clay_wet", 0.45, 0.07, Basis(Y, 0.3), 4)
	kit.stone(Vector3(0.1, 0.05, 0.06), Vector3(0.075, 0.052, 0.07), "clay_wet", 0.3, 0.08, Basis(Y, 1.4), 3)
	kit.stone(Vector3(0.0, 0.16, 0.01), Vector3(0.075, 0.042, 0.062), "clay_wet", 0.5, 0.07, Basis(Y, -0.5), 3)


static func _limestone(kit: Shapes) -> void:
	# It splits into flat pale slabs.
	for i in 3:
		kit.stone(Vector3(i * 0.018 - 0.02, 0.028 + i * 0.052, i * -0.012), Vector3(0.16 - i * 0.025, 0.027, 0.12 - i * 0.015), "limestone",
				0.9, 0.09, Basis(Y, i * 0.3), 3)
	_shard(kit, Vector3(0.14, 0.03, 0.1), Vector3(0.04, 0.03, 0.035), "limestone")


static func _stone(kit: Shapes) -> void:
	kit.stone(Vector3(-0.02, 0.1, 0), Vector3(0.15, 0.1, 0.12), "quarry_rock", 0.75, 0.16, Basis(Y, 0.2), 3)
	_shard(kit, Vector3(0.14, 0.035, 0.09), Vector3(0.055, 0.04, 0.045), "quarry_rock")


## Squared blocks or bricks, stacked.
static func _blocks(kit: Shapes, material: String, half: Vector3, count: int) -> void:
	var small := count > 2
	for i in count:
		var row := i / 2 if small else i
		var side := (i % 2) * 2.0 - 1.0 if small and i < count - 1 else 0.0
		var at := Vector3(0.0 if small else i * 0.03, half.y + row * half.y * 2.02, side * half.z * 1.08)
		kit.stone(at, half, material, 0.98, 0.025, Basis(Y, (i % 3) * 0.07 - 0.05), 2)


static func _slime(kit: Shapes) -> void:
	# A stave bucket of it, slopping over.
	kit.turned(Vector3.ZERO, Y, [Vector2(0, 0), Vector2(0, 0.095), Vector2(0.14, 0.12), Vector2(0.14, 0.104), Vector2(0.1, 0.1)], "oak_board", 12, 0.002)
	for y: float in [0.03, 0.11]:
		kit.hoop(Vector3(0, y, 0), Y, 0.104 + y * 0.18, 0.02, 0.009, "iron_bar", 14)
	kit.turned(Vector3(0, 0.1, 0), Y, [Vector2(0, 0.105), Vector2(0.045, 0.092), Vector2(0.072, 0.045), Vector2(0.078, 0)], "marsh_slime", 11, 0.012)
	for p: Vector3 in [Vector3(0.115, 0.11, 0.02), Vector3(0.125, 0.05, 0.03), Vector3(0.15, 0.012, 0.05)]:
		kit.stone(p, Vector3(0.02, 0.035 if p.y > 0.03 else 0.012, 0.024), "marsh_slime", 0.1, 0.15, Basis.IDENTITY, 2)


static func _rock_oil(kit: Shapes) -> void:
	# A stoppered stoneware jug, black where it has run.
	kit.turned(Vector3.ZERO, Y, [Vector2(0, 0), Vector2(0, 0.08), Vector2(0.06, 0.12), Vector2(0.14, 0.11), Vector2(0.2, 0.05), Vector2(0.25, 0.038),
			Vector2(0.265, 0.05), Vector2(0.27, 0.03)], "clay_wet", 13, 0.002)
	kit.turned(Vector3(0, 0.265, 0), Y, [Vector2(0, 0.032), Vector2(0.04, 0.028), Vector2(0.042, 0)], "oak_end", 8)
	kit.hoop(Vector3(0, 0.215, 0), Y, 0.052, 0.018, 0.009, "rope", 12)
	for p: Array in [[Vector3(0.052, 0.225, 0.0), 0.012], [Vector3(0.102, 0.165, 0.005), 0.016], [Vector3(0.12, 0.09, 0.008), 0.014]]:
		kit.stone(p[0], Vector3(p[1], p[1] * 2.6, p[1]), "coal_lump", 0.1, 0.1, Basis(Z, 0.55), 2)
	kit.turned(Vector3(0.13, 0, 0.03), Y, [Vector2(0, 0.07), Vector2(0.006, 0.05), Vector2(0.007, 0)], "coal_lump", 10, 0.012)


static func _prism(kit: Shapes, at: Vector3, lean: Vector3, radius: float, high: float) -> void:
	kit.turned(at, lean, [Vector2(0, radius), Vector2(high * 0.75, radius * 0.92), Vector2(high, 0)], "crystal_raw", 6)


static func _raw_crystal(kit: Shapes) -> void:
	kit.stone(Vector3(0, 0.035, 0), Vector3(0.14, 0.045, 0.11), "loose_rock", 0.4, 0.25, Basis.IDENTITY, 2)
	_prism(kit, Vector3(-0.02, 0.04, 0), Vector3(-0.15, 1, 0.05), 0.045, 0.23)
	_prism(kit, Vector3(0.05, 0.04, 0.02), Vector3(0.6, 1, 0.2), 0.033, 0.17)
	_prism(kit, Vector3(-0.07, 0.04, 0.03), Vector3(-0.8, 0.8, 0.4), 0.027, 0.13)
	_prism(kit, Vector3(0.0, 0.04, -0.05), Vector3(0.2, 1, -0.7), 0.025, 0.14)


static func _crystal(kit: Shapes) -> void:
	# Cut and set in a brass collar.
	kit.turned(Vector3(0, 0.02, 0), Y, [Vector2(0, 0), Vector2(0, 0.07), Vector2(0.035, 0.075), Vector2(0.04, 0.052)], "brass", 12)
	_prism(kit, Vector3(0, 0.05, 0), Y, 0.055, 0.22)


static func _slag(kit: Shapes) -> void:
	for s: Array in [[Vector3(-0.04, 0.055, 0), Vector3(0.12, 0.06, 0.1), "charcoal"], [Vector3(0.1, 0.04, 0.06), Vector3(0.07, 0.045, 0.06), "iron_ore"],
			[Vector3(0.02, 0.1, -0.03), Vector3(0.065, 0.04, 0.06), "charcoal"]]:
		var name: String = s[2]
		kit.stone(s[0], s[1], name, 0.2, 0.5, Basis(Y, s[0].x * 20.0), 4)


static func _canvas(kit: Shapes) -> void:
	# A rolled bolt, tied.
	kit.turned(Vector3(-0.17, 0.08, 0), X, [Vector2(0, 0), Vector2(0, 0.078), Vector2(0.34, 0.078), Vector2(0.34, 0)], "canvas", 13, 0.003)
	for x: float in [-0.16, 0.16]:
		for r: float in [0.052, 0.026]:
			kit.hoop(Vector3(x * 1.07, 0.08, 0), X, r, 0.004, 0.006, "leather", 12)
	kit.bar(Vector3(-0.17, 0.012, 0.1), Vector3(0.17, 0.012, 0.1), 0.07, 0.008, Y, "canvas", 0.004)
	for x: float in [-0.08, 0.08]:
		kit.hoop(Vector3(x, 0.08, 0), X, 0.085, 0.018, 0.009, "rope", 14)


static func _planks(kit: Shapes) -> void:
	kit.bar(Vector3(-0.2, 0.02, -0.045), Vector3(0.2, 0.02, -0.045), 0.085, 0.03, Y, "oak_board", 0.004, "oak_end")
	kit.bar(Vector3(-0.19, 0.02, 0.05), Vector3(0.21, 0.02, 0.05), 0.085, 0.03, Y, "oak_board", 0.004, "oak_end")
	kit.bar(Vector3(-0.2, 0.052, 0.0), Vector3(0.19, 0.052, 0.02), 0.09, 0.03, Y, "oak_board", 0.004, "oak_end")


static func _frame(kit: Shapes) -> void:
	# Four rails halved into each other, a brace across, and an iron plate bolted over each corner.
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-0.2, 0.024, side * 0.125), Vector3(0.2, 0.024, side * 0.125), 0.05, 0.042, Y, "oak_beam", 0.003, "oak_end")
		kit.bar(Vector3(side * 0.16, 0.034, -0.16), Vector3(side * 0.16, 0.034, 0.16), 0.05, 0.042, Y, "oak_beam", 0.003, "oak_end")
	kit.bar(Vector3(-0.15, 0.03, -0.115), Vector3(0.15, 0.03, 0.115), 0.042, 0.03, Y, "oak_board", 0.002)
	for x: float in [-0.16, 0.16]:
		for z: float in [-0.125, 0.125]:
			kit.bar(Vector3(x - 0.036, 0.059, z), Vector3(x + 0.036, 0.059, z), 0.068, 0.009, Y, "iron_plate", 0.0)
			for turn: float in [-1.0, 1.0]:
				kit.rivet(Vector3(x + turn * 0.018, 0.063, z + turn * 0.018), Y, "iron_bar", 0.011)


static func _silk(kit: Shapes) -> void:
	# Wound on a wooden spool.
	kit.turned(Vector3(-0.12, 0.1, 0), X, [Vector2(0, 0.03), Vector2(0.03, 0.075), Vector2(0.12, 0.09), Vector2(0.21, 0.075), Vector2(0.24, 0.03)], "spider_silk", 14, 0.004)
	for x: float in [-0.135, 0.135]:
		kit.turned(Vector3(x - 0.012, 0.1, 0), X, [Vector2(0, 0), Vector2(0, 0.1), Vector2(0.024, 0.1), Vector2(0.024, 0)], "oak_end", 12)

## A broken, sharp-faced piece, such as flint or crushed ore. Only 20 triangles, so a belt can
## be full of them.
static func _shard(kit: Shapes, at: Vector3, half: Vector3, name: String, turn := Basis.IDENTITY, rough := 0.3) -> void:
	var tool := kit._tool(name)
	var g := (1.0 + sqrt(5.0)) / 2.0
	var points: Array[Vector3] = []
	for p: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0),
			Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g),
			Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]:
		points.append(at + turn * (p.normalized() * half * kit._luck.randf_range(1.0 - rough, 1.0 + rough)))
	for f: Array in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4],
			[11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
			[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		_face(kit, tool, [points[f[0]], points[f[1]], points[f[2]]], at)


## A block that is narrower at the top than at the bottom, such as a cast ingot. `bottom` and
## `top` are half sizes along x and z.
static func _frustum(kit: Shapes, at: Vector3, bottom: Vector2, top: Vector2, high: float, name: String, turn := Basis.IDENTITY) -> void:
	var tool := kit._tool(name)
	var points: Array[Vector3] = []
	for level: Array in [[bottom, 0.0], [top, high]]:
		var half: Vector2 = level[0]
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(at + turn * Vector3(corner.x * half.x, level[1], corner.y * half.y))
	var middle := at + turn * Vector3(0, high / 2.0, 0)
	for f: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		_face(kit, tool, [points[f[0]], points[f[1]], points[f[2]]], middle)
		_face(kit, tool, [points[f[0]], points[f[2]], points[f[3]]], middle)


## One flat triangle, facing away from `inside`.
static func _face(kit: Shapes, tool: SurfaceTool, points: Array, inside: Vector3) -> void:
	var a: Vector3 = points[0]
	var cross: Vector3 = (points[1] - a).cross(points[2] - a)
	var normal := cross.normalized()
	if normal.dot(a - inside) < 0.0:
		normal = -normal
	var order: Array = points if cross.dot(normal) < 0.0 else [a, points[2], points[1]]
	var axis := normal.abs().max_axis_index()
	for p: Vector3 in order:
		var uv := Vector2(p.z, -p.y) if axis == 0 else (Vector2(p.x, p.z) if axis == 1 else Vector2(p.x, -p.y))
		kit._put(tool, p, normal, uv)
