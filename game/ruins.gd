class_name Ruins
## What earlier owners left in the valley. Goblins built in crooked oak and rope, so anyone can see
## what went wrong. The dwarves before them cut great square stones and set fine brass machines in
## them, broken now past telling what they were for. Nothing here carries a religious shape.

## Per ruin: what it is, where it stands and how it is turned. Its floor is `at.y` above the land there,
## or at the height `level`. `clear` is how far round it trees keep away, and a `pad` is leveled for it.
const PLACES: Array[Dictionary] = [
	{"kind": "wind_tower", "at": Vector3(292, 0.0, -421), "yaw": 35.0, "clear": 11.0},
	{"kind": "hall", "at": Vector3(494, 0.0, -174), "yaw": 0.0, "clear": 16.0},
	{"kind": "lookout", "at": Vector3(-280, 0.0, -18), "yaw": 90.0, "clear": 6.0},
	{"kind": "last_oak", "at": Vector3(440, 0.0, 42), "yaw": 0.0, "clear": 11.0},
	{"kind": "piers", "at": Vector3(141, 0.0, 238), "yaw": -90.0, "clear": 4.0, "level": -13.4},
	{"kind": "cave_in", "at": Vector3(78, 0.0, -216), "yaw": 20.0, "clear": 8.0},
	{"kind": "scrapyard", "at": Vector3(676, 0.0, 312), "yaw": 40.0, "clear": 11.0, "pad": true},
	{"kind": "kilns", "at": Vector3(352, 0.0, 462), "yaw": 15.0, "clear": 11.0, "pad": true},
	{"kind": "bathhouse", "at": Vector3(-258, 0.0, 346), "yaw": 10.0, "clear": 11.0, "level": 8.3},
	{"kind": "vault", "at": Vector3(-340, 0.0, -400), "yaw": 50.0, "clear": 13.0},
	{"kind": "aqueduct", "at": Vector3(-76, 0.0, 74), "yaw": 30.0, "clear": 17.0},
	{"kind": "relay", "at": Vector3(310, 0.0, -466), "yaw": -60.0, "clear": 9.0, "pad": true},
]
const PAD_AT := {"scrapyard": Vector3(676, 13.4, 312), "kilns": Vector3(352, -25.7, 462), "relay": Vector3(310, 36.8, -466)}
const Geo := preload("res://geo.gd")
const Y := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT

## Material in the kit -> [what it is made from, tint, how much verdigris].
const AGED := {
	"brass": ["brass", Color(0.60, 0.55, 0.47), 0.35],
	"copper_plate": ["copper_plate", Color(0.60, 0.56, 0.52), 0.6],
	"steel_plate": ["steel_plate", Color(0.42, 0.38, 0.35), 0.0],
	"limestone": ["quarry_rock", Color(0.33, 0.42, 0.54), 0.0],  # Dwarf stone: close-grained and cold.
	"oak_beam": ["oak_beam", Color(0.36, 0.34, 0.32), 0.0], "oak_board": ["oak_board", Color(0.33, 0.31, 0.29), 0.0],
	"oak_planks": ["oak_planks", Color(0.37, 0.35, 0.33), 0.0], "oak_end": ["oak_end", Color(0.30, 0.28, 0.26), 0.0],
	"canvas": ["canvas", Color(0.22, 0.23, 0.23), 0.0], "red_cloth": ["red_cloth", Color(0.20, 0.10, 0.10), 0.0],
	"iron_plate": ["iron_plate", Color(0.42, 0.36, 0.32), 0.0], "furnace_brick": ["furnace_brick", Color(0.25, 0.22, 0.21), 0.0],
	"iron_ore": ["iron_ore", Color(0.40, 0.34, 0.32), 0.0], "rune_stone": ["rune_stone", Color(0.45, 0.48, 0.52), 0.0],
	"rope": ["rope", Color(0.38, 0.36, 0.33), 0.0],
}

static var _worn: Dictionary = {}
static var _made: Dictionary = {}  # Kind -> {"mesh": Mesh, "solid": Array, "lights": Array}


## Level ground for those that need it, for the land to be shaped by.
static func pads() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for place in PLACES:
		if place.get("pad", false):
			out.append({"from": PAD_AT[place.kind] - Vector3(2, 0, 0), "to": PAD_AT[place.kind] + Vector3(2, 0, 0), "width": place.clear * 2.0, "tall": 0.0, "way": Geo.Way.GUIDE})
	return out


static func build(parent: Node3D, height: Callable) -> void:
	for place in PLACES:
		var made := look(place.kind)
		var body := StaticBody3D.new()
		body.name = "Ruin_%s" % place.kind
		body.set_meta("tag", "scenery")
		body.position = Vector3(place.at.x, place.get("level", height.call(place.at.x, place.at.z)) + place.at.y, place.at.z)
		body.rotation_degrees.y = place.yaw
		for part: Array in [[made.mesh, 600.0], [made.fine, 130.0]]:
			if part[0] != null:
				var mesh := MeshInstance3D.new()
				mesh.mesh = part[0]
				Undergrowth.softly(mesh, part[1], 10.0)
				body.add_child(mesh)
		for part: Array in made.extra:
			var mesh := MeshInstance3D.new()
			mesh.mesh = part[0]
			mesh.transform = part[1]
			Undergrowth.softly(mesh, 300.0, 15.0)
			body.add_child(mesh)
		for box: Array in made.solid:
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = box[1]
			shape.transform = Transform3D(box[2], box[0])
			body.add_child(shape)
		for spot: Vector3 in made.lights:
			var glow := OmniLight3D.new()
			glow.position = spot
			glow.light_color = Color(0.36, 0.72, 0.86)
			glow.light_energy = 0.5
			glow.omni_range = 4.5
			glow.distance_fade_enabled = true
			glow.distance_fade_begin = 40.0
			glow.distance_fade_length = 12.0
			body.add_child(glow)
		Solid.mesh(body, made.mesh)
		parent.add_child(body)


