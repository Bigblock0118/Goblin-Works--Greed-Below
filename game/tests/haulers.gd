extends RefCounted
## Checks for haulers, the wagons players drive, in the real valley. Called from run_tests.gd.
## The rules alone are checked in ../../factory/rules/tests/haul.rs.

const Examples := preload("res://examples.gd")
const Geo := preload("res://geo.gd")
const GoblinSaves := preload("res://goblin_saves.gd")
const Rails := preload("res://tests/rails.gd")
const World := preload("res://world.gd")
const SAVE := "user://test_haulers.json"
const PORT := 24615  # Free again once rails.gd is done.
const TICK := 1.0 / 60.0
const ROAD: Array[Vector3] = [Vector3(203, 0, 20), Vector3(205, 0, 34), Vector3(205, 0, 51), Vector3(198, 0, 120), Vector3(177.6, 0, 180), Vector3(177.6, 0, 198)]


static func run_all(suite: SceneTree) -> void:
	print("-- Haulers")
	_between_areas(suite)
	await _hands_on(suite)
	await _coop(suite)
	for path: String in [SAVE, SAVE + ".bak", Rails.LOOK]:
		DirAccess.remove_absolute(path)


## Steers along some points the way a player would. False if it stops, or if iron appears or goes missing.
static func _drive(world: World, hauler: int, points: Array[Vector3]) -> bool:
	var next := 0
	for i in 60 * 120:
		var at := world.pose(hauler)
		var to := points[next] - at.origin
		to.y = 0.0
		if to.length() < 2.0:
			next += 1
			if next == points.size():
				world.execute({"c": "steer", "id": hauler, "pedal": 0.0, "turn": 0.0})
				return true
			continue
		if i % 6 == 0:
			world.execute({"c": "steer", "id": hauler, "pedal": 1.0, "turn": clampf(to.normalized().dot(at.basis.z) * 3.0, -1.0, 1.0)})
		world.step(TICK)
		if world.iron_total() != World.ORE:
			return false
	return false


## Ore goes from a miner in the quarry to a smelter in the marsh, through a save on the way.
static func _between_areas(suite: SceneTree) -> void:
	var world := World.new()
	world.save_path = SAVE
	var o := Geo.origin("quarry")
	var hauler: int = Examples._put(world, "hauler", Vector3(203, world.land_top(203, 8) + 0.35, 8), {"yaw": 3})
	suite.check(hauler != 0, "a hauler stands on the quarry floor")
	if hauler == 0:
		return
	var bin: int = Examples._put(world, "bin", world.pose(hauler) * Vector3(-0.1, 0.75, 0), {"on": hauler})
	var second: int = Examples._put(world, "bin", world.pose(hauler) * Vector3(-0.95, 0.75, 0), {"on": hauler})
	var miner: int = Examples._put(world, "miner", o + Vector3(5, 0.5, 6.5))
	var other: int = Examples._put(world, "miner", o + Vector3(1, 0.5, 6.5))
	var wheel: int = Examples._put(world, "wheel", o + Vector3(8.5, 0.75, 6))
	Examples._link(world, miner, bin)
	Examples._link(world, other, second)
	Examples._link(world, wheel, miner)
	Examples._link(world, wheel, other)
	var chest: int = Examples._smelter_by(world, bin, Vector3(178, 0, 196))
	Examples._link(world, second, world.part(bin).to)
	suite.check(bin != 0 and second != 0 and chest != 0, "with two bins on its bed")
	var cargo := func() -> int: return world.state(bin)["in"] + world.state(second)["in"]
	suite.check(Rails._until(world, 90.0, func() -> bool: return cargo.call() >= 8), "two miners fill the bins while it is parked")
	var home := world.pose(hauler).origin
	var half: Array[Vector3] = ROAD.slice(0, 4)
	suite.check(_drive(world, hauler, half), "it can be driven out of the quarry and along the road (%s, %s)" % [world.pose(hauler).origin, world.state(hauler).status])
	var held: int = cargo.call()
	var at := world.pose(hauler).origin
	suite.check(held >= 8 and world.pose(bin).origin.distance_to(world.pose(hauler) * Vector3(-0.1, 0.75, 0)) < 0.02, "the ore rides along (%d)" % held)
	suite.check(world.save_game(), "a game can be saved on the way")
	_drive(world, hauler, ROAD.slice(4))
	suite.check(world.load_game() and world.pose(hauler).origin.distance_to(at) < 0.01 and cargo.call() == held and world.iron_total() == World.ORE, "loading puts the hauler and its ore back where they were")
	suite.check(_drive(world, hauler, ROAD.slice(4)), "it goes on down to the marsh (%s, %s)" % [world.pose(hauler).origin, world.state(hauler).status])
	suite.check(Geo.site_at(home) == "quarry" and Geo.site_at(world.pose(hauler).origin) == "marsh", "which is %d m away" % roundi(home.distance_to(world.pose(hauler).origin)))
	suite.check(Rails._until(world, 30.0, func() -> bool: return cargo.call() == 0), "the bins tip out into a crusher once it is parked there")
	suite.check(Rails._until(world, 200.0, func() -> bool: return world.state(chest)["in"] >= 3), "and ingots come out, with all %d iron accounted for" % World.ORE)


