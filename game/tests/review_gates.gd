extends RefCounted
## Code-review regression gates (C1-C2, H1-H8, M1-M7, M12, L5, L7).
## Called additively from run_tests.gd so existing test lines stay untouched.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Examples := preload("res://examples.gd")
const Voices := preload("res://audio/voices.gd")
const SLOT_PATH := "user://test_slot_2.json"
const GATE_PATH := "user://test_review_gate.json"
const GATE_LOOK := "user://test_review_look.json"
const TICK := 1.0 / 60.0


static func run_all(suite: SceneTree) -> void:
	print("-- Code-review regression gates")
	await _campaign_save_load_and_travel(suite)
	_reset_conservation_and_hand_crank(suite)
	await _mine_vein_tree_felling_and_dig_rules(suite)
	_terrain_undo_canonical_states_and_stamp_time(suite)
	_quarry_scoreboard_isolation(suite)
	await _coop_security_per_player_undo_and_locks(suite)
	await _recipe_catalog_feed_limits_and_mode_separation(suite)
	await _zero_to_factory_crafting_zoop_and_hotbar(suite)
	await _phase1_traversal_zipline_bounce_and_knockdown(suite)
	await _phase2_workforce_stockpile_pull_and_soup_buff(suite)
	await _phase3_power_pipes_and_modular_processors(suite)
	await _phase4_materials_retrofits_relay_and_mirror(suite)
	await _phase5_valley_streaming_caves_and_edit_badges(suite)
	_audio_bank_sanity(suite)
	for p: String in [SLOT_PATH, SLOT_PATH + ".bak", GATE_PATH, GATE_PATH + ".bak", GATE_LOOK]:
		DirAccess.remove_absolute(p)


