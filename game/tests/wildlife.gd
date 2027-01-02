extends RefCounted
## Birds come and go as decoration, and never touch the game. Called from run_tests.gd.

const Geo := preload("res://geo.gd")
const Birds := preload("res://wildlife/birds.gd")
const SAVE := "user://test_wildlife.json"
const LOOK := "user://test_wildlife_look.json"


static func run_all(suite: SceneTree) -> void:
	print("-- Wildlife")
	await _birds(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK]:
		DirAccess.remove_absolute(path)


static func _birds(suite: SceneTree) -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	suite.root.add_child(game)
	await suite.frames(3)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	game.time_of_day = 0.5
	var o := Geo.origin("yard")
	game.player.position = o + Vector3(0, 0.1, 6)
	var birds: Node = game.birds
	for i in 60 * 12:
		await suite.physics_frame
		if not birds.ground.is_empty():
			break
	suite.check(not birds.ground.is_empty() and birds.ground.size() <= Birds.MAX_GROUND, "a few birds settle near you by day (%d)" % birds.ground.size())
	suite.check(not birds.sky.is_empty() and birds.sky.size() <= Birds.MAX_SKY, "birds circle overhead (%d)" % birds.sky.size())
	if not birds.ground.is_empty():
		var first: Node3D = birds.ground[0].node
		var on: Variant = birds.floor_at(first.position, first.position.y)
		suite.check(on != null and absf(on.y - first.position.y) < 0.2, "they stand on the ground")
		var scares: int = birds.scares
		var stone: int = int(game.world.stock().get("stone", 0))
		var dug: String = game.world.execute({"c": "dig", "p": o + Vector3(0, 0, 2), "size": 1.0})
		await suite.frames(40)
		var flying: bool = birds.ground.all(func(b: Dictionary) -> bool: return b.state == Birds.FLY)
		suite.check(dug == "" and birds.scares > scares and flying, "digging puts them to flight (%s)" % dug)
		var parts: int = game.world.ids().size()
		await suite.frames(60 * 7)
		suite.check(birds.ground.is_empty(), "and they fly off")
		suite.check(game.world.ids().size() == parts and int(game.world.stock().get("stone", 0)) >= stone, "birds change nothing in the world")
	game.player.position = Geo.origin("quarry") + Vector3(0, 0.1, 12)
	await suite.frames(60 * 4)
	suite.check(birds.ground.is_empty() and not birds.sky.is_empty(), "the quarry has birds overhead only")
	game.time_of_day = 0.0
	await suite.frames(30)
	suite.check(birds.sky.is_empty() and birds.ground.is_empty(), "no birds fly at night")
	suite.root.remove_child(game)
	game.queue_free()
