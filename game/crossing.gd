class_name Crossing
## Third Crew's old village, where the roads meet below the quarry. Everyone left in one evening: the
## bunks are as they slept in them, the ore is still in the carts, and the tramway to the marsh has
## dropped two spans. Nobody has touched it since.

const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK

## Each building: its kind in shacks.gd, where its middle stands and the way its front is turned.
const PLACES: Array[Dictionary] = [
	{"kind": "bunkhouse", "at": Vector2(189.5, 42.0), "yaw": 4.0, "room": Vector2(11.5, 8.5)},
	{"kind": "cookhouse", "at": Vector2(219.5, 41.5), "yaw": -5.0, "room": Vector2(8.5, 6.5)},
	{"kind": "smithy", "at": Vector2(231.5, 40.5), "yaw": -14.0, "room": Vector2(8.0, 7.0)},
	{"kind": "weigh_house", "at": Vector2(212.0, 62.0), "yaw": 0.0, "room": Vector2(9.0, 8.0), "up": Shacks.LOFT},
	{"kind": "store", "at": Vector2(224.0, 60.5), "yaw": 187.0, "room": Vector2(6.5, 5.5)},
	{"kind": "privy", "at": Vector2(199.0, 38.6), "yaw": 25.0, "room": Vector2(2.2, 2.2)},
	{"kind": "well", "at": Vector2(195.6, 58.8), "yaw": 30.0, "room": Vector2(3.0, 3.0)},
]
const WORDS := {
	"bunkhouse": [["Third Crew", Vector3(1.0, 2.24, 4.37), 0.42, 3.0], ["Gone for soup", Vector3(0.03, 1.36, 4.32), 0.16, 0.95], ["Back soon", Vector3(0.0, 1.16, 4.32), 0.16, 0.95]],
	"cookhouse": [["Soup", Vector3(-1.4, 1.92, 2.64), 0.3, 1.3]],
	"weigh_house": [["All weights final", Vector3(0, 2.07, 2.23), 0.24, 2.6]],
	"store": [["No credit", Vector3(-1.3, 1.5, 2.085), 0.26, 1.6]],
}
## The roster by the bunkhouse table. The last name has been scratched out, hard.
const ROSTER := ["Wedge", "Bramble", "Kettle", "Clover", "and six more", "Foreman"]

## The tramway's line, from the weigh house down to the marsh road, and how high its deck is there.
const TRAM: Array[Vector3] = [Vector3(212, 0, 64.2), Vector3(209.5, 0, 84), Vector3(207.5, 0, 110), Vector3(207, 0, 136), Vector3(203, 0, 157), Vector3(198, 0, 173)]
const BAY := 4.0
const FALLEN: Array[int] = [8, 9, 17]  # Bays that are down.

const FENCES: Array[Array] = [
	[Vector2(180.5, 47.3), Vector2(182.8, 48.3), Vector2(185.0, 48.4)],
	[Vector2(189.2, 48.5), Vector2(196.8, 47.5)],
	[Vector2(199.3, 61), Vector2(196.0, 72), Vector2(193.8, 88), Vector2(192.6, 104)],
	[Vector2(206.5, 70), Vector2(203.6, 84), Vector2(202.6, 100)],
	[Vector2(209.3, 36.8), Vector2(209.0, 46.0), Vector2(214.0, 46.3), Vector2(214.2, 36.9), Vector2(209.3, 36.8)],
	[Vector2(228.5, 55.6), Vector2(236.5, 53.6), Vector2(244.0, 52.6)],
]

## Crates still worth opening: [kind of scrap, how many, and where, as a building and a spot in it].
const FINDS: Array[Array] = [
	[9, 4, "store", Vector3(0.9, 0.0, 1.1)], [8, 5, "smithy", Vector3(2.1, 0.0, 0.9)],
	[3, 4, "weigh_house", Vector3(1.2, 0.0, 1.0)], [1, 4, "cookhouse", Vector3(2.4, 0.0, 1.2)],
]
## Stone and soil that has stood in the weather, not been cut this morning.
const DULL := {"quarry_rock": Color(0.30, 0.30, 0.29), "clay_ground": Color(0.34, 0.30, 0.27)}

static var _made: Dictionary = {}
static var _dulled: Dictionary = {}


