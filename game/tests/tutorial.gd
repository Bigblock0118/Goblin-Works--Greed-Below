extends RefCounted
## The opening of a campaign, played with the keys a player has. Called from run_tests.gd.

const SAVE := "user://test_tutorial.json"
const LOOK := "user://test_tutorial_look.json"

const Bot := preload("res://tests/player_bot.gd")
const World := preload("res://world.gd")
const Geo := preload("res://geo.gd")


static func run_all(suite: SceneTree) -> void:
	print("-- Tutorial")
	await _tidy_piles(suite)
	await _no_floating_text(suite)
	await _played_through(suite)
	await _no_way_round(suite)
	await _out_of_timber(suite)
	await _skipped(suite)
	await _light_ahead(suite)
	await _saved_halfway(suite)
	await _with_a_friend(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK]:
		DirAccess.remove_absolute(path)


## In a space of its own, because games from earlier tests may still stand in the shared one.
static func _space(suite: SceneTree) -> SubViewport:
	var space := SubViewport.new()
	space.own_world_3d = true
	space.gui_disable_input = true
	suite.root.add_child(space)
	return space


static func _game(suite: SceneTree) -> Node3D:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	_space(suite).add_child(game)
	await suite.frames(3)
	game.start_new_game()
	game.world.save_path = SAVE
	await suite.frames(3)
	return game


static func _close(suite: SceneTree, game: Node3D) -> void:
	game.get_parent().queue_free()
	await suite.process_frame


static func _piles(game: Node3D) -> Array:
	return game.view._scenery.get_children().filter(func(n: Node) -> bool: return str(n.get_meta("tag", "")).begins_with("scrap:") and n.visible)


## Stands in front of something, looks at it and presses a key.
static func _press_at(suite: SceneTree, game: Node3D, at: Vector3, key: Key, from := Vector3(0.5, 0, 0.9)) -> void:
	var player: CharacterBody3D = game.player
	player.position = Vector3(at.x, at.y, at.z) + from
	player.velocity = Vector3.ZERO
	await suite.frames(2)
	player.camera.look_at(at + Vector3.UP * 0.1)
	game.builder.press(key)