static func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Built, boarded and driven with the player's own hands, in the yard.
static func _hands_on(suite: SceneTree) -> void:
	var space := SubViewport.new()
	space.own_world_3d = true
	space.gui_disable_input = true
	suite.root.add_child(space)
	var game := await Rails._game(suite, space)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	var world: World = game.world
	var builder: Node = game.builder
	var player: CharacterBody3D = game.player
	await suite.aim_from(player, Vector3(-4, 0.1, 6), Vector3(-4, 0, 3))
	builder.build_mode = true
	builder.kind = "hauler"
	await suite.frames(3)
	builder.try_place()
	await suite.frames(3)
	var hauler: int = world.last_id
	suite.check(world.part(hauler).get("k") == "hauler", "a hauler can be built by hand (%s)" % builder.message)
	builder.build_mode = false
	if world.part(hauler).get("k") != "hauler":
		return
	await suite.aim_from(player, world.pose(hauler).origin + Vector3(0, -0.25, 2.2), world.pose(hauler).origin)
	suite.check(builder.aimed_id == hauler, "the player can aim at it")
	builder.press(KEY_E)
	await suite.frames(3)
	suite.check(game.driving.riding == hauler, "E gets on (%s)" % builder.message)
	var from := world.pose(hauler).origin
	var right: Vector3 = world.pose(hauler).basis.x.cross(Vector3.UP)  # It faces wherever the builder looked.
	_key(KEY_W, true)
	await suite.frames(75)
	_key(KEY_D, true)
	await suite.frames(30)
	_key(KEY_D, false)
	_key(KEY_W, false)
	var there := world.pose(hauler)
	suite.check(from.distance_to(there.origin) > 2.0 and there.basis.x.dot(right) > 0.1, "W pedals and D steers right (%.1f m)" % from.distance_to(there.origin))
	suite.check(player.position.distance_to(there * game.driving.SEAT) < 0.25, "the player stays in the seat")
	suite.check(absf(game.view.nodes[hauler].get_node("Front").get_child(1).rotation.z) > 0.1 and game.view.nodes[hauler].position.distance_to(there.origin) < 0.3, "and its wheels turn")
	await suite.frames(60)
	builder.press(KEY_E)
	await suite.frames(20)
	suite.check(game.driving.riding == 0 and not player.riding and player.is_on_floor() and player.position.distance_to(world.pose(hauler).origin) < 2.2, "E gets off, beside it")
	var left := world.pose(hauler).origin
	await suite.frames(40)
	suite.check(world.pose(hauler).origin.distance_to(left) < 0.02, "and it stays where it was left")
	suite.root.remove_child(space)
	space.queue_free()
	await suite.frames(2)