## Level floors and trampled ground, in world x and z, where nothing should grow.
static func bare() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for place in PLACES:
		out.append(Rect2(place.at - place.room / 2.0, place.room))
	return out


## Lines that trees keep off, as [from, to, how far].
static func kept_open() -> Array[Array]:
	var out: Array[Array] = [[Vector2(184, 44), Vector2(236, 44), 14.0], [Vector2(194, 60), Vector2(230, 60), 9.0]]
	for i in TRAM.size() - 1:
		out.append([Vector2(TRAM[i].x, TRAM[i].z), Vector2(TRAM[i + 1].x, TRAM[i + 1].z), 4.0])
	return out


static func build(parent: Node3D, height: Callable) -> void:
	for place in PLACES:
		var at := stand(place.kind, height).origin
		var body := _raise(parent, place.kind, _look(place.kind), Transform3D(Basis(Y, deg_to_rad(place.yaw)), at))
		if WORDS.has(place.kind):
			body.add_child(Signs.lettering(WORDS[place.kind]))
		if place.kind == "bunkhouse":
			var lines: Array = []
			for i in ROSTER.size():
				lines.append([ROSTER[i], Vector3(0, 1.78 - i * 0.145, 0.0), 0.14, 0.66])
			var roster := Signs.lettering(lines)
			roster.position = Vector3(4.85, 0.1, 1.45)
			roster.rotation_degrees.y = -90.0
			body.add_child(roster)
		Grime.trodden(parent, Vector3(at.x, at.y - 0.12 - place.get("up", 0.0), at.z), maxf(place.room.x, place.room.y) * 0.75, height)
	_tramway(parent, height)
	_leavings(parent, height)


## Where a building's own middle is in the world, floor and all.
static func stand(kind: String, height: Callable) -> Transform3D:
	for place in PLACES:
		if place.kind == kind:
			return Transform3D(Basis(Y, deg_to_rad(place.yaw)), Vector3(place.at.x, _floor(place, height), place.at.y))
	return Transform3D.IDENTITY


static func _floor(place: Dictionary, height: Callable) -> float:
	var ground := -INF
	for corner: Vector2 in [Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4), Vector2.ZERO]:
		var spot: Vector2 = place.at + corner * place.room
		ground = maxf(ground, height.call(spot.x, spot.y))
	return ground + 0.12 + place.get("up", 0.0)


static func _dull(name: String) -> Material:
	if not _dulled.has(name):
		var worn: BaseMaterial3D = Art.material(name).duplicate()
		worn.albedo_color = DULL[name]
		worn.roughness = 1.0
		worn.metallic_specular = 0.2
		_dulled[name] = worn
	return _dulled[name]


static func _look(kind: String) -> Dictionary:
	if not _made.has(kind):
		var kit := Shapes.new(hash(kind) % 1000)
		var fine := Shapes.new(hash(kind) % 1000 + 1)
		var made := {"solid": []}
		match kind:
			"bunkhouse":
				Shacks.bunkhouse(kit, fine, made)
				# A name board over the porch, a note beside the door, and the roster inside.
				kit.bar(Vector3(-0.7, 2.24, 4.33), Vector3(2.7, 2.27, 4.33), 0.48, 0.05, Z, "oak_planks", 0.01, "oak_end")
				for x: float in [-0.4, 2.4]:
					Works._beam(kit, Vector3(x, 1.85, 4.25), Vector3(x, 2.55, 4.25), 0.08)
				kit.bar(Vector3(-0.52, 1.24, 4.285), Vector3(0.55, 1.26, 4.285), 0.46, 0.035, Z, "oak_board", 0.01, "oak_end")
				kit.bar(Vector3(4.89, 1.55, 1.05), Vector3(4.89, 1.55, 1.85), 1.0, 0.05, -X, "oak_planks", 0.01, "oak_end")
				for i in 7:
					fine.bar(Vector3(4.85, 1.10 + i * 0.015, 1.18), Vector3(4.85, 1.20 - i * 0.02, 1.75), 0.012, 0.012, -X, "iron_bar", 0.003)
			"cookhouse":
				Shacks.cookhouse(kit, fine, made)
				kit.bar(Vector3(-2.15, 1.92, 2.6), Vector3(-0.65, 1.92, 2.6), 0.34, 0.05, Z, "oak_planks", 0.01, "oak_end")
			"smithy": Shacks.smithy(kit, fine, made)
			"weigh_house":
				Shacks.weigh_house(kit, fine, made)
				kit.bar(Vector3(-1.45, 2.07, 2.19), Vector3(1.45, 2.07, 2.19), 0.3, 0.05, Z, "oak_planks", 0.01, "oak_end")
			"store":
				Shacks.store(kit, fine, made)
				kit.bar(Vector3(-2.2, 1.5, 2.05), Vector3(-0.4, 1.47, 2.05), 0.32, 0.04, Z, "oak_planks", 0.01, "oak_end")
			"privy": Shacks.privy(kit, fine, made)
			"well": Shacks.well(kit, fine, made)
		_finish(kit, fine, made)
		_made[kind] = made
	return _made[kind]


