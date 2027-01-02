extends RefCounted
## The crew notice a stuck machine and something waking below. Called from run_valley_tests.gd.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const CrewMind := preload("res://crew_mind.gd")
const SAVE := "user://test_crew.json"
const LOOK := "user://test_crew_look.json"


static func run_all(suite: SceneTree) -> void:
	print("-- Crew")
	_causes(suite)
	await _jam(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK]:
		DirAccess.remove_absolute(path)


static func _causes(suite: SceneTree) -> void:
	var right := true
	for pair: Array in [["jammed by beam", "jam"], ["jammed by a creature, press E to free it", "creature"], ["stuck, its gears fight each other", "gears"],
			["full", "full"], ["out of charcoal", "fuel"], ["belt too steep (45 degrees max)", "route"], ["out of reach", "route"], ["seam empty", ""], ["no wind underground", ""]]:
		right = right and CrewMind.cause(pair[0]) == pair[1]
	suite.check(right, "they know a jam from a fight between gears")
	var lines := true
	for why: String in CrewMind.SAYS:
		for who: String in CrewMind.PACE:
			lines = lines and str(CrewMind.SAYS[why].get(who, "")) != ""
	suite.check(lines, "and each has something to say about all of it")


static func _until(suite: SceneTree, seconds: float, done: Callable) -> bool:
	for i in roundi(seconds * 60.0):
		await suite.physics_frame
		if done.call():
			return true
	return false


static func _jam(suite: SceneTree) -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	suite.root.add_child(game)
	await suite.frames(3)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	game.time_of_day = 0.4
	var o := Geo.origin("quarry")
	game.player.position = o + Vector3(-9, 0.4, 7)
	await suite.frames(5)
	var w: World = game.world
	var crew: CrewMind = game.view.crew
	var clank: Node = game.view._npcs["clank"]
	w.execute({"c": "place", "k": "crusher", "p": o + Vector3(-5, 0.5, 10)})
	var crusher: int = w.last_id
	await suite.frames(60)
	suite.check(not crew.is_busy("clank"), "nobody fusses over a machine that is only waiting")
	w.jam(crusher)
	var iron := w.iron_total()
	# The sound clock runs in real time and the test doesn't, so the player's own shout would never end.
	await suite.frames(5)
	game.voices._bark_player.stop()
	suite.check(await _until(suite, 25.0, func() -> bool: return clank.errand_there()), "Clank walks over to a jam")
	var far: float = clank.feet().distance_to(w.pose(crusher).origin)
	suite.check(far < 2.6, "and stands beside it (%.1f m)" % far)
	await suite.frames(3)
	suite.check(clank.muttering == CrewMind.SAYS.creature.clank, "he says what is wrong (%s)" % clank.muttering)
	suite.check(game.builder.hud._dialogue_text.text.contains("Bite marks"), "with a caption for a player nearby")
	suite.check(await _until(suite, 6.0, func() -> bool: return clank.goblin.job == "hammer"), "then has a go at it")
	suite.check(w.is_jammed(crusher) and w.iron_total() == iron, "but it is still jammed: that is the player's to mend")
	w.free_jam(crusher)
	suite.check(await _until(suite, 2.0, func() -> bool: return clank.muttering in CrewMind.MENDED.clank), "he cheers when it runs again")
	suite.check(await _until(suite, 5.0, func() -> bool: return not crew.is_busy("clank")), "and goes back to his rounds")

	# Nobody wants a goblin back at the same machine every minute.
	w.jam(crusher)
	crew._rested.clear()
	suite.check(not await _until(suite, 8.0, func() -> bool: return crew.is_busy("clank")), "the same machine is left alone for a while")
	w.free_jam(crusher)

	# Something wakes under the quarry.
	var den: RefCounted = game.creatures.den
	den.focus = o + Vector3(0, -30, 10)
	den.warning = 8.0
	suite.check(await _until(suite, 4.0, func() -> bool: return crew.is_busy("clank") and crew.is_busy("splinter")), "one feels something wake, and passes it on")
	suite.check(await _until(suite, 4.0, func() -> bool: return game.view._npcs["splinter"].goblin.job == "cower"), "Splinter is not brave about it")
	den.warning = -1.0
	suite.check(await _until(suite, 3.0, func() -> bool: return not crew.is_busy("clank") and not crew.is_busy("splinter")), "they get up once it is quiet")

	# The way there is cut off, so he calls over.
	crew.clear()
	w.execute({"c": "place", "k": "crusher", "p": o + Vector3(-9, 8.0, 16)})
	var high: int = w.last_id
	w.jam(high)
	var called := await _until(suite, 25.0, func() -> bool: return clank.muttering == CrewMind.NO_WAY.clank or game.view._npcs["splinter"].muttering == CrewMind.NO_WAY.splinter)
	suite.check(called, "one that they can't get to is shouted about from where they are")
	suite.root.remove_child(game)
	game.queue_free()
