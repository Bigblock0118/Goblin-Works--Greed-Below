extends Node
## Getting on a hauler with E, driving it with the walking keys, and getting off again.
## The host's rules move it (../factory/rules/src/haul.rs). This only says what the driver wants.

const Geo := preload("res://geo.gd")
const SEAT := Vector3(0.72, 0.02, 0)  # The goblin's feet, from the middle of the hauler.
const SEND_EVERY := 0.1
const REACH := 4.0
const HOLD := 0.6  # Seconds a driver keeps the seat after the last thing heard from them.

var game: Node3D
var riding := 0  # The hauler the player here is driving.

var _wait := 0.0
var _look := 0.0
var _facing := 0.0
var _drivers: Dictionary = {}  # On the host: hauler id -> who drives it, and until when.


func _ready() -> void:
	var before: Callable = game.builder.interact
	game.builder.interact = func() -> bool:
		if riding != 0:
			get_off()
			return true
		return (before.is_valid() and before.call()) or get_on(game.builder.aimed_id)


## True if that was a hauler, even if its seat is taken.
func get_on(id: int) -> bool:
	if id == 0 or game.world.part(id).get("k") != "hauler":
		return false
	if game.world.state(id).hand > 0.0:
		game.builder.message = "Somebody is driving that."
		return true
	if game.player.global_position.distance_to(game.world.pose(id).origin) > REACH:
		game.builder.message = "Move closer first."
		return true
	riding = id
	_wait = 0.0
	_facing = _heading()
	game.player.riding = true
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = _facing
	game.builder.message = "W, S   pedal      A, D   steer      E   get off"
	return true


func get_off() -> void:
	var hauler: Transform3D = game.world.pose(riding)
	riding = 0
	game.player.riding = false
	game.player.velocity = Vector3.ZERO
	# Beside it, on whichever side has room, or else standing on it.
	for side: float in [-1.25, 1.25]:
		var at := hauler * Vector3(SEAT.x, 0.2, side)
		var ground := _ground_by(at)
		if ground != Vector3.INF:
			game.player.position = ground
			return
	game.player.position = hauler * (SEAT + Vector3.UP * 0.4)


## The ground below a point, if the player's body has room there. Otherwise Vector3.INF.
func _ground_by(at: Vector3) -> Vector3:
	var body := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.25
	body.shape = capsule
	body.transform.origin = at + Vector3.UP * 0.7
	body.exclude = [game.player.get_rid()]
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.5, 0xffffffff, [game.player.get_rid()])
	var hit := space.intersect_ray(down)
	return Vector3.INF if hit.is_empty() or not space.intersect_shape(body, 1).is_empty() else hit.position + Vector3.UP * 0.02


## Which way the player faces to look ahead along it.
func _heading() -> float:
	var ahead: Vector3 = game.world.pose(riding).basis.x
	return atan2(-ahead.x, -ahead.z)


## Other players sit down when they are in a hauler's seat.
func _seat_others() -> void:
	var seats: Array[Vector3] = []
	for id: int in game.view.nodes:
		if game.view.nodes[id].get_meta("part_kind", "") == "hauler" and game.world.state(id).hand > 0.0:
			seats.append(game.world.pose(id) * SEAT)
	for peer: int in game._avatars:
		var goblin: Goblin = game._avatars[peer]
		goblin.driving = seats.any(func(seat: Vector3) -> bool: return seat.distance_to(goblin.position) < 0.8)


func _physics_process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0 and not game._avatars.is_empty():
		_look = 0.2
		_seat_others()
	if riding == 0:
		return
	if game.world.part(riding).get("k") != "hauler" or not game.player.riding:
		riding = 0
		game.player.riding = false
		return
	var hauler: Transform3D = game.world.pose(riding)
	game.player.position = hauler * SEAT
	# The player turns with it, and can still look around.
	var now := _heading()
	game.player.rotation.y += angle_difference(_facing, now)
	_facing = now
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = SEND_EVERY
	var pedal := 0.0
	var turn := 0.0
	if not game.player.frozen:
		pedal = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		turn = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var refusal: String = game.send({"c": "steer", "id": riding, "pedal": pedal, "turn": turn})
	if refusal != "":
		game.builder.message = refusal


## On the host, why somebody can't steer a hauler: somebody else has its seat, or they are not on it.
func refusal(command: Dictionary, actor: int) -> String:
	var id := int(command.get("id", 0))
	var now := Time.get_ticks_msec() * 0.001
	var driver: Dictionary = _drivers.get(id, {})
	if not driver.is_empty() and driver.who != actor and now < driver.until:
		return "Somebody else is driving that."
	_drivers[id] = {"who": actor, "until": now + HOLD}
	return ""
