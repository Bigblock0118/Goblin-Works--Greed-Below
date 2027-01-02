extends RefCounted
## Checks for what lives in the deep (M5b). Called from run_tests.gd.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Den := preload("res://creatures/den.gd")
const Depths := preload("res://creatures/depths.gd")
const SAVE := "user://test_creatures.json"
const LOOK := "user://test_creatures_look.json"
const PORT := 24613
const TICK := 1.0 / 60.0


static func run_all(suite: SceneTree) -> void:
	print("-- M5b creatures")
	_zones(suite)
	await _attack(suite)
	await _traps(suite)
	await _weapons(suite)
	await load("res://tests/creature_kinds.gd").run_all(suite)
	await _hands_on(suite)
	await _coop(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK]:
		DirAccess.remove_absolute(path)


static func _zones(suite: SceneTree) -> void:
	var world := World.new()
	var quarry := Geo.origin("quarry")
	var safe := true
	for x in range(-60, 61, 20):
		for z in range(-60, 61, 20):
			for y: float in [-17.9, -10.0, 0.0, 12.0]:
				safe = safe and Depths.zone_at(quarry + Vector3(x, y, z), world) == Depths.Zone.SAFE
	suite.check(safe, "the scored quarry is safe everywhere down to 18 m")
	suite.check(Depths.zone_at(quarry + Vector3(5, -20, 5), world) == Depths.Zone.TREMOR, "under it, 20 m down is the tremor band")
	suite.check(Depths.zone_at(quarry + Vector3(5, -40, 5), world) == Depths.Zone.DEEP and Depths.zone_at(quarry + Vector3(5, -70, 5), world) == Depths.Zone.GREED, "and it gets worse further down")
	var surface := true
	for spawn: Vector3 in Geo.SPAWNS:
		surface = surface and Depths.zone_at(spawn, world) == Depths.Zone.SAFE
	suite.check(surface, "every place players arrive at is safe, the foot of the sink included")
	suite.check(Depths.zone_at(Geo.origin("cavern") + Vector3(30, 2, 0), world) == Depths.Zone.DEEP, "the cavern under its roof is deep")


static func _game(suite: SceneTree, parent: Node) -> Node3D:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	parent.add_child(game)
	await suite.frames(5)
	return game


## Runs only the den and the factory, as fast as they go, until something is true.
static func _until(game: Node3D, feet: Vector3, seconds: float, done: Callable) -> bool:
	for i in roundi(seconds * 60.0):
		game.world.step(TICK)
		game.creatures.den.step(TICK, {1: feet})
		if done.call():
			return true
	return false


static func _part(world: World, kind: String) -> int:
	for id: int in world.ids():
		if world.part(id).k == kind:
			return id
	return 0


static func _happened(den: Den, what: String) -> bool:
	return den.events.any(func(event: Dictionary) -> bool: return event.e == what)


