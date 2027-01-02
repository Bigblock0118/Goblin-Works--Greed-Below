class_name GreatWorks
extends Node3D
## The old works that climb the cliff across the brook: decks stacked on timber legs, a great wheel
## under a flume, its cogs, a furnace and a copper still. Scenery: nobody builds on it. The whole frame
## is one baked mesh, and only the wheel and the two cogs turn.
##
## +x is out from the cliff, over the water. The brook runs towards +z. y 0 is the quarry floor.

const Geo := preload("res://geo.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

const PARTS := ["frame", "wheel", "cog", "pinion"]
const WHEEL := Vector3(4.2, 4.35, 3.2)
const REACH := 4.7  # The great wheel's radius.
const COG := Vector3(3.15, 7.3, -4.3)
const PINION := Vector3(3.15, 4.9, -6.98)
const AT := Vector3(-25.1, 0.0, 25.0)  # From the middle of the quarry.
const SPACE := AABB(Vector3(-4.6, -2.6, -9.6), Vector3(10.6, 23.6, 19.2))  # What it fills, round AT.
const PACE := 0.32  # Radians a second.
const SEEN := 420.0
const MOVES := 150.0  # Nobody sees it turn from farther away than this.
const DECKS := [  # [height, from x, to x, from z, to z]
	[1.3, -0.7, 3.0, -9.2, -1.9], [4.9, -1.2, 2.5, -9.2, 9.2], [8.7, -1.6, 2.6, -9.2, 9.2], [12.5, -4.2, 1.7, -9.2, 4.6], [15.9, -4.2, 0.6, -4.4, 0.4],
]
const LAMPS := [  # [its hook, z of the post that holds it, brightness, reach]. Those without brightness are only seen.
	[Vector3(2.36, 3.35, -8.25), -8.9, 1.8, 8.0],  # The foot of the first ladder.
	[Vector3(2.27, 6.95, -4.80), -5.4, 1.8, 7.0],  # The shed door.
	[Vector3(2.27, 6.95, 6.60), 6.0, 0.0, 0.0],  # The ladder behind the wheel.
	[Vector3(1.53, 10.75, 1.00), 0.4, 2.2, 9.0],  # The ladder to the still.
	[Vector3(1.30, 14.55, 3.10), 2.5, 0.0, 0.0],  # The winch.
	[Vector3(0.30, 17.95, -3.70), -4.3, 0.0, 0.0],  # The lookout.
]

static var _made: Dictionary = {}

var _wheel: MeshInstance3D
var _cog: MeshInstance3D
var _pinion: MeshInstance3D
var _turned := 0.0


## Whether it stands in this world. In a game from before it was built, players may have machines there,
## and those keep their place.
static func stands(world: RefCounted) -> bool:
	for id: int in world.ids():
		if fills(world.pose(id).origin):
			return false
	return true


static func fills(at: Vector3) -> bool:
	return SPACE.has_point(at - Geo.origin("quarry") - AT)


static func mesh(part: String) -> Mesh:
	if not _made.has(part):
		_made[part] = Models.baked("great_works_" + part, make.bind(part))
	return _made[part]


static func make(part: String) -> Mesh:
	var kit := Worn.new(hash(part) % 1000)
	kit.reach = 1.3  # Its corners are metres deep, not centimetres.
	match part:
		"frame": _frame(kit)
		"wheel": _great_wheel(kit)
		"cog": _great_cog(kit, 2.6, 26, 6)
		"pinion": _great_cog(kit, 1.2, 12, 4)
	return kit.build()


## Its lamps are added to `lamps`, which the day dims.
func _init(lamps: Array[OmniLight3D] = []) -> void:
	name = "GreatWorks"
	_piece("frame", Vector3.ZERO)
	_wheel = _piece("wheel", WHEEL)
	_cog = _piece("cog", COG)
	_pinion = _piece("pinion", PINION)
	_solid()
	for spot: Array in LAMPS:
		var hung := MeshInstance3D.new()
		hung.mesh = Models.fitting("hung_lantern")
		hung.position = spot[0]
		hung.scale = Vector3.ONE * 1.5
		hung.visibility_range_end = 160.0
		add_child(hung)
		if spot[2] > 0.0:
			lamps.append(_light(spot[0] - Y * 0.64, spot[2], spot[3]))
	lamps.append(_light(Vector3(3.3, 2.5, -4.2), 2.6, 9.0, Color(1.0, 0.56, 0.27)))
	# The flume pours on the wheel, which carries the water round and drops it in the brook.
	var rows: Array = [[Vector3(0.7, 10.26, WHEEL.z), 0.9, 0.25], [Vector3(3.2, 10.08, WHEEL.z), 0.9, 0.35]]
	add_child(Water.node(Water.strip(rows, 3), Water.look()))
	rows = [[Vector3(WHEEL.x - 0.25, 10.08, WHEEL.z + 0.3), 0.9, 0.5], [Vector3(WHEEL.x, 9.9, WHEEL.z - 0.25), 1.0, 0.8]]
	for i in 9:
		var angle := PI / 2.0 + 0.22 + i * 0.155
		rows.append([WHEEL + Vector3(0, sin(angle), cos(angle)) * (REACH + 0.10 + i * 0.02), 1.15 + i * 0.03, 0.9])
	for i in 5:
		rows.append([WHEEL + Vector3(0, 0.3 - i * 1.25, -REACH - 0.30 - i * 0.05), 1.45 + i * 0.08, 0.98])
	add_child(Water.node(Water.strip(rows, 5), Water.look()))
	_air(SiteFx.mist(Vector3(WHEEL.x, 0.1, WHEEL.z - REACH - 0.4), 10), 70.0)
	_air(SiteFx.flame(Vector3(2.15, 2.05, -4.2)), 60.0)
	for at: Vector3 in [Vector3(-2.2, 20.4, -2.0), Vector3(-0.9, 17.6, -6.2)]:
		var smoke := SiteFx.smoke(at, 14)
		smoke.lifetime = 6.0
		smoke.scale_amount_min = 1.8
		smoke.scale_amount_max = 3.2
		_air(smoke, 260.0)


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or eye.global_position.distance_squared_to(global_position) > MOVES * MOVES:
		return
	_turned = fposmod(_turned + delta * PACE, TAU * 13.0)
	# The top of the wheel goes against the brook and its foot along with it.
	_wheel.rotation.x = -_turned
	_cog.rotation.x = -_turned
	_pinion.rotation.x = _turned * 26.0 / 12.0 + 0.16


func _piece(part: String, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(part)
	node.position = at
	node.visibility_range_end = SEEN
	add_child(node)
	return node


func _air(puff: CPUParticles3D, seen: float) -> void:
	puff.visibility_range_end = seen
	add_child(puff)


func _light(at: Vector3, bright: float, reach: float, color := Color(1.0, 0.68, 0.40)) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = bright
	lamp.omni_range = reach
	lamp.light_volumetric_fog_energy = 0.6
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 60.0
	lamp.distance_fade_length = 15.0
	lamp.set_meta("base_energy", bright)
	add_child(lamp)
	return lamp


func _solid() -> void:
	var body := StaticBody3D.new()
	body.set_meta("tag", "scenery")
	var boxes: Array = [[WHEEL, Vector3(1.9, REACH * 1.8, REACH * 1.5)], [Vector3(0.9, 2.3, -4.2), Vector3(2.4, 2.2, 2.6)], [Vector3(-1.3, 14.0, -6.9), Vector3(2.8, 3.0, 2.8)]]
	for deck: Array in DECKS:
		boxes.append([Vector3((deck[1] + deck[2]) / 2.0, deck[0], (deck[3] + deck[4]) / 2.0), Vector3(deck[2] - deck[1], 0.2, deck[4] - deck[3])])
	for z: float in _bays():
		boxes.append([Vector3(2.3, 4.0, z), Vector3(0.4, 9.5, 0.4)])
	for box: Array in boxes:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box[1]
		shape.position = box[0]
		body.add_child(shape)
	add_child(body)


static func _bays() -> Array[float]:
	return [-8.9, -5.4, -1.9, 0.4, 6.0, 8.9]


# --- The frame

## A hewn timber. Its ends are never quite where they should be.
static func _log(kit: Worn, from: Vector3, to: Vector3, wide := 0.3, name := "oak_beam") -> void:
	var luck := kit._luck
	var off := func() -> Vector3: return Vector3(luck.randf_range(-1, 1), luck.randf_range(-1, 1), luck.randf_range(-1, 1)) * wide * 0.2
	var up := Y if absf((to - from).normalized().y) < 0.9 else X
	kit.bar(from + off.call(), to + off.call(), wide * luck.randf_range(0.88, 1.12), wide * luck.randf_range(0.88, 1.12), up, name, 0.0, "oak_end", luck.randf_range(0.88, 1.0))


## Boards laid side by side along `run`, each as long as `across`, with gaps, steps and one or two missing.
static func _boards(kit: Worn, from: Vector3, run: Vector3, across: Vector3, wide := 0.3, name := "oak_board", lost := 0.03) -> void:
	var count := maxi(1, roundi(run.length() / wide))
	var face := run.cross(across).normalized()
	for i in count:
		if kit._luck.randf() < lost:
			continue
		var at := from + run * (i + 0.5) / count + face * kit._luck.randf_range(-0.015, 0.015)
		var a := kit._luck.randf_range(-0.03, 0.04)
		var b := kit._luck.randf_range(-0.03, 0.04)
		var skew := run.normalized() * kit._luck.randf_range(-0.02, 0.02)
		kit.bar(at - across * (0.5 + a) - skew, at + across * (0.5 + b) + skew, run.length() / count * kit._luck.randf_range(0.84, 0.97), 0.06, face, name, 0.0, "oak_end")


static func _rail(kit: Worn, from: Vector3, to: Vector3, posts: int) -> void:
	var before := Vector3.INF
	for i in posts + 1:
		var at := from.lerp(to, float(i) / posts)
		_log(kit, at - Y * 0.25, at + Y * kit._luck.randf_range(0.95, 1.15), 0.13)
		if before != Vector3.INF:
			_log(kit, before + Y * 0.92, at + Y * 0.92, 0.10)
			if kit._luck.randf() < 0.6:
				_log(kit, before + Y * 0.5, at + Y * 0.5, 0.08)
			else:  # Mended with rope.
				var low := before.lerp(at, 0.5) + Y * 0.36
				kit.pipe(before + Y * 0.55, low, 0.025, "rope", 5)
				kit.pipe(low, at + Y * 0.55, 0.025, "rope", 5)
		before = at


## A pipe through some points, with a collar where two lengths meet.
static func _pipe(kit: Worn, points: Array[Vector3], radius: float, name := "copper_plate") -> void:
	for i in points.size() - 1:
		var way := (points[i + 1] - points[i]).normalized()
		kit.turned(points[i], points[i + 1] - points[i], [Vector2(0, radius), Vector2(points[i].distance_to(points[i + 1]), radius)], name, 14)
		kit.turned(points[i] - way * radius, way, [Vector2(0, 0), Vector2(radius * 0.35, radius * 0.8), Vector2(radius, radius * 1.12), Vector2(radius * 1.65, radius * 0.8), Vector2(radius * 2.0, 0)], name, 14)
		for k in maxi(1, floori(points[i].distance_to(points[i + 1]) / 1.6)):
			kit.hoop(points[i] + way * (0.5 + k * 1.6), way, radius * 1.05, 0.09, 0.03, "iron_bar", 14)


static func _barrel(kit: Worn, at: Vector3, tall := 0.95) -> void:
	var wide := tall * 0.33
	kit.turned(at, Y, [Vector2(0, 0), Vector2(0, wide * 0.84), Vector2(tall * 0.25, wide * 0.97), Vector2(tall * 0.5, wide), Vector2(tall * 0.75, wide * 0.97), Vector2(tall, wide * 0.84), Vector2(tall, wide * 0.74), Vector2(tall * 0.96, wide * 0.72), Vector2(tall * 0.96, 0)], "oak_board", 14, 0.006)
	for f: float in [0.08, 0.3, 0.7, 0.92]:
		kit.hoop(at + Y * tall * f, Y, wide * (0.90 if f < 0.1 or f > 0.9 else 1.0), 0.05, 0.016, "iron_bar", 14)


static func _crate(kit: Worn, at: Vector3, size := 0.9, turn := 0.0) -> void:
	var before := kit.here
	kit.here = before * Transform3D(Basis(Y, turn), at)
	var half := size / 2.0
	for side in 4:
		var way := Basis(Y, side * PI / 2.0)
		_boards(kit, way * Vector3(-half, half, half), way * Vector3(size, 0, 0), Y * size, size / 4.0, "oak_board", 0.0)
		_log(kit, way * Vector3(-half, 0, half), way * Vector3(-half, size + 0.03, half), 0.11)
	_boards(kit, Vector3(-half, size * 0.97, 0), X * size, Z * size, size / 4.0, "oak_board", 0.0)
	kit.here = before


static func _frame(kit: Worn) -> void:
	var luck := kit._luck
	var bays := _bays()
	# Legs: the front row stands in the brook, the back row on the bank and the ledges of the cliff.
	for z: float in bays:
		_log(kit, Vector3(2.5, -2.4, z), Vector3(2.3, 5.0, z), 0.44)
		_log(kit, Vector3(2.3, 4.6, z), Vector3(2.25, 8.8, z), 0.40)
		_log(kit, Vector3(-0.3, -1.0, z), Vector3(-0.5, 8.8, z), 0.40)
		kit.band(Vector3(2.31, 4.75, z), Y, X, 0.44, 0.44, 0.13)
		kit.stone(Vector3(2.5, -0.95, z), Vector3(0.55, 0.65, -0.55), "loose_rock", 0.55, 0.16, Basis(Y, z), 4)
		if z < 5.0:
			_log(kit, Vector3(1.6, 8.5, z), Vector3(1.45, 12.6, z), 0.36)
			_log(kit, Vector3(-1.4, 1.5, z), Vector3(-1.5, 12.6, z), 0.34)
			_log(kit, Vector3(-3.9, 1.8, z), Vector3(-3.9, 12.6, z), 0.34)
			kit.band(Vector3(1.5, 12.2, z), Y, X, 0.36, 0.36, 0.12)
	# Beams under each deck, struts and crossed braces between the legs.
	for deck: Array in DECKS:
		var low: float = deck[0] - 0.24
		for x: float in [deck[1] + 0.3, deck[2] - 0.3]:
			_log(kit, Vector3(x, low, deck[3] - 0.35), Vector3(x, low, deck[4] + 0.35), 0.30)
		for z: float in bays:
			if z > deck[3] - 0.5 and z < deck[4] + 0.5:
				_log(kit, Vector3(deck[1] - 0.2, low - 0.28, z), Vector3(deck[2] + 0.55, low - 0.28, z), 0.28)
				_log(kit, Vector3(deck[2] - 0.5, low - 1.5, z), Vector3(deck[2] + 0.35, low - 0.35, z), 0.19)
		_boards(kit, Vector3((deck[1] + deck[2]) / 2.0, deck[0], deck[3]), Vector3(0, 0, deck[4] - deck[3]), Vector3(deck[2] - deck[1], 0, 0), 0.32, "oak_board", 0.02)
	for i in bays.size() - 1:
		var a := bays[i]
		var b := bays[i + 1]
		for story: Array in [[-0.4, 4.2, 2.42], [5.1, 8.1, 2.2], [9.0, 11.9, 1.5]]:
			if story[0] > 8.5 and b > 5.0:
				continue
			if story[0] < 0.0 and a < -5.0 and b > -5.5:
				continue  # The furnace door.
			var up := luck.randf() < 0.5
			_log(kit, Vector3(story[2] - 0.12, story[0] if up else story[1], a), Vector3(story[2] - 0.12, story[1] if up else story[0], b), 0.20)
			if b - a > 2.6:
				_log(kit, Vector3(story[2] + 0.02, story[1] if up else story[0], a), Vector3(story[2] + 0.02, story[0] if up else story[1], b), 0.18)
				kit.nut(Vector3(story[2] + 0.11, (story[0] + story[1]) / 2.0, (a + b) / 2.0), X, 0.05)
	_sheds(kit)
	_furnace(kit, Vector3(0.9, 1.36, -4.2))
	_still(kit, Vector3(-1.3, 12.56, -6.9))
	_flume(kit)
	_gearing(kit)
	# Rails along the open edges, except where something passes.
	_rail(kit, Vector3(2.9, 1.3, -6.3), Vector3(2.9, 1.3, -9.1), 2)
	_rail(kit, Vector3(2.4, 4.9, 9.0), Vector3(2.4, 4.9, 7.9), 1)
	_rail(kit, Vector3(2.4, 4.9, -0.9), Vector3(2.4, 4.9, -5.6), 3)
	_rail(kit, Vector3(2.5, 8.7, 9.0), Vector3(2.5, 8.7, 4.3), 3)
	_rail(kit, Vector3(2.5, 8.7, 2.2), Vector3(2.5, 8.7, -1.5), 2)
	_rail(kit, Vector3(2.5, 8.7, -7.0), Vector3(2.5, 8.7, -9.0), 1)
	_rail(kit, Vector3(1.6, 12.5, 4.4), Vector3(1.6, 12.5, -9.0), 7)
	_rail(kit, Vector3(-4.0, 12.5, 4.5), Vector3(1.6, 12.5, 4.5), 3)
	_rail(kit, Vector3(0.5, 15.9, 0.3), Vector3(0.5, 15.9, -4.3), 3)
	_rail(kit, Vector3(-4.1, 15.9, 0.3), Vector3(0.5, 15.9, 0.3), 3)
	_rail(kit, Vector3(-0.6, 4.9, 9.1), Vector3(2.4, 4.9, 9.1), 2)
	_rail(kit, Vector3(-1.4, 8.7, 9.1), Vector3(2.4, 8.7, 9.1), 2)
	# Ladders from deck to deck.
	for climb: Array in [[Vector3(2.0, 1.3, -8.2), Vector3(1.2, 5.9, -8.2)], [Vector3(2.0, 4.9, 7.2), Vector3(1.2, 9.7, 7.2)], [Vector3(1.9, 8.7, -0.2), Vector3(1.0, 13.5, -0.2)], [Vector3(0.9, 12.5, -2.8), Vector3(0.2, 16.9, -2.8)]]:
		for side: float in [-0.26, 0.26]:
			_log(kit, climb[0] + Z * side, climb[1] + Z * side, 0.10)
		for i in 12:
			var at: Vector3 = climb[0].lerp(climb[1], (i + 0.7) / 12.5)
			kit.bar(at - Z * 0.33, at + Z * 0.33, 0.06, 0.05, Y, "oak_beam", 0.0, "oak_end")
	# What people left standing about.
	for at: Vector3 in [Vector3(2.3, 1.33, -7.4), Vector3(1.6, 1.33, -7.9), Vector3(2.1, 4.93, -2.3), Vector3(2.0, 8.73, 8.4), Vector3(1.4, 8.73, 8.6), Vector3(1.2, 12.53, 3.9), Vector3(1.1, 12.53, -3.6), Vector3(0.1, 15.93, -3.9)]:
		_barrel(kit, at, luck.randf_range(0.85, 1.1))
	_crate(kit, Vector3(1.8, 4.96, -3.4), 0.85, 0.3)
	_crate(kit, Vector3(1.9, 8.76, 5.2), 1.0, -0.2)
	_crate(kit, Vector3(1.7, 9.76, 5.1), 0.7, 0.4)
	_crate(kit, Vector3(0.8, 12.56, -8.3), 0.9, 0.15)
	for i in 10:  # Ore that waits for the furnace.
		var size := luck.randf_range(0.14, 0.3)
		kit.stone(Vector3(2.3 + luck.randf_range(-0.5, 0.5), 1.36 + size * 0.6, 2.6 + luck.randf_range(-0.5, 0.4)), Vector3(size, size * 0.8, size), "iron_ore", 0.4, 0.2, Basis(Y, i), 3)
	# A bracket for each lantern.
	for spot: Array in LAMPS:
		var hook: Vector3 = spot[0]
		var post := Vector3(hook.x, hook.y, spot[1])
		kit.bar(post + Y * 0.07, hook + Y * 0.07 + Z * 0.1 * signf(hook.z - post.z), 0.11, 0.12, Y, "oak_beam", 0.0, "oak_end")
		_log(kit, post - Y * 0.5, hook.lerp(post, 0.3) + Y * 0.03, 0.09)
		kit.hoop(hook + Y * 0.01, X, 0.035, 0.014, 0.01, "iron_bar", 10)
	# A jib over the brook, with a crate of ore on its rope.
	_log(kit, Vector3(-3.0, 15.4, 2.6), Vector3(5.3, 16.5, 2.4), 0.30)
	_log(kit, Vector3(1.3, 12.5, 2.5), Vector3(1.3, 16.0, 2.5), 0.32)
	_log(kit, Vector3(1.3, 13.8, 2.5), Vector3(3.6, 16.1, 2.45), 0.20)
	kit.turned(Vector3(5.0, 16.0, 2.5), Z, [Vector2(0, 0), Vector2(0, 0.38), Vector2(0.05, 0.38), Vector2(0.09, 0.30), Vector2(0.13, 0.38), Vector2(0.18, 0.38), Vector2(0.18, 0)], "iron_plate", 18)
	kit.pipe(Vector3(5.38, 12.9, 2.4), Vector3(5.38, 16.0, 2.4), 0.035, "rope", 6)
	kit.pipe(Vector3(4.8, 16.3, 2.4), Vector3(0.6, 13.2, 2.5), 0.035, "rope", 6)
	kit.coil(Vector3(0.5, 13.2, 3.1), Vector3(0.5, 13.2, 1.9), 0.24, 0.045, "rope", 12)
	for z: float in [1.75, 3.25]:
		_log(kit, Vector3(0.5, 12.5, z), Vector3(0.5, 13.7, z), 0.20)
	_crate(kit, Vector3(5.38, 11.0, 2.4), 1.1, 0.5)
	for side in 4:
		kit.pipe(Vector3(5.38, 12.1, 2.4) + Basis(Y, side * PI / 2.0 + 0.5) * Vector3(0.5, 0, -0.5), Vector3(5.38, 12.95, 2.4), 0.025, "rope", 5)


## The rooms: boarded walls with lit windows, plank roofs, chimneys and faded awnings.
static func _sheds(kit: Worn) -> void:
	# At the back of the second and third decks, so that nobody sees through to bare rock.
	for wall: Array in [[4.96, 3.6, 6.0, 9.0], [4.96, 3.6, -9.0, -1.9], [8.76, 3.6, 4.8, 9.0], [8.76, 3.6, -9.0, 1.2], [12.56, 2.9, -4.4, 0.4]]:
		var x := -0.9 if wall[0] < 8.0 else (-1.2 if wall[0] < 12.0 else -1.6)
		_boards(kit, Vector3(x, wall[0] + wall[1] / 2.0, wall[2]), Z * (wall[3] - wall[2]), Y * wall[1], 0.34, "oak_board", 0.04)
		_log(kit, Vector3(x + 0.1, wall[0] + wall[1] * 0.55, wall[2]), Vector3(x + 0.1, wall[0] + wall[1] * 0.55, wall[3]), 0.16)
	# The end room on the second deck stands forward, with a door and a window towards the brook.
	_boards(kit, Vector3(1.9, 6.6, -6.0), Z * -0.9, Y * 3.3, 0.3)
	_boards(kit, Vector3(1.9, 5.5, -6.9), Z * -1.2, Y * 1.1, 0.3)
	_boards(kit, Vector3(1.9, 7.85, -6.9), Z * -1.2, Y * 0.8, 0.3)
	_boards(kit, Vector3(1.9, 6.6, -8.1), Z * -0.9, Y * 3.3, 0.3)
	_boards(kit, Vector3(0.5, 6.6, -9.05), X * 2.7, Y * 3.3, 0.3)
	_window(kit, Vector3(1.9, 6.75, -7.5), 1.2, 1.3)
	_window(kit, Vector3(-1.05, 10.6, 7.0), 1.1, 1.1)
	_window(kit, Vector3(-1.05, 10.6, -3.4), 1.3, 1.1)
	_window(kit, Vector3(-1.45, 14.0, -1.2), 1.0, 1.0)
	# The roof over the top deck's shed, and the lookout above it.
	for z: float in [-4.3, -2.0, 0.3]:
		_log(kit, Vector3(0.3, 15.8, z), Vector3(0.3, 18.5, z), 0.24)
		_log(kit, Vector3(-3.9, 15.8, z), Vector3(-3.9, 19.3, z), 0.24)
		_log(kit, Vector3(-4.3, 19.35, z), Vector3(1.3, 18.25, z), 0.20)
		_log(kit, Vector3(0.3, 12.5, z), Vector3(0.3, 15.8, z), 0.26)
	_boards(kit, Vector3(-1.5, 18.95, 0.9), Z * -5.8, Vector3(5.9, -1.15, 0), 0.36, "oak_planks", 0.03)
	_boards(kit, Vector3(-3.7, 17.4, 0.3), Z * -4.6, Y * 3.0, 0.34)
	# A lean-to roof over the third deck's end.
	for z: float in [5.0, 6.9, 8.9]:
		_log(kit, Vector3(1.9, 8.7, z), Vector3(1.9, 11.3, z), 0.22)
		_log(kit, Vector3(-1.5, 12.5, z), Vector3(2.9, 11.2, z), 0.18)
	_boards(kit, Vector3(0.75, 11.98, 9.3), Z * -4.7, Vector3(4.7, -1.4, 0), 0.36, "oak_planks", 0.03)
	for cloth: Array in [[Vector3(2.4, 11.9, -0.6), Z * -4.4, Vector3(1.3, -1.6, 0)], [Vector3(2.4, 8.1, -5.9), Z * -3.2, Vector3(1.1, -1.4, 0)], [Vector3(1.0, 18.1, -0.2), Z * -3.4, Vector3(1.1, -1.3, 0)], [Vector3(2.9, 4.55, -6.3), Z * -2.5, Vector3(1.0, -1.1, 0)], [Vector3(1.5, 15.3, -4.9), Z * -3.9, Vector3(1.2, -1.4, 0)]]:
		kit.soot = 0.4
		Works._cloth(kit, cloth[0], cloth[1], cloth[2], "red_cloth", 0.12)
		kit.soot = 0.0
		var run: Vector3 = cloth[1]
		var fall: Vector3 = cloth[2]
		for f: float in [0.03, 0.97]:
			_log(kit, cloth[0] + run * f - Y * 1.1, cloth[0] + run * f + fall * 0.97 - Y * 0.04, 0.09)
			_log(kit, cloth[0] + run * f - Y * 0.05, cloth[0] + run * f + fall - Y * 0.05, 0.08)
	_log(kit, Vector3(1.5, 12.5, -4.9), Vector3(1.5, 15.4, -4.9), 0.2)
	_log(kit, Vector3(1.5, 12.5, -8.8), Vector3(1.5, 15.4, -8.8), 0.2)
	_log(kit, Vector3(1.5, 15.35, -4.7), Vector3(1.5, 15.35, -9.0), 0.18)


## A window in a wall that faces +x: a frame, crossed bars, and firelight behind grimy panes.
static func _window(kit: Worn, at: Vector3, wide: float, tall: float) -> void:
	kit.bar(at - Y * tall / 2.0 - X * 0.04, at + Y * tall / 2.0 - X * 0.04, wide, 0.03, X, "charcoal", 0.0)
	# The glow of a lamp glass (lamp_light.gdshader), ten times as big.
	var corners: Array = []
	for corner: Vector2 in [Vector2(0.5, -0.5), Vector2(-0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		corners.append([at + Vector3(0.01, corner.y * tall, corner.x * wide), X, Vector2(corner.x * wide, corner.y * tall - 0.1) * 0.1, Vector2.ZERO])
	kit._face(kit._tool("lamp_light"), corners)
	for side: float in [-1.0, 1.0]:
		_log(kit, at + Vector3(0.05, -tall / 2.0 - 0.1, side * wide / 2.0), at + Vector3(0.05, tall / 2.0 + 0.1, side * wide / 2.0), 0.15)
		_log(kit, at + Vector3(0.06, side * tall / 2.0, -wide / 2.0 - 0.15), at + Vector3(0.06, side * tall / 2.0, wide / 2.0 + 0.15), 0.15)
	for f: float in [-0.17, 0.17]:
		kit.bar(at + Vector3(0.03, -tall / 2.0, f * wide), at + Vector3(0.03, tall / 2.0, f * wide), 0.05, 0.05, X, "oak_beam", 0.0)
	kit.bar(at + Vector3(0.035, 0, -wide / 2.0), at + Vector3(0.035, 0, wide / 2.0), 0.05, 0.05, X, "oak_beam", 0.0)


## A round stone furnace on a rubble pier, with a brick arch and a fire that faces the brook.
static func _furnace(kit: Worn, at: Vector3) -> void:
	var luck := kit._luck
	kit.turned(at - Y * 2.6, Y, [Vector2(0, 1.35), Vector2(2.6, 1.25)], "loose_rock", 18, 0.05)
	kit.soot = 0.45
	kit.turned(at, Y, [Vector2(0, 1.08), Vector2(1.5, 1.02), Vector2(2.2, 0.72), Vector2(2.7, 0.40), Vector2(3.0, 0.34)], "loose_rock", 20, 0.02)
	for course: Array in [[-1.9, 1.38], [-1.2, 1.36], [-0.5, 1.33], [0.18, 1.14], [0.52, 1.13], [0.86, 1.11], [1.20, 1.08], [1.54, 1.0], [1.86, 0.88], [2.16, 0.72], [2.44, 0.55]]:
		var count := maxi(8, roundi(course[1] * TAU / (0.55 if course[0] > 0.0 else 0.8)))
		for i in count:
			var angle: float = (i + 0.5 * (roundi(course[0] * 10) % 2) + luck.randf_range(-0.1, 0.1)) * TAU / count
			var out := Vector3(cos(angle), 0, sin(angle))
			if course[0] > 0.0 and course[0] < 1.3 and out.x > 0.75:
				continue  # The mouth.
			if course[0] < 0.0 and out.x < -0.3:
				continue  # Against the cliff.
			kit.soot = clampf(0.2 + course[0] * 0.2 + maxf(0.0, out.x) * 0.3 * float(course[0] > 1.0), 0.0, 0.9)
			kit.stone(at + out * course[1] + Y * course[0], Vector3(0.14, 0.20 if course[0] > 0.0 else 0.38, course[1] * PI / count * luck.randf_range(0.95, 1.1)), "loose_rock", 0.5, 0.14, Basis(Y, -angle), 3)
	kit.soot = 0.7
	for side: float in [-1.0, 1.0]:
		for i in 3:
			kit.bar(at + Vector3(0.75, 0.12 + i * 0.22, side * 0.72), at + Vector3(1.38, 0.12 + i * 0.22, side * 0.72), 0.26, 0.20, Y, "furnace_brick", 0.0)
	for i in 11:
		var angle := PI * i / 10.0
		var out := Vector3(0, sin(angle), cos(angle))
		kit.bar(at + Vector3(0.75, 0.68, 0) + out * 0.72, at + Vector3(1.40, 0.68, 0) + out * 0.72, 0.26, 0.19, out.cross(X), "furnace_brick", 0.0)
	kit.soot = 0.0
	kit.turned(at + Vector3(1.0, 0.62, 0), X, [Vector2(0, 0), Vector2(0, 0.66)], "embers", 16)
	for i in 16:
		var size := luck.randf_range(0.09, 0.17)
		kit.stone(at + Vector3(1.15 + luck.randf_range(-0.05, 0.12), 0.12 + (i % 3) * 0.13, luck.randf_range(-0.5, 0.5)), Vector3(size, size * 0.8, size), "embers" if i % 3 else "charcoal", 0.4, 0.2, Basis(Y, i), 2)
	for y: float in [0.05, 1.42, 2.35]:
		kit.hoop(at + Y * y, Y, 1.24 if y < 2.0 else 0.72, 0.12, 0.04, "iron_bar", 24)
	# Its flue: copper, up the front of the sheds and out above the roof.
	kit.soot = 0.5
	_pipe(kit, [at + Y * 2.8, at + Y * 3.5, Vector3(-0.3, 5.6, -2.9), Vector3(-0.3, 12.2, -2.9), Vector3(-2.2, 13.6, -2.0), Vector3(-2.2, 20.0, -2.0)], 0.30)
	kit.turned(Vector3(-2.2, 19.8, -2.0), Y, [Vector2(0, 0.34), Vector2(0.25, 0.44), Vector2(0.5, 0.40), Vector2(0.5, 0.3)], "copper_plate", 16)
	kit.soot = 0.0


## The copper still on the top deck: riveted belly, domed shoulder, and a neck that bends down to the cogs.
static func _still(kit: Worn, at: Vector3) -> void:
	for i in 7:
		var out := Vector3(cos(i * TAU / 7.0), 0, sin(i * TAU / 7.0))
		kit.stone(at + out * 1.15 + Y * 0.22, Vector3(0.24, 0.26, -0.46), "loose_rock", 0.6, 0.12, Basis(Y, -i * TAU / 7.0), 3)
	kit.turned(at + Y * 0.3, Y, [Vector2(0, 0), Vector2(0, 1.15), Vector2(0.12, 1.34), Vector2(1.5, 1.38), Vector2(1.62, 1.44), Vector2(1.72, 1.38), Vector2(2.15, 1.12), Vector2(2.5, 0.72), Vector2(2.72, 0.44), Vector2(3.3, 0.34), Vector2(3.3, 0.0)], "copper_plate", 28, 0.008)
	for y: float in [0.55, 1.15, 1.92]:
		kit.hoop(at + Y * y, Y, 1.40 if y < 1.8 else 1.45, 0.11, 0.035, "iron_bar", 28)
		for i in 18:
			var out := Vector3(cos(i * TAU / 18.0), 0, sin(i * TAU / 18.0))
			kit.rivet(at + Y * y + out * (1.43 if y < 1.8 else 1.48), out, "iron_bar", 0.035)
	# A gauge, a hatch and a tap.
	kit.turned(at + Vector3(1.38, 1.55, -0.5), X, [Vector2(0, 0), Vector2(0, 0.17), Vector2(0.08, 0.17), Vector2(0.09, 0.13), Vector2(0.06, 0)], "brass", 16)
	kit.turned(at + Vector3(1.34, 0.95, 0.3), X, [Vector2(0, 0), Vector2(0, 0.34), Vector2(0.07, 0.32), Vector2(0.09, 0)], "iron_plate", 16)
	_pipe(kit, [at + Y * 3.5, at + Vector3(0, 3.95, 0), at + Vector3(0.5, 4.3, 0), at + Vector3(2.1, 4.1, -0.2), at + Vector3(3.25, 3.3, -0.3), at + Vector3(3.3, -2.6, -0.4), at + Vector3(2.4, -3.4, -0.4)], 0.24)
	_pipe(kit, [at + Vector3(0.4, 2.4, -0.7), at + Vector3(0.4, 4.8, -0.7)], 0.13, "iron_plate")


## A tub that a pipe fills from the brook, and the trough from it to the top of the wheel.
static func _flume(kit: Worn) -> void:
	var tub := Vector3(-0.3, 8.9, WHEEL.z)
	for side: float in [-1.0, 1.0]:
		_log(kit, tub + Vector3(-1.4, -0.05, side * 0.8), tub + Vector3(1.4, -0.05, side * 0.8), 0.24)
	kit.grease = 0.3
	kit.turned(tub + Y * 0.1, Y, [Vector2(0, 0), Vector2(0, 1.32), Vector2(1.95, 1.22), Vector2(1.95, 1.10), Vector2(1.6, 1.08), Vector2(1.6, 0)], "oak_board", 26, 0.012)
	for y: float in [0.3, 1.0, 1.75]:
		kit.hoop(tub + Y * y, Y, 1.335 - y * 0.05, 0.10, 0.035, "iron_bar", 26)
	kit.grease = 0.0
	_pipe(kit, [Vector3(1.5, -0.8, 8.3), Vector3(1.5, 7.2, 8.3), Vector3(0.6, 11.4, 6.0), Vector3(-0.1, 11.5, WHEEL.z + 0.5), Vector3(-0.1, 10.5, WHEEL.z + 0.5)], 0.16)
	var from := Vector3(0.9, 10.05, WHEEL.z)
	var to := Vector3(WHEEL.x - 0.5, 9.84, WHEEL.z)
	kit.grease = 0.3
	kit.bar(from, to, 1.05, 0.08, Y, "oak_planks", 0.0, "oak_end")
	for side: float in [-1.0, 1.0]:
		kit.bar(from + Vector3(0, 0.26, side * 0.52), to + Vector3(0.0, 0.26, side * 0.52), 0.5, 0.07, Z * side, "oak_planks", 0.0, "oak_end")
	kit.grease = 0.0
	for x: float in [1.2, 2.1, 3.2]:
		var low := lerpf(10.05, 9.84, (x - 0.9) / 2.8)
		_log(kit, Vector3(x, low - 0.12, WHEEL.z - 0.75), Vector3(x, low - 0.12, WHEEL.z + 0.75), 0.15)
		for side: float in [-1.0, 1.0]:
			_log(kit, Vector3(x, low - 0.15, WHEEL.z + side * 0.64), Vector3(x, low + 0.62, WHEEL.z + side * 0.62), 0.12)
			if x < 2.2:
				_log(kit, Vector3(x, 8.7, WHEEL.z + side * 0.85), Vector3(x, low - 0.1, WHEEL.z + side * 0.6), 0.17)
	for side: float in [-1.0, 1.0]:
		_log(kit, Vector3(2.35, 8.2, WHEEL.z + side * 0.5), Vector3(3.3, 9.7, WHEEL.z + side * 0.5), 0.16)


## Axles and their bearings, and the belt that takes the wheel's turning up to the cogs.
static func _gearing(kit: Worn) -> void:
	# An outer bearing for the great wheel, on two legs in the brook.
	for side: float in [-1.0, 1.0]:
		_log(kit, Vector3(5.45, -2.2, WHEEL.z + side * 2.0), Vector3(5.4, WHEEL.y - 0.2, WHEEL.z + side * 0.3), 0.34)
	_log(kit, Vector3(5.42, 1.3, WHEEL.z - 1.35), Vector3(5.42, 1.3, WHEEL.z + 1.35), 0.24)
	kit.bar(Vector3(5.42, WHEEL.y - 0.28, WHEEL.z - 0.75), Vector3(5.42, WHEEL.y - 0.28, WHEEL.z + 0.75), 0.44, 0.32, Y, "oak_beam", 0.0, "oak_end")
	kit.grease = 0.7
	kit.hoop(Vector3(5.42, WHEEL.y, WHEEL.z), X, 0.20, 0.34, 0.12, "iron_plate", 16)
	for axle: Array in [[WHEEL, -0.8, 5.75, 0.17], [COG, -0.9, 3.75, 0.13], [PINION, 1.0, 3.7, 0.10]]:
		var at: Vector3 = axle[0]
		kit.pipe(Vector3(axle[1], at.y, at.z), Vector3(axle[2], at.y, at.z), axle[3], "iron_bar", 12)
		kit.hoop(Vector3(2.3, at.y, at.z), X, axle[3] + 0.05, 0.46, 0.14, "iron_plate", 14)
	kit.grease = 0.0
	for at: Vector3 in [COG, PINION, WHEEL]:
		_log(kit, Vector3(2.3, at.y - 0.36, at.z - 2.4 if at != PINION else at.z - 2.1), Vector3(2.3, at.y - 0.36, at.z + 2.4 if at != PINION else at.z + 1.7), 0.32)
	# Two drums and a long leather belt, patched once or twice.
	var low := Vector3(1.75, WHEEL.y, WHEEL.z)
	var high := Vector3(1.75, COG.y, COG.z)
	for drum: Array in [[low, 0.95], [high, 0.62]]:
		kit.turned(drum[0] - X * 0.28, X, [Vector2(0, 0), Vector2(0, drum[1]), Vector2(0.05, drum[1] + 0.05), Vector2(0.1, drum[1]), Vector2(0.28, drum[1] + 0.02), Vector2(0.46, drum[1]), Vector2(0.51, drum[1] + 0.05), Vector2(0.56, drum[1]), Vector2(0.56, 0)], "oak_board", 20)
	var along := (high - low).normalized()
	var out := along.cross(X).normalized()
	for side: float in [-1.0, 1.0]:
		kit.bar(low + out * side * 0.98, high + out * side * 0.65, 0.34, 0.025, out * side, "leather", 0.0)
	for f: float in [0.35, 0.72]:
		kit.bar(low.lerp(high, f) + out * (0.99 - f * 0.33) - along * 0.2, low.lerp(high, f) + out * (0.99 - f * 0.33) + along * 0.2, 0.30, 0.05, out, "leather", 0.0)


# --- What turns. Each is made round its own axle, which lies along x.

static func _great_wheel(kit: Worn) -> void:
	var spokes := 12
	kit.grease = 0.35
	kit.turned(-X * 0.85, X, [Vector2(0, 0), Vector2(0, 0.46), Vector2(0.05, 0.52), Vector2(1.65, 0.52), Vector2(1.7, 0.46), Vector2(1.7, 0)], "oak_beam", 12, 0.01)
	for x: float in [-0.78, -0.3, 0.3, 0.78]:
		kit.hoop(X * x, X, 0.54, 0.12, 0.05, "iron_bar", 20)
	for side: float in [-1.0, 1.0]:
		var at := X * side * 0.62
		var face := X * side
		for i in spokes:
			var angle := i * TAU / spokes
			var out := Vector3(0, cos(angle), sin(angle))
			var on := face.cross(out)
			kit.bar(at + out * 0.4, at + out * (REACH - 0.25), 0.34, 0.2, X, "oak_beam", 0.0, "oak_end", 0.8)
			kit.nut(at + out * 0.72 + face * 0.1, face, 0.05)
			# The rim is cut from thick boards, with iron plates over the joints.
			for ring: Array in [[REACH - 0.62, REACH], [2.35, 2.62]]:
				kit.turned(at - X * 0.08, X, [Vector2(0, ring[0]), Vector2(0, ring[1]), Vector2(0.16, ring[1]), Vector2(0.16, ring[0]), Vector2(0, ring[0])], "oak_planks", 4, 0.0, TAU / spokes - 0.008, angle + 0.004)
			kit.strap(at + out * (REACH - 0.31) + face * 0.10 - on * 0.45, at + out * (REACH - 0.31) + face * 0.10 + on * 0.45, 0.24, face, 4, "iron_bar", 0.03)
	# The sole behind the buckets, and the buckets.
	for i in 30:
		var angle := (i + 0.5) * TAU / 30
		var out := Vector3(0, cos(angle), sin(angle))
		var on := X.cross(out)
		kit.bar(out * (REACH - 0.64) - X * 0.56, out * (REACH - 0.64) + X * 0.56, 0.92, 0.06, out, "oak_board", 0.0)
		kit.bar(out * (REACH - 0.28) - X * 0.70, out * (REACH - 0.28) + X * 0.70, 0.62, 0.07, (on + out * 0.35).normalized(), "oak_board", 0.0, "oak_end")
	kit.grease = 0.0


## A wooden cog with iron tyres and pegged teeth.
static func _great_cog(kit: Worn, radius: float, teeth: int, spokes: int) -> void:
	var deep := 0.30
	var rim := radius - deep
	for side: float in [-1.0, 1.0]:
		kit.turned(X * side * 0.16 - X * 0.06, X, [Vector2(0, rim * 0.80), Vector2(0, rim), Vector2(0.12, rim), Vector2(0.12, rim * 0.80), Vector2(0, rim * 0.80)], "oak_planks", 36)
		kit.hoop(X * side * 0.17, X, rim, 0.09, 0.03, "iron_bar", 36)
	for i in teeth:
		var angle := i * TAU / teeth
		var out := Vector3(0, cos(angle), sin(angle))
		kit.bar(out * (rim - 0.12), out * radius, 0.30, 0.30, X, "oak_beam", 0.0, "oak_end", 0.62)
	for i in spokes:
		var angle := i * TAU / spokes
		var out := Vector3(0, cos(angle), sin(angle))
		kit.bar(out * 0.15, out * rim * 0.86, radius * 0.13, 0.24, X, "oak_beam", 0.0, "", 0.85)
		kit.nut(out * rim * 0.88 + X * 0.22, X, 0.045)
	kit.grease = 0.6
	kit.turned(-X * 0.34, X, [Vector2(0, 0), Vector2(0, radius * 0.15), Vector2(0.08, radius * 0.19), Vector2(0.60, radius * 0.19), Vector2(0.68, radius * 0.15), Vector2(0.68, 0)], "iron_plate", 16)
	kit.grease = 0.0
