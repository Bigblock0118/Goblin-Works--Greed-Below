extends RefCounted
## Jumping and crouching, on a floor of its own high above the map. Called from run_tests.gd.

const Player := preload("res://player.gd")
const HIGH := Vector3(0, 400, 0)


static func run_all(suite: SceneTree) -> void:
	print("-- Jumping and crouching")
	var floor_body := _box(suite, HIGH + Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	var player: CharacterBody3D = Player.new()
	player.position = HIGH
	suite.root.add_child(player)
	await _frames(suite, 20)

	var normal: float = await _jump(suite, player)
	suite.check(normal > 0.9 and normal < 1.2, "Space jumps about a metre (%.2f m)" % normal)
	player.encumbered = true
	var heavy: float = await _jump(suite, player)
	suite.check(heavy > 0.45 and heavy < normal - 0.25, "a heavy load makes it a smaller hop (%.2f m)" % heavy)
	player.encumbered = false
	player.frozen = true
	var still: float = await _jump(suite, player)
	suite.check(still < 0.05, "no jumping while a menu is open")
	player.frozen = false

	# A beam 1 m off the floor: too low to walk under upright.
	var roof := _box(suite, HIGH + Vector3(0, 1.25, -3), Vector3(4, 0.5, 2))
	_key(KEY_W, true)
	await _frames(suite, 90)
	suite.check(player.position.z > -2.0, "a low beam stops an upright goblin (z %.2f)" % player.position.z)
	_key(KEY_CTRL, true)
	await _frames(suite, 45)
	_key(KEY_W, false)
	await _frames(suite, 15)
	suite.check(player.crouched and player.position.z < -2.2 and player.position.z > -3.8, "crouching fits under it (z %.2f)" % player.position.z)
	suite.check(player.camera.position.y < 0.8, "the view drops when crouching")
	_key(KEY_CTRL, false)
	await _frames(suite, 15)
	suite.check(player.crouched and player.stance() == 1, "letting go under the beam stays crouched")
	_key(KEY_W, true)
	await _frames(suite, 120)
	_key(KEY_W, false)
	await _frames(suite, 10)
	suite.check(not player.crouched and player.position.z < -4.0, "it stands up once clear (z %.2f)" % player.position.z)

	_key(KEY_Z, true)
	_key(KEY_CTRL, true)
	await _frames(suite, 5)
	suite.check(not player.crouched, "Ctrl+Z undoes without ducking")
	_key(KEY_Z, false)
	await _frames(suite, 5)
	suite.check(player.crouched, "Ctrl on its own ducks")
	_key(KEY_CTRL, false)
	await _frames(suite, 5)

	for node: Node in [player, roof, floor_body]:
		node.queue_free()
	await suite.frames(1)
	_avatar(suite)


## Another player's goblin shows what they are doing.
static func _avatar(suite: SceneTree) -> void:
	var goblin := Goblin.new()
	suite.root.add_child(goblin)
	goblin.set_process(false)
	var standing := _settle(goblin, 0.0)
	goblin.crouched = true
	var ducked := _settle(goblin, 0.0)
	suite.check(ducked < standing - 0.15, "a crouching goblin's head comes down (%.2f to %.2f m)" % [standing, ducked])
	goblin.crouched = false
	goblin.airborne = true
	_settle(goblin, 6.4)
	suite.check(goblin._air > 0.9, "a jump at a sprint looks like a jump, not a run")
	goblin.free()


## Runs the goblin forward for a second and returns how high its head is.
static func _settle(goblin: Goblin, speed: float) -> float:
	var from := goblin.position
	for i in 60:
		goblin.go(from + Vector3(0, 0, -speed * (i + 1) / 60.0), 0.0)
		goblin._process(1.0 / 60.0)
	var head: int = goblin.skeleton.find_bone("head")
	return (goblin.skeleton.transform * goblin.skeleton.get_bone_global_pose(head).origin).y


static func _jump(suite: SceneTree, player: CharacterBody3D) -> float:
	var from := player.position.y
	var top := from
	_key(KEY_SPACE, true)
	await _frames(suite, 4)
	_key(KEY_SPACE, false)
	for i in 70:
		top = maxf(top, player.position.y)
		await _frames(suite, 1)
	return top - from


static func _box(suite: SceneTree, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	suite.root.add_child(body)
	return body


static func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


static func _frames(suite: SceneTree, count: int) -> void:
	for i in count:
		await suite.physics_frame