## A guest drives, drops out on the way and comes back to the same hauler with the same cargo.
static func _coop(suite: SceneTree) -> void:
	var host := await Rails._seat(suite, "HaulHost")
	var guest := await Rails._seat(suite, "HaulGuest")
	host.start_sandbox_game()
	host.world.save_path = SAVE
	var hauler: int = Examples._put(host.world, "hauler", Vector3(-6, 0.35, 3))
	var bin: int = Examples._put(host.world, "bin", Vector3(-6.6, 1.1, 3), {"on": hauler})
	GoblinSaves.keep_coop_look(host.game_id, GoblinLook.plain(), Rails.LOOK)  # So the guest is not asked to make one.
	suite.check(hauler != 0 and bin != 0 and host.net.host(PORT) == OK and guest.net.join("127.0.0.1", PORT) == OK, "host and guest start")
	await suite.frames(60)
	guest.player.position = guest.world.pose(hauler) * Vector3(0, 0, 1.6)
	await suite.frames(20)
	suite.check(guest.driving.get_on(hauler) and guest.driving.riding == hauler, "a guest gets on (%s)" % guest.builder.message)
	# Both games read the same keyboard here, but only the guest is riding.
	_key(KEY_W, true)
	await suite.frames(30)
	host.player.position = host.world.pose(hauler) * Vector3(0, 0.5, 1.6)
	host.driving.get_on(hauler)
	suite.check(host.driving.riding == 0 and host.send({"c": "steer", "id": hauler, "pedal": -1.0, "turn": 0.0}) != "", "nobody else can take the seat meanwhile")
	await suite.frames(40)
	var at: Vector3 = host.world.pose(hauler).origin
	suite.check(at.x > -4.5 and guest.world.pose(hauler).origin.distance_to(at) < 0.6, "and drives it, and both see it in the same place")
	suite.check(host._avatars.values().any(func(goblin: Goblin) -> bool: return goblin.driving), "the host sees the guest sitting on it")
	guest.net.leave()
	var holder: Node = guest.get_parent()
	suite.root.remove_child(holder)
	holder.free()
	_key(KEY_W, false)
	await suite.frames(150)
	at = host.world.pose(hauler).origin
	await suite.frames(20)
	suite.check(host.world.pose(hauler).origin.distance_to(at) < 0.01, "with its driver gone, it rolls to a stop")
	guest = await Rails._seat(suite, "HaulGuest")
	suite.check(guest.net.join("127.0.0.1", PORT) == OK, "the guest comes back")
	await suite.frames(90)
	suite.check(guest.world.pose(hauler).origin.distance_to(at) < 0.01 and suite.snapshot(host.world) == suite.snapshot(guest.world), "and finds it where it stopped, with the same cargo")
	guest.player.position = guest.world.pose(hauler) * Vector3(0, 0, 1.6)
	await suite.frames(20)
	guest.driving.get_on(hauler)
	_key(KEY_S, true)
	await suite.frames(60)
	_key(KEY_S, false)
	suite.check(host.world.pose(hauler).origin.x < at.x - 0.3, "and can back it up")
	# As if the guest had missed the last updates before it stops.
	for i in 300:
		if guest.driving.riding != 0:
			guest.driving.get_off()
		if host.world.state(hauler).status == "parked":
			break
		await suite.frames(1)
	guest.world.state(hauler).belt = [-20.0, 0.35, 3.0, 0.0, 0.0, 0.0]
	await suite.frames(60)
	suite.check(host.world.state(hauler).status == "parked" and suite.snapshot(host.world) == suite.snapshot(guest.world), "a guest that misses an update is put right")
	guest.net.leave()
	host.net.leave()
	for game: Node3D in [host, guest]:
		var seat: Node = game.get_parent()
		suite.root.remove_child(seat)
		seat.free()