static func _finish(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	made.mesh = Ruins._aged(kit)
	for i in kit._tools.size():
		if DULL.has(kit._tools.keys()[i]):
			made.mesh.surface_set_material(i, _dull(kit._tools.keys()[i]))
	made.fine = null if fine == null or fine._tools.is_empty() else Ruins._aged(fine)


static func _raise(parent: Node3D, title: String, made: Dictionary, at: Transform3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Old_%s" % title
	body.set_meta("tag", "scenery")
	body.transform = at
	for part: Array in [[made.mesh, 420.0], [made.fine, 45.0]]:
		if part[0] != null:
			var look := MeshInstance3D.new()
			look.mesh = part[0]
			look.visibility_range_end = part[1]
			if part[0] == made.fine:
				look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(look)
	for box: Array in made.solid:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box[1]
		shape.transform = Transform3D(box[2], box[0])
		body.add_child(shape)
	parent.add_child(body)
	return body


# --- The tramway ----------------------------------------------------------------------------------

## The bents it stands on, as the middle of the deck over each.
static func bents(height: Callable) -> PackedVector3Array:
	var long := 0.0
	for i in TRAM.size() - 1:
		long += TRAM[i].distance_to(TRAM[i + 1])
	var start := stand("weigh_house", height).origin.y
	var last := TRAM[-1]
	var end: float = height.call(last.x, last.z) + 3.0
	var out := PackedVector3Array()
	var count := roundi(long / BAY)
	for k in count + 1:
		var left := long * k / count
		for i in TRAM.size() - 1:
			var leg := TRAM[i].distance_to(TRAM[i + 1])
			if left <= leg + 0.01:
				var at := TRAM[i].lerp(TRAM[i + 1], left / leg)
				at.y = lerpf(start, end, float(k) / count)
				out.append(at)
				break
			left -= leg
	return out


static func _tramway(parent: Node3D, height: Callable) -> void:
	var line := bents(height)
	const PIECE := 6
	var bay := 0
	while bay < line.size() - 1:
		var origin := line[bay]
		var kit := Shapes.new(300 + bay)
		var made := {"solid": []}
		for k in range(bay, mini(bay + PIECE, line.size() - 1)):
			_bay(kit, made, line[k] - origin, line[k + 1] - origin, k, height.call(line[k].x, line[k].z) - origin.y)
		if bay + PIECE >= line.size() - 1:
			_tipple(kit, made, line[-1] - origin, (line[-1] - line[-2]).normalized(), height.call(line[-1].x, line[-1].z) - origin.y)
		_finish(kit, null, made)
		_raise(parent, "tramway", made, Transform3D(Basis.IDENTITY, origin))
		bay += PIECE


static func _bay(kit: Shapes, made: Dictionary, from: Vector3, to: Vector3, k: int, ground: float) -> void:
	var luck := kit._luck
	var along := (to - from).normalized()
	var side := along.cross(Y).normalized()
	var up := side.cross(along)
	var down := k in FALLEN
	if not (down and (k - 1) in FALLEN):
		_bent(kit, made, from, side, ground)
	if down:
		# What is left hangs off the last bent, or lies where it fell.
		for z: float in [-0.5, 0.5]:
			kit.pipe(from + side * z + up * 0.06, from + side * z + along * 1.1 - Y * 0.15, 0.03, "iron_bar", 6)
			kit.pipe(from + side * z + along * 1.1 - Y * 0.15, from + side * z * 1.3 + along * 2.0 - Y * 1.1, 0.03, "iron_bar", 6)
		for i in 9:
			var at := from.lerp(to, luck.randf()) + side * luck.randf_range(-2.2, 2.2)
			at.y = ground + luck.randf_range(0.0, 0.5)
			var way := (along.rotated(Y, luck.randf_range(-1.3, 1.3)) + Y * luck.randf_range(-0.1, 0.35)).normalized()
			Works._beam(kit, at - way * luck.randf_range(0.6, 1.5), at + way * luck.randf_range(0.6, 1.5), luck.randf_range(0.12, 0.2))
		if k == FALLEN[0]:
			var cart := Vector3(0, ground + 0.55, 0) + (from + along * 3.0 + side * 1.0) * Vector3(1, 0, 1)
			_cart(kit, made, cart, Basis(Y, 0.7) * Basis(Z, 1.9), true)
		return
	for z: float in [-0.55, 0.55]:
		kit.bar(from + side * z - up * 0.17, to + side * z - up * 0.17, 0.16, 0.22, up, "oak_beam", 0.008, "oak_end")
		kit.bar(from + side * z * 0.9 + up * 0.06, to + side * z * 0.9 + up * 0.06, 0.045, 0.06, up, "iron_bar", 0.0)
	var ties := 9
	for i in ties:
		if luck.randf() < 0.1:
			continue
		var at := from.lerp(to, (i + 0.5) / ties)
		kit.bar(at - side * luck.randf_range(0.78, 0.95) - up * 0.03, at + side * luck.randf_range(0.78, 0.95) - up * 0.03, 0.27, 0.08, up, "oak_planks" if i % 3 else "oak_board", 0.006, "oak_end")
	Ruins._block(made, (from + to) / 2.0 - up * 0.14, Vector3(1.75, 0.28, from.distance_to(to) + 0.05), Basis(side, up, side.cross(up)))
	if k in [3, 21]:
		_cart(kit, made, from + along * 2.0 + up * 0.42, Basis(side, up, side.cross(up)), false)


## A trestle: splayed legs on stones, a cap, and braces nailed on wherever it once shook.
static func _bent(kit: Shapes, made: Dictionary, at: Vector3, side: Vector3, ground: float) -> void:
	var tall := at.y - 0.3 - ground
	if tall < 0.4:
		return
	var cap := at - Y * 0.38
	Works._beam(kit, cap - side * 1.1, cap + side * 1.1, 0.24)
	for end: float in [-1.0, 1.0]:
		var foot := Vector3(at.x, ground - 0.5, at.z) + side * end * (0.75 + tall * 0.17)
		Works._beam(kit, foot, cap + side * end * 0.72, 0.21)
		kit.stone(foot + Y * 0.45, Vector3(0.33, 0.28, 0.33), "quarry_rock", 0.6, 0.15, Basis(Y, kit._luck.randf() * 3.0), 3)
		Ruins._block_beam(made, foot, cap + side * end * 0.72, 0.26)
	var low := Vector3(at.x, ground + 0.5, at.z)
	var wide := 0.75 + tall * 0.13
	Works._beam(kit, low - side * wide, cap + side * 0.7 - Y * 0.3, 0.11)
	if kit._luck.randf() < 0.75:
		Works._beam(kit, low + side * wide + side.cross(Y) * 0.14, cap - side * 0.7 - Y * 0.3 + side.cross(Y) * 0.14, 0.11)


## Where the carts were tipped down a chute to the marsh road.
static func _tipple(kit: Shapes, made: Dictionary, at: Vector3, along: Vector3, ground: float) -> void:
	var flat := Vector3(along.x, 0, along.z).normalized()
	var side := flat.cross(Y)
	_bent(kit, made, at, side, ground)
	for i in 6:
		kit.bar(at + flat * (0.15 + i * 0.3) - side * 1.3 - Y * 0.03, at + flat * (0.15 + i * 0.3) + side * 1.3 - Y * 0.03, 0.29, 0.07, Y, "oak_planks", 0.006, "oak_end")
	Ruins._block(made, at + flat * 0.9 - Y * 0.14, Vector3(2.6, 0.28, 1.9), Basis(side, Y, side.cross(Y)))
	for end: float in [-1.0, 1.0]:
		Works._beam(kit, Vector3(at.x, ground - 0.5, at.z) + flat * 1.7 + side * end * 1.25, at + flat * 1.7 + side * end * 1.2 + Y * 2.3, 0.18)
		Works._beam(kit, at - flat * 0.1 + side * end * 1.2, at - flat * 0.1 + side * end * 1.2 + Y * 2.3, 0.15)
		Works._beam(kit, at - flat * 0.4 + side * end * 1.2 + Y * 2.3, at + flat * 2.1 + side * end * 1.2 + Y * 2.2, 0.13)
		kit.bar(at + flat * 1.8 + side * end * 0.6 + Y * 0.1, Vector3(at.x, ground + 0.8, at.z) + flat * 5.0 + side * end * 0.55, 0.34, 0.05, side, "oak_planks", 0.01, "oak_end")
	for i in 7:
		kit.bar(at + flat * (-0.4 + i * 0.42) - side * 1.5 + Y * 2.4, at + flat * (-0.4 + i * 0.42) + side * 1.5 + Y * 2.36, 0.45, 0.035, Y, "oak_board", 0.01, "oak_end")
	for i in 3:
		kit.bar(at + flat * 1.8 + side * (i - 1) * 0.38, Vector3(at.x, ground + 0.62, at.z) + flat * 5.0 + side * (i - 1) * 0.36, 0.37, 0.05, (Y + flat * 0.6).normalized(), "iron_plate", 0.006)
	# The last load, never fetched.
	for i in 26:
		var r := sqrt(kit._luck.randf()) * 1.7
		var spot := Vector3(at.x, ground, at.z) + flat * 5.9 + X.rotated(Y, kit._luck.randf() * TAU) * r
		kit.stone(spot + Y * (1.7 - r) * 0.42, Vector3.ONE * kit._luck.randf_range(0.16, 0.36), "iron_ore", 0.4, 0.22, Basis(Y, kit._luck.randf() * 6.0), 2)
	Ruins._block(made, Vector3(at.x, ground + 0.25, at.z) + flat * 5.9, Vector3(1.9, 0.6, 1.9))


## An ore cart of planks and straps, on its wheels or off them.
static func _cart(kit: Shapes, made: Dictionary, at: Vector3, turn: Basis, tipped: bool) -> void:
	for end: float in [-1.0, 1.0]:
		for row in 3:
			kit.bar(at + turn * Vector3(end * (0.5 + row * 0.05), 0.12 + row * 0.24, -0.85), at + turn * Vector3(end * (0.5 + row * 0.05), 0.12 + row * 0.24, 0.85), 0.23, 0.05, turn.x, "oak_planks", 0.006, "oak_end")
			kit.bar(at + turn * Vector3(-0.56, 0.12 + row * 0.24, end * 0.85), at + turn * Vector3(0.56, 0.12 + row * 0.24, end * 0.85), 0.23, 0.05, turn.z, "oak_planks", 0.006, "oak_end")
		for z: float in [-0.5, 0.5]:
			kit.bar(at + turn * Vector3(end * 0.55, -0.02, z), at + turn * Vector3(end * 0.66, 0.74, z), 0.07, 0.02, turn.x, "iron_plate", 0.0)
			kit.turned(at + turn * Vector3(end * 0.5 - 0.03, -0.14, z), turn.x, [Vector2(0, 0), Vector2(0, 0.2), Vector2(0.06, 0.2), Vector2(0.06, 0)], "iron_plate", 14)
	kit.bar(at + turn * Vector3(0, 0.0, -0.85), at + turn * Vector3(0, 0.0, 0.85), 1.0, 0.07, turn.y, "oak_planks", 0.0, "oak_end")
	for i in 16 if not tipped else 11:
		var spot := turn * Vector3(kit._luck.randf_range(-0.42, 0.42), 0.68 + kit._luck.randf_range(0.0, 0.16), kit._luck.randf_range(-0.7, 0.7))
		if tipped:
			spot = Vector3(-1.0 + kit._luck.randf_range(-0.9, 0.7), -0.4 + kit._luck.randf() * 0.12, kit._luck.randf_range(-1.1, 1.1))
		kit.stone(at + spot, Vector3.ONE * kit._luck.randf_range(0.12, 0.22), "iron_ore", 0.4, 0.22, Basis(Y, kit._luck.randf() * 6.0), 2)
	Ruins._block(made, at + turn * Vector3(0, 0.32, 0), Vector3(1.25, 0.9, 1.75), turn)


# --- What lies about ------------------------------------------------------------------------------

static func _leavings(parent: Node3D, height: Callable) -> void:
	var origin := Vector3(205, 0, 50)
	var kit := Shapes.new(77)
	var made := {"solid": []}
	var on := func(x: float, z: float) -> Vector3: return Vector3(x - origin.x, height.call(x, z), z - origin.z)
	for fence: Array in FENCES:
		for i in fence.size() - 1:
			_fence(kit, made, fence[i], fence[i + 1], on)
	# A handcart left across the roadside with its load, and one on its side.
	_cart(kit, made, on.call(198.2, 55.9) + Y * 0.34, Basis(Y, 1.2), false)
	_cart(kit, made, on.call(227.0, 46.8) + Y * 0.5, Basis(Y, 0.3) * Basis(Z, -1.7), true)
	# The garden: four rows, gone to seed, and something in a hat to watch them.
	for row in 4:
		for i in 9:
			kit.stone(on.call(210.2 + row * 1.0, 38.0 + i * 0.95) - Y * 0.02, Vector3(0.3, 0.11, 0.52), "clay_ground", 0.35, 0.16, Basis.IDENTITY, 2)
	var crow: Vector3 = on.call(211.7, 42.0)
	Works._beam(kit, crow - Y * 0.3, crow + Y * 1.55, 0.08)
	Works._beam(kit, crow + Vector3(-0.62, 1.12, 0), crow + Vector3(0.6, 1.2, 0.05), 0.06)
	kit.stone(crow + Y * 1.58, Vector3(0.15, 0.18, 0.15), "canvas", 0.35, 0.12, Basis.IDENTITY, 3)
	kit.turned(crow + Y * 1.68, Y + X * 0.15, [Vector2(0, 0.24), Vector2(0.02, 0.24), Vector2(0.04, 0.16), Vector2(0.16, 0.13), Vector2(0.2, 0)], "iron_plate", 14, 0.01)
	Ruins._rag(kit, crow + Vector3(-0.5, 1.15, 0.03), Vector3(1.0, 0.03, 0), Vector3(0, -0.72, 0.05), "red_cloth")
	# Washing, still out.
	var pole_a: Vector3 = on.call(194.3, 37.6)
	var pole_b: Vector3 = on.call(184.5, 37.2)
	for pole: Vector3 in [pole_a, pole_b]:
		Works._beam(kit, pole - Y * 0.4, pole + Y * 1.9, 0.1)
		Ruins._block(made, pole + Y * 0.9, Vector3(0.16, 1.8, 0.16))
	Ruins._slack(kit, pole_a + Y * 1.85, pole_b + Y * 1.85, 0.3)
	for i in 6:
		var t := 0.14 + i * 0.14
		var hang := (pole_a + Y * 1.85).lerp(pole_b + Y * 1.85, t) - Y * 0.3 * 4.0 * t * (1.0 - t)
		Ruins._rag(kit, hang, (pole_b - pole_a).normalized() * (0.45 + (i % 3) * 0.2), Vector3(0, -0.5 - (i % 2) * 0.3, 0.05), ["canvas", "red_cloth", "canvas", "leather"][i % 4])
	# Split wood by the cookhouse, and the block it was split on.
	for row in 4:
		for i in 9 - row:
			var log: Vector3 = on.call(224.9, 38.6) + Vector3(0, 0.12 + row * 0.2, i * 0.24 + row * 0.12)
			kit.turned(log, X, [Vector2(0, 0), Vector2(0, 0.115), Vector2(0.8, 0.11), Vector2(0.8, 0)], "oak_bark", 7, 0.012)
	Ruins._block(made, on.call(224.9, 38.6) + Vector3(0.4, 0.4, 1.0), Vector3(0.8, 0.85, 2.3))
	# What is left of the trees the props were cut from.
	for spot: Vector2 in [Vector2(183, 64), Vector2(187.5, 68.5), Vector2(181.5, 72), Vector2(188, 77), Vector2(184, 83), Vector2(229.5, 70), Vector2(236, 75), Vector2(232, 82.5), Vector2(241.5, 68), Vector2(244, 79), Vector2(226, 89)]:
		var tall := kit._luck.randf_range(0.28, 0.6)
		var fat := kit._luck.randf_range(0.28, 0.46)
		kit.turned(on.call(spot.x, spot.y) - Y * 0.3, Y, [Vector2(0, fat * 1.5), Vector2(0.35, fat * 1.12), Vector2(0.3 + tall, fat)], "oak_bark", 12, 0.05)
		kit.turned(on.call(spot.x, spot.y) + Y * (tall - 0.02), Y, [Vector2(0, fat), Vector2(0.03, 0)], "oak_end", 12, 0.02)
		Ruins._block(made, on.call(spot.x, spot.y) + Y * tall / 2.0, Vector3(fat * 1.6, tall, fat * 1.6))
	for felled: Array in [[Vector2(185.5, 73.5), 0.5, 5.0], [Vector2(233, 77.5), -0.7, 6.0], [Vector2(234, 78.8), -0.62, 4.2]]:
		var way: Vector3 = Vector3(cos(felled[1]), 0, sin(felled[1])) * felled[2] / 2.0
		var from: Vector3 = on.call(felled[0].x - way.x, felled[0].y - way.z) + Y * 0.2
		var to: Vector3 = on.call(felled[0].x + way.x, felled[0].y + way.z) + Y * 0.2
		kit.turned(from, (to - from).normalized(), [Vector2(0, 0), Vector2(0, 0.27), Vector2(from.distance_to(to), 0.2), Vector2(from.distance_to(to), 0)], "oak_bark", 10, 0.03)
		Ruins._block_beam(made, from, to, 0.42)
	# Heaps of waste rock behind the smithy and along the tramway.
	for heap: Array in [[Vector2(238.5, 58.5), 3.0], [Vector2(216.5, 78.0), 2.6], [Vector2(214.0, 99.0), 3.4], [Vector2(201.0, 127.0), 2.8]]:
		var wide: float = heap[1]
		for i in int(wide * 26):
			var r := sqrt(kit._luck.randf()) * wide
			var turn := kit._luck.randf() * TAU
			var spot: Vector3 = on.call(heap[0].x + cos(turn) * r, heap[0].y + sin(turn) * r)
			kit.stone(spot + Y * (wide - r) * 0.5 * kit._luck.randf_range(0.7, 1.0), Vector3.ONE * kit._luck.randf_range(0.2, 0.5), "quarry_rock", 0.55, 0.2, Basis(Y, turn), 2)
		Ruins._block(made, on.call(heap[0].x, heap[0].y) + Y * wide * 0.16, Vector3(wide * 1.2, wide * 0.4, wide * 1.2))
	_finish(kit, null, made)
	_raise(parent, "leavings", made, Transform3D(Basis.IDENTITY, origin))


static func _fence(kit: Shapes, made: Dictionary, from: Vector2, to: Vector2, on: Callable) -> void:
	var luck := kit._luck
	var count := maxi(1, roundi(from.distance_to(to) / 2.1))
	for i in count:
		var a := from.lerp(to, float(i) / count)
		var b := from.lerp(to, float(i + 1) / count)
		var foot: Vector3 = on.call(a.x, a.y)
		var next: Vector3 = on.call(b.x, b.y)
		var lean := Vector3(luck.randf_range(-0.12, 0.12), 0, luck.randf_range(-0.12, 0.12))
		Works._beam(kit, foot - Y * 0.4, foot + Y * luck.randf_range(0.95, 1.15) + lean, 0.12)
		if luck.randf() < 0.16:
			continue  # A way through, or firewood.
		for high: float in [0.42, 0.82]:
			var drop := 0.0 if luck.randf() > 0.17 else -high + 0.06
			Works._beam(kit, foot + Y * high + lean * high, next + Y * (high + drop), 0.075)
		var along := (next - foot).normalized()
		var side := along.cross(Y).normalized()
		Ruins._block(made, (foot + next) / 2.0 + Y * 0.45, Vector3(foot.distance_to(next), 0.95, 0.12), Basis(along, side.cross(along), side))
