extends RefCounted
## The Swagback: what it takes, how to stop it, and that everything comes back. Called from run_valley_tests.gd.

const World := preload("res://world.gd")
const Den := preload("res://creatures/den.gd")
const Thief := preload("res://creatures/thief.gd")
const Gates := preload("res://tests/creature_gates.gd")
const Kinds := preload("res://tests/creature_kinds.gd")

const HELD := 6


static func run_all(suite: SceneTree) -> void:
	print("-- The thief")
	var game := await Gates._game(suite, suite.root)
	game.start_creature_practice()
	game.world.save_path = Gates.SAVE
	game.set_physics_process(false)
	game.creatures.set_physics_process(false)
	var world: World = game.world
	var iron: int = world.iron_total()
	var room := Kinds._room(game)
	var chest: int = game.creatures._put(world, "chest", room + Vector3(-1.8, 0.5, 1.5))
	_empties(world)
	_fill(world, chest)
	var total: int = world.iron_total()
	suite.check(chest != 0 and world.tempting(chest) == Vector2i(2, HELD), "a chest of ingots is worth stealing from %s" % world.tempting(chest))

	# Somebody who stands by the chest keeps it away, and it gives up.
	var den := Kinds._fresh(game)
	var beast := den.put_beast(Thief.KIND, room + Vector3(2.0, 0.5, -1.0))
	var beside := func(_t: float) -> Vector3: return room + Vector3(-1.5, 0.0, 2.0)
	suite.check(not Kinds._run(game, Thief.WAITS - 2.0, beside, func() -> bool: return world.loot().y > 0), "it takes nothing while a goblin stands by")
	suite.check(Kinds._run(game, 6.0, beside, func() -> bool: return den.beasts.is_empty()), "and gives up in the end")

	# With everybody far off it helps itself, hides, and runs when it is found.
	var far := func(_t: float) -> Vector3: return room + Vector3(0.0, 0.0, 14.0)
	beast = _steals(suite, game, den, far)
	suite.check(world.loot() == Vector2i(2, Thief.LOAD) and world.tempting(chest).y == HELD - Thief.LOAD, "it takes %d ingots out of the chest" % Thief.LOAD)
	suite.check(world.iron_total() == total, "which still count")
	suite.check(den.picture().get("loot") == Vector2i(2, Thief.LOAD) and den.picture().beasts[0].kind == Thief.KIND, "and everybody can see them on its back")
	suite.check(Kinds._run(game, 12.0, far, func() -> bool: return beast.mood == "hoard"), "then it hides")
	var found := func(_t: float) -> Vector3: return beast.at + Vector3(0.9, -0.4, 0.0)
	suite.check(Kinds._run(game, 3.0, found, func() -> bool: return beast.mood == "scurry"), "found, it runs again")
	suite.check(den.goblins[1].hp == Den.HEARTS, "without hurting anybody")
	var stock: int = world.stock().iron
	den.hurt(beast, 1, 0.3, 1)
	suite.check(world.loot().y == 0 and world.stock().iron == stock + Thief.LOAD and Gates._happened(den, "won_back"), "one hit and it drops the lot")
	suite.check(Kinds._run(game, 4.0, far, func() -> bool: return den.beasts.is_empty()), "and it has had enough")

	# Nobody looks for it: the goods come back by themselves.
	_fill(world, chest)
	stock = world.stock().iron
	beast = _steals(suite, game, den, far)
	beast.stalk = Thief.TIRES - 10.0
	suite.check(Kinds._run(game, 30.0, far, func() -> bool: return den.beasts.is_empty()) and world.stock().iron == stock + Thief.LOAD, "left alone, it brings them back")

	# Peaceful, or any other way that it vanishes.
	_fill(world, chest)
	stock = world.stock().iron
	_steals(suite, game, den, far)
	den.set_manner("peaceful")
	suite.check(Kinds._run(game, 3.0, far, func() -> bool: return world.loot().y == 0) and world.stock().iron == stock + Thief.LOAD, "sent away, it leaves them behind")
	den.set_manner("attack")

	# Saved with its load, and carried on from there.
	_fill(world, chest)
	stock = world.stock().iron
	_steals(suite, game, den, far)
	total = world.iron_total()
	suite.check(world.save_game(), "the game saves with the goods gone")
	world.return_loot(1)
	den.beasts.clear()
	var loaded: bool = world.load_game()
	suite.check(loaded and world.loot().y == Thief.LOAD and world.iron_total() == total, "and loads the same way (%s, %s, %d of %d)" % [loaded, world.loot(), world.iron_total(), total])
	Kinds._run(game, 1.0, far, func() -> bool: return false)
	suite.check(den.beasts.size() == 1 and den.grub.mood in ["scurry", "hoard"] and world.loot().y == Thief.LOAD, "with the thief still hiding them")
	den.beasts.clear()
	Kinds._run(game, 0.1, far, func() -> bool: return false)
	suite.check(world.loot().y == 0 and world.stock().iron == stock + Thief.LOAD, "goods whose thief is gone come back at once")

	# It only comes if there is something to take.
	_empties(world)
	den = Kinds._fresh(game)
	den.woken = Den.PRACTICE_TURNS.find(Thief.KIND)
	den.focus = room
	den._players = {1: far.call(0.0)}
	den._emerge()
	suite.check(den.grub.get("kind") == "grub", "with nothing to steal a grub comes instead (%s)" % den.grub.get("kind"))
	_fill(world, chest)
	den.beasts.clear()
	den.woken = Den.PRACTICE_TURNS.find(Thief.KIND)
	den._emerge()
	suite.check(den.grub.get("kind") == Thief.KIND, "and the thief when there is")
	await _looks(suite, game, den, room)
	den.beasts.clear()
	suite.check(iron != 0, "the burrow had iron to begin with")
	suite.root.remove_child(game)
	game.queue_free()


## Its model shows the load on its back.
static func _looks(suite: SceneTree, game: Node3D, den: Den, room: Vector3) -> void:
	den.beasts.clear()
	var beast := den.put_beast(Thief.KIND, room + Vector3(0.0, 0.4, 0.0))
	den._mood(beast, "hoard")
	var picture := den.picture()
	game.creatures.seen = picture
	game.creatures._show_beasts(0.1)
	var view: Node3D = game.creatures._views[beast.id]
	suite.check(view._load != null and not view._load.visible, "a thief with nothing has an empty back")
	picture.loot = Vector2i(2, 3)
	game.creatures._show_beasts(0.1)
	suite.check(view._load.visible and view._load.mesh != null, "one with a load shows it")
	await suite.process_frame


static func _steals(suite: SceneTree, game: Node3D, den: Den, far: Callable) -> Dictionary:
	den.beasts.clear()
	den.events.clear()
	var beast := den.put_beast(Thief.KIND, Kinds._room(game) + Vector3(2.0, 0.5, -1.0))
	suite.check(Kinds._run(game, 15.0, far, func() -> bool: return game.world.loot().y > 0) and Gates._happened(den, "swipe"), "the thief gets its load (%s)" % beast.mood)
	return beast


static func _fill(world: World, chest: int) -> void:
	var all: Dictionary = world.data
	var held: Dictionary = all.state[str(chest)]
	all.drawn += 2 * (HELD - int(held["in"]))
	held.merge({"in": HELD, "cargo": 2}, true)
	world.data = all


## Nothing else in the burrow to steal.
static func _empties(world: World) -> void:
	var all: Dictionary = world.data
	for id: int in world.ids():
		var loot := world.tempting(id)
		if loot.y > 0:
			all.state[str(id)]["out"] = 0
			all.state[str(id)]["in"] = 0
	world.data = all
