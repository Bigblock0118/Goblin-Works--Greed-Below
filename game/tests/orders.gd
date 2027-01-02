extends RefCounted
## The orders that follow the quarry's first 20 ingots, as the player meets them. What fills them is
## tested in factory/rules/tests/orders.rs.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const PORT := 24631


static func run_all(suite: SceneTree) -> void:
	print("-- Orders")
	await _the_board(suite)
	await _together(suite)


static func _campaign(world: World, delivered: int) -> void:
	world.execute({"c": "start_campaign"})
	var all: Dictionary = world.data
	all.quarry_iron = delivered
	all.wood = 40
	world.data = all


static func _game(suite: SceneTree, title: String) -> Node3D:
	var holder := Node.new()
	holder.name = title
	suite.root.add_child(holder)
	suite.set_multiplayer(SceneMultiplayer.new(), holder.get_path())
	var game: Node3D = load("res://main.tscn").instantiate()
	game.world.save_path = "user://test_orders.json"
	game.look_path = "user://test_orders_goblin.json"
	holder.add_child(game)
	return game


static func _the_board(suite: SceneTree) -> void:
	var game := _game(suite, "Orders")
	var world: World = game.world
	_campaign(world, 19)
	await suite.frames(5)
	suite.check(world.orders().is_empty(), "no orders before the first 20 ingots")
	for place: Array in [["yard", Vector3(10, 0.5, -6)], ["quarry", Vector3(0, 12.5, -14)]]:
		game.player.position = Geo.origin(place[0]) + place[1]
		await suite.frames(5)
		var boards: Array = game.view.find_children("*", "StaticBody3D", true, false).filter(func(body: Node) -> bool: return body.get_meta("tag", "") == "order_board")
		suite.check(boards.size() == 1, "an order board stands in the %s" % place[0])
	game.open_orders()
	await suite.frames(2)
	suite.check(game.order_board.is_open() and game.player.frozen, "the board opens and the goblin stands still")
	_campaign(world, 20)
	await suite.frames(3)
	var orders: Array = world.orders()
	suite.check(orders.size() == 3 and orders.all(func(order: Dictionary) -> bool: return Orders.LETTERS.has(order.id) and order.wants.all(func(want: Array) -> bool: return Orders.GOODS.has(want[0]))), "each order has a letter, and a name for all it wants")
	suite.check(game.order_board._letters.get_child_count() == 3, "three letters are up as soon as the 20 are in")
	var needs: Vector2 = Vector2.ZERO
	for part: Control in game.order_board.find_children("*", "PanelContainer", true, false):
		needs = needs.max(part.get_combined_minimum_size())
	suite.check(needs.x > 400.0 and needs.x <= 1280.0 and needs.y <= 720.0, "the letters fit a small screen (%s)" % needs)
	suite.check(game.send({"c": "take_order", "order": 2}) == "" and Orders.sheet(world.orders()).text.contains("0 / 12 planks"), "the HUD counts the order that was taken")
	game.order_board.close()
	suite.check(not game.player.frozen, "closing it lets the goblin go")
	# A chest on the rim with planks in it, as a belt would leave it.
	var at := Geo.origin("quarry") + Vector3(0, 12.5, -13)
	suite.check(game.send({"c": "place", "k": "chest", "p": at}) == "", "a chest stands on the rim")
	for load: Array in [[14, 12], [2, 12]]:
		var all: Dictionary = world.data
		all.state[str(world.last_id)]["cargo"] = load[0]
		all.state[str(world.last_id)]["in"] = load[1]
		all.drawn += 2 * load[1] if load[0] == 2 else 0
		world.data = all
		game.send({"c": "collect", "id": world.last_id})
	await suite.frames(3)
	suite.check(bool(world.orders()[1].done) and game.builder.message.contains("Baron"), "handing over the last of it fills the order and says so (%s)" % game.builder.message)
	await _the_market(suite, game, world.last_id)
	world.save_game()
	var again := World.new()
	again.save_path = world.save_path
	suite.check(again.load_game() and bool(again.orders()[1].done) and int(again.stock().braided_cable) == 4, "a save keeps it")
	suite.check(int(again.stock().coin) == int(world.stock().coin) and again.market().offers[2].always and again.market().offers[6].price < 5, "and the coin, the cart and the worn prices (%s of %s, %s)" % [again.stock().coin, world.stock().coin, again.stock().glut])
	_end(suite, game)