## The mesh, collision boxes as [middle, size, turn] and rune lights of one kind of ruin.
static func look(kind: String) -> Dictionary:
	if not _made.has(kind):
		var kit := Shapes.new(hash(kind) % 1000)
		# Small works go in a mesh of their own, which is not drawn from far off.
		var fine := Shapes.new(hash(kind) % 1000 + 1)
		var made := {"solid": [], "lights": [], "extra": [], "fine": null}
		match kind:
			"wind_tower": _wind_tower(kit, made)
			"hall": _hall(kit, fine, made)
			_: RuinSites.make(kind, kit, fine, made)
		made.mesh = _aged(kit)
		if not fine._tools.is_empty():
			made.fine = _aged(fine)
		_made[kind] = made
	return _made[kind]


## The kit's mesh in weathered versions of its materials: dull, dark and green where water sat.
static func _aged(kit: Shapes) -> Mesh:
	var names := kit._tools.keys()
	var mesh := kit.build()
	for i in names.size():
		if AGED.has(names[i]):
			mesh.surface_set_material(i, _weathered(names[i]))
	return mesh


static func _weathered(name: String) -> Material:
	if _worn.has(name):
		return _worn[name]
	var how: Array = AGED[name]
	var worn: BaseMaterial3D = Art.material(how[0]).duplicate()
	worn.albedo_color = how[1]
	if worn.emission_enabled:  # Runes are nearly spent.
		worn.emission_energy_multiplier *= 0.22
		worn.uv1_scale *= 0.5
	if how[2] > 0.0:
		# Verdigris in patches, over everything that holds copper.
		var noise := FastNoiseLite.new()
		noise.seed = 7
		noise.frequency = 0.035
		noise.fractal_octaves = 4
		var patches := Image.create(128, 128, true, Image.FORMAT_RGBA8)
		var shape := noise.get_seamless_image(128, 128)
		for y in 128:
			for x in 128:
				var much := smoothstep(0.62 - how[2] * 0.4, 0.80 - how[2] * 0.3, shape.get_pixel(x, y).r)
				patches.set_pixel(x, y, Color(0.13, 0.21, 0.185, much * 0.85).lerp(Color(0.10, 0.075, 0.05, 0.35), 1.0 - much))
		patches.generate_mipmaps()
		worn.detail_enabled = true
		worn.detail_albedo = ImageTexture.create_from_image(patches)
	_worn[name] = worn
	return worn


static func _block(made: Dictionary, middle: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	made.solid.append([middle, size, turn])


## A box round a beam, so that it can be bumped into and stood on.
static func _block_beam(made: Dictionary, from: Vector3, to: Vector3, wide: float) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Y if absf(along.y) < 0.9 else X).normalized()
	_block(made, (from + to) / 2.0, Vector3(wide, from.distance_to(to), wide), Basis(side, along, side.cross(along)))


# --- Goblin ---------------------------------------------------------------------------------------

