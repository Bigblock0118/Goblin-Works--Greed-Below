extends RefCounted
## What each creature goes for, and when it runs. Called from run_valley_tests.gd.

const World := preload("res://world.gd")
const Den := preload("res://creatures/den.gd")
const Habits := preload("res://creatures/habits.gd")
const Gates := preload("res://tests/creature_gates.gd")
const Kinds := preload("res://tests/creature_kinds.gd")


static func run_all(suite: SceneTree) -> void:
	print("-- Creature wits")
	var game := await Gates._game(suite, suite.root)
	game.start_creature_practice()
	game.world.save_path = Gates.SAVE
	game.set_physics_process(false)
	game.creatures.set_physics_process(false)
	_wrecker(suite, game)
	_stalking(suite, game)
	_running(suite, game)
	_manners(suite, game)
	_waves(suite, game)
	suite.root.remove_child(game)
	game.queue_free()


## A hammer that runs, and a goblin who stands by.
static func _wrecker(suite: SceneTree, game: Node3D) -> void:
	var den := Kinds._fresh(game)
	var world: World = game.world
	var room := Kinds._room(game)
	world.execute({"c": "toggle", "id": Gates._part(world, "lever")})
	for i in 3:
		world.step(0.1)
	var feet := room + Vector3(-3.0, 0.0, 3.0)
	var still := func(_t: float) -> Vector3: return feet
	var beast := den.put_beast("grub", room + Vector3(-1.0, 0.5, -1.5))
	suite.check(beast.at.distance_to(feet) < Den.SMELLS and Kinds._run(game, 4.0, still, func() -> bool: return beast.part != 0) and beast.prey == 0, "a grub walks past a goblin to get at a machine that runs")
	den.hurt(beast, 1, 0.1, 1)
	suite.check(Kinds._run(game, 2.0, still, func() -> bool: return beast.prey == 1), "until the goblin hits it")
	world.execute({"c": "toggle", "id": Gates._part(world, "lever")})


static func _stalking(suite: SceneTree, game: Node3D) -> void:
	var den := Kinds._fresh(game)
	var world: World = game.world
	var room := Kinds._room(game)
	for id: int in world.ids():
		if world.can_wedge(id):
			world.jam(id)
	# A goblin walks off down the passage, then potters about there.
	var feet := room + Vector3(0.0, 0.0, 0.5)
	var off := func(t: float) -> Vector3: return feet + Vector3(0.0, 0.0, t * 0.9)
	var pace := func(t: float) -> Vector3: return feet + Vector3(0.0, 0.0, 5.6 + sin(t * 2.0) * 0.4)
	var beast := den.put_beast("stalker", room + Vector3(-2.5, 0.5, -2.5))
	var near := [INF]
	var followed := Kinds._run(game, 1.2 + Habits.STALKS - 0.5, off, func() -> bool:
		near[0] = minf(near[0], den._players[1].distance_to(beast.at))
		return beast.mood == "pounce")
	suite.check(not followed and Gates._happened(den, "stalk"), "a stalker follows somebody for a while first (never nearer than %.1f m, %s after %.1f s)" % [near[0], beast.mood, beast.stalk])
	suite.check(Kinds._run(game, 20.0, pace, func() -> bool: return beast.mood in ["pounce", "windup"]), "then goes for them")

	# Two goblins together, and one alone who is a little further off.
	den = Kinds._fresh(game)
	beast = den.put_beast("stalker", room + Vector3(0.0, 0.5, 0.0))
	den._mood(beast, "hunt")
	var three := {1: room + Vector3(2.0, 0, 1.5), 2: room + Vector3(2.5, 0, 2.0), 3: room + Vector3(-3.5, 0, 2.5)}
	den.step(Kinds.TICK, three)
	for who: int in three:
		den.goblins[who].still = 0.0
	den._choose(beast)
	suite.check(beast.prey == 3, "and it picks on whoever is alone (%d)" % beast.prey)
	beast.kind = "grub"
	den._choose(beast)
	suite.check(beast.prey in [1, 2], "which a grub doesn't care about")
	den.beasts.clear()


