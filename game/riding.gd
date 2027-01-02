extends Node
## Riding a mine cart: E gets on, W and S pump it along or drag a foot, A and D lean, Space jumps off.
## Up to four goblins fit, and they pump and brake together. Too fast for a corner, or for the end of
## the track, and whoever doesn't lean in or brake is thrown off. Nobody loses anything by it.
## The host's rules roll the cart (../factory/rules/src/ride.rs). This only says what the rider does.

const World := preload("res://world.gd")
const SEATS: Array[Vector2] = [Vector2(0.42, -0.27), Vector2(-0.42, 0.27), Vector2(0.42, 0.27), Vector2(-0.42, -0.27)]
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
var _top := 0.0  # Of whatever is under the seat, above the middle of the cart.
var _facing := 0.0
var _ahead := 1.0  # Which way along the cart the rider looks.
var _lean := 0
var _braking := false  # Until the key is let go, so that it stops instead of going back.
var _going := Vector3.ZERO
var _pulled := Vector3.ZERO  # Which way the corner turns them, and how hard.
var _tops: Dictionary = {}  # peer id -> as _top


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
	_top = _top_under(riding, seat)


## The nearest seat to the player that nobody has, or -1.
func _free_seat(cart: int) -> int:
	var best := -1
	var near := INF
	for i in SEATS.size():
		if others.values().any(func(other: Dictionary) -> bool: return other.cart == cart and other.seat == i):
			continue
		var at: Vector3 = game.world.pose(cart) * Vector3(SEATS[i].x, 0.3, SEATS[i].y)
		if at.distance_to(game.player.position) < near:
			near = at.distance_to(game.player.position)
			best = i
	return best


## The height of what there is to sit on: the cart's bed, or whatever is built on it.
func _top_under(cart: int, number: int) -> float:
	var world: World = game.world
	var pose := world.pose(cart)
	var top: float = World.size_of(world.part(cart)).y * 0.5
	for id: int in world.assembly(cart):
		if id == cart or world.driver_of(id) != world.driver_of(cart):
			continue
		var half: Vector3 = World.size_of(world.part(id)) * 0.5
		var at := pose.affine_inverse() * world.pose(id)
		var reach := Vector3(absf(at.basis.x.x) * half.x + absf(at.basis.y.x) * half.y + absf(at.basis.z.x) * half.z,
				absf(at.basis.x.y) * half.x + absf(at.basis.y.y) * half.y + absf(at.basis.z.y) * half.z,
				absf(at.basis.x.z) * half.x + absf(at.basis.y.z) * half.y + absf(at.basis.z.z) * half.z)
		if absf(at.origin.x - SEATS[number].x) < reach.x and absf(at.origin.z - SEATS[number].y) < reach.z:
			top = maxf(top, at.origin.y + reach.y)
	return top


func _seat_of(cart: int, number: int, top: float) -> Vector3:
	return game.world.pose(cart) * Vector3(SEATS[number].x, top, SEATS[number].y)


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
		_tops[peer] = _top_under(cart, number) if not game.world.part(cart).is_empty() else 0.3
	others[peer] = {"cart": cart, "seat": number, "lean": (told >> 5 & 3) - 1}


func left(peer: int) -> void:
	_forget(peer)


func _forget(peer: int) -> void:
	others.erase(peer)
	_tops.erase(peer)


## Sat on the cart as it is here, as word of where they are is always a little old.
func _seat_others() -> void:
	for peer: int in others:
		var on: Dictionary = others[peer]
		if not game._avatars.has(peer) or game.world.part(on.cart).is_empty():
			continue
		var goblin: Goblin = game._avatars[peer]
		goblin.sit(_seat_of(on.cart, on.seat, _tops[peer]))
		goblin.thrill = clampf((absf(game.world.cart_speed(on.cart)) - 4.5) / 4.0, 0.0, 1.0)
		goblin.sway = on.lean


## Steps down beside the cart, or jumps if it is going too fast for that.
func get_off() -> void:
	if _going.length() > 1.5:
		var ahead: Vector3 = -game.player.basis.z
		_leap(_going + ahead * 2.0 + Vector3.UP * 3.2)
		return
	var pose: Transform3D = game.world.pose(riding)
	var top := _seat_of(riding, seat, _top)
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
	player.position = _seat_of(riding, seat, _top)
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