## A windmill whose builders kept adding one more level. The wind was there all right.
static func _wind_tower(kit: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	# Each level is narrower, leans further and is worse built than the one under it.
	var levels := [
		[Vector3(0, 0, 0), 3.4], [Vector3(0.2, 6.2, 0.1), 2.6], [Vector3(0.75, 11.4, 0.2), 2.05],
		[Vector3(1.75, 16.0, 0.1), 1.6], [Vector3(3.2, 20.2, -0.2), 1.25], [Vector3(5.1, 23.6, -0.5), 1.0]]
	for i in levels.size() - 1:
		var low: Vector3 = levels[i][0]
		var high: Vector3 = levels[i + 1][0]
		var a: float = levels[i][1]
		var b: float = levels[i + 1][1]
		var wood := "oak_beam" if i != 2 and i != 4 else "oak_board"
		var thick := 0.46 - i * 0.055
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var from := low + Vector3(x * a, -0.8 if i == 0 else -0.5, z * a)
				var to := high + Vector3(x * b, 0.25, z * b)
				Works._beam(kit, from, to, thick, wood)
				if i < 2:
					_block_beam(made, from, to, thick)
				if i > 0:
					_lashing(kit, low + Vector3(x * a, 0.0, z * a), (to - from).normalized(), thick * 0.8)
				elif x > 0.0:
					# The first leg to sink was propped on whatever was to hand.
					kit.stone(low + Vector3(x * a, 0.1, z * a), Vector3(0.7, 0.4, 0.6), "loose_rock", 0.55, 0.16, Basis(Y, z), 3)
		for side: float in [-1.0, 1.0]:
			# A ring of beams at each joint, and braces that were added in a hurry.
			Works._beam(kit, high + Vector3(-b - 0.45, 0.0, side * b), high + Vector3(b + 0.45, luck.randf_range(-0.12, 0.12), side * b), thick * 0.75, wood)
			Works._beam(kit, high + Vector3(side * b, 0.15, -b - 0.45), high + Vector3(side * b, 0.15 + luck.randf_range(-0.12, 0.12), b + 0.45), thick * 0.75, wood)
			if i != 3 or side > 0.0:
				Works._beam(kit, low + Vector3(-side * a, 0.3, side * a), high + Vector3(side * b, -0.2, side * b), thick * 0.5)
			if i != 1:
				Works._beam(kit, low + Vector3(side * a, 0.3, side * a), high + Vector3(side * b, -0.2, -side * b), thick * 0.5)
		# Boards still hang on the lower levels, with gaps where the wind took the rest.
		if i < 4:
			for face in 4:
				var out := Basis(Y, face * PI / 2.0)
				for row in int((high.y - low.y) / 0.42):
					var f := (row + 0.5) / ((high.y - low.y) / 0.42)
					var gap := 0.14 + i * 0.13 + (0.35 if face == 1 else 0.0) + 0.25 * sin(row * 0.9 + face * 2.0)
					if luck.randf() < gap or (face == 0 and i == 0 and row < 7):
						continue
					var middle := low.lerp(high, f)
					var half := lerpf(a, b, f) + 0.12
					var from := -half * luck.randf_range(0.75, 1.05)
					var to := half * (luck.randf_range(0.0, 0.6) if luck.randf() < 0.3 else luck.randf_range(0.85, 1.08))
					var tilt := luck.randf_range(-0.04, 0.04) + (luck.randf_range(-0.5, 0.5) if luck.randf() < 0.08 else 0.0)
					kit.bar(middle + out * Vector3(from, -tilt * half, half), middle + out * Vector3(to, tilt * half, half + 0.05), 0.07, 0.37, Y,
							"oak_planks" if luck.randf() < 0.7 else "oak_board", 0.0, "oak_end")
	# The doorway, with a beam across that is not level.
	for x: float in [-1.0, 1.0]:
		Works._beam(kit, Vector3(x, -0.3, 3.25), Vector3(x * 0.95, 2.9, 3.05), 0.26)
	Works._beam(kit, Vector3(-1.5, 2.75, 3.1), Vector3(1.5, 3.05, 3.05), 0.30)
	for side: Array in [[Vector3(0, 1.3, -3.2), Vector3(6.0, 2.6, 0.3)], [Vector3(-3.2, 1.3, 0), Vector3(0.3, 2.6, 6.0)], [Vector3(3.2, 1.3, 0), Vector3(0.3, 2.6, 6.0)],
			[Vector3(-2.1, 1.3, 3.2), Vector3(2.0, 2.6, 0.3)], [Vector3(2.1, 1.3, 3.2), Vector3(2.0, 2.6, 0.3)]]:
		_block(made, side[0], side[1])
	# The millstones under it, still waiting for their first sack of anything.
	for stone: Array in [[Vector3(0, 0.15, -0.4), 1.15], [Vector3(0.08, 0.5, -0.36), 1.05]]:
		kit.turned(stone[0], Y, [Vector2(0, 0.14), Vector2(0, stone[1]), Vector2(0.28, stone[1] * 0.98), Vector2(0.3, 0.14)], "cut_stone", 20, 0.02)
	_block(made, Vector3(0, 0.45, -0.4), Vector3(1.9, 0.75, 1.9))
	# The drive shaft snapped where the lean was worst.
	kit.pipe(Vector3(0, 0.7, -0.4), Vector3(0.45, 9.3, 0.1), 0.12, "oak_bark", 9)
	kit.pipe(Vector3(1.9, 15.2, 0.3), Vector3(4.9, 22.9, -0.5), 0.11, "oak_bark", 9)
	# The cap and what is left of the sails: one whole, one broken, one in the ground over there.
	var cap := Vector3(5.5, 24.4, -0.6)
	var face := Vector3(0.45, 0.12, 1.0).normalized()
	_beams_round(kit, cap)
	var hub := cap + face * 2.0
	kit.pipe(cap - face * 1.2, hub + face * 0.5, 0.24, "oak_beam", 10)
	kit.turned(hub, face, [Vector2(0, 0), Vector2(0, 0.55), Vector2(0.35, 0.5), Vector2(0.42, 0)], "iron_plate", 12)
	var right := Y.cross(face).normalized()
	var up := face.cross(right)
	for sail: Array in [[0.62, 9.6, 1.0], [0.62 + PI / 2.0, 4.1, 0.35], [0.62 + PI, 9.0, 0.5], [0.62 + PI * 1.5, 1.6, 0.0]]:
		_sail(kit, hub + face * 0.2, right * cos(sail[0]) + up * sin(sail[0]), face, sail[1], sail[2])
	var fell := Vector3(-7.2, -0.6, 4.5)
	_sail(kit, fell, Vector3(0.42, 0.86, 0.1).normalized(), Vector3(0.1, -0.1, 1.0).normalized(), 8.4, 0.6)
	_block_beam(made, fell, fell + Vector3(0.42, 0.86, 0.1).normalized() * 8.4, 0.3)
	# Ropes that were meant to pull it straight. Two hold; one lies where it parted.
	for line: Array in [[Vector3(1.2, 16.2, 1.7), Vector3(-9.0, 0.3, 5.5)], [Vector3(2.4, 20.3, -1.4), Vector3(-9.5, 0.3, -5.0)]]:
		_slack(kit, line[0], line[1], 1.5)
		Works._beam(kit, line[1] + Vector3(-0.3, 0.5, 0), line[1] + Vector3(0.3, -0.9, 0), 0.22)
	_slack(kit, Vector3(1.2, 11.4, 2.2), Vector3(1.0, 4.2, 3.6), 0.3)
	kit.pipe(Vector3(-4.0, 0.08, -6.0), Vector3(-8.2, 0.08, -7.4), 0.035, "rope", 5)
	# A ladder up one side, tied on in three lengths that do not quite meet.
	for part: Array in [[Vector3(-1.2, 0.0, -4.0), Vector3(-1.0, 6.6, -2.75)], [Vector3(-0.4, 6.3, -2.85), Vector3(0.2, 11.6, -2.1)], [Vector3(0.9, 12.2, -2.1), Vector3(1.6, 16.1, -1.7)]]:
		for x: float in [-0.28, 0.28]:
			Works._beam(kit, part[0] + Vector3(x, 0, 0), part[1] + Vector3(x, 0, 0), 0.09)
		var rungs := int(part[0].distance_to(part[1]) / 0.42)
		for i in rungs:
			if luck.randf() > 0.16:
				var at: Vector3 = part[0].lerp(part[1], (i + 0.5) / rungs)
				Works._beam(kit, at + Vector3(-0.36, luck.randf_range(-0.05, 0.05), 0), at + Vector3(0.36, 0, 0), 0.055)
	# A tally on a board by the door: every level they meant to be the last one.
	Works._beam(kit, Vector3(2.3, -0.4, 4.3), Vector3(2.25, 1.9, 4.35), 0.13)
	kit.bar(Vector3(1.55, 1.35, 4.42), Vector3(2.95, 1.45, 4.42), 0.06, 0.75, Y, "oak_board", 0.01, "oak_end")
	for i in 5:
		kit.bar(Vector3(1.75 + i * 0.21, 1.2 + i * 0.01, 4.47), Vector3(1.79 + i * 0.21, 1.55 + i * 0.03, 4.47), 0.035, 0.02, Z, "red_cloth", 0.0)
	_rag(kit, Vector3(-1.6, 9.2, 2.75), Vector3(2.1, 0.1, 0), Vector3(0.1, -2.4, 0.35), "red_cloth")
	_rag(kit, cap + Vector3(-0.9, 1.7, 0.0), Vector3(-2.6, 0.2, -0.3), Vector3(-0.1, -1.0, 0.1), "red_cloth")
	# What came down.
	for i in 22:
		var turn := luck.randf() * TAU
		var at := Vector3(cos(turn), 0, sin(turn)) * luck.randf_range(4.2, 9.0) + Vector3(0, 0.1, 0)
		var lie := Vector3(luck.randf_range(-1, 1), luck.randf_range(-0.05, 0.22), luck.randf_range(-1, 1)).normalized() * luck.randf_range(0.5, 1.5)
		kit.bar(at - lie, at + lie, 0.3, 0.06, Y, "oak_planks" if i % 3 else "oak_beam", 0.008, "oak_end")


## The little house on top that turned the sails to the wind, roofed on one side.
static func _beams_round(kit: Shapes, at: Vector3) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.1, 1.1]:
			Works._beam(kit, at + Vector3(x, -0.9, z), at + Vector3(x * 0.95, 0.9, z), 0.17)
		Works._beam(kit, at + Vector3(x, 0.9, -1.4), at + Vector3(x, 0.95, 1.4), 0.16)
		for z: float in [-1.1, 0.0, 1.1]:
			Works._beam(kit, at + Vector3(x * 1.2, 0.75, z), at + Vector3(0, 1.95, z), 0.13)
	Works._beam(kit, at + Vector3(0, 1.95, -1.5), at + Vector3(0.1, 1.9, 1.5), 0.15)
	Works._planks(kit, at + Vector3(-1.35, 0.78, 0), Vector3(1.3, 1.25, 0), Vector3(0, 0, 2.9), 6, "oak_planks")
	Works._planks(kit, at + Vector3(1.35, 0.78, -0.7), Vector3(-0.8, 0.75, 0), Vector3(0, 0, 1.3), 3, "oak_planks")