static func _running(suite: SceneTree, game: Node3D) -> void:
	var room := Kinds._room(game)
	var feet := room + Vector3(0.5, 0.0, 2.5)
	var still := func(_t: float) -> Vector3: return feet
	for kind: String in ["grub", "stalker"]:
		var den := Kinds._fresh(game)
		var beast := den.put_beast(kind, feet + Vector3(0, 0.5, -1.8))
		den._mood(beast, "hunt")
		den.step(Kinds.TICK, {1: feet})
		den.hurt(beast, Den.KINDS[kind].hp - Habits.RUNS_AT, 0.2, 1)
		var at: Vector3 = beast.at
		suite.check(Kinds._run(game, 2.0, still, func() -> bool: return beast.mood == "flee"), "a badly hurt %s runs" % kind)
		suite.check(Kinds._run(game, 10.0, still, func() -> bool: return beast.mood == "lick") and beast.at.distance_to(feet) > at.distance_to(feet) + 2.0, "well away (%.1f m)" % beast.at.distance_to(feet))
		suite.check(Kinds._run(game, 10.0, still, func() -> bool: return beast.mood == "hunt") and beast.hp == Habits.RUNS_AT + Habits.HEALS, "and comes back with some of its strength")
		den.hurt(beast, Habits.HEALS, 0.1, 1)
		suite.check(not Kinds._run(game, 5.0, still, func() -> bool: return beast.mood == "flee"), "but only once")
		suite.check(den.save().beasts[0].fled, "which a save remembers")
	var den := Kinds._fresh(game)
	var delver := den.put_beast("delver", den.habits.foot(feet + Vector3(0, 0.5, -2.5)))
	den._mood(delver, "hunt")
	den.hurt(delver, Den.KINDS.delver.hp - 1, 0.1, 1)
	suite.check(not Kinds._run(game, 4.0, still, func() -> bool: return delver.mood == "flee"), "a delver never runs")
	# Hit again while it hides, it is beaten like any other time.
	den = Kinds._fresh(game)
	var grub := den.put_beast("grub", room)
	den._mood(grub, "lick")
	den.hurt(grub, 9, 0.5, 1)
	suite.check(grub.mood == "beaten", "one that hides can be finished off")
	den.beasts.clear()


## The setting for each game: attack, only hit back, or peaceful.
static func _manners(suite: SceneTree, game: Node3D) -> void:
	var den := Kinds._fresh(game)
	var world: World = game.world
	var room := Kinds._room(game)
	var feet := room + Vector3(0.5, 0.0, 2.5)
	var pace := func(t: float) -> Vector3: return feet + Vector3(sin(t * 2.0) * 0.4, 0.0, 0.0)
	suite.check(den.manner == "attack", "creatures attack unless told otherwise")
	game.creatures.next_manner()
	suite.check(den.manner == "defend" and game.creatures.manner_words()[0] == "Only Hit Back", "the pause menu's button makes them only hit back")
	for id: int in world.ids():  # Nothing else to go for.
		if world.can_wedge(id):
			world.jam(id)
	for kind: String in ["grub", "stalker", "delver"]:
		den.beasts.clear()
		den.events.clear()
		var beast := den.put_beast(kind, den.habits.foot(feet + Vector3(0, 0.5, -1.8)))
		var left_alone := not Kinds._run(game, 6.0, pace, func() -> bool: return beast.prey != 0)
		den.hurt(beast, 1, 0.1, 1)
		suite.check(left_alone and Kinds._run(game, 6.0, pace, func() -> bool: return beast.prey == 1), "a %s leaves goblins be until one hits it" % kind)
	suite.check(world.save_game(), "the game saves")
	den.manner = "attack"
	suite.check(world.load_game() and den.manner == "defend", "with the choice")
	den.pressure = 80.0
	game.creatures.next_manner()
	suite.check(den.manner == "peaceful" and den.pressure == 0.0 and Kinds._run(game, 3.0, pace, func() -> bool: return den.beasts.is_empty()), "peaceful sends away whatever is there")
	den.calm = 0.0
	for i in 200:
		den.hear(room, 30.0)
	suite.check(den.pressure == 0.0 and not Kinds._run(game, 14.0, pace, func() -> bool: return den.warning >= 0.0 or not den.beasts.is_empty()), "and no noise wakes anything")
	den.restore({"manner": "rude"})
	suite.check(den.manner == "attack", "a damaged choice is the usual one")


## Pressure, a short peak, then quiet.
static func _waves(suite: SceneTree, game: Node3D) -> void:
	var den := Kinds._fresh(game)
	den.practice = AABB(Kinds._room(game) - Vector3(13, 4, 10), Vector3(24.0, 7.5, 25.0))
	var room := Kinds._room(game)
	den.focus = room
	den._players = {1: room}
	suite.check(den.crowd() == 1, "one goblin in the deep draws one creature")
	den._players = {1: room, 2: room, 3: room + Vector3(1, 0, 0), 4: room + Vector3(0, 0, 1)}
	suite.check(den.crowd() == Den.MOST_AT_ONCE, "four draw a few")
	var far := room + Vector3(0, 0, 4)
	den.calm = 0.0
	den.warning = 0.1
	var both := {1: far, 2: far + Vector3(1, 0, 0)}
	var most := 0
	for i in roundi((Den.NEXT_ONE + 3.0) * 60.0):
		den.step(Kinds.TICK, both)
		most = maxi(most, den.beasts.size())
	suite.check(most == 2, "two goblins get two, one after the other (%d)" % most)
	den.beasts.clear()
	den.put_grub(room)
	den.hurt(den.grub, 99, 0.0, 1)
	den.practice = AABB()
	for i in 120:
		den.step(Kinds.TICK, both)
	suite.check(den.beasts.is_empty() and den.calm > Den.CALM_LEAST - 3.0 and den.calm <= Den.CALM, "then it is quiet for a while (%.0f s)" % den.calm)
