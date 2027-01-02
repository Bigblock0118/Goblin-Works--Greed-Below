extends RefCounted
## Checks for tracks and mine carts in the real valley. Called from run_tests.gd.
## The rules alone are checked in ../../factory/rules/tests/rails.rs.

const Examples := preload("res://examples.gd")
const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const SAVE := "user://test_rails.json"
const LOOK := "user://test_rails_look.json"
const PORT := 24615
const TICK := 1.0 / 60.0


static func run_all(suite: SceneTree) -> void:
	print("-- Rails and mine carts")
	_between_areas(suite)
	await _hands_on(suite)
	await _coop(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK]:
		DirAccess.remove_absolute(path)


## Steps until something is true. False if it never is, or if iron appears or goes missing.
static func _until(world: World, seconds: float, done: Callable) -> bool:
	for i in roundi(seconds / TICK):
		world.step(TICK)
		if world.iron_total() != World.ORE:
			return false
		if done.call():
			return true
	return false


## Ore goes from the quarry to the marsh, 190 m by rail, through a save on the way.
static func _between_areas(suite: SceneTree) -> void:
	var world := World.new()
	world.save_path = SAVE
	var line := Examples.railway(world)
	var start: int = line.rails[0]
	suite.check(world.tracks().size() == 1 and line.cart != 0, "one track runs from the quarry floor to the marsh")
	if line.cart == 0:
		return
	var home: Vector3 = world.pose(line.cart).origin
	suite.check(_until(world, 90.0, func() -> bool: return world.state(start).t > 0.0), "the winch sets off by itself once both bins are full, and a clamp catches the cart")
	suite.check(world.save_game() and world.load_game() and world.state(start).t > 0.0, "a game can be saved and loaded while the clamp holds it")
	suite.check(_until(world, 30.0, func() -> bool: return world.state(start).t == 0.0) and world.state(line.second_bin)["in"] == 0 and world.state(line.bin)["in"] > 0, "one load tips out there, and the other stays on")
	suite.check(_until(world, 90.0, func() -> bool: return world.state(start).prog > 0.5), "then it goes on by itself")
	var at: Vector3 = world.pose(line.cart).origin
	var held: int = world.state(line.bin)["in"]
	suite.check(held > 0 and world.pose(line.bin).origin.distance_to(world.pose(line.cart) * Vector3(-0.4, 0.7, 0)) < 0.02, "the ore rides along (%d)" % held)
	suite.check(world.save_game(), "a game can be saved with a cart on its way")
	_until(world, 10.0, func() -> bool: return false)
	suite.check(world.load_game() and world.pose(line.cart).origin.distance_to(at) < 0.01 and world.state(line.bin)["in"] == held and world.iron_total() == World.ORE, "loading puts the cart and its ore back where they were")
	suite.check(_until(world, 60.0, func() -> bool: return world.state(line.bin)["in"] == 0), "it goes on and tips out at the far end")
	var end: Vector3 = world.pose(line.cart).origin
	suite.check(Geo.site_at(home) == "quarry" and Geo.site_at(end) == "marsh" and end.y < -12.0, "which is in the marsh, %d m away" % roundi(home.distance_to(end)))
	suite.check(_until(world, 90.0, func() -> bool: return world.state(start).prog == 0.0), "then the cart comes back for more")
	suite.check(_until(world, 250.0, func() -> bool: return world.state(line.chest)["in"] >= 3 and world.state(line.halfway_chest)["in"] >= 3), "and ingots pile up at both stops, with all %d iron accounted for" % World.ORE)


static func _game(suite: SceneTree, parent: Node) -> Node3D:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	game.world.save_path = SAVE
	parent.add_child(game)
	await suite.frames(5)
	return game


