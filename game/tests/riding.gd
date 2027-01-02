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
	_seats(suite, game, cart)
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
	var off: float = player.position.distance_to(game.riding._place(cart, game.riding._spot))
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


## Room for everybody: four on the bare bed, and one to a barrel.
static func _seats(suite: SceneTree, game: Node3D, cart: int) -> void:
	var world: World = game.world
	var apart := func(spots: Array) -> float:
		var near := INF
		for i in spots.size():
			for j in i:
				near = minf(near, spots[i].at.distance_to(spots[j].at))
		return near
	var bare: Array = game.riding._spots(cart)
	suite.check(bare.all(func(spot: Dictionary) -> bool: return spot.get("perch") == "edge") and apart.call(bare) > 0.65, "four sit on the bare cart, two a side")
	var pose := world.pose(cart)
	var bins: Array[int] = []
	for x: float in [-0.4, 0.4]:
		bins.append(Examples._put(world, "bin", pose * Vector3(x, 0.7, 0), {"on": cart}))
	var tubs: Array = game.riding._spots(cart).filter(func(spot: Dictionary) -> bool: return not spot.is_empty())
	suite.check(0 not in bins and tubs.size() == 2 and tubs.all(func(spot: Dictionary) -> bool: return spot.perch == "tub") and apart.call(tubs) > 0.75, "with two barrels on it, each holds one goblin")
	for kind: String in GoblinBody.KINDS:
		var goblin := Goblin.new()
		game.add_child(goblin)
		goblin.become(kind)
		goblin.aboard = true
		goblin.perch = "tub"
		goblin.sit(Transform3D.IDENTITY)
		goblin._sit_aboard()
		var off := 0.0
		for side: String in ["left", "right"]:
			var hand: Transform3D = goblin.skeleton.get_bone_global_pose(goblin._bones[side + "_hand"])
			off = maxf(off, hand.origin.distance_to(Vector3(-Goblin.RIM_OUT if side == "left" else Goblin.RIM_OUT, Goblin.RIM, -0.04)))
		suite.check(off < 0.13, "%s has both hands on the rim (%.2f m)" % [kind, off])
		goblin.free()
	suite.check(game.send({"c": "remove", "ids": bins}) == "", "and the barrels come off again")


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
	suite.check(seen.aboard and seen.position.distance_to(host.riding._place(cart, guest.riding._spot)) < 0.15, "the host sees the guest sitting behind them")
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
