extends Node
## Riding a mine cart: E gets on, W and S pump it along or drag a foot, A and D lean, Space jumps off.
## Up to four goblins fit, and they pump and brake together. Too fast for a corner, or for the end of
## the track, and whoever doesn't lean in or brake is thrown off. Nobody loses anything by it.
## The host's rules roll the cart (../factory/rules/src/ride.rs). This only says what the rider does.

const World := preload("res://world.gd")
const SEATS: Array[Vector2] = [Vector2(0.4, -0.35), Vector2(-0.4, 0.35), Vector2(0.4, 0.35), Vector2(-0.4, -0.35)]
const BED_EDGE := 0.55  # How far out the edge of the bare bed is.
const ORE_TOP := 0.2  # Above the middle of a bin.
const EYE := 0.68  # Above the seat.
const SEND_EVERY := 0.1
const REACH := 4.0
const HOLDS := 9.0  # How hard a corner can pull at a rider who sits up straight, in m/s².
const LEANING := 8.0  # What leaning into it adds.
const LEANING_OUT := 4.0  # And what leaning the wrong way costs.
const CRASH := 4.0  # Losing this much speed at once, in m/s, throws the riders over the front.

var game: Node3D
var riding := 0  # The cart that the player here sits on.
var seat := 0
var others: Dictionary = {}  # peer id -> {cart, seat, lean}

var _wait := 0.0
var _since := 0.0  # Seconds aboard.
var _spot: Dictionary = {}  # The seat, as _spots() gives it.
var _facing := 0.0
var _ahead := 1.0  # Which way along the cart the rider looks.
var _lean := 0
var _braking := false  # Until the key is let go, so that it stops instead of going back.
var _going := Vector3.ZERO
var _pulled := Vector3.ZERO  # Which way the corner turns them, and how hard.
var _others_spots: Dictionary = {}  # peer id -> as _spot


func _ready() -> void:
	var before: Callable = game.builder.interact
	game.builder.interact = func() -> bool:
		if riding != 0:
			get_off()
			return true
		return (before.is_valid() and before.call()) or get_on(cart_at(game.builder.aimed_id))


## The cart that this is, or whose deck it is. Otherwise 0.
func cart_at(id: int) -> int:
	var world: World = game.world
	var kind: String = world.part(id).get("k", "")
	if kind == "deck" and world.part(world.driver_of(id)).get("k") == "rail":
		return world.load_of(world.driver_of(id))
	return id if kind == "cart" else 0


## True if that was a cart, even if there is no getting on it.
func get_on(cart: int) -> bool:
	if cart == 0:
		return false
	var world: World = game.world
	var rail := world.driver_of(cart)
	if world.part(rail).get("k") != "rail":
		game.builder.message = "It needs a track to run on."
	elif game.player.global_position.distance_to(world.pose(cart).origin) > REACH:
		game.builder.message = "Move closer first."
	elif _free_seat(cart) < 0:
		game.builder.message = "That cart is full."
	else:
		riding = cart
		_sit_at(_free_seat(cart))
		_wait = 0.0
		_since = 0.0
		_lean = 0
		_going = Vector3.ZERO
		_pulled = Vector3.ZERO
		_facing = world.pose(cart).basis.get_euler().y
		game.player.riding = true
		game.player.seat_eye = EYE
		game.player.velocity = Vector3.ZERO
		game.builder.message = "Lean into corners with A and D, and mind the end of the track." if world.motor_of(rail) == 0 \
				else "The winch does the work here. Press O on the winch to take its rope off, and the cart is yours to ride."
	return true


func _sit_at(number: int) -> void:
	seat = number
	_spot = _spots(riding)[seat]


## The nearest seat to the player that nobody has, or -1.
func _free_seat(cart: int) -> int:
	var best := -1
	var near := INF
	var spots := _spots(cart)
	for i in SEATS.size():
		if spots[i].is_empty():
			continue
		if others.values().any(func(other: Dictionary) -> bool: return other.cart == cart and other.seat == i):
			continue
		var at: Vector3 = _place(cart, spots[i])
		if at.distance_to(game.player.position) < near:
			near = at.distance_to(game.player.position)
			best = i
	return best