## Wake, block, save and reload in the middle, repair, and count the iron.
static func _attack(suite: SceneTree) -> void:
	var game := await _game(suite, suite.root)
	game.start_creature_practice()
	game.world.save_path = SAVE
	game.set_physics_process(false)
	game.creatures.set_physics_process(false)
	var world: World = game.world
	var den: Den = game.creatures.den
	var room: Vector3 = Geo.origin("grove") + game.creatures.PRACTICE_ROOM
	var surface: Vector3 = Geo.origin("grove") + game.creatures.PRACTICE_START
	var crusher := _part(world, "crusher")
	var iron: int = world.iron_total()
	suite.check(crusher != 0 and _part(world, "wheel") != 0 and world.driver_of(crusher) == 0, "the test burrow is dug and has its machines")
	suite.check(world.land_distance(room + Vector3.UP) > 0.5 and not world.crawl_path(room, surface).is_empty() and world.crawl_path(room, surface)[-1].distance_to(surface) < 1.5, "an open way joins it to the surface")

	# Noise: shallow digging never counts, deep digging does.
	den.pressure = 0.0
	for i in 500:
		den.hear(Geo.origin("quarry") + Vector3(0, -15, 0), Den.DIG_LOUD)
		den.hear(surface, Den.DIG_LOUD)
	suite.check(den.pressure == 0.0, "no amount of digging in the quarry or on the surface wakes anything")
	for i in 24:
		game.run({"c": "dig", "p": room + Vector3(-2.0 + (i % 6) * 0.9, -0.2, 1.5 + int(i / 6) * 0.6), "size": 0.4})
	suite.check(den.pressure > 50.0, "digging in the deep does (%.0f of 100)" % den.pressure)
	den.pressure = Den.WAKE_AT
	den.focus = room
	suite.check(_until(game, surface, 1.0, func() -> bool: return den.warning > 0.0) and den.grub.is_empty(), "a warning comes first")
	suite.check(not _until(game, surface, Den.WARNING - 2.0, func() -> bool: return not den.grub.is_empty()), "with time to get ready")
	suite.check(_until(game, surface, 4.0, func() -> bool: return not den.grub.is_empty()), "then the grub comes out")
	suite.check(den.zone(den.grub.at) != Depths.Zone.SAFE and world.land_distance(den.grub.at) > 0.0, "in open tunnel, in the deep")

	# It goes for the machine, which stops and keeps what it holds.
	var held := {"in": world.state(crusher)["in"], "out": world.state(crusher)["out"]}
	suite.check(_until(game, surface, 40.0, func() -> bool: return world.is_jammed(crusher)), "it crawls to the crusher and wedges it")
	suite.check(str(world.state(crusher).status) != "" and world.state(crusher)["in"] == held["in"] and world.iron_total() == iron, "the cargo stays and the iron still adds up")
	world.step(TICK)
	suite.check(world.machine_state(crusher) == "Blocked" and str(world.state(crusher).status).contains("press E"), "the machine says what is wrong and how to fix it")

	# Save and reload during the attack.
	den.grub.hp = 4
	var at: Vector3 = den.grub.at
	suite.check(world.save_game(), "a game can be saved during an attack")
	world.free_jam(crusher)
	den.reset()
	suite.check(world.load_game() and not den.grub.is_empty() and den.grub.hp == 4 and den.grub.at.distance_to(at) < 0.01, "loading it brings back the same grub")
	suite.check(world.is_jammed(crusher) and world.iron_total() == iron, "the same damage, and the same iron")
	den.step(TICK, {1: surface})
	suite.check(den.free_machine(1, crusher) != "", "a machine can't be freed from far away")
	den.step(TICK, {1: room + Vector3(1, 0, 0)})
	suite.check(den.free_machine(1, crusher) == "" and not world.is_jammed(crusher), "a goblin beside it frees it in place")

	# It never follows anyone up to safety, and gives up in the end.
	den.grub.at = room + Vector3(-1, 0.5, 2)
	den.grub.mood = "hunt"
	world.jam(crusher)
	var rose := false
	var left := _until(game, surface, 60.0, func() -> bool:
		rose = rose or (not den.grub.is_empty() and den.zone(den.grub.at) == Depths.Zone.SAFE)
		return den.grub.is_empty())
	suite.check(left and not rose, "it never comes up to where it is safe, and gives up")
	world.free_jam(crusher)

	# What players build holds it off: a wall across the passage.
	var feet := Geo.origin("grove") + Vector3(-6.0, -9.0, 15.0)
	den.put_grub(room + Vector3(0, 0.5, 0))
	var open: PackedVector3Array = world.crawl_path(den.grub.at, feet)
	suite.check(open[-1].distance_to(feet) < 1.5, "the passage is open to it")
	var gate: String = world.execute({"c": "place", "k": "deck", "up": true, "len": 3.0, "wid": 3.0, "p": Geo.origin("grove") + Vector3(-6.0, -7.5, 10.0)})
	suite.check(gate == "", "a deck stood on end fits across it")
	world.jam(crusher)
	var shut: PackedVector3Array = world.crawl_path(den.grub.at, feet)
	suite.check(shut[-1].z < feet.z - 3.0, "and shuts it (stops %.1f m short)" % shut[-1].distance_to(feet))
	den.events.clear()
	_until(game, feet, 15.0, func() -> bool: return false)
	suite.check(not _happened(den, "bite") and den.goblins[1].hp == Den.HEARTS, "and the goblin behind it is not touched")
	suite.root.remove_child(game)
	game.queue_free()


