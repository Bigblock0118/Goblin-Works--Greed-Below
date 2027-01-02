extends RefCounted
## The crew notice a stuck machine and something waking below. Called from run_valley_tests.gd.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Feelings := preload("res://crew_feelings.gd")
const CrewMind := preload("res://crew_mind.gd")
const SAVE := "user://test_crew.json"
const LOOK := "user://test_crew_look.json"


static func run_all(suite: SceneTree) -> void:
	print("-- Crew")
	_causes(suite)
	_feelings(suite)
	await _jam(suite)
	await _moods(suite)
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


static func _feelings(suite: SceneTree) -> void:
	var f := Feelings.new()
	f.pass_time(900.0, "", [])
	suite.check(f.is_hungry("grizzle") and f.is_tired("grizzle"), "a day's work leaves them hungry and worn out")
	f.pass_time(60.0, "supper", ["grizzle"])
	suite.check(not f.is_hungry("grizzle") and f.is_hungry("clank"), "soup helps whoever gets some")
	f.pass_time(560.0, "sleep", [])
	suite.check(not f.is_tired("grizzle"), "a night's sleep helps too")
	f.warm("splinter", "clank", -0.9)
	suite.check(f.words("clank").contains("Not speaking to Splinter.") and f.words("splinter").contains("Not speaking to Clank."), "a falling-out goes both ways (%s)" % f.words("clank"))
	var kept: Variant = JSON.parse_string(JSON.stringify(f.save()))
	var g := Feelings.new()
	g.restore(kept)
	suite.check(is_equal_approx(g.bond("clank", "splinter"), f.bond("clank", "splinter")) and is_equal_approx(g.tired.clank, f.tired.clank), "and is saved with the game")
	g.restore({"bonds": {"clank|grizzle": "rot", "x|y": 1}, "hunger": {"clank": 99.0}, "tired": 4})
	suite.check(g.bond("clank", "grizzle") == Feelings.USUAL["clank|grizzle"] and g.hunger.clank == 1.0 and not g.bonds.has("x|y"), "a damaged save does no harm")
	f.pass_time(9000.0, "", [])
	suite.check(f.bond("clank", "splinter") == Feelings.USUAL["clank|splinter"], "grudges wear off in the end")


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
	game.voices._quiet_from = 0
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


static func _moods(suite: SceneTree) -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	suite.root.add_child(game)
	await suite.frames(3)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	game.time_of_day = 0.4
	var o := Geo.origin("quarry")
	game.player.position = o + Vector3(-9, 0.4, 4)
	await suite.frames(5)
	var w: World = game.world
	var crew: CrewMind = game.view.crew
	var clank: Node = game.view._npcs["clank"]
	var splinter: Node = game.view._npcs["splinter"]
	var f: Feelings = crew.feelings

	f.bonds["clank|splinter"] = 0.6
	suite.check(await _until(suite, 30.0, func() -> bool: return clank.goblin.job == "chat" and crew._busy.get("clank", {}).get("kind", "") == "visit" \
			or splinter.goblin.job == "chat" and crew._busy.get("splinter", {}).get("kind", "") == "visit"), "one of two friends goes to see the other")
	var was: float = f.bond("clank", "splinter")
	await _until(suite, 25.0, func() -> bool: return not crew.is_busy("clank") and not crew.is_busy("splinter"))
	suite.check(f.bond("clank", "splinter") > was, "which does them good")

	crew.clear()
	f.bonds["clank|splinter"] = -0.6
	suite.check(clank.feet().distance_to(splinter.feet()) < CrewMind.NEAR_FOE and await _until(suite, 12.0, func() -> bool: return crew._busy.get("clank", {}).get("kind", "") == "row"), "two who have fallen out have a row")
	suite.check(clank.mood.contains("Not speaking to Splinter."), "and whoever looks at one can read why")
	await _until(suite, 15.0, func() -> bool: return not crew.is_busy("clank") and not crew.is_busy("splinter"))
	suite.check(f.bond("clank", "splinter") > Feelings.FOES, "after which they are speaking again")

	crew.clear()
	f.reset()
	f.tired.splinter = 0.9
	suite.check(await _until(suite, 20.0, func() -> bool: return splinter.goblin.job == "doze"), "a worn-out goblin nods off by day")
	w.execute({"c": "place", "k": "crusher", "p": o + Vector3(-5, 0.5, 10)})
	w.jam(w.last_id)
	suite.check(await _until(suite, 20.0, func() -> bool: return crew._busy.get("clank", {}).get("kind", "") == "trouble") and splinter.goblin.job == "doze", "and lets somebody else see to a jam")
	w.free_jam(w.last_id)

	crew.clear()
	f.reset()
	clank.end_errand()
	splinter.end_errand()
	var cooked := w.execute({"c": "place", "k": "soup_cauldron", "p": o + Vector3(-10, 0.55, 9)})
	f.hunger.clank = 0.95
	suite.check(await _until(suite, 30.0, func() -> bool: return crew._busy.get("clank", {}).get("kind", "") == "pine" and clank.errand_there()), "a hungry one goes and looks at the pot (%s)" % cooked)
	game.time_of_day = 0.79
	suite.check(await _until(suite, 40.0, func() -> bool: return not f.is_hungry("clank") and f.hunger.clank < 0.5), "and is happier after supper")
	suite.check(w.save_game(), "the game saves")
	f.reset()
	suite.check(w.load_game() and f.hunger.clank != 0.2, "with how they are")
	suite.root.remove_child(game)
	game.queue_free()