## Selling by hand and from the rim, and what coin buys.
static func _the_market(suite: SceneTree, game: Node3D, chest: int) -> void:
	var world: World = game.world
	var all: Dictionary = world.data
	all.copper = 20
	world.data = all
	game.open_orders()
	for page in [1, 2]:
		game.order_board.turn_to(page)
		await suite.frames(2)
		var needs: Vector2 = Vector2.ZERO
		for part: Control in game.order_board.find_children("*", "PanelContainer", true, false):
			if part.is_visible_in_tree():
				needs = needs.max(part.get_combined_minimum_size())
		suite.check(needs.x > 400.0 and needs.x <= 1280.0 and needs.y <= 720.0, "the %s page fits a small screen (%s)" % [game.order_board.PAGES[page], needs])
	game.order_board.turn_to(1)
	var buttons: Array = game.order_board.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "Sell 5" and not button.disabled)
	suite.check(not buttons.is_empty(), "there is something to sell")
	for i in 3:
		game.send({"c": "sell", "offer": 6, "n": 5})
	suite.check(int(world.stock().copper) == 5 and int(world.stock().coin) > 30, "selling copper brings coin (%d)" % int(world.stock().coin))
	suite.check(game.send({"c": "sell", "offer": 6, "n": 50}) != "", "nobody can sell what isn't there")
	var reeds := int(world.stock().fiber)
	suite.check(game.send({"c": "buy", "what": "fiber"}) == "" and int(world.stock().fiber) == reeds + 5, "coin buys reeds")
	game.send({"c": "sell_always", "offer": 2, "on": true})
	all = world.data
	all.state[str(chest)]["cargo"] = 14
	all.state[str(chest)]["in"] = 3
	world.data = all
	var coin := int(world.stock().coin)
	await suite.frames(150)
	suite.check(int(world.stock().coin) > coin and int(world.state(chest)["in"]) == 0, "the cart takes planks off the rim by itself")
	game.order_board.close()


## A guest takes an order, and both see it.
static func _together(suite: SceneTree) -> void:
	var host := _game(suite, "OrderHost")
	var guest := _game(suite, "OrderGuest")
	_campaign(host.world, 25)
	preload("res://goblin_saves.gd").keep_coop_look(host.game_id, GoblinLook.plain(), guest.look_path)
	suite.check(host.net.host(PORT) == OK and guest.net.join("127.0.0.1", PORT) == OK, "a host and a guest")
	await _until(suite, func() -> bool: return guest.net.connected() and guest.net.synced)
	guest.send({"c": "take_order", "order": 3})
	await _until(suite, func() -> bool: return bool((guest.world.orders() + [{}, {}, {"active": false}])[2].active))
	suite.check(bool(host.world.orders()[2].active) and bool(guest.world.orders()[2].active), "a guest can take an order, and both see which")
	guest.net.leave()
	host.net.leave()
	_end(suite, guest)
	_end(suite, host)


static func _until(suite: SceneTree, what: Callable) -> void:
	var end := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < end and not what.call():
		await suite.frames(1)


static func _end(suite: SceneTree, game: Node3D) -> void:
	for path: String in [game.world.save_path, game.world.save_path + ".bak", game.look_path, game.look_path.get_basename() + "_coop.json", game.look_path.get_basename() + "_before_saves.json"]:
		DirAccess.remove_absolute(path)
	var holder: Node = game.get_parent()
	suite.root.remove_child(holder)
	holder.free()
