extends RefCounted
## Saving and loading never lose a game without asking. Called from run_tests.gd.
## Everything is kept in files of its own, so a player's saves are never touched.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Examples := preload("res://examples.gd")
const LOOK := "user://test_safety_look.json"
const MAIN := "user://test_safety_campaign.json"
const OTHER := "user://test_safety_other.json"
const SLOTS := "user://test_safety_slots"
const TICK := 1.0 / 60.0


static func run_all(suite: SceneTree) -> void:
	print("-- Safe saving and loading")
	_clean()
	_half_done_cycles(suite)
	_workers_mid_walk(suite)
	_backup_is_kept(suite)
	await _menus(suite)
	_clean()


static func _clean() -> void:
	var paths := [MAIN, OTHER]
	for i in range(1, 6):
		paths.append("%s/slot_%d.json" % [SLOTS, i])
	for path: String in paths:
		for end: String in ["", ".bak", ".tmp", ".damaged"]:
			DirAccess.remove_absolute(path + end)
	for look: String in [LOOK, LOOK.get_basename() + "_before_saves.json"]:
		DirAccess.remove_absolute(look)
	DirAccess.remove_absolute(SLOTS)


static func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


static func _sim(w: World, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		w.step(TICK)


## Where two states first differ, or "". Reading a save back can move a number by its last digit.
static func _differs(a: Variant, b: Variant, path := "") -> String:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return path + " has other keys"
		for key: Variant in a:
			var below := _differs(a[key], b.get(key), "%s.%s" % [path, key])
			if below != "":
				return below
		return ""
	if a is Array and b is Array and a.size() == b.size():
		for i in (a as Array).size():
			var below := _differs(a[i], b[i], "%s[%d]" % [path, i])
			if below != "":
				return below
		return ""
	if (a is float or a is int) and (b is float or b is int):
		return "" if absf(float(a) - float(b)) < 1e-9 else "%s: %s, not %s" % [path, b, a]
	return "" if typeof(a) == typeof(b) and a == b else "%s: %s, not %s" % [path, b, a]


## The same machines, saved part way through their work, go on exactly as if never saved.
static func _carries_on(suite: SceneTree, w: World, what: String) -> void:
	w.save_path = MAIN
	suite.check(w.save_game(), "%s: saves part way through" % what)
	var copy := World.new()
	copy.save_path = MAIN
	suite.check(copy.load_game(), "%s: loads again" % what)
	var first := ""
	for second in 40:
		_sim(w, 1.0)
		_sim(copy, 1.0)
		var differs := _differs(w.data, copy.data)
		if differs != "":
			first = " (after %d s %s)" % [second + 1, differs]
			break
	suite.check(first == "", "%s: carries on the same after loading%s" % [what, first])
	# Loading back over the world that went on matches a world that only just loaded.
	copy.load_game()
	w.load_game()
	_sim(w, 12.0)
	_sim(copy, 12.0)
	var over := _differs(copy.data, w.data)
	suite.check(over == "", "%s: loading over a running game matches loading afresh %s" % [what, over])


static func _half_done_cycles(suite: SceneTree) -> void:
	for design: String in ["lift", "railway", "ramp", "chute_relay", "drawbridge", "gearbox"]:
		for at: float in [2.35, 11.7]:
			var w := World.new()
			(Examples.new() as Object).call(design, w)
			_sim(w, at)
			_carries_on(suite, w, "%s at %.2f s" % [design, at])


static func _workers_mid_walk(suite: SceneTree) -> void:
	var w := World.new()
	var from := Examples._put(w, "chest", Vector3(-2, 0.5, 2))
	var to := Examples._put(w, "chest", Vector3(9, 0.5, 9))
	var data := w.data
	data.state[str(from)].in = 12
	data.workers = [{"id": 1, "name": "Tester", "look_seed": 3, "pos": [-3.0, 0.0, 2.0], "role": 2, "src": from, "dst": to, "cargo": 0, "carried": 0, "nap": 0.0, "status": ""}]
	w.data = data
	suite.check((w.data.workers as Array).size() == 1, "a porter is at work")
	_sim(w, 3.4)
	# The way a porter walks is worked out again after a load, so the time may differ a little.
	# Nothing it carries may be lost or doubled, and it must go on working.
	w.save_path = MAIN
	w.save_game()
	var copy := World.new()
	copy.save_path = MAIN
	copy.load_game()
	var delivered: int = copy.state(to).in
	_sim(copy, 60.0)
	var held: int = copy.state(from).in + copy.state(to).in + int((copy.data.workers as Array)[0].carried)
	suite.check(held == 12 and int(copy.state(to).in) > delivered, "a porter saved on the way carries on, with nothing lost")


static func _backup_is_kept(suite: SceneTree) -> void:
	_clean()
	var w := World.new()
	w.save_path = MAIN
	w.execute({"c": "start_campaign"})
	w.save_game()
	w.save_game()
	var good := FileAccess.get_file_as_string(MAIN + ".bak")
	_write(MAIN, "{ damaged")
	w.save_game()
	suite.check(FileAccess.get_file_as_string(MAIN + ".bak") == good, "saving over a damaged file keeps the good backup")


static func _button(under: Node, text: String) -> Button:
	for node in under.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == text and button.is_visible_in_tree() and not button.disabled and not button.is_queued_for_deletion():
			return button
	return null


static func _press(suite: SceneTree, under: Node, text: String) -> bool:
	var button := _button(under, text)
	if button == null:
		suite.check(false, "there is a %s button to press" % text)
		return false
	button.pressed.emit()
	await suite.frames(2)
	return true


static func _says(under: Node, part: String) -> bool:
	for node in under.find_children("*", "Label", true, false):
		if (node as Label).is_visible_in_tree() and part in (node as Label).text:
			return true
	return false


static func _slot(menu: CanvasLayer, number: int) -> Node:
	var rows: Array = menu._slot_list.get_children().filter(func(row: Node) -> bool: return not row.is_queued_for_deletion())
	return rows[number - 1]


static func _done(suite: SceneTree, game: Node3D) -> void:
	if game._creator != null:
		game._creator.closed.emit(game._creator.look)
		await suite.frames(2)


static func _menus(suite: SceneTree) -> void:
	_clean()
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	game.set("campaign_path", MAIN)
	suite.root.add_child(game)
	await suite.frames(3)
	var menu: CanvasLayer = game.main_menu
	menu.set("campaign_path", MAIN)
	menu.set("saves_dir", SLOTS)
	DirAccess.make_dir_recursive_absolute(SLOTS)
	var slot_one := SLOTS + "/slot_1.json"
	var slot_two := SLOTS + "/slot_2.json"

	game.start_new_game()
	await suite.frames(2)
	await _done(suite, game)
	game.world.save_path = MAIN
	var home := Vector3(15.5, 0.1, 8.2)
	game.player.position = home
	await suite.frames(20)
	home = game.player.position

	# The menu has its own view of the quarry. The player stays where they stood.
	game._open_main_menu()
	await suite.frames(30)
	suite.check(game.player.position.distance_to(home) < 0.05, "opening the main menu leaves the player where they were")
	suite.check(game.view.site == "quarry", "while the menu shows the quarry")
	game._save_slot(slot_one)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot_one))
	var at: Array = saved.session.pos
	suite.check(Vector3(at[0], at[1], at[2]).distance_to(home) < 0.05, "a save made from the menu keeps the player's place")
	suite.check(game.world.save_path == MAIN, "saving to a slot leaves the game saving where it did")

	# A slot that cannot be loaded or saved says so, and changes nothing.
	_write(slot_two, "{ damaged")
	menu._show_panel(menu._saves_panel)
	await suite.frames(2)
	await _press(suite, _slot(menu, 2), "Load")
	suite.check(menu.is_open() and game.world.save_path == MAIN, "a damaged slot changes nothing")
	suite.check(_says(menu, "Could not load"), "and the menu says it could not load it")
	DirAccess.make_dir_recursive_absolute(SLOTS + "/slot_3.json.tmp")
	await _press(suite, _slot(menu, 3), "Save")
	suite.check(_says(menu, "Could not save") and game.world.save_path == MAIN, "a slot that cannot be written says so")
	DirAccess.remove_absolute(SLOTS + "/slot_3.json.tmp")

	# Overwriting and deleting ask first.
	var kept := FileAccess.get_file_as_string(slot_one)
	game.player.position = home + Vector3(1, 0, 0)
	await _press(suite, _slot(menu, 1), "Save")
	suite.check(FileAccess.get_file_as_string(slot_one) == kept, "saving over a slot asks first")
	await _press(suite, menu, "Cancel")
	suite.check(FileAccess.get_file_as_string(slot_one) == kept, "Cancel keeps the slot")
	await _press(suite, _slot(menu, 1), "Save")
	await _press(suite, menu, "Overwrite")
	suite.check(FileAccess.get_file_as_string(slot_one) != kept, "Overwrite saves over it")
	await _press(suite, _slot(menu, 1), "Del")
	suite.check(FileAccess.file_exists(slot_one), "deleting a slot asks first")
	await _press(suite, menu, "Cancel")
	suite.check(FileAccess.file_exists(slot_one), "Cancel keeps it")
	await _press(suite, _slot(menu, 1), "Del")
	await _press(suite, menu, "Delete")
	suite.check(not FileAccess.file_exists(slot_one), "Delete removes it")

	# A new campaign over a saved one asks first.
	game.world.save_path = MAIN
	game.world.save_game()
	menu.open(true)
	await suite.frames(2)
	var before: Object = game.world
	await _press(suite, menu, "New Campaign")
	suite.check(menu.is_open() and game.world == before, "New Campaign asks before it can replace the saved one")
	suite.check(_button(menu, "Start at the quarry, without the tutorial") != null, "and lets whoever has played before pass the tutorial by")
	await _press(suite, menu, "Cancel")

	# A campaign that will not load offers a way back, and never starts a new one by itself.
	game.world.save_game()  # Twice, for a good backup.
	var good := FileAccess.get_file_as_string(MAIN + ".bak")
	_write(MAIN, "{ damaged")
	before = game.world
	var path_before: String = game.world.save_path
	await _press(suite, menu, "Continue")
	suite.check(menu.is_open() and game.world == before and game._creator == null, "a save that will not load does not start a new campaign")
	suite.check(_button(menu, "Try Again") != null and _button(menu, "Restore Backup") != null and _button(menu, "Cancel") != null, "it offers to try again, restore the backup or cancel")
	await _done(suite, game)
	await _press(suite, menu, "Cancel")
	suite.check(menu.is_open() and FileAccess.get_file_as_string(MAIN) == "{ damaged" and game.world.save_path == path_before, "Cancel changes nothing")
	await _press(suite, menu, "Continue")
	await _press(suite, menu, "Restore Backup")
	suite.check(not menu.is_open() and bool(game.world.stock().get("gated", false)), "Restore Backup brings the campaign back")
	suite.check(FileAccess.get_file_as_string(MAIN + ".damaged") == "{ damaged", "and sets the damaged file aside")
	await _done(suite, game)
	var stood: Array = (JSON.parse_string(good) as Dictionary).session.pos
	await suite.frames(30)
	suite.check(absf(game.player.position.y - float(stood[1])) < 0.5, "the player stands where the save left them, not falling")
	game.world.save_game()
	suite.check(FileAccess.get_file_as_string(MAIN + ".bak") == good, "the next save keeps the good backup")

	# Developer shortcuts: off in a campaign outside debug runs, on in the sandbox.
	await _done(suite, game)
	game.builder.set("debug_run", false)
	game.player.position = home
	game.builder.press(KEY_F2)
	suite.check(game.player.position.distance_to(home) < 0.05, "F2 does nothing in a campaign in the released game")
	game.start_sandbox_game()
	await suite.frames(2)
	game.builder.press(KEY_F2)
	suite.check(Geo.site_at(game.player.position) == "quarry", "F2 still works in the sandbox")

	game.get_parent().remove_child(game)
	game.queue_free()
	await suite.frames(2)
