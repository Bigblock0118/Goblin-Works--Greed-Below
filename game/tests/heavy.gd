extends RefCounted
## Checks for carrying heavy finds. Called from run_hauling_tests.gd.
## What they weigh and pay is checked in ../../factory/rules/tests/together.rs.

const Examples := preload("res://examples.gd")
const GoblinSaves := preload("res://goblin_saves.gd")
const Haulers := preload("res://tests/haulers.gd")
const Rails := preload("res://tests/rails.gd")
const Riding := preload("res://tests/riding.gd")
const World := preload("res://world.gd")
const SAVE := "user://test_heavy.json"
const PORT := 24615  # Free again once riding.gd is done.


static func run_all(suite: SceneTree) -> void:
	print("-- Heavy finds")
	await _alone(suite)
	await _together(suite)
	for path: String in [SAVE, SAVE + ".bak", Rails.LOOK]:
		DirAccess.remove_absolute(path)


## Lays the first find down in the yard.
static func _lay(game: Node3D, at: Vector3) -> void:
	var find: Dictionary = game.heavy.finds[1]
	find.at = at
	find.on = 0
	find.fall = -1.0
	game.heavy._changed()


static func _alone(suite: SceneTree) -> void:
	var space := SubViewport.new()
	space.own_world_3d = true
	space.gui_disable_input = true
	suite.root.add_child(space)
	var game := await Rails._game(suite, space)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	var heavy: Node3D = game.heavy
	var world: World = game.world
	var player: CharacterBody3D = game.player
	var sunk := 0.0
	for id: int in heavy.finds:
		var at: Vector3 = heavy.finds[id].at
		sunk = maxf(sunk, absf(world.land_top(at.x, at.z) - at.y))
	suite.check(heavy.finds.size() == heavy.LYING.size() and sunk < 0.1, "every find lies on the ground (%d, %.2f m)" % [heavy.finds.size(), sunk])

	var made := Riding._track(world)
	var cart := made[1]
	_lay(game, Vector3(-4, 0.02, 9))
	game.builder.build_mode = false
	await suite.aim_from(player, Vector3(-4, 0.1, 10.6), heavy.where(1) + Vector3.UP * 0.15)
	suite.check(game.builder.aimed_tag == "find:1" and "25 coin" in game.builder.aim_text(), "the HUD says what it is and what it is worth (%s)" % game.builder.aimed_tag)
	game.builder.press(KEY_E)
	await suite.frames(5)
	suite.check(heavy.held_by(1) == 1 and game.builder.hands_full, "E takes hold (%s)" % game.builder.message)
	player.rotation.y = PI  # Away from it.
	Haulers._key(KEY_W, true)
	Haulers._key(KEY_SHIFT, true)
	var from: Vector3 = player.position
	await suite.frames(120)
	var went: float = player.position.distance_to(from)
	var behind: float = player.position.distance_to(heavy.where(1))
	suite.check(went > 2.2 and went < 3.4 and behind < 1.5 and absf(heavy.where(1).y) < 0.15, "one goblin drags it behind, slowly (%.1f m in 2 s, %.1f m behind)" % [went, behind])
	Haulers._key(KEY_W, false)
	Haulers._key(KEY_SHIFT, false)
	game.builder.try_place()
	suite.check(game.builder.message.begins_with("Your hands are full"), "with no hands left for tools")
	game.builder.build_mode = false
	game.builder.aimed_id = 0
	game.builder.aimed_tag = ""
	heavy._use()
	await suite.frames(5)
	suite.check(heavy.held_by(1) == 0 and not game.builder.hands_full and player.load_pace == 0.0 and absf(heavy.where(1).y) < 0.15, "and E lets go of it on the ground")

	# Onto the cart: too high for one, and no trouble for two.
	player.position = world.pose(cart).origin + Vector3(0, -0.3, 1.9)
	_lay(game, world.pose(cart).origin + Vector3(0, -0.4, 1.3))
	heavy._hold(1, 1)
	var bed := world.pose(cart) * Vector3(0, 0.3, 0)
	var alone: String = heavy._drop(1, 1, cart, bed)
	game.net._peer_pos[2] = player.position + Vector3(1, 0, 0)
	heavy._hold(1, 2)
	var both: String = heavy._drop(1, 1, cart, bed)
	game.net._peer_pos.erase(2)
	suite.check(alone.begins_with("Too high to lift alone") and both == "" and heavy.finds[1].on == cart, "one can't lift it onto a cart, two can (%s / %s)" % [alone, both])
	var rail := made[0]
	world.state(rail).free = true
	world.state(rail).speed = 6.0
	await suite.frames(60)
	suite.check(world.state(rail).prog > 0.05 and heavy._bodies[1].position.distance_to(world.pose(cart) * Vector3(0, 0.3, 0)) < 0.35, "it rides along on the cart (%.2f)" % world.state(rail).prog)
	suite.check(world.part(cart).size() > 0 and game.riding._spots(cart).filter(func(spot: Dictionary) -> bool: return not spot.is_empty()).size() >= 1, "with room left for a rider")

	# A save keeps it where it is.
	var kept: Variant = JSON.parse_string(JSON.stringify(heavy.save()))
	heavy.restore(kept)
	suite.check(heavy.finds.size() == heavy.LYING.size() and heavy.finds[1].on == cart, "a save keeps it on the cart")
	suite.check(game.send({"c": "remove", "ids": [cart]}) == "", "the cart goes from under it")
	await suite.frames(90)
	suite.check(heavy.finds[1].on == 0 and absf(heavy.where(1).y) < 0.3, "and it falls to the ground (%.2f)" % heavy.where(1).y)

	# To the scales.
	var coin: int = world.stock().coin
	_lay(game, heavy.scales() + Vector3(1, 0.1, 0))
	await suite.frames(50)
	suite.check(not heavy.finds.has(1) and world.stock().coin == coin + 25 and game.builder.message.begins_with("The buyer takes"), "the scales on the rim pay for it, once (%s)" % game.builder.message)
	heavy.restore(JSON.parse_string(JSON.stringify(heavy.save())))
	suite.check(not heavy.finds.has(1) and 1 in heavy.paid, "and it doesn't come back with a save")
	suite.root.remove_child(space)
	space.queue_free()
	await suite.frames(2)