## Traps from the normal parts: the burrow's drop gate, and its drop hammer as bait.
static func _traps(suite: SceneTree) -> void:
	var game := await _game(suite, suite.root)
	game.start_creature_practice()
	game.world.save_path = SAVE
	game.set_physics_process(false)
	game.creatures.set_physics_process(false)
	var world: World = game.world
	var den: Den = game.creatures.den
	var grove := Geo.origin("grove")
	var room: Vector3 = grove + game.creatures.PRACTICE_ROOM
	var behind := grove + Vector3(-6.0, -9.0, 9.6)
	var hinge := _part(world, "hinge")
	var iron: int = world.iron_total()
	den.pressure = 0.0
	den.calm = 60.0
	for i in 60:
		world.step(TICK)
	suite.check(hinge != 0 and world.state(hinge).prog == 0.0, "the gate hangs open")
	suite.check(world.crawl_path(room + Vector3(0, 0.5, 2), behind)[-1].distance_to(behind) < 1.0, "and the way under it is clear")
	den.put_grub(room + Vector3(0.5, 0.5, 2.5))
	suite.check(_until(game, behind, 10.0, func() -> bool: return _happened(den, "crushed")), "the grub treads on the plate and the gate falls on it")
	suite.check(den.grub.hp == Den.GRUB_HEALTH - 3 and den.grub.mood == "stunned", "which hurts it and lays it flat")
	_until(game, behind, 15.0, func() -> bool: return false)
	suite.check(not _happened(den, "bite") and den.grub.at.z < grove.z + game.creatures.GATE, "the shut gate keeps it from the goblin behind")
	suite.check(world.save_game() and world.load_game() and absf(world.state(hinge).prog) > 0.9, "the gate is still shut after a reload")
	den.reset()
	world.step(2.0)
	suite.check(world.execute({"c": "safe_reset", "id": hinge}) == "" and world.state(hinge).prog == 0.0, "and is set again with one key")
	world.step(1.0)
	suite.check(world.state(hinge).prog == 0.0, "then stays up")

	den.practice = AABB(grove + game.creatures.PRACTICE_SPACE.position, game.creatures.PRACTICE_SPACE.size)
	den.calm = 60.0
	var hammer := _part(world, "cam_hammer")
	suite.check(world.beats(hammer) == 0.0 and world.machine_noise(hammer) == 0.0, "the drop hammer starts still and quiet")
	world.execute({"c": "toggle", "id": _part(world, "lever")})
	world.step(TICK)
	world.step(TICK)
	suite.check(world.beats(hammer) > 0.0 and world.machine_noise(hammer) > world.machine_noise(_part(world, "crusher")), "its lever makes it the loudest thing there, even with no ore")
	den.put_grub(room + Vector3(-1.5, 0.5, 1.5))
	var far: Vector3 = grove + game.creatures.PRACTICE_START
	suite.check(_until(game, far, 20.0, func() -> bool: return not den.grub.is_empty() and den.grub.mood == "beaten"), "the grub goes for it and is pounded flat")
	suite.check(not world.is_jammed(hammer) and world.iron_total() == iron, "before it can wedge the hammer, and the iron still adds up")
	suite.root.remove_child(game)
	game.queue_free()


