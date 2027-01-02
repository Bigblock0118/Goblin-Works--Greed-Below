extends RefCounted
## Checks for riding mine carts. Called from run_hauling_tests.gd.
## How they roll is checked in ../../factory/rules/tests/ride.rs.

const Examples := preload("res://examples.gd")
const GoblinSaves := preload("res://goblin_saves.gd")
const Haulers := preload("res://tests/haulers.gd")
const Rails := preload("res://tests/rails.gd")
const World := preload("res://world.gd")
const SAVE := "user://test_riding.json"
const PORT := 24615  # Free again once haulers.gd is done.


static func run_all(suite: SceneTree) -> void:
	print("-- Riding mine carts")
	await _alone(suite)
	await _together(suite)
	for path: String in [SAVE, SAVE + ".bak", Rails.LOOK]:
		DirAccess.remove_absolute(path)


## A level track with one corner in the yard. Gives [first rail, cart].
static func _track(world: World) -> Array[int]:
	var first := 0
	for at: Vector3 in [Vector3(-8, 0.1, 3), Vector3(-1, 0.1, 3), Vector3(5, 0.1, 3), Vector3(9, 0.1, 7), Vector3(9, 0.1, 13)]:
		var rail := Examples._put(world, "rail", at)
		first = rail if first == 0 else first
	return [first, Examples._put(world, "cart", Vector3.ZERO, {"on": first})]


static func _alone(suite: SceneTree) -> void:
	var space := SubViewport.new()
	space.own_world_3d = true
	space.gui_disable_input = true
	suite.root.add_child(space)
	var game := await Rails._game(suite, space)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	var world: World = game.world
	var player: CharacterBody3D = game.player
	var made := _track(world)
	var rail := made[0]
	var cart := made[1]
	suite.check(cart != 0 and world.tracks().size() == 1, "a track with a corner, and a cart on it")
	if cart == 0:
		return
	game.builder.build_mode = false
	await suite.aim_from(player, world.pose(cart).origin + Vector3(0, -0.3, 2.0), world.pose(cart).origin)
	suite.check(game.builder.aimed_id == cart, "the player can aim at it")
	game.builder.press(KEY_E)
	player.rotation.y = -PI / 2  # Looking along the track.
	await suite.frames(40)
	suite.check(game.riding.riding == cart and player.riding and world.state(rail).prog == 0.0, "E gets on, and it waits (%s)" % game.builder.message)
	Haulers._key(KEY_W, true)
	await suite.frames(70)
	var speed := world.cart_speed(cart)
	var off: float = player.position.distance_to(game.riding._seat_of(cart, game.riding.seat, game.riding._top))
	suite.check(speed > 1.0 and off < 0.15, "W pumps it along, and the rider stays in the seat (%.1f m/s, %.2f m)" % [speed, off])
	Haulers._key(KEY_W, false)
	Haulers._key(KEY_S, true)
	await suite.frames(70)
	suite.check(absf(world.cart_speed(cart)) < 0.3, "S drags a foot until it stops (%.1f m/s)" % world.cart_speed(cart))
	Haulers._key(KEY_S, false)
	await suite.frames(5)
	game.builder.press(KEY_E)
	await suite.frames(20)
	suite.check(game.riding.riding == 0 and not player.riding and player.is_on_floor() and player.position.distance_to(world.pose(cart).origin) < 2.5, "E gets off, beside it")

	# The same corner, at the same speed, sitting up and then leaning in.
	var stayed: Array[bool] = []
	for lean: Key in [KEY_NONE, KEY_D]:
		world.state(rail).prog = 0.3
		world.state(rail).speed = 0.0
		await suite.frames(3)
		player.position = world.pose(cart).origin + Vector3(0, 0, 1.3)
		player.knockdown_timer = 0.0
		game.riding.get_on(cart)
		player.rotation.y = -PI / 2
		if lean != KEY_NONE:
			Haulers._key(lean, true)
		await suite.frames(5)
		world.state(rail).free = true
		world.state(rail).speed = 8.0
		for i in 240:
			await suite.frames(1)
			if world.state(rail).prog > 0.9:
				break
		stayed.append(game.riding.riding == cart)
		if lean != KEY_NONE:
			Haulers._key(lean, false)
	suite.check(stayed == [false, true], "a fast corner throws whoever sits up straight, and not who leans in %s" % [stayed])
	for i in 200:
		if game.riding.riding == 0:
			break
		world.state(rail).speed = maxf(world.cart_speed(cart), 6.0)
		await suite.frames(1)
	suite.check(game.riding.riding == 0 and player.velocity.length() > 2.0 and game.builder.message.begins_with("End of the line"), "and hitting the end of the track throws them over the front (%s)" % game.builder.message)
	await suite.frames(150)
	suite.check(world.cart_speed(cart) == 0.0 and not world.state(rail).free and player.is_on_floor() and world.iron_total() == World.ORE, "the cart stops by itself, and the rider lands on their feet")
	suite.root.remove_child(space)
	space.queue_free()
	await suite.frames(2)


static func _together(suite: SceneTree) -> void:
	var host := await Rails._seat(suite, "RideHost")
	var guest := await Rails._seat(suite, "RideGuest")
	host.start_sandbox_game()
	host.world.save_path = SAVE
	var made := _track(host.world)
	var cart := made[1]
	GoblinSaves.keep_coop_look(host.game_id, GoblinLook.plain(), Rails.LOOK)
	suite.check(host.net.host(PORT) == OK and guest.net.join("127.0.0.1", PORT) == OK, "host and guest start")
	await suite.frames(60)
	for game: Node3D in [host, guest]:
		game.player.position = game.world.pose(cart).origin + Vector3(0, 0, 1.5 if game == host else -1.5)  # They share the ground here.
		game.player.rotation.y = -PI / 2
	await suite.frames(20)
	# Both at once, and for the same seat.
	var boarded: bool = host.riding.get_on(cart) and guest.riding.get_on(cart)
	guest.riding._sit_at(host.riding.seat)
	suite.check(boarded and host.riding.seat == guest.riding.seat, "both sit down at the same moment")
	await suite.frames(30)
	suite.check(host.riding.riding == cart and guest.riding.riding == cart and host.riding.seat != guest.riding.seat, "and end up in different seats")
	Haulers._key(KEY_W, true)  # Both games read the same keyboard.
	await suite.frames(60)
	var speed: float = host.world.cart_speed(cart)
	suite.check(speed > 2.5, "two pump it faster than one (%.1f m/s)" % speed)
	var apart: float = host.world.pose(cart).origin.distance_to(guest.world.pose(cart).origin)
	suite.check(apart < 0.35, "and both see it in the same place (%.2f m)" % apart)
	var seen: Goblin = host._avatars.values()[0]
	suite.check(seen.aboard and seen.position.distance_to(host.riding._seat_of(cart, guest.riding.seat, guest.riding._top)) < 0.15, "the host sees the guest sitting behind them")
	Haulers._key(KEY_W, false)
	Haulers._key(KEY_S, true)
	await suite.frames(60)
	Haulers._key(KEY_S, false)
	guest.riding.get_off()
	host.riding.get_off()
	await suite.frames(40)
	suite.check(not seen.aboard and host.riding.others.is_empty(), "and getting off again")
	suite.check(suite.snapshot(host.world) == suite.snapshot(guest.world), "once it has stopped, both have the same cart in the same place")
	guest.net.leave()
	host.net.leave()
	for game: Node3D in [host, guest]:
		var holder: Node = game.get_parent()
		suite.root.remove_child(holder)
		holder.free()