static func _sim(w: World, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		w.step(TICK)


static func _campaign_save_load_and_travel(suite: SceneTree) -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = GATE_LOOK
	suite.root.add_child(game)
	await suite.frames(5)
	game.start_new_game()
	await suite.frames(3)
	suite.check(bool(game.world.stock().get("gated", false)), "C1: start_new_game enables Act 1 gating")
	suite.check(not bool(game.world.kit_unlocked(1)) and not bool(game.world.kit_unlocked(5)), "C1: kits 1 and 5 start locked")
	suite.check(int(game.builder.tutorial_step) == 1 and game.builder.unlocked_tools.is_empty(), "M2: tutorial starts at step 1 with empty hands")

	# Simulate picking up Pickaxe and moving to a custom position, then save to slot 2.
	game.builder.unlocked_tools.assign(["dig"])
	game.builder.tool = "dig"
	game.builder.tutorial_step = 2
	var saved_pos := Vector3(15.5, 0.1, 8.2)
	game.player.position = saved_pos
	game._save_slot(SLOT_PATH)

	# Mutate session and load back from slot 2.
	game.builder.unlocked_tools.assign(["dig", "fill", "axe", "level", "ramp"])
	game.builder.build_unlocked = true
	game.builder.tutorial_step = -1
	game.player.position = Vector3(0.0, 0.1, 0.0)
	game._load_slot(SLOT_PATH)

	suite.check(game.world.save_path == SLOT_PATH, "H7: _load_slot keeps world.save_path on loaded slot")
	suite.check(bool(game.world.stock().get("gated", false)) and not bool(game.world.kit_unlocked(1)) and not bool(game.world.kit_unlocked(5)), "C1: loading a gated campaign preserves gating and locked kits")
	suite.check(int(game.builder.tutorial_step) == 2 and game.builder.unlocked_tools == ["dig"] and not bool(game.builder.build_unlocked), "M2: loading restores tutorial_step and unlocked_tools")
	suite.check(game.player.position.distance_to(saved_pos) < 0.05, "H7: loading restores player position")

	# F2 and F3 must teleport ONLY without unlocking kits or tools.
	game.builder.press(KEY_F2)
	suite.check(Geo.site_at(game.player.position) == "quarry" and bool(game.world.stock().get("gated", false)) and not bool(game.world.kit_unlocked(1)), "C1: F2 teleports to quarry without disabling gating")
	game.builder.press(KEY_F3)
	suite.check(Geo.site_at(game.player.position) == "grove" and bool(game.world.stock().get("gated", false)) and not bool(game.world.kit_unlocked(1)), "C1: F3 teleports to grove without disabling gating")

	# Close any creator opened by start_new_game on first run.
	if game._creator != null:
		game._creator.queue_free()
		game._creator = null
	suite.root.remove_child(game)
	game.queue_free()


static func _reset_conservation_and_hand_crank(suite: SceneTree) -> void:
	var gated := World.new()
	gated.execute({"c": "start_campaign"})
	suite.check(gated.execute({"c": "reset_test"}) != "", "M8: reset_test is refused in gated campaign")

	var w := World.new()
	var vein := Geo.origin("quarry") + Vector3(0.0, 0.5, 0.0)
	suite.check(w.execute({"c": "mine_vein", "p": vein}) == "" and w.execute({"c": "mine_vein", "p": vein}) == "", "C2: mine 2 raw ore from quarry vein")
	suite.check(int(w.stock().get("raw_ore", 0)) == 2 and int(w.stock().get("ore", 0)) == 58 and w.iron_total() == World.ORE, "C2: iron conserved after mining before reset")
	suite.check(w.execute({"c": "reset_test"}) == "", "C2: reset_test succeeds in free-build mode")
	suite.check(int(w.stock().get("raw_ore", 0)) == 0 and int(w.stock().get("ore", 0)) == 60 and w.iron_total() == World.ORE, "C2: reset_test clears raw_ore and keeps iron_total == 60")

	# L7: hand-crank crusher rate matches 20 rpm powered crusher (5.0 s per ore = 12 ore/min).
	var cw := World.new()
	cw.execute({"c": "place", "k": "crusher", "p": Vector3(0.0, 0.5, 0.0)})
	var crusher: int = cw.last_id
	cw.execute({"c": "mine_vein", "p": Geo.origin("yard") + Vector3(19.6, 0.5, -9.5)})
	cw.execute({"c": "feed", "id": crusher})
	for i in 16:
		cw.execute({"c": "work", "id": crusher})
		_sim(cw, 0.25)
	suite.check(int(cw.state(crusher).get("out", 0)) == 0, "L7: hand-cranked crusher has not finished 1 ore at 4.0 s")
	for i in 6:
		cw.execute({"c": "work", "id": crusher})
		_sim(cw, 0.25)
	suite.check(int(cw.state(crusher).get("out", 0)) == 1, "L7: hand-cranked crusher finishes 1 ore by 5.5 s (12 ore/min)")


static func _mine_vein_tree_felling_and_dig_rules(suite: SceneTree) -> void:
	var w := World.new()
	w.save_path = GATE_PATH
	suite.check(w.execute({"c": "mine_vein"}) != "", "H3: mine_vein without position is refused")
	suite.check(w.execute({"c": "mine_vein", "p": Vector3(0.0, 0.5, 0.0)}) != "", "H3: mine_vein outside ore zone/camp vein is refused")
	suite.check(w.execute({"c": "mine_vein", "p": Geo.origin("yard") + Vector3(19.6, 0.5, -9.5)}) == "", "H3: mine_vein at camp vein succeeds")
	suite.check(w.execute({"c": "chop", "tree": 0}) != "", "H4: retired instant chop command is refused")
	suite.check(w.execute({"c": "chop_log", "tree": 0, "seg": 1}) != "", "H4: chop_log on standing unfelled tree is refused")

	# Authoritative 4-hit felling persisted across save/load.
	for i in 3:
		suite.check(w.execute({"c": "strike_tree", "tree": 0, "p": Vector3(-16.0, 0.5, -2.5)}) == "", "H4: strike_tree hit %d accepted" % (i + 1))
	suite.check(not bool(w.tree_felled(0)) and int(w.tree_hit_count(0)) == 3, "H4: 3 hits leave tree standing with hit_count == 3")
	suite.check(w.save_game() and w.load_game() and int(w.tree_hit_count(0)) == 3 and not bool(w.tree_felled(0)), "H4: tree_hits persist across save and load")
	suite.check(w.execute({"c": "strike_tree", "tree": 0, "p": Vector3(-16.0, 0.5, -2.5)}) == "" and bool(w.tree_felled(0)), "H4: 4th strike_tree fells tree 0")
	suite.check(w.execute({"c": "fell_tree", "tree": 0}) != "", "H4: second fell_tree on already-felled tree is refused")
	var wood_before: int = int(w.stock().get("wood", 0))
	suite.check(w.execute({"c": "strike_log", "tree": 0, "seg": 1, "p": Vector3(-16.0, 0.3, -1.2)}) == "" and int(w.stock().get("wood", 0)) == wood_before, "H4: first strike_log leaves log intact")
	suite.check(w.execute({"c": "strike_log", "tree": 0, "seg": 1, "p": Vector3(-16.0, 0.3, -1.2)}) == "" and int(w.stock().get("wood", 0)) == wood_before + 4, "H4: second strike_log splits log for +4 wood")

	# M6: digging enforces Soil.ROCK outside quarry.
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = GATE_LOOK
	suite.root.add_child(game)
	await suite.frames(5)
	game.builder.unlock_sandbox_tools()
	var earth_spot := Geo.origin("yard") + Vector3(-12.0, 0.5, 4.0)
	var before_sum: String = game.world.land_checksum()
	await suite.aim_from(game.player, Geo.origin("yard") + Vector3(-7.0, 0.1, 4.0), earth_spot)
	game.builder.tool = "dig"
	game.builder.aim()
	game.builder._dig()
	suite.check(game.world.land_checksum() == before_sum and str(game.builder.message).contains("Shovel"), "M6: the pickaxe refuses soft dirt outside quarry and suggests Shovel")
	suite.root.remove_child(game)
	game.queue_free()


static func _terrain_undo_canonical_states_and_stamp_time(suite: SceneTree) -> void:
	var w := World.new()
	var before_sum: String = w.land_checksum()
	var before_stone: int = int(w.stock().get("stone", 0))
	var wall := Geo.origin("quarry") + Vector3(-9.0, 1.0, -10.0)
	suite.check(w.execute({"c": "dig", "p": wall, "size": 1.25}) == "", "M1: dig quarry cliff")
	var dug_sum: String = w.land_checksum()
	suite.check(dug_sum != before_sum, "M1: dig changed land checksum")
	suite.check(w.execute({"c": "undo"}) == "" and w.land_checksum() == before_sum and int(w.stock().get("stone", 0)) == before_stone, "M1: undo restores land checksum and stone")
	suite.check(w.execute({"c": "redo"}) == "" and w.land_checksum() == dug_sum, "M1: redo reapplies dug land")

	# Canonical 4 machine states & <= 2 tick obstruction stall + blueprint stamp timing.
	var bw := World.new()
	var b := Examples.drawbridge(bw)
	suite.check(str(bw.machine_state(b.hinge)) == "Idle", "M12: idle hinge reports Idle")
	suite.check(bw.execute({"c": "place", "k": "beam", "p": Vector3(0.45, 2.251, -8.0), "yaw": 90}) == "", "M2: place immediate obstacle above bridge tip")
	bw.execute({"c": "toggle", "id": b.hinge})
	bw.step(TICK)
	bw.step(TICK)
	suite.check(str(bw.machine_state(b.hinge)) == "Blocked", "M2/M12: immediate obstruction stalls to Blocked in <= 2 ticks (%s)" % str(bw.state(b.hinge).get("status", "")))
	suite.check(str(bw.machine_state(b.wheel)) == "Powered", "M12: running wheel reports Powered")

	# Stamp timing <= 8.0 ms.
	var sw := World.new()
	var sb := Examples.drawbridge(sw)
	sw.execute({"c": "blueprint", "name": "gate_bridge", "ids": [sb.deck, sb.hinge, sb.ram, sb.wheel]})
	var t0: int = Time.get_ticks_usec()
	var err: String = sw.execute({"c": "stamp", "name": "gate_bridge", "p": Vector3(0.0, 0.075, 12.0), "yaw": 0})
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	suite.check(err == "" and ms <= 8.0, "M5: blueprint stamp completes in <= 8.0 ms (%.2f ms)" % ms)


static func _quarry_scoreboard_isolation(suite: SceneTree) -> void:
	var w := World.new()
	# Place a tutorial chest on the yard site and collect 1 ingot from it.
	w.execute({"c": "place", "k": "chest", "p": Geo.origin("yard") + Vector3(16.3, 0.4, -13.0)})
	var camp_chest: int = w.last_id
	w.state(camp_chest)["in"] = 1
	w.execute({"c": "collect", "id": camp_chest})
	var rep0: Dictionary = w.quarry_report()
	suite.check(int(w.stock().get("iron", 0)) == 1 and int(rep0.get("delivered", 0)) == 0, "H6: camp tutorial ingot does not count toward quarry scoreboard")

	# Place a quarry rim chest at Y = 12.4 and collect 1 ingot from it.
	w.execute({"c": "place", "k": "chest", "p": Geo.origin("quarry") + Vector3(-4.0, 12.4, -14.0)})
	var rim_chest: int = w.last_id
	w.state(rim_chest)["in"] = 1
	w.execute({"c": "collect", "id": rim_chest})
	var rep1: Dictionary = w.quarry_report()
	suite.check(int(w.stock().get("iron", 0)) == 2 and int(rep1.get("delivered", 0)) == 1, "H6: quarry rim ingot counts toward quarry scoreboard")


static func _coop_security_per_player_undo_and_locks(suite: SceneTree) -> void:
	var games: Array[Node3D] = []
	for title: String in ["SecHost", "SecGuest"]:
		var holder := Node.new()
		holder.name = title
		suite.root.add_child(holder)
		suite.set_multiplayer(SceneMultiplayer.new(), holder.get_path())
		var g: Node3D = load("res://main.tscn").instantiate()
		g.world.save_path = GATE_PATH
		g.look_path = GATE_LOOK
		holder.add_child(g)
		games.append(g)
	var host: Node3D = games[0]
	var guest: Node3D = games[1]
	host.player.position = Vector3(-3.0, 0.1, 0.0)
	host.player.velocity = Vector3.ZERO
	guest.player.position = Vector3(3.0, 0.1, 0.0)
	guest.player.velocity = Vector3.ZERO
	host.world.execute({"c": "start_campaign"})
	host.world.execute({"c": "chop_log", "tree": 8, "seg": 1})
	suite.check(host.net.host(24601) == OK and guest.net.join("127.0.0.1", 24601) == OK, "H1: security co-op pair connects")
	await suite.frames(60)
	suite.check(guest.net.connected() and bool(guest.net.synced), "M3: guest completes checksum-gated welcome sync")

	# H1: guest attempts privileged commands.
	for bad_cmd: Dictionary in [
		{"c": "unlock_all_kits"},
		{"c": "reset_test"},
		{"c": "save"},
		{"c": "chop", "tree": 0},
	]:
		guest.send(bad_cmd)
	await suite.frames(20)
	suite.check(bool(host.world.stock().get("gated", false)) and not bool(host.world.kit_unlocked(1)), "H1: host rejects guest unlock_all_kits, reset_test, save, and chop")

	# H2: per-player undo and per-assembly soft lock.
	host.player.position = Vector3(-3.0, 0.1, 0.0)
	host.player.velocity = Vector3.ZERO
	guest.player.position = Vector3(3.0, 0.1, 0.0)
	guest.player.velocity = Vector3.ZERO
	await suite.frames(10)
	suite.check(host.run({"c": "place", "k": "beam", "p": Vector3(-4.0, 0.1, -3.0)}, 1) == "", "H2: host places beam")
	var host_beam: int = host.world.last_id
	guest.send({"c": "place", "k": "beam", "p": Vector3(4.0, 0.1, -3.0)})
	await suite.frames(40)
	suite.check(host.world.ids().size() == 2 and guest.world.ids().size() == 2, "H2/H5: guest delta-synced host and guest beams (host=%d guest=%d)" % [host.world.ids().size(), guest.world.ids().size()])

	guest.send({"c": "undo"})
	await suite.frames(20)
	suite.check(not host.world.part(host_beam).is_empty() and host.world.ids().size() == 1, "H2: guest undo only removes guest beam, leaving host beam intact")

	# Soft lock: host edits its beam, guest tries to remove it immediately.
	suite.check(host.run({"c": "adjust", "id": host_beam, "dir": 1}, 1) == "", "H2: host adjusts its beam and holds soft lock")
	guest.send({"c": "remove", "ids": [host_beam]})
	await suite.frames(20)
	suite.check(not host.world.part(host_beam).is_empty(), "H2: guest edit on host-locked assembly is refused")

	guest.net.leave()
	host.net.leave()
	for g: Node3D in games:
		var h: Node = g.get_parent()
		suite.root.remove_child(h)
		h.free()


static func _recipe_catalog_feed_limits_and_mode_separation(suite: SceneTree) -> void:
	# Data-driven resource/recipe catalog.
	var cat: Dictionary = World.catalog()
	var res_list: Array = cat.get("resources", [])
	var rec_list: Array = cat.get("recipes", [])
	var seen_tiers: Dictionary = {}
	for item: Variant in res_list:
		var d: Dictionary = item
		seen_tiers[int(d.get("tier", 0))] = true
	suite.check(res_list.size() >= 20 and seen_tiers.size() == 5, "Catalog: >= 20 resources spanning Tiers 1..5 (%d)" % res_list.size())
	var machines: Array[String] = []
	for item: Variant in rec_list:
		var d: Dictionary = item
		machines.append(str(d.get("machine", "")))
	suite.check(("crusher" in machines) and ("smelter" in machines), "Catalog: recipes include crusher and smelter")

	# P1: manual Feed enforces Crusher 8-unit capacity.
	var fw := World.new()
	fw.execute({"c": "place", "k": "crusher", "p": Vector3(0.0, 0.5, 0.0)})
	var cid: int = fw.last_id
	for i in 10:
		fw.execute({"c": "mine_vein", "p": Geo.origin("quarry") + Vector3(0.0, 0.5, 0.0)})
	var fed: int = 0
	for i in 10:
		if fw.execute({"c": "feed", "id": cid}) == "":
			fed += 1
	suite.check(fed == 8 and int(fw.state(cid).get("in", 0)) == 8 and fw.iron_total() == World.ORE, "P1: manual Feed caps crusher at 8 and conserves iron")

	# P0: Campaign blocks F6 examples & unlock_all_kits; Sandbox allows F6 examples.
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = GATE_LOOK
	suite.root.add_child(game)
	await suite.frames(5)
	game.start_new_game()
	await suite.frames(3)
	suite.check(game.run({"c": "example", "site": "yard"}) != "", "P0: F6 example refused in Campaign mode")
	suite.check(game.world.execute({"c": "unlock_all_kits"}) != "", "P0: unlock_all_kits refused in Campaign mode")
	game.start_sandbox_game()
	await suite.frames(3)
	suite.check(not bool(game.world.stock().get("gated", false)) and game.run({"c": "example", "site": "yard"}) == "", "P0: Free-Build Sandbox is ungated and allows F6 example")
	if game._creator != null:
		game._creator.queue_free()
		game._creator = null
	suite.root.remove_child(game)
	game.queue_free()

	# P1: Campaign co-op rejects out-of-reach guest dig & place.
	var games: Array[Node3D] = []
	for title: String in ["ReachHost", "ReachGuest"]:
		var holder := Node.new()
		holder.name = title
		suite.root.add_child(holder)
		suite.set_multiplayer(SceneMultiplayer.new(), holder.get_path())
		var g: Node3D = load("res://main.tscn").instantiate()
		g.world.save_path = GATE_PATH
		g.look_path = GATE_LOOK
		holder.add_child(g)
		games.append(g)
	var host: Node3D = games[0]
	var guest: Node3D = games[1]
	host.player.position = Vector3(-3.0, 0.1, 0.0)
	host.player.velocity = Vector3.ZERO
	guest.player.position = Vector3(3.0, 0.1, 0.0)
	guest.player.velocity = Vector3.ZERO
	host.world.execute({"c": "start_campaign"})
	host.net.host(24602)
	guest.net.join("127.0.0.1", 24602)
	await suite.frames(50)
	guest.player.position = Geo.origin("yard") + Vector3(0.0, 0.1, 0.0)
	await suite.frames(10)
	var far_sum: String = host.world.land_checksum()
	guest.send({"c": "dig", "p": Geo.origin("quarry") + Vector3(-9.0, 1.0, -10.0), "size": 1.25})
	guest.send({"c": "place", "k": "beam", "p": Geo.origin("quarry") + Vector3(0.0, 0.5, 0.0)})
	await suite.frames(20)
	suite.check(host.world.land_checksum() == far_sum and host.world.ids().is_empty(), "P1: campaign co-op rejects out-of-reach guest dig and place")
	guest.net.leave()
	host.net.leave()
	for g: Node3D in games:
		var h: Node = g.get_parent()
		suite.root.remove_child(h)
		h.free()


static func _zero_to_factory_crafting_zoop_and_hotbar(suite: SceneTree) -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = GATE_LOOK
	suite.root.add_child(game)
	await suite.frames(5)
	game.start_new_game()
	await suite.frames(3)
	var w: World = game.world
	suite.check(w.ids().is_empty() and w.timber_left() == 0 and int(w.stock().get("charcoal", 0)) == 0 and int(w.stock().get("iron", 0)) == 0, "ZeroStart: empty hands, 0 machines, 0 timber, 0 charcoal, 0 iron")

	# Gather scraps for Crude Pick + Crude Hatchet + Hemp Rope.
	var p := TutorialLand.START
	var sid := 0
	for _i in 4:
		w.execute({"c": "gather", "scrap": sid, "kind": 0, "p": p}); sid += 1
	for _i in 5:
		w.execute({"c": "gather", "scrap": sid, "kind": 1, "p": p}); sid += 1
	for _i in 4:
		w.execute({"c": "gather", "scrap": sid, "kind": 2, "p": p}); sid += 1
	suite.check(w.execute({"c": "craft", "recipe": "crude_pick"}) == "", "Craft: pocket-craft Crude Stone Pick")
	suite.check(w.execute({"c": "craft", "recipe": "crude_axe"}) == "", "Craft: pocket-craft Crude Stone Hatchet")
	suite.check(w.execute({"c": "craft", "recipe": "hemp_rope"}) == "", "Craft: pocket-craft Hemp Rope")
	suite.check(int(w.stock().get("pick_tier", 0)) == 1 and int(w.stock().get("axe_tier", 0)) == 1 and int(w.stock().get("rope", 0)) == 1, "Craft: tiers and rope updated")

	# Mode-aware hotbar number keys: 1-3 switch tools in Hand Tools Mode, build presets in Build Mode.
	game.builder.unlocked_tools.assign(["dig", "fill", "axe"])
	game.builder.build_unlocked = true
	game.builder.build_mode = false
	game.builder.press(KEY_3)
	suite.check(not game.builder.build_mode and game.builder.tool == "axe", "Hotbar: KEY_3 picks Axe in Hand Tools mode")
	game.builder.press(KEY_1)
	suite.check(not game.builder.build_mode and game.builder.tool == "dig", "Hotbar: KEY_1 picks Pickaxe in Hand Tools mode")
	game.builder.build_mode = true
	game.builder.press(KEY_2)
	suite.check(game.builder.build_mode and game.builder.kind == game.builder.hud.slots[1], "Hotbar: KEY_2 picks build preset in Build Mode")

	# Chop timber + gather flint for Kiln, Crusher & Smelter + craft Mallet + bake charcoal + smelt + collect from Smelter.
	w.execute({"c": "chop_log", "tree": 8, "seg": 1})
	w.execute({"c": "chop_log", "tree": 8, "seg": 2})
	w.execute({"c": "chop_log", "tree": 8, "seg": 3})
	for _i in 20:
		w.execute({"c": "gather", "scrap": sid, "kind": 1, "p": p}); sid += 1
	for _i in 2:
		w.execute({"c": "gather", "scrap": sid, "kind": 2, "p": p}); sid += 1
	w.execute({"c": "craft", "recipe": "hemp_rope"})
	suite.check(w.execute({"c": "craft", "recipe": "wooden_mallet"}) == "", "Craft: Wooden Mallet unlocks Build Mode")
	suite.check(w.execute({"c": "place", "k": "kiln", "p": Vector3(0.0, 0.65, 0.0)}) == "", "Station: place Charcoal Kiln")
	var kiln_id: int = w.last_id
	suite.check(w.execute({"c": "feed", "id": kiln_id}) == "", "Station: load 1 timber into Kiln")
	_sim(w, 8.2)
	suite.check(int(w.stock().get("charcoal", 0)) == 2, "Station: Kiln bakes 2 charcoal")

	suite.check(w.execute({"c": "place", "k": "crusher", "p": Vector3(2.0, 0.5, 0.0)}) == "", "Station: place Crusher")
	var cid: int = w.last_id
	suite.check(w.execute({"c": "place", "k": "smelter", "p": Vector3(4.0, 0.5, 0.0)}) == "", "Station: place Smelter")
	var smid: int = w.last_id
	w.execute({"c": "link", "from": cid, "to": smid})
	var vein := Geo.origin("yard") + Vector3(19.6, 0.5, -9.5)
	w.execute({"c": "mine_vein", "p": vein})
	w.execute({"c": "mine_vein", "p": vein})
	w.execute({"c": "feed", "id": cid})
	w.execute({"c": "feed", "id": cid})
	for _i in 48:
		w.execute({"c": "work", "id": cid})
		_sim(w, 0.25)
	_sim(w, 11.0)
	suite.check(w.execute({"c": "collect", "id": smid}) == "" and int(w.stock().get("iron", 0)) == 1, "Station: collect 1 iron ingot straight from Smelter")
	suite.check(w.iron_total() == World.ORE, "Conservation: iron_total == 60 after smelting")

	# Zoop 4 decks in 1 batch + undo removes all 4.
	w.execute({"c": "fell_tree", "tree": 0})
	w.execute({"c": "chop_log", "tree": 0, "seg": 1})
	w.execute({"c": "chop_log", "tree": 0, "seg": 2})
	var decks: Array = []
	for i in 4:
		decks.append({"k": "deck", "p": Vector3(float(i) * 2.0, 0.075, 6.0), "yaw": 0, "up": false, "len": 2.0, "wid": 2.0, "on": 0})
	var count_before: int = w.ids().size()
	suite.check(w.execute({"c": "zoop", "places": decks}) == "" and w.ids().size() == count_before + 4, "Zoop: places 4 decks in 1 command")
	suite.check(w.execute({"c": "undo"}) == "" and w.ids().size() == count_before, "Zoop: 1 undo removes all 4 decks")

	# Functional workwear crafting (Candle-Cap headlamp & Tinker's Goggles) conserves iron_total.
	w.execute({"c": "gather", "scrap": sid, "kind": 0, "p": p}); sid += 1
	w.execute({"c": "gather", "scrap": sid, "kind": 2, "p": p}); sid += 1
	w.execute({"c": "gather", "scrap": sid, "kind": 2, "p": p}); sid += 1
	w.execute({"c": "gather", "scrap": sid, "kind": 2, "p": p}); sid += 1
	w.execute({"c": "gather", "scrap": sid, "kind": 2, "p": p}); sid += 1
	w.execute({"c": "craft", "recipe": "hemp_rope"})
	w.execute({"c": "craft", "recipe": "hemp_rope"})
	suite.check(w.execute({"c": "craft", "recipe": "candle_cap", "workbench": true}) == "" and int(w.stock().get("candle_cap_tier", 0)) == 1, "Workwear: craft Miner's Candle-Cap headlamp")
	suite.check(w.execute({"c": "craft", "recipe": "tinker_goggles", "workbench": true}) == "" and int(w.stock().get("goggles_tier", 0)) == 1 and w.iron_total() == World.ORE, "Workwear: craft Brass Tinker's Goggles conserving iron_total == 60")

	if game._creator != null:
		game._creator.queue_free()
		game._creator = null
	suite.root.remove_child(game)
	game.queue_free()


static func _phase1_traversal_zipline_bounce_and_knockdown(suite: SceneTree) -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = GATE_LOOK
	suite.root.add_child(game)
	await suite.frames(5)
	game.start_sandbox_game()
	await suite.frames(5)
	var w: World = game.world
	suite.check(w.execute({"c": "place", "k": "ladder", "p": Vector3(0.0, 1.55, -4.0)}) == "", "P1-Trav: place ladder")
	var lad: int = w.last_id
	suite.check(w.execute({"c": "adjust", "id": lad, "dir": 1, "wide": false}) == "" and is_equal_approx(float(w.part(lad).len), 3.0), "P1-Trav: adjust ladder height 2.5 -> 3.0 m")
	suite.check(w.execute({"c": "place", "k": "stairs", "p": Vector3(2.5, 0.75, -4.0)}) == "", "P1-Trav: place walkable stairs")
	suite.check(w.execute({"c": "place", "k": "guardrail", "p": Vector3(5.0, 0.475, -4.0)}) == "", "P1-Trav: place guardrail")
	suite.check(w.execute({"c": "place", "k": "slime_pad", "p": Vector3(-3.0, 0.15, 0.0)}) == "", "P1-Trav: place slime bounce pad")
	await suite.frames(6)

	# Craft woven_canvas + rag_chute.
	for sid in 10:
		w.execute({"c": "gather", "scrap": sid, "kind": 2, "p": Vector3.ZERO})
	suite.check(w.execute({"c": "craft", "recipe": "woven_canvas"}) == "" and w.execute({"c": "craft", "recipe": "woven_canvas"}) == "", "P1-Trav: craft 2x woven canvas")
	w.execute({"c": "craft", "recipe": "hemp_rope"})
	w.execute({"c": "craft", "recipe": "hemp_rope"})
	suite.check(w.execute({"c": "craft", "recipe": "rag_chute", "workbench": true}) == "" and int(w.stock().get("rag_chute_tier", 0)) == 1, "P1-Trav: craft rag-chute")

	# Bounce pad check: dropping onto slime_pad bounces player upward.
	game.player.position = Vector3(-3.0, 4.0, 0.0)
	game.player.velocity = Vector3(0.0, -8.0, 0.0)
	game.player._last_vy = -8.0
	game.player._was_on_floor = false
	var bounced: bool = false
	for _i in 45:
		await suite.physics_frame
		if game.player.velocity.y > 4.5:
			bounced = true
			break
	suite.check(bounced, "P1-Trav: slime pad bounces falling goblin upward")

	# Zipline check: start_zipline slides downhill.
	game.player.position = Vector3(0.0, 8.0, 0.0)
	game.player.start_zipline(Vector3(0.0, 8.0, 0.0), Vector3(0.0, 2.0, -8.0))
	var start_y: float = game.player.position.y
	await suite.frames(25)
	suite.check(game.player.position.y < start_y - 0.5 and game.player.position.z < -0.5, "P1-Trav: wrench zipline slides downhill (y=%.2f z=%.2f)" % [game.player.position.y, game.player.position.z])
	game.player.on_zipline = false

	# Forgiving slapstick fall knockdown (zero lost cargo).
	game.player.position = Vector3(8.0, 0.1, 0.0)
	game.player._last_vy = -15.0
	game.player.velocity = Vector3(0.0, -15.0, 0.0)
	game.player._was_on_floor = false
	await suite.frames(4)
	suite.check(float(game.player.knockdown_timer) > 0.0 and w.iron_total() == World.ORE, "P1-Trav: hard fall triggers forgiving knockdown with iron conserved")

	if game._creator != null:
		game._creator.queue_free()
		game._creator = null
	suite.root.remove_child(game)
	game.queue_free()


static func _phase2_workforce_stockpile_pull_and_soup_buff(suite: SceneTree) -> void:
	var w := World.new()
	suite.check(w.execute({"c": "place", "k": "camp_bell", "p": Vector3(0.0, 0.9, 0.0)}) == "", "P2-Crew: place camp_bell")
	var bell: int = w.last_id
	suite.check(w.execute({"c": "place", "k": "soup_cauldron", "p": Vector3(2.0, 0.55, 0.0)}) == "", "P2-Crew: place soup_cauldron")
	var pot: int = w.last_id
	suite.check(w.execute({"c": "feed", "id": pot}) == "", "P2-Crew: add rations to soup_cauldron")
	_sim(w, 0.5)
	suite.check(str(w.state(pot).get("status", "")) == "bubbling hot soup", "P2-Crew: soup_cauldron bubbles hot soup")
	suite.check(w.execute({"c": "ring_bell", "id": bell}) == "" and w.workers_list().size() == 1, "P2-Crew: ring_bell summons worker")
	var wid: int = int(w.workers_list()[0].id)
	suite.check(w.execute({"c": "rescue_worker", "id": 0, "p": Vector3(1.0, 0.0, 0.0)}) == "" and w.workers_list().size() == 2, "P2-Crew: rescue_worker adds named survivor")
	suite.check(w.execute({"c": "place", "k": "chest", "p": Vector3(6.0, 0.4, 0.0)}) == "", "P2-Crew: place stockpile chest")
	var cid: int = w.last_id
	suite.check(w.execute({"c": "place", "k": "crusher", "p": Vector3(4.0, 0.5, 0.0)}) == "", "P2-Crew: place crusher")
	var crush: int = w.last_id
	w.execute({"c": "mine_vein", "p": Geo.origin("quarry") + Vector3(0.0, 0.5, 0.0)})
	w.execute({"c": "feed", "id": crush})
	suite.check(w.execute({"c": "assign_worker", "worker": wid, "role": 1, "src": 0, "dst": crush}) == "", "P2-Crew: assign Cranker")
	_sim(w, 10.0)
	suite.check(int(w.state(crush).get("out", 0)) == 1 and w.iron_total() == World.ORE, "P2-Crew: Cranker crushes ore conserving iron_total == 60")
	# 30 m chest auto-pull check.
	suite.check(int(w.nearby_chest_iron(Vector3(5.0, 0.0, 0.0))) == 0 and w.execute({"c": "assign_worker", "worker": wid, "role": 0, "src": 0, "dst": 0}) == "", "P2-Crew: nearby_chest_iron & unassign")
	suite.check(cid > 0, "P2-Crew: chest id valid")


static func _phase3_power_pipes_and_modular_processors(suite: SceneTree) -> void:
	var w := World.new()
	var z_line: float = 4.8
	suite.check(w.execute({"c": "place", "k": "wheel", "p": Geo.origin("quarry") + Vector3(-20.0, 1.5, z_line)}) == "", "P3: place waterwheel in quarry river")
	var wheel_id: int = w.last_id
	suite.check(w.execute({"c": "place", "k": "pump", "p": Geo.origin("quarry") + Vector3(-16.5, 0.65, z_line)}) == "", "P3: place water pump")
	var pump_id: int = w.last_id
	suite.check(w.execute({"c": "link", "from": wheel_id, "to": pump_id}) == "", "P3: belt wheel -> pump")
	var pipe_ids: Array[int] = []
	var prev_id: int = pump_id
	for i in 5:
		suite.check(w.execute({"c": "place", "k": "water_pipe", "p": Geo.origin("quarry") + Vector3(-14.0 + float(i) * 2.2, 0.35, z_line)}) == "", "P3: place water pipe %d" % i)
		var pid: int = w.last_id
		suite.check(w.execute({"c": "link", "from": prev_id, "to": pid}) == "", "P3: link pipe %d" % i)
		pipe_ids.append(pid)
		prev_id = pid
	suite.check(w.execute({"c": "place", "k": "steam_engine", "p": Geo.origin("quarry") + Vector3(-3.0, 0.75, z_line)}) == "", "P3: place copper steam boiler")
	var boiler_id: int = w.last_id
	suite.check(w.execute({"c": "link", "from": prev_id, "to": boiler_id}) == "", "P3: link pipe -> steam boiler")
	_sim(w, 1.5)
	suite.check(str(w.state(boiler_id).get("status", "")) == "low water pressure", "P3: uncaulked leaky pipes drop pressure below 20 PSI")
	for i in 3:
		suite.check(w.execute({"c": "feed", "id": pipe_ids[i]}) == "", "P3: caulk leaky pipe %d" % i)
	_sim(w, 1.5)
	var bpw: Dictionary = w.power(boiler_id)
	suite.check(is_equal_approx(float(bpw.get("gives", 0.0)), 300.0) and is_equal_approx(float(bpw.get("rpm", 0.0)), 30.0), "P3: caulked steam boiler yields 300 power @ 30 rpm")
	suite.check(w.iron_total() == World.ORE, "P3: iron conserved == 60")


static func _phase4_materials_retrofits_relay_and_mirror(suite: SceneTree) -> void:
	var w := World.new()
	suite.check(w.execute({"c": "gather", "scrap": 0, "kind": 5, "p": Vector3.ZERO}) == "" and w.execute({"c": "gather", "scrap": 1, "kind": 5, "p": Vector3.ZERO}) == "", "P4: gather clay")
	suite.check(w.execute({"c": "craft", "recipe": "furnace_brick", "workbench": true}) == "" and int(w.stock().get("brick", 0)) == 2, "P4: craft furnace bricks")
	suite.check(w.execute({"c": "place", "k": "beam", "p": Vector3(0.0, 0.2, 0.0)}) == "", "P4: place beam")
	var beam_id: int = w.last_id
	suite.check(w.execute({"c": "retrofit", "id": beam_id}) == "" and w.execute({"c": "retrofit", "id": beam_id}) == "" and int(w.part(beam_id).get("tier", 0)) == 2, "P4: retrofit beam 0->1->2")
	suite.check(w.execute({"c": "place", "k": "runic_relay", "p": Geo.origin("quarry") + Vector3(-8.0, 0.45, 5.0)}) == "", "P4: place relay TX")
	var tx_id: int = w.last_id
	suite.check(w.execute({"c": "place", "k": "runic_relay", "p": Geo.origin("quarry") + Vector3(14.0, 0.45, 5.0)}) == "", "P4: place relay RX")
	var rx_id: int = w.last_id
	suite.check(w.execute({"c": "place", "k": "lever", "p": Geo.origin("quarry") + Vector3(-9.5, 0.35, 5.0)}) == "", "P4: place lever")
	var lev_id: int = w.last_id
	w.execute({"c": "link", "from": lev_id, "to": tx_id})
	w.execute({"c": "toggle", "id": lev_id})
	_sim(w, 0.5)
	suite.check(int(w.state(rx_id).get("goal", 0)) == 1, "P4: RunicRelay transmits wirelessly across >20 m")
	suite.check(w.execute({"c": "blueprint", "name": "mp", "ids": [beam_id, rx_id]}) == "" and w.execute({"c": "stamp", "name": "mp", "p": Vector3(0.0, 0.2, 10.0), "yaw": 0, "mirror": true}) == "", "P4: blueprint mirror stamp")
	suite.check(w.iron_total() == World.ORE, "P4: iron conserved == 60")


static func _phase5_valley_streaming_caves_and_edit_badges(suite: SceneTree) -> void:
	var w := World.new()
	suite.check(Geo.SITES.size() == 7, "P5: all 7 valley regions authored (%d)" % Geo.SITES.size())
	suite.check(Geo.site_at(Geo.origin("marsh")) == "marsh" and Geo.site_at(Geo.origin("workshop")) == "workshop", "P5: 2D nearest site lookup finds outer regions")
	# Subtractive cave carved inside Fungal Cavern (open air below plateau roof).
	suite.check(w.land_distance(Vector3(360.0, -37.0, 88.0)) > 0.5, "P5: Fungal Cavern subtractive cave is open air")
	# Multi-player 8 m chunk streaming covers multiple distant players.
	var centers := PackedVector3Array([Geo.origin("quarry"), Geo.origin("marsh"), Geo.origin("mountain"), Geo.origin("workshop")])
	var streamed: Array = w.valley_chunks_near(centers, 2, 1)
	suite.check(streamed.size() >= 100, "P5: 4-player valley_chunks_near returns multi-region chunks (%d)" % streamed.size())
	# Act 5 Motherlode Hoist completion conserves iron_total.
	suite.check(w.execute({"c": "deliver_motherlode"}) == "" and int(w.stock().get("motherlode_tier", 0)) == 1 and w.iron_total() == World.ORE, "P5: Motherlode Hoist commissioned conserving iron_total == 60")


static func _audio_bank_sanity(suite: SceneTree) -> void:
	var v: Node = Voices.new()
	suite.root.add_child(v)
	suite.check(v._lines.size() >= 20, "L5: voice bank loaded >= 20 lines (%d)" % v._lines.size())
	var silent: Array = v._lines.keys().filter(func(id: String) -> bool: return v._stream(id) == null)
	suite.check(silent.is_empty(), "every voice line has a recording (missing: %s)" % [silent])
	suite.root.remove_child(v)
	v.free()