## A lattice sail with `dressed` of its cloth left.
static func _sail(kit: Shapes, root: Vector3, along: Vector3, face: Vector3, reach: float, dressed: float) -> void:
	var side := along.cross(face).normalized()
	kit.bar(root, root + along * reach, 0.2, 0.16, face, "oak_beam", 0.01, "oak_end")
	var bars := int((reach - 1.2) / 0.62)
	for i in bars:
		var at := root + along * (1.3 + i * 0.62)
		var wide := reach * 0.2 * (0.55 if kit._luck.randf() < 0.18 else 1.0)
		kit.bar(at - side * 0.25, at + side * wide, 0.07, 0.05, face, "oak_board", 0.0, "oak_end")
	if bars < 2:
		return
	kit.bar(root + along * 1.1 + side * reach * 0.19, root + along * (1.3 + (bars - 1) * 0.62) + side * reach * 0.19, 0.07, 0.05, face, "oak_board", 0.0, "oak_end")
	if dressed > 0.0:
		_rag(kit, root + along * 1.4 + side * 0.1 + face * 0.08, along * (reach - 1.9) * dressed, side * reach * 0.19, "canvas")


## Cloth torn into strips of all lengths.
static func _rag(kit: Shapes, at: Vector3, run: Vector3, fall: Vector3, name: String) -> void:
	var s := 0.0
	while s < 0.97:
		var w := minf(kit._luck.randf_range(0.08, 0.24), 1.0 - s)
		var long := kit._luck.randf_range(0.35, 1.05)
		Works._cloth(kit, at + run * s, run * w * 0.97, fall * long + run * kit._luck.randf_range(-0.03, 0.03), name)
		s += w


static func _lashing(kit: Shapes, at: Vector3, along: Vector3, radius: float) -> void:
	for i in 5:
		kit.hoop(at + along * (i - 2.0) * 0.085, along + Vector3(0.06 * (i % 2), 0, 0.05), radius, 0.075, 0.06, "rope", 9)


static func _slack(kit: Shapes, from: Vector3, to: Vector3, sag: float) -> void:
	var last := from
	for i in range(1, 9):
		var f := i / 8.0
		var at := from.lerp(to, f) - Y * sag * 4.0 * f * (1.0 - f)
		kit.pipe(last, at, 0.035, "rope", 5)
		last = at


# --- Dwarf ----------------------------------------------------------------------------------------

