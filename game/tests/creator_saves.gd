extends RefCounted
## Every new game makes a goblin, and every save brings back its own. Called from run_tests.gd.

const World := preload("res://world.gd")
const GoblinSaves := preload("res://goblin_saves.gd")
const LOOK := "user://test_creator_look.json"
const OLD := "user://test_creator_old.json"
const ONE := "user://test_creator_one.json"
const TWO := "user://test_creator_two.json"
const GUEST_LOOK := "user://test_creator_guest.json"
const PORT := 24616


static func run_all(suite: SceneTree) -> void:
	print("-- A goblin for each game")
	_clean()
	await _solo(suite)
	await _coop(suite)
	_clean()


static func _clean() -> void:
	var paths := [OLD, ONE, TWO]
	for look: String in [LOOK, GUEST_LOOK]:
		paths.append_array([look, look.get_basename() + "_before_saves.json", look.get_basename() + "_coop.json"])
	for path: String in paths:
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path + ".bak")


static func _wearing(hat: String) -> Dictionary:
	return GoblinLook.plain().merged({"hat": hat}, true)


static func _game(suite: SceneTree, holder: Node, look_path: String) -> Node3D:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = look_path
	holder.add_child(game)
	await suite.frames(3)
	return game


static func _drop(game: Node) -> void:
	game.get_parent().remove_child(game)
	game.queue_free()


## Picks a hat in the open creator and presses Done.
static func _make(suite: SceneTree, game: Node3D, hat: String) -> void:
	if game._creator == null:
		suite.check(false, "the creator is open, to pick the %s" % hat)
		return
	game._creator._set_one("hat", hat)
	game._creator.closed.emit(game._creator.look)
	await suite.frames(2)


static func _solo(suite: SceneTree) -> void:
	# A player from before: a goblin of their own, and a save that says nothing about it.
	GoblinLook.save(_wearing("pot"), LOOK)
	var before := World.new()
	before.save_path = OLD
	before.execute({"c": "start_campaign"})
	before.save_game()
	var old_text := FileAccess.get_file_as_string(OLD)

	var game: Node3D = await _game(suite, suite.root, LOOK)
	var menu: CanvasLayer = game.main_menu
	for entry: Array in [["New Campaign", menu.new_game_pressed], ["Free-Build Sandbox", menu.sandbox_pressed], ["Creature Test Burrow", menu.creatures_pressed]]:
		(entry[1] as Signal).emit()
		await suite.frames(2)
		suite.check(game._creator != null and game.player.frozen, "%s opens the goblin creator before play" % entry[0])
		await _make(suite, game, "pot")
		suite.check(game._creator == null and not game.player.frozen, "%s: Done starts play" % entry[0])

	menu.new_game_pressed.emit()
	await _make(suite, game, "helmet")
	game.world.save_path = ONE
	suite.check(game.send({"c": "save"}) == "", "the first game is saved")
	menu.new_game_pressed.emit()
	game.world.save_path = ONE  # As if it were still the last game's file.
	await _make(suite, game, "top_hat")
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(ONE))
	suite.check(kept.session.goblin.hat == "helmet", "an unsaved new game leaves the last save's goblin alone")
	game.world.save_path = TWO
	game.send({"c": "save"})

	game._load_slot(ONE)
	suite.check(game.net.look.hat == "helmet" and game._creator == null, "loading the first save brings back its goblin without asking")
	game._load_slot(TWO)
	suite.check(game.net.look.hat == "top_hat" and game._creator == null, "and the second has a different one")
	game._load_slot(OLD)
	suite.check(game.net.look.hat == "pot" and game._creator == null, "a save from before keeps the goblin the player had then")
	suite.check(FileAccess.get_file_as_string(OLD) == old_text, "and loading it changes nothing in the file")

	game._load_slot(ONE)
	game.open_creator()
	await _make(suite, game, "miner_cap")
	game._load_slot(TWO)
	game.send({"c": "load"})
	suite.check(game.net.look.hat == "top_hat", "a change of goblin leaves other saves alone")
	_drop(game)
	await suite.frames(2)

	game = await _game(suite, suite.root, LOOK)
	game._load_slot(ONE)
	suite.check(game.net.look.hat == "miner_cap" and game._creator == null, "F7 changed the save being played, and it lasts a restart")
	game._load_slot(OLD)
	game.open_creator()
	await _make(suite, game, "helmet")
	game._load_slot(TWO)
	game._load_slot(OLD)
	suite.check(game.net.look.hat == "helmet", "F7 gives an old save a goblin of its own")
	_drop(game)
	await suite.frames(2)


static func _coop(suite: SceneTree) -> void:
	var holders: Array[Node] = []
	for title: String in ["CreatorHost", "CreatorGuest"]:
		var holder := Node.new()
		holder.name = title
		suite.root.add_child(holder)
		suite.set_multiplayer(SceneMultiplayer.new(), holder.get_path())
		holders.append(holder)
	var host: Node3D = await _game(suite, holders[0], LOOK)
	var guest: Node3D = await _game(suite, holders[1], GUEST_LOOK)
	host.main_menu.new_game_pressed.emit()
	await _make(suite, host, "pot")
	suite.check(host.net.host(PORT) == OK and guest.net.join("127.0.0.1", PORT) == OK, "a host and a friend start")
	await suite.frames(60)
	suite.check(guest._creator != null and guest.game_id == host.game_id, "joining a friend's new game opens the creator")
	await _make(suite, guest, "top_hat")
	await suite.frames(10)
	var id: int = guest.multiplayer.get_unique_id()
	suite.check(host._looks.get(id, {}).get("hat") == "top_hat" and guest._looks.get(1, {}).get("hat") == "pot", "each sees the goblin the other made")

	guest.net.leave()
	_drop(guest)
	GoblinLook.save(_wearing("helmet"), GUEST_LOOK)  # The friend made another goblin in the meantime.
	suite.set_multiplayer(SceneMultiplayer.new(), holders[1].get_path())
	guest = await _game(suite, holders[1], GUEST_LOOK)
	suite.check(guest.net.join("127.0.0.1", PORT) == OK, "the friend rejoins")
	await suite.frames(90)
	suite.check(guest._creator == null and guest.net.look.hat == "top_hat", "and has the same goblin without being asked")
	id = guest.multiplayer.get_unique_id()
	suite.check(host._looks.get(id, {}).get("hat") == "top_hat", "which the host sees")
	guest.open_creator()
	await _make(suite, guest, "miner_cap")
	suite.check(GoblinSaves.coop_look(host.game_id, GUEST_LOOK).get("hat") == "miner_cap" and host.net.look.hat == "pot", "F7 as a friend changes only their own goblin for that game")

	guest.net.leave()
	host.net.leave()
	for holder in holders:
		holder.queue_free()
	await suite.frames(2)