## Each weapon does its own job, and costs what it says.
static func _weapons(suite: SceneTree) -> void:
	var game := await _game(suite, suite.root)
	game.start_creature_practice()
	game.world.save_path = SAVE
	game.set_physics_process(false)
	game.creatures.set_physics_process(false)
	var world: World = game.world
	var den: Den = game.creatures.den
	var room: Vector3 = Geo.origin("grove") + game.creatures.PRACTICE_ROOM
	var feet := room + Vector3(0.5, 0.0, 3.5)
	var eye := feet + Vector3.UP
	den.calm = 60.0
	den.step(TICK, {1: feet})
	var ahead := func(far: float) -> Dictionary:
		den.put_grub(feet + Vector3(0, 0.5, -far))
		den.grub.mood = "emerge"
		den.grub.t = -60.0
		return den.grub
	var use := func(weapon: String) -> String:
		for i in 150:  # Until the last one is ready again.
			den.arms.step(TICK)
		den.events.clear()
		return game.run({"c": "weapon", "k": weapon, "p": eye, "d": (den.grub.at - eye).normalized()})

	var grub: Dictionary = ahead.call(1.6)
	suite.check(use.call("skillet") == "" and grub.hp == 5 and grub.mood == "stunned" and grub.hold > Den.STUN, "the skillet rings a grub's head for longer than a pickaxe does")
	grub = ahead.call(1.6)
	grub.mood = "windup"
	grub.t = 0.0
	grub.prey = 1
	den.arms.guard(1, true, Vector3.FORWARD)
	for i in 60:
		den.arms.guard(1, true, Vector3.FORWARD)
		den.step(TICK, {1: feet})
	suite.check(_happened(den, "gong") and den.goblins[1].hp == Den.HEARTS, "the lid stops a bite from the front and leaves the grub reeling")
	den.arms.guard(1, true, Vector3.BACK)
	suite.check(not den.arms.blocks(1, grub.at), "but not one from behind")
	den.arms.guard(1, false, Vector3.BACK)

	grub = ahead.call(3.0)
	var at: Vector3 = grub.at
	suite.check(use.call("boot") == "" and grub.hp == 4 and grub.at.distance_to(at) >= 1.0, "the boot hits from further off and sends it flying (%.1f m)" % grub.at.distance_to(at))
	grub = ahead.call(3.0)
	at = grub.at
	for i in 3:
		use.call("kettle")
	suite.check(grub.hp == 5 and grub.at.distance_to(at) > 0.4, "steam drives it back and scalds it")
	var puffs := 0
	for i in 20:
		for j in 26:
			den.arms._busy[1] = maxf(0.0, den.arms._busy.get(1, 0.0) - TICK)
		game.run({"c": "weapon", "k": "kettle", "p": eye, "d": Vector3.FORWARD})
		puffs = den.arms.steam_of(1)
	suite.check(puffs == 0, "a kettle runs out of steam")
	for i in 60 * 12:
		den.arms.step(TICK)
	suite.check(den.arms.steam_of(1) == den.Arms.STEAM_MOST, "and boils up again")

	grub = ahead.call(3.0)
	use.call("jar")
	suite.check(_until(game, feet, 2.0, func() -> bool: return not den.arms.slimes.is_empty()) and grub.slow > 0.5, "a jar breaks into slime that holds what is in it")
	suite.check(grub.hp == Den.GRUB_HEALTH, "without hurting it")
	den.arms.reset()
	grub = ahead.call(3.0)
	var iron: int = world.iron_total()
	var open: float = world.land_distance(grub.at + Vector3.DOWN)
	use.call("keg")
	suite.check(not _until(game, feet + Vector3(0, 0, 6), 1.5, func() -> bool: return _happened(den, "blast")), "a keg gives time to run")
	suite.check(_until(game, feet + Vector3(0, 0, 6), 2.0, func() -> bool: return _happened(den, "blast")) and grub.hp == Den.GRUB_HEALTH - Den.Arms.BLAST_HURT, "then goes off and hurts the grub")
	suite.check(world.land_distance(grub.at + Vector3.DOWN) > open or den.events.any(func(event: Dictionary) -> bool: return event.e == "blast" and world.land_distance(event.at) > 0.6), "and digs a hole")
	suite.check(world.iron_total() == iron and den.goblins[1].hp == Den.HEARTS, "the iron still adds up, and no goblin lost a heart")
	suite.check(den.arms.use(1, "trebuchet", eye, Vector3.FORWARD) != "", "nothing else is a weapon")
	suite.root.remove_child(game)
	game.queue_free()


## The player's own hands: the swing, a bite, being beaten and waking at camp.
static func _hands_on(suite: SceneTree) -> void:
	var game := await _game(suite, suite.root)
	game.start_creature_practice()
	game.world.save_path = SAVE
	var den: Den = game.creatures.den
	den.pressure = 0.0
	var room: Vector3 = Geo.origin("grove") + game.creatures.PRACTICE_ROOM
	var player: CharacterBody3D = game.player
	await suite.aim_from(player, room + Vector3(0.5, 0.3, 2.5), room + Vector3(0.5, 0.3, 0.5))
	await suite.frames(30)
	suite.check(absf(player.position.y - room.y) < 0.6, "the player stands on the floor of the burrow (%.2f m off)" % (player.position.y - room.y))
	den.put_grub(room + Vector3(0.5, 0.3, 0.7))
	await suite.frames(12)
	den.grub.mood = "emerge"
	den.grub.t = -60.0  # Hold it still.
	await suite.aim_from(player, player.position, den.grub.at)
	var land: String = game.world.land_checksum()
	game.builder._execute_tool_impact("dig")
	suite.check(den.grub.hp == Den.GRUB_HEALTH - 1 and game.world.land_checksum() == land, "a pickaxe aimed at the grub hits it and not the ground")
	game.builder._execute_tool_impact("dig")
	suite.check(den.grub.hp == Den.GRUB_HEALTH - 1, "one swing counts once")
	for i in Den.GRUB_HEALTH:
		await suite.frames(25)
		if not den.grub.is_empty():
			den.grub.at = player.position + Vector3(0, 0.3, -1.4).rotated(Vector3.UP, player.rotation.y)
			den.grub.mood = "emerge"
			den.grub.t = -60.0
			den.swing(1, player.camera.global_position, den.grub.at - player.camera.global_position)
			if den.grub.hp <= 0:
				break
	suite.check(not den.grub.is_empty() and den.grub.mood == "beaten", "enough hits beat it")
	await suite.frames(130)
	suite.check(den.grub.is_empty() and den.calm > 0.0, "it burrows off and the deep goes quiet")

	# Left alone with it, a goblin gets bitten, goes down and wakes at camp with everything.
	var stone: int = game.world.stock().stone
	den.put_grub(room + Vector3(0.5, 0.3, 0.7))
	var bitten := false
	var knees := false
	for i in 60 * 30:
		await suite.frames(1)
		bitten = bitten or den.goblins[1].hp < Den.HEARTS
		knees = knees or den.is_down(1)
		if knees and not den.is_down(1):
			break
	suite.check(bitten and knees, "the grub bites, and a goblin with no hearts left goes down")
	await suite.frames(5)
	suite.check(den.zone(player.position) == Depths.Zone.SAFE and player.position.y > -1.0 and den.goblins[1].hp == Den.HEARTS, "then wakes at camp, healed")
	suite.check(game.world.stock().stone == stone, "with everything still carried")
	suite.root.remove_child(game)
	game.queue_free()