## The four seats, each {at, way, perch} as the cart sees it: where, which way the rider's front goes
## (x is along the track, and turns with the rider), and Goblin.perch. Empty if something is in the way.
## On the bare bed or a deck, two sit on each side with their legs over the edge. Anything else on the
## cart takes one goblin, so nobody sits in anybody's lap.
func _spots(cart: int) -> Array[Dictionary]:
	var world: World = game.world
	var pose := world.pose(cart)
	var bed: float = World.size_of(world.part(cart)).y * 0.5
	var things: Array[Dictionary] = []
	for id: int in world.assembly(cart):
		if id == cart or world.driver_of(id) != world.driver_of(cart):
			continue
		var half: Vector3 = World.size_of(world.part(id)) * 0.5
		var at := pose.affine_inverse() * world.pose(id)
		things.append({"id": id, "k": world.part(id).k, "at": at.origin, "reach": Vector3(
				absf(at.basis.x.x) * half.x + absf(at.basis.y.x) * half.y + absf(at.basis.z.x) * half.z,
				absf(at.basis.x.y) * half.x + absf(at.basis.y.y) * half.y + absf(at.basis.z.y) * half.z,
				absf(at.basis.x.z) * half.x + absf(at.basis.y.z) * half.y + absf(at.basis.z.z) * half.z)})
	for id: int in game.heavy.finds:
		var find: Dictionary = game.heavy.finds[id]
		if find.on == cart:
			var size: Vector3 = game.heavy.KINDS[find.kind].size
			things.append({"id": -id, "k": "find", "at": find.rest + Vector3.UP * size.y * 0.5, "reach": size * 0.5})
	var out: Array[Dictionary] = []
	var taken: Array[int] = []
	for spot in SEATS:
		var side := signf(spot.y)
		var on: Dictionary = {}
		for thing in things:
			if absf(thing.at.x - spot.x) < thing.reach.x + 0.1 and absf(thing.at.z - spot.y) < thing.reach.z + 0.1 \
					and (on.is_empty() or thing.at.y + thing.reach.y > on.at.y + on.reach.y):
				on = thing
		if on.is_empty() or on.k == "deck" and on.reach.y < 0.2:
			var edge: float = BED_EDGE if on.is_empty() else on.at.z * side + on.reach.z
			out.append({"at": Vector3(spot.x, bed if on.is_empty() else on.at.y + on.reach.y, (edge - Goblin.EDGE) * side), "way": Vector2(0.3, side), "perch": "edge"})
			continue
		if on.id in taken:
			out.append({})
			continue
		taken.append(on.id)
		# Whoever has something in front turns aside, to have room for their legs.
		var blocked := func(way: float) -> bool:
			return things.any(func(other: Dictionary) -> bool: return (other.at.x - on.at.x) * way > 0.3 and absf(other.at.z - on.at.z) < 0.5 and other.at.y + other.reach.y > on.at.y)
		var tub: bool = on.k == "bin"
		out.append({"at": on.at + Vector3.UP * (ORE_TOP if tub else on.reach.y), "way": Vector2(1, 0), "perch": "tub" if tub else "flat",
				"aside": {1.0: side if blocked.call(1.0) else 0.0, -1.0: side if blocked.call(-1.0) else 0.0}})
	return out


func _place(cart: int, spot: Dictionary) -> Vector3:
	return game.world.pose(cart) * (spot.at as Vector3)


## What others need to draw this player on a cart, on top of Player.stance(). 0 if on none.
func stance() -> int:
	return 0 if riding == 0 else 4 | seat << 3 | (_lean + 1) << 5 | riding << 7


## Another player's stance has arrived.
func heard(peer: int, told: int) -> void:
	var goblin: Goblin = game._avatars[peer]
	goblin.aboard = told & 4 != 0
	if not goblin.aboard:
		_forget(peer)
		return
	var cart := told >> 7
	var number := told >> 3 & 3
	var was: Dictionary = others.get(peer, {})
	if was.is_empty() or was.cart != cart or was.seat != number:
		_others_spots[peer] = {} if game.world.part(cart).is_empty() else _spots(cart)[number]
	others[peer] = {"cart": cart, "seat": number, "lean": (told >> 5 & 3) - 1}


func left(peer: int) -> void:
	_forget(peer)


func _forget(peer: int) -> void:
	others.erase(peer)
	_others_spots.erase(peer)


## Sat on the cart as it is here, as word of where they are is always a little old.
func _seat_others() -> void:
	for peer: int in others:
		var on: Dictionary = others[peer]
		if not game._avatars.has(peer) or game.world.part(on.cart).is_empty():
			continue
		var goblin: Goblin = game._avatars[peer]
		if _others_spots[peer].is_empty():
			_others_spots[peer] = _spots(on.cart)[on.seat]
			if _others_spots[peer].is_empty():
				continue
		var spot: Dictionary = _others_spots[peer]
		var pose: Transform3D = game.world.pose(on.cart)
		var along := (-Basis(Vector3.UP, goblin.heading).z).dot(pose.basis.x)
		if absf(along) > 0.25 or not spot.has("ahead"):
			spot.ahead = 1.0 if along >= 0.0 else -1.0
		var way := Vector2(spot.way.x * spot.ahead, spot.way.y)
		if spot.has("aside") and spot.aside[spot.ahead] != 0.0:
			way = Vector2(0.6 * spot.ahead, 0.8 * spot.aside[spot.ahead])
		var yaw := atan2(-way.x, -way.y)
		spot.yaw = lerp_angle(spot.get("yaw", yaw), yaw, 0.15)
		goblin.perch = spot.perch
		goblin.waves = "left" if on.seat % 2 == 0 else "right"
		goblin.sit(pose * Transform3D(Basis(Vector3.UP, spot.yaw), spot.at))
		goblin.thrill = clampf((absf(game.world.cart_speed(on.cart)) - 4.5) / 4.0, 0.0, 1.0)
		goblin.sway = on.lean


