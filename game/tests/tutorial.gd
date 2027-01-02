extends RefCounted
## The opening of a campaign, played with the keys a player has. Called from run_tests.gd.

const SAVE := "user://test_tutorial.json"
const LOOK := "user://test_tutorial_look.json"

const World := preload("res://world.gd")


static func run_all(suite: SceneTree) -> void:
	print("-- Tutorial")
	await _tidy_piles(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK]:
		DirAccess.remove_absolute(path)


static func _game(suite: SceneTree) -> Node3D:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	suite.root.add_child(game)
	await suite.frames(3)
	game.start_new_game()
	game.world.save_path = SAVE
	await suite.frames(3)
	return game


static func _close(suite: SceneTree, game: Node3D) -> void:
	suite.root.remove_child(game)
	game.queue_free()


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
	suite.check(piles.size() == 10, "the tutorial has ten piles to gather, not a litter of pieces (%d)" % piles.size())
	var in_chamber := piles.filter(func(n: Node3D) -> bool: return n.position.z > 13.8)
	suite.check(in_chamber.size() == 3, "the chamber has three")
	for pile: Node3D in in_chamber:
		await _press_at(suite, game, pile.position, KEY_E)
	await suite.frames(2)
	suite.check(in_chamber.all(func(n: Node3D) -> bool: return not n.visible), "E takes a whole pile")
	suite.check(w.execute({"c": "craft", "recipe": "crude_pick"}) == "" and w.execute({"c": "craft", "recipe": "crude_axe"}) == "", "the chamber's piles make the pickaxe and the hatchet")
	var flint := 0
	for pile: Node3D in piles:
		if str(pile.get_meta("tag")).begins_with("scrap:1:"):
			flint += (pile.get_meta("sids") as Array).size()
	suite.check(flint >= 20, "there is flint for the tools, a kiln, a crusher and a smelter (%d)" % flint)
	_close(suite, game)