## A guest sees the same grub, can hit it, is bitten by it, and is helped up.
static func _coop(suite: SceneTree) -> void:
	var games: Array[Node3D] = []
	for title: String in ["DeepHost", "DeepGuest"]:
		var holder := Node.new()
		holder.name = title
		suite.root.add_child(holder)
		suite.set_multiplayer(SceneMultiplayer.new(), holder.get_path())
		games.append(await _game(suite, holder))
	var host := games[0]
	var guest := games[1]
	host.start_creature_practice()
	host.world.save_path = SAVE
	var den: Den = host.creatures.den
	den.pressure = 0.0
	var room: Vector3 = Geo.origin("grove") + host.creatures.PRACTICE_ROOM
	suite.check(host.net.host(PORT) == OK and guest.net.join("127.0.0.1", PORT) == OK, "host and guest start")
	await suite.frames(60)
	guest.player.position = room + Vector3(0.5, 0.3, 2.5)
	host.player.position = room + Vector3(2.0, 0.3, 2.5)
	await suite.frames(40)
	var id: int = guest.multiplayer.get_unique_id()
	den.put_grub(room + Vector3(0.5, 0.3, 0.7))
	den.grub.t = -600.0
	await suite.frames(30)
	suite.check(not guest.creatures.seen.grub.is_empty() and guest.creatures.seen.grub.at.distance_to(den.grub.at) < 0.1, "the guest sees the host's grub")
	suite.check(guest.creatures.den.grub.is_empty(), "only the host runs it")
	await suite.aim_from(guest.player, guest.player.position, den.grub.at)
	guest.builder._execute_tool_impact("dig")
	await suite.frames(20)
	suite.check(den.grub.hp == Den.GRUB_HEALTH - 1 and guest.creatures.seen.grub.hp == den.grub.hp, "a guest's hit counts for both")
	guest.builder.tool = "jar"
	suite.check(guest.creatures.fire() and not guest.creatures.fire(), "a guest throws a jar, one at a time")
	await suite.frames(60)
	suite.check(den.arms.slimes.size() == 1 and guest.creatures.seen.slimes.size() == 1 and guest.creatures._effects._slimes[0].visible, "and both see its slime")
	guest.builder.tool = "skillet"
	guest.send({"c": "guard", "up": true, "d": -guest.player.camera.global_basis.z})
	await suite.frames(8)
	suite.check(den.arms.blocks(id, guest.player.position - guest.player.camera.global_basis.z), "the host knows the guest's lid is up")
	guest.builder.tool = "dig"
	den.grub = {}
	den.calm = 60.0

	var crusher := _part(host.world, "crusher")
	host.world.jam(crusher)
	await suite.frames(20)
	suite.check(guest.world.is_jammed(crusher), "the guest sees the wedged crusher")
	guest.send({"c": "free_jam", "id": crusher})
	await suite.frames(20)
	suite.check(not host.world.is_jammed(crusher) and not guest.world.is_jammed(crusher), "and frees it for both")

	for i in Den.HEARTS:
		den.bite(id, room)
	await suite.frames(20)
	suite.check(den.is_down(id) and guest.creatures._hearts(id)[1] > 5.0 and host.creatures._hearts(id)[1] > 5.0, "a beaten guest waits for help, and both see it")
	host.player.position = guest.player.position + Vector3(0.0, 0.1, -1.0)
	await suite.frames(20)
	suite.check(host.creatures.interact(), "the host can help")
	await suite.frames(20)
	suite.check(not den.is_down(id) and guest.creatures._hearts(id) == [Den.HEARTS - 1, -1.0], "and the guest is back up")
	guest.net.leave()
	host.net.leave()
	for game in games:
		var holder: Node = game.get_parent()
		suite.root.remove_child(holder)
		holder.free()