static func _tidy_piles(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	var w: World = game.world
	var piles := _piles(game)
	suite.check(piles.size() == 10 and piles.all(func(n: Node3D) -> bool: return n.has_meta("source")), "the tutorial has ten places to gather from, and nothing lies about loose (%d)" % piles.size())
	var in_chamber := piles.filter(func(n: Node3D) -> bool: return n.position.z > 13.8)
	suite.check(in_chamber.size() == 3, "the cave has three")
	var judged := 0
	for thing: Node in game.view._scenery.get_children():
		if thing is Node3D and (thing.has_meta("rests") or thing.has_meta("prop")):
			judged += 1
			var wrong := HeldLights.fault(thing, w.land_distance)
			suite.check(wrong == "", "the %s at %s %s" % [thing.get_meta("prop", "lantern"), (thing as Node3D).position, wrong if wrong != "" else "rests on something"])
	suite.check(judged > 15, "every lantern and prop of the yard is judged (%d)" % judged)
	for group: Array in TutorialYard.LEFT:
		for scene: Array in group:
			suite.check(absf(w.land_distance(scene[1])) < 0.2, "the %s left behind stands on the ground (%.2f)" % [scene[0], w.land_distance(scene[1])])
	for pile: Node3D in in_chamber:
		await _press_at(suite, game, pile.position, KEY_E, pile.basis.z * 1.3 + Vector3.DOWN * (pile.position.y - 0.1))
	await suite.frames(2)
	suite.check(in_chamber.all(func(n: Node3D) -> bool: return not n.visible), "E takes all there is at a place")
	suite.check(w.execute({"c": "craft", "recipe": "crude_pick"}) == "" and w.execute({"c": "craft", "recipe": "crude_axe"}) == "", "the chamber's piles make the pickaxe and the hatchet")
	var flint := 0
	for pile: Node3D in piles:
		if str(pile.get_meta("tag")).begins_with("scrap:1:"):
			flint += (pile.get_meta("sids") as Array).size()
	suite.check(flint >= 20, "there is flint for the tools, a kiln, a crusher and a smelter (%d)" % flint)
	await _close(suite, game)


## Words belong on boards and in the HUD. Nothing else in the world carries any.
static func _no_floating_text(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	var w: World = game.world
	w.execute({"c": "chop_log", "tree": 8, "seg": 1})
	for sid in range(200, 212):
		w.execute({"c": "gather", "scrap": sid, "kind": 1, "p": Vector3.ZERO})
	var refused := w.execute({"c": "place", "k": "kiln", "p": Vector3(16.0, 0.65, -9.0)})
	suite.check(refused == "", "a kiln for the signal arm to stand on " + refused)
	var kiln: int = w.last_id
	await suite.frames(3)
	for site: String in Geo.SITES:
		game.player.position = Geo.SPAWNS[Geo.SITES.find(site)]
		await suite.frames(2)
		var floating := game.find_children("*", "Label3D", true, false).filter(func(l: Label3D) -> bool: return l.billboard != BaseMaterial3D.BILLBOARD_DISABLED)
		suite.check(floating.is_empty(), "no text floats in the %s" % site)
	game.player.position = Vector3(16.3, 0.1, -7.0)
	await suite.frames(3)
	var arm: SignalArm = game.view.nodes[kiln].get_node("Signal")
	suite.check(arm.state == "Idle", "a cold kiln's arm hangs")
	w.execute({"c": "feed", "id": kiln})
	await suite.frames(40)
	suite.check(arm.state == "Powered" and arm._arm.rotation_degrees.z > 30.0, "a burning kiln's arm is up")
	await _close(suite, game)


static func _step(suite: SceneTree, game: Node3D, wanted: String, title: String) -> void:
	await suite.frames(3)
	var now: String = game.builder.tutorial.step_id()
	suite.check(now == wanted, "%s (now at %s: %s)" % [title, now, game.builder.message])


static func _take(bot: Bot, piles: Array) -> void:
	for at: Vector3 in piles:
		await bot.walk(at, 1.6)
		await bot.press(KEY_E, at)


## The whole opening, from waking up to the quarry road, with nothing handed over.
static func _played_through(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	var bot := Bot.new(suite, game)
	var b: Node3D = game.builder
	var t: Tutorial = b.tutorial
	suite.check(t.step_id() == "gather" and b.hud._sheet_box.visible and t.sheet().toward.is_finite(), "a campaign opens on its first job, with a needle to it")

	await _take(bot, [Vector3(24.1, 0.5, 24.35), Vector3(31.8, 1.15, 26.4), Vector3(21.0, 1.3, 29.8)])
	await _step(suite, game, "pick", "three piles, then a pickaxe")
	await bot.craft("crude_pick")
	await _step(suite, game, "breakout", "a pickaxe, then the rockfall")
	await bot.walk(Vector3(21.8, 0, 24.0), 0.5)
	await bot.walk(Vector3(21.8, 0, 22.3), 0.5)
	var swings := 0
	while swings < 30 and game.player.position.z > 17.5:
		await bot.swing(Vector3(21.8, 0.25 + swings % 3 * 0.6, game.player.position.z - 1.0))
		await bot.walk(Vector3(21.8, 0, 16.0), 0.5, 0.6)
		swings += 1
	await _step(suite, game, "hatchet", "%d swings break out" % swings)
	await bot.craft("crude_axe")
	await bot.walk(Vector3(18.4, 0, 9.0), 0.5)
	await _step(suite, game, "oak", "a hatchet, then the oak")
	for child: Node in game.view._scenery.get_children():
		if str(child.get_meta("tag", "")).begins_with("log:8:"):
			for i in 8:
				if not child.visible:
					break
				await bot.walk(child.global_position, 1.5, 1.0)
				await bot.swing(child.global_position)
	await _step(suite, game, "gather2", "the oak, then Splinter's piles")
	await _take(bot, [Vector3(21.9, 0.5, 5.45), Vector3(22.7, 1.1, 4.5), Vector3(16.6, 0.4, 5.5)])
	await bot.craft("wooden_spade")
	await _step(suite, game, "ditch", "a spade, then the ditch")

	# A sprinting jump clears the ditch, but not the stakes behind it. The ladder leads back out.
	await bot.walk(Vector3(21.1, 0, 6.4), 0.5)
	await bot.walk(Vector3(21.1, 0, -1.0), 0.5, 4.0, true)
	suite.check(game.player.position.z > 0.2, "nobody jumps the ditch (z %.1f)" % game.player.position.z)
	await _climb_out(suite, bot, Vector3(22.2, 0, 2.4), Vector3(22.2, 0, 4.9), "the ditch")
	await bot.walk(Vector3(18.7, 0, 6.9), 0.5)
	await bot.walk(Vector3(18.7, 0, -1.0), 0.5, 4.0, true)
	suite.check(game.player.position.z > 0.2, "nor off the top of the mound (z %.1f)" % game.player.position.z)
	await _climb_out(suite, bot, Vector3(22.2, 0, 2.4), Vector3(22.2, 0, 4.9), "the ditch again")
	var shovelled := 0
	while t.step_id() == "ditch" and shovelled < 60:
		if float(game.world.stock().stone) < 900.0:
			await bot.walk(Vector3(18.6, 0, 7.3), 0.5, 3.0)
			b.tool = "fill"
			for i in 3:
				var spot := Vector3(17.9 + (shovelled % 4) * 0.5, 1.4, 4.9 + (shovelled % 3) * 0.5)
				while spot.y > -0.6 and game.world.land_distance(spot) > 0.0:
					spot.y -= 0.1
				await bot.swing(spot)
				shovelled += 1
		else:
			await bot.walk(Vector3(20.9, 0, 6.8), 0.5, 3.0)
			await bot.walk(Vector3(20.9, 0, 5.0), 0.4, 3.0)
			await bot.pour(Vector3(20.9, -2.5, 1.8))
			shovelled += 1
	await _step(suite, game, "over", "%d shovelfuls fill the ditch" % shovelled)
	await suite.frames(150)
	await bot.walk(Vector3(20.9, 0, 4.6), 0.5, 3.0)
	await bot.walk(Vector3(20.9, 0, -1.4), 0.5)
	suite.check(game.player.position.z < -0.5 and game.player.position.y > -0.5, "the gate opens and the filling carries a goblin over")

	await _step(suite, game, "rope", "the ditch counts once the player is across")
	await bot.craft("hemp_rope")
	await _step(suite, game, "mallet", "rope, then a mallet")
	await bot.craft("wooden_mallet")
	await _step(suite, game, "bridge", "a mallet, then the bridge")
	await bot.walk(Vector3(18.6, 0, -8.0), 0.5, 3.0, true)
	suite.check(game.player.position.z > -5.9, "nobody jumps the gap (z %.1f)" % game.player.position.z)
	await _climb_out(suite, bot, Vector3(22.0, 0, -4.4), Vector3(22.0, 0, -2.0), "the gap")
	await bot.walk(Vector3(18.6, 0, -2.0), 0.5)
	await bot.press(KEY_B)
	bot.look(Vector3(18.6, -0.1, -4.3))
	await suite.frames(4)
	b.try_place()
	await _step(suite, game, "cross", "one deck bridges the gap")
	await suite.frames(150)
	await bot.walk(Vector3(18.6, 0, -8.3), 0.6, 6.0)
	await _step(suite, game, "stores", "over the bridge into the camp")

	await _take(bot, [Vector3(18.9, 0.5, -16.6), Vector3(12.8, 1.15, -19.0)])
	await _step(suite, game, "ore", "the stores, then the ore")
	await _mine(bot)
	await _step(suite, game, "kiln", "two lumps of ore, then the kiln")
	await bot.walk(Vector3(18.5, 0, -9.6), 0.4)
	await bot.build("kiln", Vector3(17.0, 0, -8.0))
	suite.check(["kiln", "crusher", "smelter"].all(func(kind: String) -> bool: return kind in b.hud.slots), "the camp's machines are on the build bar")
	await _step(suite, game, "charcoal", "a kiln, then charcoal")
	await bot.use("kiln", KEY_E)
	for i in 30:
		await suite.frames(60)
		if t.step_id() != "charcoal":
			break
	await _step(suite, game, "rope2", "charcoal, then rope for the crusher")
	await bot.craft("hemp_rope")
	await bot.walk(Vector3(18.5, 0, -10.4), 0.4)
	await bot.build("crusher", Vector3(17.0, 0, -11.3))
	await _step(suite, game, "smelter", "a crusher, then a smelter")
	await bot.walk(Vector3(16.2, 0, -9.8), 0.4)
	await bot.build("smelter", Vector3(15.5, 0, -11.3))
	await _step(suite, game, "crank", "a smelter that the crusher already feeds")
	await _crank_an_ingot(suite, bot)
	await _step(suite, game, "tree", "the first ingot, then timber")

	for i in 40:
		if t.step_id() != "tree":
			break
		var tree := t._tree()
		await bot.walk(tree, 1.9, 8.0)
		await bot.swing(tree + Vector3(0, 0.35, 0))
	await _step(suite, game, "kit", "a tree, then the workbench")
	await _at_bench(bot)
	await bot.unlock(1)
	await _step(suite, game, "again", "the water kit, then one more ingot")
	await bot.walk(Vector3(18.5, 0, -10.0), 0.4)
	await _mine(bot)
	await _crank_an_ingot(suite, bot)
	await _step(suite, game, "fittings", "an ingot, then iron fittings")
	await _at_bench(bot)
	await bot.craft("iron_fittings", true)
	await _step(suite, game, "wheel", "fittings, then the waterwheel")
	await bot.walk(Vector3(18.4, 0, -14.6), 0.4, 6.0)
	if not b.build_mode:
		await bot.press(KEY_B)
	await bot.press(KEY_6)
	bot.look(Vector3(20.4, 0, -15.9))
	await suite.frames(4)
	b.try_place()
	await suite.frames(20)
	await bot.press(KEY_B)
	if t.step_id() == "belt":
		await bot.use("crusher", KEY_L)
		await bot.use("wheel", KEY_L)
		await suite.frames(20)
	await _step(suite, game, "watch", "the flume's water turns the crusher")
	await bot.walk(Vector3(18.5, 0, -12.4), 0.5)
	await bot.walk(Vector3(18.5, 0, -10.0), 0.4)
	await _mine(bot)
	await bot.use("crusher", KEY_E)
	await suite.frames(60 * 5)
	await _step(suite, game, "road", "it crushes ore with nobody cranking")
	# The needle alone leads there, on foot.
	var legs := 0
	while t.active() and legs < 130:
		await bot.walk(t.sheet().toward, 2.0, 1.0)
		legs += 1
	suite.check(not t.active() and game.player.position.distance_to(Geo.origin("quarry")) < 46.0, "following the needle on foot reaches the quarry (%s after %d legs)" % [game.player.position, legs])
	suite.check(not t.active() and not b.hud._sheet_box.visible and b.message.contains("20 iron"), "the quarry ends the tutorial and hands over its order")
	await suite.frames(40)
	suite.check(b.quarry_goals.next() == "Drive a machine with the waterfall", "which starts with a smaller goal")
	suite.check(game.view._scenery.get_children().all(func(n: Node) -> bool: return not str(n.get_meta("tag", "")).begins_with("travel:")), "and no arch to skip the road")
	await _close(suite, game)


static func _climb_out(suite: SceneTree, bot: Bot, foot: Vector3, top: Vector3, where: String) -> void:
	for i in 3:
		if bot.game.player.position.y > -0.5 and absf(bot.game.player.position.z - top.z) < 1.0:
			break
		await bot.walk(foot, 0.5, 2.0)
		await bot.walk(top, 0.5, 4.0)
	suite.check(bot.game.player.position.y > -0.5, "a ladder leads out of %s" % where)


static func _mine(bot: Bot) -> void:
	await bot.walk(Vector3(18.3, 0, -9.6), 0.4)
	for i in 12:
		if int(bot.game.world.stock().raw_ore) >= 2:
			break
		await bot.swing(Vector3(19.6, 0.5, -9.5))


static func _at_bench(bot: Bot) -> void:
	await bot.walk(Vector3(18.4, 0, -9.0), 0.5, 12.0)
	await bot.walk(Vector3(18.3, 0, -12.4), 0.5, 12.0)
	await bot.press(KEY_E, Vector3(19.6, 0.6, -12.8))


static func _crank_an_ingot(suite: SceneTree, bot: Bot) -> void:
	var w: World = bot.game.world
	var before := int(w.stock().iron)
	await bot.use("crusher", KEY_E)
	await bot.use("crusher", KEY_E)
	for i in 8:
		if int(w.state(bot.game.builder.tutorial._has("crusher"))["in"]) == 0:
			break
		await bot.crank("crusher", 3.0)
	for i in 30:
		if int(w.stock().iron) > before:
			break
		await suite.frames(60)
		await bot.use("smelter", KEY_E)


## Until the camp, tools only work on the job in hand.
static func _no_way_round(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	var t: Tutorial = game.builder.tutorial
	for sid in 12:
		game.send({"c": "gather", "scrap": sid, "kind": 0 if sid < 4 else 1 if sid < 9 else 2, "p": Vector3.ZERO})
	game.send({"c": "craft", "recipe": "crude_pick"})
	await suite.frames(3)
	var refused := func(command: Dictionary) -> bool: return game.send(command) != ""
	for wall: Vector3 in [Vector3(13.2, 1.0, 26.5), Vector3(31.8, 1.0, 26.0), Vector3(22.5, 1.0, 30.6), Vector3(18.0, 1.0, 21.0), Vector3(26.0, 1.0, 21.0), Vector3(13.8, 1.0, 9.0), Vector3(21.8, 0.0, 25.0)]:
		suite.check(refused.call({"c": "dig", "p": wall, "size": 0.75}), "no digging out at %s" % wall)
	suite.check(refused.call({"c": "place", "k": "deck", "p": Vector3(21.8, 2.0, 26.0), "len": 2.0, "wid": 2.0}) and refused.call({"c": "undo"}), "no building out either")
	suite.check(refused.call({"c": "fill", "p": Vector3(21.8, 0.1, 25.0), "size": 0.75}) and refused.call({"c": "fill", "p": Vector3(19.5, -2.0, 2.0), "size": 0.75}), "no filling before its time")
	suite.check(not refused.call({"c": "dig", "p": Vector3(21.8, 1.0, 21.0), "size": 0.75}), "the rockfall can be dug")
	suite.check(not t.gate_open("ditch") and not t.gate_open("gap"), "both gates stand")
	t.go_to_chapter(Tutorial.CAMP)
	suite.check(not refused.call({"c": "dig", "p": Vector3(2.0, 0.0, 2.0), "size": 0.75}) and t.gate_open("ditch") and t.gate_open("gap"), "from the camp on, the land is the player's")
	game.start_sandbox_game()
	game.world.save_path = SAVE
	await suite.frames(3)
	suite.check(not t.active() and t.gate_open("gap") and not refused.call({"c": "dig", "p": Vector3(2.0, 0.0, 2.0), "size": 0.75}), "free building has no tutorial, gates or limits")
	await _close(suite, game)


## Spending timber on the wrong things leaves a way on.
static func _out_of_timber(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	var t: Tutorial = game.builder.tutorial
	for sid in range(33, 39):
		game.world.execute({"c": "gather", "scrap": sid, "kind": 1, "p": Vector3.ZERO})
	t.at = Tutorial.STEPS.find_custom(func(step: Dictionary) -> bool: return step.id == "kiln")
	game.player.position = Vector3(16.3, 0.1, -9.0)
	await suite.frames(3)
	var sheet := t.sheet()
	suite.check(game.world.timber_left() == 0 and sheet.do.contains("Fell a tree") and sheet.toward.is_finite(), "with no timber left, the sheet leads to a tree")
	await _close(suite, game)


## Whoever has done it before can start at the quarry.
static func _skipped(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	game.start_past_tutorial()
	await suite.frames(20)
	var st: Dictionary = game.world.stock()
	suite.check(not game.builder.tutorial.active() and Geo.site_at(game.player.position) == "quarry", "a campaign can start at the quarry")
	suite.check(["pick_tier", "axe_tier", "shovel_tier", "mallet_tier"].all(func(tool: String) -> bool: return int(st[tool]) == 1) and game.world.kit_unlocked(1)
		and not game.world.kit_unlocked(2), "with the tutorial's tools and its kit")
	suite.check(["dig", "fill", "axe"].all(func(tool: String) -> bool: return tool in game.builder.unlocked_tools) and game.builder.build_unlocked and game.world.timber_left() >= 8,
		"in hand, and timber to start on (%s, %d)" % [game.builder.unlocked_tools, game.world.timber_left()])
	await _close(suite, game)


## Daylight through the crack points at the rockfall until somebody is through it.
static func _light_ahead(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	await suite.frames(5)
	var chamber: Chamber = game.view._scenery.find_child("Chamber", false, false)
	suite.check(chamber != null and chamber._shine > 0.9, "daylight comes in over the rockfall")
	for z: float in [20.6, 19.6, 18.6]:
		game.world.execute({"c": "dig", "p": Vector3(21.8, 1.4, z), "size": 1.0})
	await suite.frames(200)
	suite.check(chamber._shine == 0.0 and not chamber._light.visible, "and the beam goes once the way is open")
	await _close(suite, game)


static func _saved_halfway(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	var t: Tutorial = game.builder.tutorial
	for sid in 12:
		game.send({"c": "gather", "scrap": sid, "kind": 0 if sid < 4 else 1 if sid < 9 else 2, "p": Vector3.ZERO})
	game.send({"c": "craft", "recipe": "crude_pick"})
	await suite.frames(3)
	var saved: Dictionary = game.builder.export_session()
	t.stop()
	game.builder.restore_session(saved, true)
	suite.check(t.step_id() == "breakout", "a save comes back to the same job")
	game.world.apply_session.call(saved)
	suite.check(t.step_id() == "breakout", "and a loaded one does too")
	# One from before the gorge was widened may have left the player inside what is rock now.
	saved.erase("tutorial_land")
	saved.pos = [19.5, 0.1, 9.0]
	game.world.apply_session.call(saved)
	suite.check(t.step_id() == "stores" and game.player.position == TutorialLand.CAMP and int(game.world.stock().mallet_tier) >= 1 and game.world.tree_chopped(8), "one from the old gorge goes on in the camp, with its tools (%s)" % t.step_id())
	var far := PackedByteArray()
	far.resize(2 * (12 + 4096))
	far.encode_s32(0, 2)  # In the gorge. The other is at the yard's middle.
	suite.check(TutorialLand.without_old(far).size() == 12 + 4096, "and what was dug there is forgotten, but nothing else")
	# Saves from before the steps had names. Five was the workbench.
	for old: Array in [[1, 1], [2, 2], [3, 3], [4, 4], [5, 6], [-1, -1]]:
		t.restore({"tutorial_step": old[0]})
		suite.check(t.chapter() == old[1], "an older save at step %d goes on at part %d" % old)
	# Somebody who had already crossed the old walkway isn't sent back to bridge it.
	t.restore({"tutorial_step": 4})
	for seg: int in [1, 2, 3]:
		game.world.execute({"c": "chop_log", "tree": 8, "seg": seg})
	game.player.position = Vector3(16.3, 0.1, -9.0)
	await suite.frames(3)
	suite.check(t.chapter() == Tutorial.CAMP, "an older save in the camp goes on in the camp (%s)" % t.step_id())
	await _close(suite, game)


## A friend sees the same job, and either of them can finish it.
static func _with_a_friend(suite: SceneTree) -> void:
	var games: Array[Node3D] = []
	for i in 2:
		var holder := _space(suite)
		suite.set_multiplayer(SceneMultiplayer.new(), holder.get_path())
		var game: Node3D = load("res://main.tscn").instantiate()
		game.look_path = LOOK
		holder.add_child(game)
		games.append(game)
	var host := games[0]
	var guest := games[1]
	await suite.frames(3)
	host.start_new_game()
	host.world.save_path = SAVE
	await suite.frames(3)
	suite.check(host.net.host(24603) == OK and guest.net.join("127.0.0.1", 24603) == OK, "a friend joins the tutorial")
	for i in 300:
		await suite.process_frame
		if guest.net.synced:
			break
	await suite.frames(5)
	suite.check(guest.player.position.distance_to(host.player.position) < 3.0, "beside the host, inside the gates")
	suite.check(guest.builder.tutorial.step_id() == "gather", "the friend is given the same first job")
	for sid in 12:
		guest.send({"c": "gather", "scrap": sid, "kind": 0 if sid < 4 else 1 if sid < 9 else 2, "p": guest.player.global_position})
	for i in 200:
		await suite.process_frame
		if host.builder.tutorial.step_id() == "pick" and guest.builder.tutorial.step_id() == "pick":
			break
	suite.check(host.builder.tutorial.step_id() == "pick" and guest.builder.tutorial.step_id() == "pick", "what one gathers counts for both")
	guest.net.leave()
	host.net.leave()
	await suite.frames(5)
	for game in games:
		game.get_parent().queue_free()
	await suite.process_frame
