extends RefCounted
## Birds and insects come and go as decoration, and never touch the game. Called from run_tests.gd.

const Geo := preload("res://geo.gd")
const Birds := preload("res://wildlife/birds.gd")
const Insects := preload("res://wildlife/insects.gd")
const Critters := preload("res://wildlife/critters.gd")
const SAVE := "user://test_wildlife.json"
const LOOK := "user://test_wildlife_look.json"


static func run_all(suite: SceneTree) -> void:
	print("-- Wildlife")
	await _birds(suite)
	await _insects(suite)
	await _critters(suite)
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


static func _insects(suite: SceneTree) -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	suite.root.add_child(game)
	await suite.frames(3)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	game.time_of_day = 0.5
	game.player.position = Geo.origin("yard") + Vector3(0, 0.1, 6)
	var bugs: Node = game.insects
	await suite.frames(60 * 3)
	var parts: int = game.world.ids().size()
	suite.check(not bugs.butterflies.is_empty() and bugs.butterflies.size() <= Insects.MAX_BUTTERFLIES, "butterflies by day (%d)" % bugs.butterflies.size())
	suite.check(bugs.fireflies.is_empty() and bugs.moths.is_empty(), "no fireflies or moths at noon")
	game.time_of_day = 0.8
	await suite.frames(60 * 5)
	suite.check(not bugs.fireflies.is_empty() and bugs.fireflies.size() <= Insects.MAX_FIREFLIES, "fireflies at dusk (%d)" % bugs.fireflies.size())
	suite.check(not bugs.midges.is_empty() and bugs.midges.size() <= Insects.MAX_MIDGES, "midges at dusk (%d)" % bugs.midges.size())
	suite.check(not bugs.moths.is_empty() and bugs.moths.size() <= Insects.MAX_MOTHS, "moths round the lanterns (%d)" % bugs.moths.size())
	suite.check(bugs.butterflies.is_empty(), "butterflies have gone to bed")
	suite.check(game.world.ids().size() == parts, "insects change nothing in the world")
	suite.root.remove_child(game)
	game.queue_free()


static func _critters(suite: SceneTree) -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	suite.root.add_child(game)
	await suite.frames(3)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	game.time_of_day = 0.5
	var small: Node = game.critters
	game.player.position = Geo.origin("yard") + Vector3(0, 0.1, 6)
	await suite.frames(60 * 5)
	suite.check(not small.rats.is_empty() and small.rats.size() <= Critters.MAX_RATS, "rats scurry about the camp (%d)" % small.rats.size())
	game.player.position = Geo.SPAWNS[Geo.SITES.find("marsh")]
	await suite.frames(60 * 6)
	var parts: int = game.world.ids().size()
	suite.check(not small.frogs.is_empty() and small.frogs.size() <= Critters.MAX_FROGS, "frogs sit on the marsh banks (%d)" % small.frogs.size())
	suite.check(small.frogs.all(func(f: Dictionary) -> bool: return f.node.position.y > Geo.MARSH_WATER.y - 0.2), "and not at the bottom of the water")
	suite.check(not small.leaves.is_empty() and small.leaves.size() <= Critters.MAX_LEAVES, "leaves drift there (%d)" % small.leaves.size())
	game.player.position = Geo.SPAWNS[Geo.SITES.find("mountain")]
	await suite.frames(60 * 8)
	suite.check(small.frogs.is_empty() and not small.lizards.is_empty() and small.lizards.size() <= Critters.MAX_LIZARDS, "lizards bask on the mountain (%d)" % small.lizards.size())
	game.player.position = Geo.origin("quarry") + Vector3(0, 0.1, 12)
	await suite.frames(60 * 3)
	suite.check(small.frogs.is_empty() and small.lizards.is_empty() and small.rats.is_empty(), "no critters in the quarry")
	suite.check(game.world.ids().size() == parts, "critters change nothing in the world")
	Weather.clock = 700.0
	var notes: Dictionary = game.world.write_session.call()
	Weather.clock = 5.0
	game.world.apply_session.call(notes)
	suite.check(is_equal_approx(Weather.clock, 700.0), "a save keeps the weather")
	game.net.is_guest = true
	game.net._time(0.5, 900.0)
	suite.check(Weather.clock == 900.0, "a guest gets the host's weather")
	game.net.is_guest = false
	Weather.clock = 0.0
	suite.root.remove_child(game)
	game.queue_free()