## Steps down beside the cart, or jumps if it is going too fast for that.
func get_off() -> void:
	if _going.length() > 1.5:
		var ahead: Vector3 = -game.player.basis.z
		_leap(_going + ahead * 2.0 + Vector3.UP * 3.2)
		return
	var pose: Transform3D = game.world.pose(riding)
	var top := _place(riding, _spot)
	_stand_up()
	var near := signf(SEATS[seat].y)
	for side: float in [near, -near]:
		var ground: Vector3 = game.driving._ground_by(pose * Vector3(SEATS[seat].x, 0.2, side * 1.05))
		if ground != Vector3.INF:
			game.player.position = ground
			return
	game.player.position = top + Vector3.UP * 0.1


func _stand_up() -> void:
	riding = 0
	_lean = 0
	game.player.riding = false
	game.player.seat_eye = game.player.SEAT_EYE
	game.player.seat_tilt = 0.0
	game.player.seat_hint = ""
	game.player.velocity = Vector3.ZERO


func _leap(velocity: Vector3) -> void:
	_stand_up()
	game.player.position += Vector3.UP * 0.25
	game.player.velocity = velocity


## Off it goes without them.
func _thrown(velocity: Vector3, why: String) -> void:
	_leap(velocity)
	var padded: bool = game.player.has_pot_helmet
	game.player.knockdown_timer = 0.6 if padded else 1.0
	game.player.add_kick(-5.0, 0.03)
	game.player.fall_knockdown.emit(padded)
	game.builder.message = why


func _physics_process(delta: float) -> void:
	_seat_others()
	if riding == 0:
		return
	var world: World = game.world
	var player: CharacterBody3D = game.player
	var rail := world.driver_of(riding)
	if world.part(riding).get("k") != "cart" or world.part(rail).get("k") != "rail" or not player.riding:
		_stand_up()
		return
	# Two who sat down at once: the one who joined the game first keeps the seat.
	for peer: int in others:
		if others[peer].cart == riding and others[peer].seat == seat and peer < multiplayer.get_unique_id():
			var free := _free_seat(riding)
			if free < 0:
				get_off()
				game.builder.message = "That cart is full."
				return
			_sit_at(free)
	_since += delta
	var cart := world.pose(riding)
	var was_going := _going
	_going = cart.basis.x * world.cart_speed(riding)
	player.position = _place(riding, _spot)
	# The player turns with it, and can still look around.
	var now := cart.basis.get_euler().y
	player.rotation.y += angle_difference(_facing, now)
	_facing = now
	if _spilled(was_going, delta):
		return
	var along: float = (-player.basis.z).dot(cart.basis.x)
	if absf(along) > 0.25:
		_ahead = signf(along)
	var pump := 0.0
	var speed := world.cart_speed(riding)
	_lean = 0
	if not player.frozen:
		pump = _ahead * (float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
		_lean = int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
		if Input.is_physical_key_pressed(KEY_SPACE) and _since > 0.4:
			_leap(_going + player.basis.z * -1.5 + Vector3.UP * 3.8)
			return
	# Only while it stands, as that is when they need to know and not to see.
	player.seat_hint = "W   pump      S   drag a foot      Space   jump off      E   get off" if absf(speed) < 0.6 else ""
	_braking = pump != 0.0 and (_braking or pump * speed < 0.0 and absf(speed) > 0.3)
	player.seat_tilt = -_lean * 0.07
	_wait -= delta
	if _wait <= 0.0:
		_wait = SEND_EVERY
		var refusal: String = game.send({"c": "ride", "id": riding, "push": pump, "brake": _braking})
		if refusal != "":
			game.builder.message = refusal


## Did the cart stop short, or a corner come too fast?
func _spilled(was_going: Vector3, delta: float) -> bool:
	var was := was_going.length()
	if was - _going.length() > CRASH or was > CRASH and _going.dot(was_going) < 0.0:
		_thrown(was_going * 0.6 + Vector3.UP * 3.5, "End of the line!")
		return true
	var turned := (_going - was_going) / delta if was > 0.5 else Vector3.ZERO
	turned = turned.slide(_going.normalized()) if _going.length() > 0.5 else Vector3.ZERO
	_pulled = _pulled.lerp(turned, 1.0 - exp(-9.0 * delta))
	var into: float = signf((game.player.basis.x * _lean).dot(_pulled)) if _lean != 0 else 0.0
	var holds := HOLDS + (LEANING if into > 0.0 else -LEANING_OUT if into < 0.0 else 0.0)
	if _pulled.length() < holds:
		return false
	_thrown(_going * 0.7 - _pulled.normalized() * 3.0 + Vector3.UP * 3.0, "Too fast for that corner! Lean into it with A or D, or drag a foot with S.")
	return true