static func _together(suite: SceneTree) -> void:
	var host := await Rails._seat(suite, "HeavyHost")
	var guest := await Rails._seat(suite, "HeavyGuest")
	host.start_sandbox_game()
	host.world.save_path = SAVE
	GoblinSaves.keep_coop_look(host.game_id, GoblinLook.plain(), Rails.LOOK)
	suite.check(host.net.host(PORT) == OK and guest.net.join("127.0.0.1", PORT) == OK, "host and guest start")
	await suite.frames(60)
	_lay(host, Vector3(-4, 0.02, 9))
	host.player.position = Vector3(-5.1, 0.1, 9)
	guest.player.position = Vector3(-2.9, 0.1, 9)
	for game: Node3D in [host, guest]:
		game.player.rotation.y = PI
	await suite.frames(30)
	suite.check(guest.heavy.finds.size() == host.heavy.finds.size() and guest.heavy.where(1).distance_to(host.heavy.where(1)) < 0.05, "a guest sees the same finds in the same places")
	for game: Node3D in [host, guest]:
		game.send({"c": "hold_find", "find": 1})
	await suite.frames(30)
	suite.check(host.heavy.finds[1].by.size() == 2 and guest.heavy.finds[1].by.size() == 2, "both take hold of it")
	var from: Vector3 = host.heavy.where(1)
	Haulers._key(KEY_W, true)
	await suite.frames(90)
	var went: float = host.heavy.where(1).distance_to(from)
	var apart: float = host.heavy.where(1).distance_to(guest.heavy._bodies[1].position)
	suite.check(went > 4.0 and apart < 0.6 and host.heavy.where(1).y > 0.35, "two carry it at a walk, off the ground (%.1f m in 1.5 s, %.2f m apart)" % [went, apart])
	Haulers._key(KEY_W, false)
	await suite.frames(20)
	suite.check(host._avatars.values()[0].job == "haul", "and the host sees the guest holding it")
	guest.send({"c": "drop_find", "onto": 0, "p": Vector3.ZERO})
	await suite.frames(20)
	suite.check(host.heavy.finds[1].by.size() == 1 and guest.player.load_pace == 0.0, "one lets go, and the other still has it")
	host.send({"c": "drop_find", "onto": 0, "p": Vector3.ZERO})
	await suite.frames(40)
	suite.check(guest.heavy.finds[1].by.is_empty() and guest.heavy.where(1).distance_to(host.heavy.where(1)) < 0.02 and absf(host.heavy.where(1).y) < 0.15, "put down, both have it in the same place")
	guest.net.leave()
	host.net.leave()
	for game: Node3D in [host, guest]:
		var holder: Node = game.get_parent()
		suite.root.remove_child(holder)
		holder.free()