## Built, pushed and ridden with the player's own hands, in the yard.
static func _hands_on(suite: SceneTree) -> void:
	var space := SubViewport.new()
	space.own_world_3d = true
	space.gui_disable_input = true
	suite.root.add_child(space)
	var game := await _game(suite, space)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	var world: World = game.world
	var builder: Node = game.builder
	var player: CharacterBody3D = game.player
	var rails: Array[int] = []
	for x: float in [-2.0, 4.0, 10.0]:
		await suite.aim_from(player, Vector3(x, 0.1, 6), Vector3(x, 0, 3))
		builder.build_mode = true
		builder.kind = "rail"
		await suite.frames(3)
		builder.try_place()
		await suite.frames(3)
		if world.last_id not in rails:
			rails.append(world.last_id)
	suite.check(rails.size() == 3 and world.tracks().size() == 1, "rails laid one after another join up (%s)" % builder.message)
	await suite.aim_from(player, Vector3(-2, 0.1, 5.5), world.pose(rails[0]).origin)
	builder.kind = "cart"
	await suite.frames(3)
	builder.try_place()
	await suite.frames(3)
	var cart: int = world.last_id
	suite.check(world.part(cart).k == "cart" and world.load_of(rails[0]) == cart, "a mine cart goes on the first rail (%s)" % builder.message)
	builder.build_mode = false
	if world.part(cart).k != "cart":
		return
	suite.check(game.view.nodes[cart].get_node_or_null("Truck") != null and game.view._rails.get_child_count() > 0, "the track and the cart's wheels are drawn")

	# Standing on it, looking along it.
	var on_bed: Vector3 = world.pose(cart).origin + Vector3(0, 0.35, 0)
	await suite.aim_from(player, on_bed, on_bed + Vector3(1.2, 0, 0))
	await suite.aim_from(player, on_bed, world.pose(cart).origin + Vector3(0.6, 0.3, 0))
	var here: float = world.pose(cart).origin.x
	suite.check(builder.aimed_id == cart, "the rider can aim at the cart")
	builder.press(KEY_T)
	for i in 40:
		game.send({"c": "work", "id": rails[0]})
		await suite.frames(6)
	var gone: float = world.pose(cart).origin.x - here
	var off: float = Vector2(player.position.x - world.pose(cart).origin.x, player.position.z - world.pose(cart).origin.z).length()
	suite.check(gone > 5.0, "T pushes it along (%.1f m)" % gone)
	suite.check(off < 0.9 and player.position.y > 0.6, "and the player rides on it (%.2f m from the middle)" % off)
	suite.root.remove_child(space)
	space.queue_free()
	await suite.frames(2)


## A guest sees the same cart, pushes it, drops out and comes back while it is on its way.
static func _coop(suite: SceneTree) -> void:
	var games: Array[Node3D] = []
	for title: String in ["RailHost", "RailGuest"]:
		games.append(await _seat(suite, title))
	var host := games[0]
	var guest := games[1]
	host.start_sandbox_game()
	host.world.save_path = SAVE
	guest.world.save_path = "user://test_rails_guest.json"
	var line := Examples.railway(host.world)
	suite.check(host.net.host(PORT) == OK and guest.net.join("127.0.0.1", PORT) == OK, "host and guest start")
	await suite.frames(60)
	suite.check(guest.world.tracks().size() == 1 and guest.world.data.parts.size() == host.world.data.parts.size(), "the guest gets the track")
	# Without the winch, somebody has to push.
	guest.send({"c": "unlink", "id": line.winch})
	await suite.frames(20)
	suite.check(host.world.motor_of(line.rails[0]) == 0, "a guest can take the winch's rope off")
	guest.send({"c": "toggle", "id": line.cart})
	for i in 30:
		guest.send({"c": "work", "id": line.cart})
		await suite.frames(6)
	var at: Vector3 = host.world.pose(line.cart).origin
	suite.check(at.distance_to(host.world.pose(line.rails[0]).origin) > 3.0 and guest.world.pose(line.cart).origin.distance_to(at) < 0.3, "and push the cart, and both see it in the same place")
	guest.net.leave()
	var holder: Node = guest.get_parent()
	suite.root.remove_child(holder)
	holder.free()
	for i in 10:
		host.send({"c": "work", "id": line.cart})
		await suite.frames(6)
	# Let the clamp catch it, so that the guest comes back to a held cart.
	var start: int = line.rails[0]
	for i in 60 * 90:
		if host.world.state(start).t > 0.0:
			break
		if i % 20 == 0:
			host.world.execute({"c": "work", "id": line.cart})
		host.world.step(TICK)
	host.set_physics_process(false)
	guest = await _seat(suite, "RailGuest")
	suite.check(guest.net.join("127.0.0.1", PORT) == OK, "the guest comes back with the cart on its way")
	await suite.frames(90)
	# Hold both still, so that one moment is compared.
	guest.set_physics_process(false)
	host.net._sent = 0
	await suite.frames(30)
	suite.check(host.world.state(start).t > 0.0 and suite.snapshot(host.world) == suite.snapshot(guest.world), "both have the same cart in the same clamp, with the same cargo")
	suite.check(host.world.iron_total() == World.ORE, "and no iron was lost")
	guest.net.leave()
	host.net.leave()
	for game: Node3D in [host, guest]:
		var seat: Node = game.get_parent()
		suite.root.remove_child(seat)
		seat.free()


static func _seat(suite: SceneTree, title: String) -> Node3D:
	var holder := Node.new()
	holder.name = title
	suite.root.add_child(holder)
	suite.set_multiplayer(SceneMultiplayer.new(), holder.get_path())
	return await _game(suite, holder)