## A machine hall. Everything in it was made to a hair, and all of it has moved since.
static func _hall(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	# Two low steps of great slabs, with the front edge broken and sunk.
	for tier in 2:
		var wide := 12.6 - tier * 1.0
		var deep := 7.6 - tier * 0.8
		var x := -wide
		while x < wide - 0.1:
			var w := minf(luck.randf_range(2.0, 3.0), wide - x)
			var z := -deep
			while z < deep - 0.1:
				var d := minf(luck.randf_range(1.8, 2.8), deep - z)
				if not (z + d > deep - 0.1 and luck.randf() < 0.22):
					var sunk := luck.randf_range(-0.05, 0.0)
					_ashlar(kit, Vector3(x + w / 2, tier * 0.22 - 0.12 + sunk, z + d / 2), Vector3(w / 2 - 0.02, 0.34, d / 2 - 0.02), Basis(Z, luck.randf_range(-0.012, 0.012)))
				z += d
			x += w
		_block(made, Vector3(0, tier * 0.22 - 0.1, 0), Vector3(wide * 2, 0.64, deep * 2))
	var floor_at := 0.44
	# The back wall, split down one side of the great wheel, and two broken side walls.
	_wall(kit, made, Vector3(-11, floor_at, -6.0), Vector3(-4.6, floor_at, -6.0), [5.5, 7.6, 9.4, 10.2], 1.5)
	_wall(kit, made, Vector3(4.6, floor_at, -6.0), Vector3(11, floor_at, -6.0), [9.6, 8.2, 5.0, 2.6], 1.5)
	_wall(kit, made, Vector3(-11, floor_at, -5.4), Vector3(-11, floor_at, 4.5), [6.4, 5.4, 3.0, 3.6, 1.4], 1.3)
	_wall(kit, made, Vector3(11, floor_at, -5.4), Vector3(11, floor_at, 1.5), [3.0, 1.8, 0.9], 1.3)
	# Stepped corbels close over the wheel, one side of them gone.
	_wall(kit, made, Vector3(-4.6, floor_at, -6.2), Vector3(4.6, floor_at, -6.2), [1.1, 1.0, 1.1], 1.3)
	for i in 5:
		_ashlar(kit, Vector3(-4.6 + i * 0.62, floor_at + 7.1 + i * 0.68, -6.0), Vector3(1.0 + i * 0.1, 0.33, 0.72), Basis.IDENTITY)
		if i < 3:
			_ashlar(kit, Vector3(4.6 - i * 0.62, floor_at + 7.1 + i * 0.68, -6.0), Vector3(1.0 + i * 0.1, 0.33, 0.72), Basis(Z, 0.02 * i))
	# Pillars, square in plan, with stepped heads. Two stand whole, one broken off, one on its side.
	for spot: Array in [[Vector3(-7.4, floor_at, 3.4), 7.2, 0.0], [Vector3(-7.4, floor_at, -2.0), 7.2, 0.01], [Vector3(7.4, floor_at, -2.0), 4.1, -0.03], [Vector3(7.4, floor_at, 3.4), 1.5, 0.0]]:
		_pillar(kit, made, spot[0], spot[1], spot[2], spot[1] > 7.0)
	_ashlar(kit, Vector3(-7.4, floor_at + 7.95, 0.7), Vector3(0.62, 0.45, 3.7), Basis(Z, 0.01))
	for i in 4:
		var at := Vector3(6.4 - i * 1.25, floor_at + 0.5, 5.3 + i * 0.33)
		var turn := Basis(Y, -0.26 + luck.randf_range(-0.12, 0.12)) * Basis(X, luck.randf_range(-0.2, 0.2))
		_ashlar(kit, at, Vector3(0.58, 0.55, 0.55), turn)
		_block(made, at, Vector3(1.1, 1.05, 1.05), turn)
	_great_wheel(kit, fine, Vector3(0, floor_at + 4.9, -5.6))
	_block(made, Vector3(0, floor_at + 3.0, -6.0), Vector3(9.2, 6.0, 1.2))
	_engine(fine, made, Vector3(0.4, floor_at, -1.0))
	_warning(fine, made, Vector3(-3.6, floor_at, 5.0))
	_rune_post(kit, made, Vector3(9.0, floor_at, -4.2))
	# A wheel that came off its pin, leaning where it rolled to, and its small change on the floor.
	var off := Vector3(5.0, floor_at + 1.3, 1.2)
	var lean := Vector3(-0.5, 0.35, 0.75).normalized()
	_cog(kit, off, lean, 1.45, 0.16, 56, 6, "brass")
	_block(made, off, Vector3(2.4, 2.4, 0.3), Basis.looking_at(lean))
	for i in 9:
		var at := Vector3(luck.randf_range(-5, 6), floor_at + 0.07, luck.randf_range(0.9, 5.2))
		_cog(fine, at, Vector3(luck.randf_range(-0.2, 0.2), 1, luck.randf_range(-0.2, 0.2)).normalized(), luck.randf_range(0.14, 0.42), 0.06, 20 + i * 2, 5, ["brass", "copper_plate", "steel_plate"][i % 3])
	# Goblins have been at it since: a prop, a crowbar, and a rope round the one gear they could not shift.
	Works._beam(kit, Vector3(3.5, floor_at - 0.1, -2.6), Vector3(3.9, floor_at + 6.6, -5.0), 0.34)
	Works._beam(kit, Vector3(2.9, floor_at, -2.3), Vector3(4.3, floor_at + 0.05, -2.9), 0.3)
	kit.bar(Vector3(5.9, floor_at + 0.1, 2.1), Vector3(5.1, floor_at + 1.9, 1.5), 0.07, 0.05, X, "iron_bar", 0.0)
	_slack(kit, Vector3(4.6, floor_at + 2.5, 1.3), Vector3(8.0, floor_at + 0.2, 5.4), 0.4)
	kit.pipe(Vector3(8.0, floor_at + 0.1, 5.4), Vector3(9.6, floor_at + 0.1, 5.0), 0.035, "rope", 5)
	# Fallen stones along the walls.
	for i in 34:
		var side := i % 3
		var at: Vector3 = [Vector3(luck.randf_range(5, 11.5), 0.5, luck.randf_range(-5.0, -3.0)), Vector3(luck.randf_range(-13.8, -12.2), 0.1, luck.randf_range(-6, 6)), Vector3(luck.randf_range(11.9, 14.5), 0.1, luck.randf_range(-7, 4))][side]
		var size := luck.randf_range(0.2, 0.62)
		_ashlar(kit, at, Vector3(size * 1.3, size * 0.8, size), Basis.from_euler(Vector3(luck.randf_range(-0.4, 0.4), luck.randf() * TAU, luck.randf_range(-0.4, 0.4))))


## One squared block with a narrow worn edge.
static func _ashlar(kit: Shapes, at: Vector3, half: Vector3, turn := Basis.IDENTITY) -> void:
	kit.bar(at - turn.x * half.x, at + turn.x * half.x, half.y * 2.0, half.z * 2.0, turn.z, "limestone", 0.0)


## Courses of great fitted blocks along a line, as high as `tops` says at each point, with a proud
## band of stones at shoulder height.
static func _wall(kit: Shapes, made: Dictionary, from: Vector3, to: Vector3, tops: Array, deep: float) -> void:
	var luck := kit._luck
	var length := from.distance_to(to)
	var along := (to - from) / length
	var turn := Basis(along, Y, along.cross(Y))
	var tall := 0.82
	var course := 0
	var highest: float = tops.max()
	while course * tall < highest:
		var s := -0.55 if course % 2 else 0.0
		while s < length - 0.05:
			var w := luck.randf_range(1.2, 1.9)
			var low := maxf(s, 0.0)
			var high := minf(s + w, length)
			s += w
			if high - low < 0.25:
				continue
			var f := clampf((low + high) / 2.0 / length, 0.0, 0.999) * (tops.size() - 1)
			var top: float = lerpf(tops[int(f)], tops[int(f) + 1], f - int(f)) + luck.randf_range(-0.35, 0.35)
			if course * tall + tall * 0.5 > top:
				continue
			var edge := (course + 1.5) * tall > top
			var batter := course * 0.025
			var block_turn := turn * Basis(Y, luck.randf_range(-0.12, 0.12)) * Basis(Z, luck.randf_range(-0.04, 0.04)) if edge and course > 1 else turn
			var proud := 0.10 if course == 3 else 0.0
			_ashlar(kit, from + along * (low + high) / 2.0 + Y * (course + 0.5) * tall, Vector3((high - low) / 2.0 - 0.012, tall / 2.0 - 0.012, deep / 2.0 - batter + proud), block_turn)
		course += 1
	for i in tops.size() - 1:
		var high: float = (tops[i] + tops[i + 1]) / 2.0
		_block(made, from + along * length * (i + 0.5) / (tops.size() - 1) + Y * high / 2.0, Vector3(length / (tops.size() - 1), high, deep), turn)


static func _pillar(kit: Shapes, made: Dictionary, at: Vector3, tall: float, lean: float, whole: bool) -> void:
	var turn := Basis(Z, lean)
	_ashlar(kit, at + Y * 0.2, Vector3(0.95, 0.22, 0.95), Basis.IDENTITY)
	_ashlar(kit, at + Y * 0.55, Vector3(0.78, 0.18, 0.78), Basis.IDENTITY)
	var y := 0.72
	while y < tall - 0.4:
		_ashlar(kit, at + turn * (Y * (y + 0.5)), Vector3(0.56, 0.49, 0.56), turn * Basis(Y, kit._luck.randf_range(-0.03, 0.03)))
		# A brass band between drums.
		if int(y) % 3 == 1:
			for side in 4:
				var out := turn * Basis(Y, side * PI / 2.0)
				kit.bar(at + turn * (Y * y) + out * Vector3(-0.58, 0, 0.56), at + turn * (Y * y) + out * Vector3(0.58, 0, 0.56), 0.05, 0.12, Y, "brass", 0.0)
		y += 1.0
	if whole:
		for i in 3:
			_ashlar(kit, at + turn * (Y * (tall - 0.35 + i * 0.22)), Vector3.ONE * 0.1 + Vector3(0.58, 0.02, 0.58) * (1.0 + i * 0.22), turn)
	_block(made, at + Y * tall / 2.0, Vector3(1.15, tall, 1.15), turn)


## A toothed wheel with a rim, tapering spokes, a boss and a ring of pins.
static func _cog(kit: Shapes, at: Vector3, axis: Vector3, radius: float, thick: float, teeth: int, spokes: int, name: String, arc := TAU, start := 0.0) -> void:
	var x := axis.cross(X if absf(axis.x) < 0.9 else Y).normalized()
	var z := axis.cross(x)
	var rim := radius * 0.13
	var h := thick / 2.0
	kit.turned(at, axis, [Vector2(-h, radius - rim), Vector2(-h, radius), Vector2(h, radius), Vector2(h, radius - rim), Vector2(-h, radius - rim)], name, clampi(teeth, 16, 64), 0.0, arc, start)
	var tooth := TAU * radius / teeth * 0.5
	for i in int(teeth * arc / TAU):
		var angle := start + TAU * (i + 0.5) / teeth
		var out := x * cos(angle) + z * sin(angle)
		if kit._luck.randf() > 0.07:
			kit.bar(at + out * (radius - rim * 0.3), at + out * (radius + tooth * 1.3), tooth, thick * 0.9, axis, name, 0.0)
	for i in spokes:
		var angle := start + TAU * i / spokes + 0.1
		if arc < TAU and angle - start > arc:
			continue
		var out := x * cos(angle) + z * sin(angle)
		kit.bar(at, at + out * (radius - rim * 0.6), radius * 0.09, thick * 0.55, axis, name, 0.0)
		if radius > 0.8:
			kit.turned(at + out * radius * 0.58, axis, [Vector2(-h * 0.8, 0), Vector2(-h * 0.8, radius * 0.085), Vector2(h * 0.8, radius * 0.085), Vector2(h * 0.8, 0)], "steel_plate", 10)
	if arc >= TAU:
		kit.turned(at, axis, [Vector2(-h * 1.5, 0), Vector2(-h * 1.5, radius * 0.16), Vector2(h * 1.5, radius * 0.16), Vector2(h * 1.9, radius * 0.08), Vector2(h * 1.9, 0)], "steel_plate" if name == "brass" else "brass", 14)


## Rings within rings, each geared to the next and each tipped its own way, like a clock that kept
## time for something nobody can name. A third of the outer ring has dropped out.
static func _great_wheel(kit: Shapes, fine: Shapes, at: Vector3) -> void:
	_cog(kit, at, Z, 4.1, 0.34, 120, 0, "brass", TAU * 0.71, -0.35)
	# Marks all the way round its face, no two spaced alike.
	for i in 60:
		var angle := -0.35 + TAU * 0.71 * (i + 0.5) / 60.0
		var x := Z.cross(X)
		var out := x * cos(angle) + Z.cross(x) * sin(angle)
		fine.bar(at + out * 3.62 + Z * 0.19, at + out * (3.95 if i % 5 == 0 else 3.78) + Z * 0.19, 0.05, 0.04, Z, "steel_plate", 0.0)
	_cog(kit, at + Vector3(0, 0, 0.25), Vector3(0.16, 0.10, 1).normalized(), 3.05, 0.22, 96, 0, "copper_plate")
	_cog(kit, at + Vector3(0.1, -0.1, 0.45), Vector3(-0.35, 0.22, 1).normalized(), 2.2, 0.2, 72, 3, "brass")
	_cog(kit, at + Vector3(0.1, -0.1, 0.8), Vector3(0.1, -0.3, 1).normalized(), 1.25, 0.18, 48, 5, "steel_plate")
	kit.pipe(at + Vector3(0.0, 0.0, -0.6), at + Vector3(0.15, -0.3, 2.1), 0.13, "steel_plate", 12)
	# Planet wheels round the rim, each with its own little train.
	for i in 7:
		var angle := 0.05 + i * 0.58
		var x := Z.cross(X)
		var out := x * cos(angle) + Z.cross(x) * sin(angle)
		if i == 4:
			continue
		_cog(fine, at + out * 3.42 + Z * 0.42, Z, 0.44, 0.14, 24, 4, "brass" if i % 2 else "copper_plate")
		_cog(fine, at + out * 2.9 + Z * 0.58, Z, 0.22, 0.12, 14, 0, "steel_plate")
		fine.pipe(at + out * 3.42 - Z * 0.2, at + out * 3.42 + Z * 0.72, 0.06, "steel_plate", 8)
	# The piece that fell out of the rim, on its edge below.
	_cog(kit, at + Vector3(2.4, -3.3, 2.6), Vector3(0.35, 0.5, 1).normalized(), 4.1, 0.34, 120, 0, "brass", TAU * 0.13, 3.6)


## The works the wheel drove: a long bed with a pinned drum, a bank of cylinders and a bent governor.
static func _engine(kit: Shapes, made: Dictionary, at: Vector3) -> void:
	var luck := kit._luck
	for x: float in [-2.6, 0.0, 2.6]:
		_ashlar(kit, at + Vector3(x, 0.45, 0), Vector3(1.28, 0.5, 1.0), Basis(Z, 0.05 if x > 2.0 else 0.0))
	_block(made, at + Vector3(0, 0.5, 0), Vector3(7.8, 1.0, 2.0))
	_block(made, at + Vector3(0, 1.6, 0), Vector3(6.6, 1.4, 1.3))
	for z: float in [-0.72, 0.72]:
		kit.bar(at + Vector3(-3.8, 1.05, z), at + Vector3(1.3, 1.05, z), 0.16, 0.2, Y, "steel_plate", 0.0)
		kit.bar(at + Vector3(1.4, 1.02, z), at + Vector3(3.9, 0.82, z), 0.16, 0.2, Y, "steel_plate", 0.0)
	# The pinned drum: a tune, or an order book, in brass.
	var drum := at + Vector3(-3.3, 1.72, 0)
	kit.turned(drum, X, [Vector2(0, 0), Vector2(0, 0.56), Vector2(0.06, 0.56), Vector2(0.06, 0.5), Vector2(2.1, 0.5), Vector2(2.1, 0.56), Vector2(2.16, 0.56), Vector2(2.16, 0)], "copper_plate", 28)
	for i in 150:
		var turn := luck.randf() * TAU
		var out := Vector3(0, cos(turn), sin(turn))
		var spot := drum + Vector3(0.14 + (i % 22) * 0.087, 0, 0) + out * 0.48
		kit.bar(spot, spot + out * 0.085, 0.022, 0.022, X, "steel_plate", 0.0)
	for i in 22:
		if i in [5, 6, 13]:
			continue
		var x := drum.x + 0.14 + i * 0.087
		var bent := luck.randf_range(0.0, 0.16) if luck.randf() < 0.3 else 0.0
		kit.bar(Vector3(x, drum.y - 0.35, at.z + 1.0), Vector3(x, drum.y + 0.12 + bent, at.z + 0.57), 0.035, 0.03, Y, "brass", 0.0)
	kit.bar(Vector3(drum.x, drum.y - 0.38, at.z + 1.02), Vector3(drum.x + 2.1, drum.y - 0.38, at.z + 1.02), 0.14, 0.12, Y, "steel_plate", 0.0)
	# The shaft and its train, out of line past the break in the bed.
	kit.pipe(at + Vector3(-3.7, 1.72, 0), at + Vector3(1.2, 1.72, 0), 0.07, "steel_plate", 10)
	kit.pipe(at + Vector3(1.3, 1.62, 0.1), at + Vector3(3.9, 1.3, 0.35), 0.07, "steel_plate", 10)
	for cog: Array in [[-0.85, 0.66, 44, "brass"], [-0.55, 0.36, 26, "steel_plate"], [-0.25, 0.8, 52, "brass"], [0.05, 0.46, 32, "copper_plate"], [0.3, 0.26, 18, "steel_plate"], [0.6, 0.58, 40, "brass"]]:
		_cog(kit, at + Vector3(cog[0], 1.72, 0), X, cog[1], 0.13, cog[2], 5, cog[3])
	for cog: Array in [[-0.55, 0.52, 36], [0.05, 0.42, 30], [0.3, 0.62, 42]]:
		_cog(kit, at + Vector3(cog[0], 1.72 + cog[1] * 0.35 + 0.34, -0.72), X, cog[1], 0.12, cog[2], 5, "brass" if cog[2] > 32 else "copper_plate")
	# Cylinders in a row, their rods all at different heights. The last has burst.
	for i in 4:
		var foot := at + Vector3(1.55 + i * 0.62, 0.92 - i * 0.045, -0.35)
		var high := 1.15
		if i < 3:
			kit.turned(foot, Y, [Vector2(0, 0), Vector2(0, 0.27), Vector2(0.08, 0.27), Vector2(0.1, 0.21), Vector2(high - 0.1, 0.21), Vector2(high - 0.08, 0.26), Vector2(high, 0.26), Vector2(high + 0.06, 0.08), Vector2(high + 0.06, 0)], "copper_plate" if i % 2 else "brass", 18)
			kit.pipe(foot + Y * high, foot + Y * (high + [0.7, 0.25, 0.95][i]) + Vector3([0, 0, 0.14][i], 0, 0), 0.045, "steel_plate", 8)
			kit.hoop(foot + Y * high * 0.5, Y, 0.235, 0.07, 0.04, "steel_plate", 18)
		else:
			kit.turned(foot, Y, [Vector2(0, 0.27), Vector2(0.08, 0.27), Vector2(0.1, 0.21), Vector2(0.6, 0.24), Vector2(0.75, 0.36)], "brass", 12, 0.03, TAU * 0.62, 1.0)
		for j in 6:
			var angle := TAU * j / 6.0
			kit.rivet(foot + Vector3(cos(angle) * 0.24, 0.08, sin(angle) * 0.24), Y, "steel_plate", 0.03)
	# Pipes that leave the cylinders, climb and stop.
	for i in 3:
		var x := at.x + 1.55 + i * 0.62
		var back := at.z - 1.0 - i * 0.12
		kit.pipe(Vector3(x, at.y + 1.1, at.z - 0.5), Vector3(x, at.y + 1.1, back), 0.055, "copper_plate", 10)
		kit.pipe(Vector3(x, at.y + 1.1, back), Vector3(x, at.y + 2.7 + i * 0.35, back), 0.055, "copper_plate", 10)
		kit.pipe(Vector3(x, at.y + 2.7 + i * 0.35, back), Vector3(x - 1.1 - i * 0.5, at.y + 2.75 + i * 0.35, back - 0.3), 0.055, "copper_plate", 10)
	# The governor, one ball up and one hanging.
	var post := at + Vector3(0.95, 2.2, 0.55)
	kit.pipe(post - Y * 1.1, post + Y * 0.9, 0.05, "steel_plate", 9)
	for side: Array in [[Vector3(0.62, 0.42, 0)], [Vector3(-0.2, -0.16, 0.05)]]:
		var ball: Vector3 = post + side[0]
		kit.bar(post + Y * 0.8, ball, 0.04, 0.04, Z, "brass", 0.0)
		kit.turned(ball - Y * 0.15, Y, [Vector2(0, 0), Vector2(0.04, 0.1), Vector2(0.15, 0.15), Vector2(0.26, 0.1), Vector2(0.3, 0)], "brass", 12)


## A cut slab with a plain warning in straight strokes. Goblins take it for an advertisement.
static func _warning(kit: Shapes, made: Dictionary, at: Vector3) -> void:
	var turn := Basis(Y, 0.3) * Basis(X, -0.08)
	_ashlar(kit, at + Y * 1.1, Vector3(0.85, 1.25, 0.2), turn)
	_block(made, at + Y * 1.1, Vector3(1.7, 2.5, 0.4), turn)
	for row in 5:
		var x := -0.6
		while x < 0.5:
			var h := 0.13
			var mark := kit._luck.randi() % 4
			var low := Vector3(x, 0.72 - row * 0.34 - h, 0.2)
			kit.bar(at + Y * 1.1 + turn * low, at + Y * 1.1 + turn * (low + Vector3(0, h * 2, 0)), 0.026, 0.02, turn.z, "charcoal", 0.0)
			if mark > 0:
				kit.bar(at + Y * 1.1 + turn * (low + Vector3(0, h * (2 if mark == 1 else 1), 0)), at + Y * 1.1 + turn * (low + Vector3(0.1, h * (1 if mark == 1 else 2), 0)), 0.024, 0.02, turn.z, "charcoal", 0.0)
			if mark == 3:
				kit.bar(at + Y * 1.1 + turn * (low + Vector3(0, h, 0)), at + Y * 1.1 + turn * (low + Vector3(0.1, 0, 0)), 0.024, 0.02, turn.z, "charcoal", 0.0)
			x += 0.2


## A rune stone that still half works, faint.
static func _rune_post(kit: Shapes, made: Dictionary, at: Vector3) -> void:
	_ashlar(kit, at + Y * 0.15, Vector3(0.6, 0.2, 0.6), Basis.IDENTITY)
	kit.stone(at + Y * 1.15, Vector3(0.3, 0.95, 0.3), "rune_stone", 0.95, 0.02, Basis(Z, 0.06), 3)
	_block(made, at + Y * 1.1, Vector3(0.7, 2.2, 0.7))
	made.lights.append(at + Vector3(-0.5, 1.4, 0.7))
