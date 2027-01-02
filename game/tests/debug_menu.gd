extends RefCounted
## The debug and test menu does what it says, asks before it touches a campaign, and marks it.
## Called from run_tests.gd. Everything is kept in files of its own.

const Geo := preload("res://geo.gd")
const DebugTools := preload("res://debug_tools.gd")
const LOOK := "user://test_debug_look.json"
const SAVE := "user://test_debug_campaign.json"
const BACKUP := "user://test_debug_campaign_before_testing.json"


static func run_all(suite: SceneTree) -> void:
	print("-- Debug and test menu")
	_clean()
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	game.campaign_path = SAVE
	suite.root.add_child(game)
	await suite.frames(3)
	var tools: Node = game.debug_tools
	var menu: CanvasLayer = game.debug_menu
	game._open_main_menu()
	menu.set_open(true)
	suite.check(not menu.is_open(), "the debug menu stays shut over the main menu")

	game.start_past_tutorial()
	game.world.save_path = SAVE
	await suite.frames(3)
	menu.set_open(true)
	suite.check(menu.is_open() and game.player.frozen, "it opens in a game, and the goblin stands still")
	var iron := int(game.world.stock().iron)
	menu.change(tools.give.bind("iron", 10))
	suite.check(int(game.world.stock().iron) == iron and not tools.tested, "a campaign is asked about before anything changes")
	menu._ask.hide()
	suite.check(int(game.world.stock().iron) == iron and not FileAccess.file_exists(BACKUP), "cancelling changes nothing")
	menu.change(tools.give.bind("iron", 10))
	menu._confirmed()
	suite.check(int(game.world.stock().iron) == iron + 10 and tools.tested, "saying yes gives the goods and marks the save")
	suite.check(FileAccess.file_exists(BACKUP), "a copy of the campaign is kept first")
	var timber: int = game.world.components_left().timber
	suite.check(tools.give("timber", 10) == "" and game.world.components_left().timber == timber + 10, "timber can be given")

	suite.check(tools.pull_part("windmill") == "" and game.builder.kind == "windmill" and game.builder.build_mode, "a part can be pulled into the hand")
	var cost: Dictionary = game.world.part_cost_of({"k": "windmill"}, true)
	var left: Dictionary = game.world.components_left()
	suite.check(cost.keys().all(func(item: String) -> bool: return left[item] >= cost[item]), "with what it costs in a campaign")
	suite.check(game.world.unlocks().all(func(group: Dictionary) -> bool: return group.open), "and the kits unlocked")
	suite.check(tools.give_gear("axe_tier") == "" and int(game.world.stock().axe_tier) == 2, "gear can be given")
	suite.check(tools.unlock_everything() == "" and int(game.world.stock().wrench_tier) == 2, "everything can be unlocked")

	game.world.save_game()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	suite.check(bool(saved.session.get("tested", false)), "the mark is saved with the game")

	var home: Vector3 = game.player.position
	var groups: Array = tools.places()
	var all_named: bool = groups.all(func(group: Array) -> bool: return not group[1].is_empty())
	suite.check(groups.size() == 4 and all_named and groups[1][1].size() == 7, "every list of places has something in it")
	suite.check(tools.teleport(Geo.SPAWNS[Geo.SITES.find("grove")]) == "" and Geo.site_at(game.player.position) == "grove", "it jumps to a place")
	suite.check(tools.go_back() == "" and game.player.position.distance_to(home) < 0.1, "and back again")

	tools.set_time(0.8)
	tools.hold_time(true)
	await suite.frames(30)
	suite.check(absf(game.time_of_day - 0.8) < 0.001, "the time of day can be set and held")
	tools.hold_time(false)

	tools.toggle_flying()
	var at: Vector3 = game.player.position + Vector3.UP * 5.0
	game.player.position = at
	await suite.frames(20)
	suite.check(game.player.position.distance_to(at) < 0.5, "flying, the goblin doesn't fall")
	tools.toggle_flying()

	var beasts: int = game.creatures.den.beasts.size()
	tools.spawn("grub")
	suite.check(game.creatures.den.beasts.size() == beasts + 1, "a creature can be spawned")
	tools.clear_creatures()
	suite.check(game.creatures.den.beasts.is_empty(), "and cleared")

	var args := DebugTools.measuring_args(PackedStringArray(["--benchmark", "--quality=low"]))
	suite.check("--" in args and args.find("--") < args.find("--benchmark"), "a measuring run is started with the benchmark's own flags")

	# Every page can be turned to, and holds its buttons.
	for page in menu.PAGES.size():
		menu._turn_to(page)
		await suite.frames(1)
	suite.check(menu._parts.size() >= 40 and menu._counts.size() >= 30, "the build and give pages list every part and good")
	menu.set_open(false)
	suite.check(not menu.is_open() and not game.player.frozen, "shutting it gives the goblin back")

	tools.set_speed(3.0)
	suite.check(tools.restore_backup() == "" and not tools.tested and int(game.world.stock().iron) == iron, "testing can be undone")
	suite.check(Engine.time_scale == 1.0 and game.world.save_path == SAVE, "and the game goes back to normal")

	game.start_sandbox_game()
	await suite.frames(2)
	suite.check(not tools.needs_warning() and tools.give("iron", 1) == "", "the free build isn't asked about")

	game.get_parent().remove_child(game)
	game.queue_free()
	await suite.frames(2)
	_clean()


static func _clean() -> void:
	for path: String in [SAVE, BACKUP, LOOK, LOOK.get_basename() + "_before_saves.json"]:
		for end: String in ["", ".bak", ".tmp"]:
			DirAccess.remove_absolute(path + end)
