extends RefCounted
## Walking, floating and splashing in water, on a floor of its own high above the map. Called from
## run_tests.gd.

const Player := preload("res://player.gd")
const Jumping := preload("res://tests/jumping.gd")
const HIGH := Vector3(0, 600, 0)


static func run_all(suite: SceneTree) -> void:
	print("-- Wading")
	_shapes(suite)
	var floor_body := Jumping._box(suite, HIGH + Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	var player: CharacterBody3D = Player.new()
	suite.root.add_child(player)
	var wading := Wading.new()
	wading.player = player
	suite.root.add_child(wading)

	var dry: float = await _walk(suite, player)
	suite.check(wading._rings.is_empty(), "dry ground makes no rings")
	_flood(0.45)
	var knees: float = await _walk(suite, player)
	suite.check(knees < dry * 0.85 and knees > dry * 0.55, "knee-deep water slows a walk (%.1f to %.1f m/s)" % [dry, knees])
	suite.check(wading._rings.size() >= 2 and Water.look().get_shader_parameter("ring_count") >= 2, "each step sends out a ring, and the water shows it")
	suite.check(player.is_on_floor() and player.position.y < HIGH.y + 0.1, "in shallow water the feet stay on the bed")

	_flood(1.5)
	player.position = HIGH
	await Jumping._frames(suite, 120)
	var eyes: float = player.camera.global_position.y - (HIGH.y + 1.5)
	suite.check(eyes > 0.1 and eyes < 0.45, "in deep water a goblin floats with the eyes above it (%.2f m)" % eyes)
	var from := player.position
	await Jumping._frames(suite, 60)
	suite.check(player.position.x > from.x + 0.1, "and is carried downstream")
	player.frozen = true
	await Jumping._frames(suite, 30)
	from = player.position
	await Jumping._frames(suite, 60)
	suite.check(player.position.distance_to(from) < 0.08, "but not while a menu is open")
	player.frozen = false

	# A bridge over the same water.
	var bridge := Jumping._box(suite, HIGH + Vector3(0, 1.8, 0), Vector3(40, 0.2, 40))
	player.position = HIGH + Vector3(0, 1.95, 0)
	await Jumping._frames(suite, 20)
	suite.check(player.water_deep == 0.0, "a bridge over the water is dry")

	WaterMap.put_stream("test", [])
	for node: Node in [bridge, player, wading, floor_body]:
		node.queue_free()
	Water.show_rings([] as Array[Vector4])
	await suite.frames(1)


static func _shapes(suite: SceneTree) -> void:
	WaterMap.put_stream("test", [[Vector3(0, 90, 0), 4.0, 0.2], [Vector3(20, 88, 0), 4.0, 0.2], [Vector3(20.5, 80, 0), 4.0, 0.9]])
	var middle := WaterMap.at(Vector3(10, 88.5, 1.5))
	suite.check(not middle.is_empty() and is_equal_approx(middle.top, 89.0) and middle.flow.x > 0.3, "a stream knows its height and its way")
	suite.check(WaterMap.at(Vector3(10, 88.5, 3.2)).is_empty(), "its bank is dry")
	suite.check(is_equal_approx(WaterMap.near(Vector3(10, 89, 5)).far, 5.0), "it can be heard from beside it")
	WaterMap.put_stream("test", [])
	suite.check(WaterMap.at(Vector3(10, 88.5, 1.5)).is_empty(), "and it can be taken away")


static func _flood(deep: float) -> void:
	WaterMap.put_stream("test", [[HIGH + Vector3(-90, deep, 0), 180.0, 0.5], [HIGH + Vector3(90, deep, 0), 180.0, 0.5]])


## Walks for a second, once up to speed, and says how fast that went.
static func _walk(suite: SceneTree, player: CharacterBody3D) -> float:
	player.position = HIGH
	player.velocity = Vector3.ZERO
	Jumping._key(KEY_W, true)
	await Jumping._frames(suite, 40)
	var from := player.position
	await Jumping._frames(suite, 60)
	var out := absf(player.position.z - from.z)
	Jumping._key(KEY_W, false)
	await Jumping._frames(suite, 5)
	return out
