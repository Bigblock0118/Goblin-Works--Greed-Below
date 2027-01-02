extends RefCounted
## The Silk-Stalker and the Ironback Delver in the test burrow. Run by creature_gates.gd.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Den := preload("res://creatures/den.gd")
const Library := preload("res://audio/library.gd")
const Gates := preload("res://tests/creature_gates.gd")

const TICK := 1.0 / 60.0


static func run_all(suite: SceneTree) -> void:
	var game := await Gates._game(suite, suite.root)
	game.start_creature_practice()
	game.world.save_path = Gates.SAVE
	game.set_physics_process(false)
	game.creatures.set_physics_process(false)
	var iron: int = game.world.iron_total()
	_turns(suite, game)
	_stalker(suite, game)
	_delver(suite, game)
	await _looks(suite, game)
	_sounds(suite, game)
	suite.check(game.world.iron_total() == iron, "after all that the iron still adds up")
	suite.root.remove_child(game)
	game.queue_free()


static func _fresh(game: Node3D) -> Den:
	var den: Den = game.creatures.den
	var space := den.practice
	den.reset()
	den.practice = space
	den.calm = 600.0
	for id: int in game.world.ids():
		game.world.free_jam(id)
	return den


static func _room(game: Node3D) -> Vector3:
	return Geo.origin("grove") + game.creatures.PRACTICE_ROOM


## Runs the den and the factory while a goblin follows `walk`, which gets the seconds so far and says where its feet are.
static func _run(game: Node3D, seconds: float, walk: Callable, done: Callable) -> bool:
	for i in roundi(seconds * 60.0):
		game.world.step(TICK)
		game.creatures.den.step(TICK, {1: walk.call(i * TICK)})
		if done.call():
			return true
	return false


static func _turns(suite: SceneTree, game: Node3D) -> void:
	var den := _fresh(game)
	var came := []
	for i in 4:
		den.beasts.clear()
		den.focus = _room(game)
		den._emerge()
		came.append(den.grub.get("kind", ""))
	suite.check(came == ["grub", "stalker", "delver", "grub"], "the burrow sends each creature in turn (%s)" % ", ".join(came))
	suite.check(Den.TURNS[1] == ["grub"] and "stalker" in Den.TURNS[2] and "delver" in Den.TURNS[3] and not "delver" in Den.TURNS[2], "the worst ones live deepest")


static func _stalker(suite: SceneTree, game: Node3D) -> void:
	var den := _fresh(game)
	var world: World = game.world
	var room := _room(game)
	var feet := room + Vector3(0.5, 0.0, 2.5)
	# A goblin that paces up and down can be heard. One that stands still can't.
	var pace := func(t: float) -> Vector3: return feet + Vector3(sin(t * 2.0) * 0.4, 0.0, 0.0)
	var still := func(_t: float) -> Vector3: return feet
	for id: int in world.ids():  # Nothing else to go for.
		if world.can_wedge(id):
			world.jam(id)
	var beast := den.put_beast("stalker", room + Vector3(-2.5, 0.5, -0.5))
	suite.check(not _run(game, 6.0, still, func() -> bool: return beast.prey != 0 and beast.t > 2.0), "the blind stalker doesn't find a goblin who stands still")
	suite.check(_run(game, 12.0, pace, func() -> bool: return beast.mood == "pounce"), "it hears one who moves, and creeps over their head")
	suite.check(beast.at.y > feet.y + 1.6 and world.land_distance(beast.at) < 1.0, "hanging from the roof (%.1f m up)" % (beast.at.y - feet.y))
	suite.check(_run(game, 2.0, pace, func() -> bool: return Gates._happened(den, "thud")) and Gates._happened(den, "bite"), "then drops on them")
	suite.check(beast.at.y < feet.y + 1.0 and beast.mood == "recover", "and is on the floor within reach for a moment")
	den.events.clear()
	_run(game, 15.0, pace, func() -> bool: return beast.mood == "pounce")
	var aside := func(t: float) -> Vector3: return feet + Vector3(0, 0, minf(t * 3.2, 4.0))
	_run(game, 2.0, aside, func() -> bool: return Gates._happened(den, "thud"))
	suite.check(Gates._happened(den, "miss") and not Gates._happened(den, "bite"), "a step aside is enough to dodge it")

	den = _fresh(game)
	var crusher := Gates._part(world, "crusher")
	beast = den.put_beast("stalker", room + Vector3(0.5, 0.5, 0.5))
	var away := func(_t: float) -> Vector3: return Geo.origin("grove") + game.creatures.PRACTICE_START
	suite.check(_run(game, 30.0, away, func() -> bool: return not den.habits.webs.is_empty()), "with no goblin about it webs a machine")
	var webbed: int = den.habits.webs.keys()[0] if not den.habits.webs.is_empty() else 0
	suite.check(world.is_jammed(webbed) and webbed in den.picture().webs, "which stops, and everyone sees the silk")
	suite.check(world.save_game() and world.load_game() and den.habits.webs.has(webbed) and den.grub.get("kind", "") == "stalker", "both are still there after a reload")
	den.beasts.clear()
	var at: Vector3 = world.pose(webbed).origin
	var by := at + Vector3(0, 0, 2.0)
	den.step(TICK, {1: by})
	suite.check(den.arms.use(1, "kettle", by + Vector3.UP * 0.6, (at - by - Vector3.UP * 0.6).normalized()) == "" and not world.is_jammed(webbed) and den.habits.webs.is_empty(), "steam takes the silk off and sets it going")

	den = _fresh(game)
	beast = den.put_beast("stalker", feet + Vector3(0, 0.5, -2.0))
	den._mood(beast, "hunt")
	den.step(TICK, {1: feet})
	at = beast.at
	den.arms.use(1, "kettle", feet + Vector3.UP, (at - feet - Vector3.UP).normalized())
	suite.check(beast.mood == "panic", "steam panics it")
	_run(game, 2.0, still, func() -> bool: return false)
	suite.check(beast.at.distance_to(feet) > at.distance_to(feet) + 0.8, "and it runs")

	den = _fresh(game)
	suite.check(world.execute({"c": "place", "k": "work_lamp", "p": room + Vector3(0.5, 1.9, 2.0)}) == "", "a work-lamp goes up")
	var lamp: int = world.last_id
	suite.check(den.habits.lit(feet + Vector3.UP * 0.5) != Vector3.INF and den.habits.lit(room + Vector3(0, 0.5, 9.0)) == Vector3.INF, "it lights the room, but not the passage")
	beast = den.put_beast("stalker", feet + Vector3(0, 0.5, -1.0))
	suite.check(_run(game, 3.0, pace, func() -> bool: return beast.mood == "panic"), "the stalker flees from it")
	suite.check(not _run(game, 12.0, pace, func() -> bool: return Gates._happened(den, "bite")), "and won't touch a goblin in its light")
	world.execute({"c": "remove", "ids": [lamp]})
	suite.check(crusher != 0 and world.part(lamp).is_empty(), "the lamp comes down again")


## Lets the burrow's gate fall, the way a creature on the plate does.
static func _shut(world: World) -> void:
	world.set_creatures(PackedVector3Array([world.pose(Gates._part(world, "trip")).origin + Vector3.UP * 0.3]))
	for i in 240:
		world.step(TICK)


static func _delver(suite: SceneTree, game: Node3D) -> void:
	var den := _fresh(game)
	var world: World = game.world
	var room := _room(game)
	var feet := room + Vector3(0.0, 0.0, 3.0)
	var still := func(_t: float) -> Vector3: return feet
	var beast := den.put_beast("delver", den.habits.foot(room + Vector3(0.0, 0.5, -1.2)))
	suite.check(_run(game, 8.0, still, func() -> bool: return beast.mood == "scrape"), "the delver lines up and scrapes the floor")
	suite.check(_run(game, 4.0, still, func() -> bool: return Gates._happened(den, "bite")), "then charges home")
	den = _fresh(game)
	beast = den.put_beast("delver", den.habits.foot(room + Vector3(0.0, 0.5, -1.2)))
	_run(game, 8.0, still, func() -> bool: return beast.mood == "scrape")
	# One who steps aside sends it into the wall.
	var aside := func(t: float) -> Vector3: return feet + Vector3(minf(maxf(0.0, t - 0.6) * 3.0, 2.4), 0, 0)
	suite.check(_run(game, 4.0, aside, func() -> bool: return Gates._happened(den, "crash") or Gates._happened(den, "clank") or beast.mood == "recover"), "a goblin who steps aside is missed")
	suite.check(not Gates._happened(den, "bite"), "and keeps their hearts")

	den = _fresh(game)
	beast = den.put_beast("delver", den.habits.foot(feet + Vector3(0, 0.5, -1.6)))
	beast.face = Vector3.BACK
	den._mood(beast, "hunt")
	den.step(TICK, {1: feet})
	var eye := feet + Vector3.UP
	var way: Vector3 = (beast.at - eye).normalized()
	beast.face = Vector3.BACK
	den.swing(1, eye, way)
	suite.check(beast.hp == Den.KINDS.delver.hp and Gates._happened(den, "tink"), "its plates turn a pickaxe from the front")
	beast.face = Vector3.FORWARD
	den.goblins[1].swung = 0.0
	den.swing(1, eye, way)
	suite.check(beast.hp == Den.KINDS.delver.hp - 1, "but not from behind")
	den._mood(beast, "stunned")
	beast.face = Vector3.BACK
	den.goblins[1].swung = 0.0
	den.swing(1, eye, way)
	suite.check(beast.hp == Den.KINDS.delver.hp - 2, "nor while it is dazed")

	# The shut gate in the passage is plain oak.
	den = _fresh(game)
	var hinge := Gates._part(world, "hinge")
	var deck := 0
	for id: int in world.ids():
		if world.part(id).k == "deck":
			deck = id
	world.execute({"c": "safe_reset", "id": hinge})
	world.step(0.1)
	_shut(world)
	suite.check(absf(world.state(hinge).prog) > 0.9, "the gate is shut")
	var behind := Geo.origin("grove") + Vector3(-6.0, -9.0, 10.5)
	var hides := func(_t: float) -> Vector3: return behind
	for id: int in world.ids():
		if world.can_wedge(id):
			world.jam(id)
	beast = den.put_beast("delver", den.habits.foot(room + Vector3(0.0, 0.5, 1.0)))
	suite.check(_run(game, 20.0, hides, func() -> bool: return Gates._happened(den, "loose")), "a shut oak gate doesn't stop it: it knocks it loose")
	suite.check(world.is_jammed(deck) and not world.part(deck).is_empty(), "nothing is lost, the gate is only loose")
	suite.check(_run(game, 12.0, hides, func() -> bool: return beast.at.z > Geo.origin("grove").z + game.creatures.GATE + 0.3), "and it comes through")
	suite.check(den.free_machine(1, deck) == "" and not world.is_jammed(deck), "the gate is set straight with one key")
	den = _fresh(game)
	world.execute({"c": "safe_reset", "id": hinge})
	suite.check(world.execute({"c": "retrofit", "id": deck}) == "", "open again, it gets iron straps")
	_shut(world)
	suite.check(absf(world.state(hinge).prog) > 0.9, "and shuts with them")
	for id: int in world.ids():
		if world.can_wedge(id):
			world.jam(id)
	beast = den.put_beast("delver", den.habits.foot(room + Vector3(0.0, 0.5, 1.0)))
	_run(game, 15.0, hides, func() -> bool: return false)
	suite.check(not world.is_jammed(deck) and beast.at.z < Geo.origin("grove").z + game.creatures.GATE, "and then it holds")


## Each kind has its own body, which stands on the ground, and nothing is left when it goes.
static func _looks(suite: SceneTree, game: Node3D) -> void:
	var den := _fresh(game)
	var room := _room(game)
	for kind: String in ["stalker", "delver"]:
		var beast := den.put_beast(kind, den.habits.foot(room + Vector3(0.5, 0.5, 1.5)))
		beast.mood = "hunt"
		game.creatures.seen = den.picture()
		for i in 30:
			game.creatures._show_beasts(TICK)
		var view: Node3D = game.creatures._views[beast.id]
		var far := 0.0
		for leg: Dictionary in view._legs:
			far = maxf(far, absf(game.world.land_distance(leg.at)))
		suite.check(view._legs.size() == (8 if kind == "stalker" else 4) and far < 0.15, "every foot of the %s is on the ground (%.2f m off)" % [kind, far])
		den.beasts.clear()
		game.creatures.seen = den.picture()
		game.creatures._show_beasts(TICK)
		suite.check(game.creatures._views.is_empty(), "and it is gone when it goes")
	await suite.frames(2)


## Everything that happens in a fight is heard, and each creature has a voice of its own.
static func _sounds(suite: SceneTree, game: Node3D) -> void:
	var missing := Array(Library.DEEP).filter(func(sound: String) -> bool:
		var clip := Library.stream(sound)
		return clip == null or clip.get_length() < 0.2)
	suite.check(missing.is_empty(), "every sound of the deep loads %s" % [missing])
	var at := _room(game)
	game.player.position = at
	var silent := []
	var voices := {}
	for kind: String in Den.KINDS:
		for what: String in ["emerge", "windup", "hit", "gnaw", "won"]:
			var before: int = game.sounds.play_counts.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0)
			game.creatures._show({"e": what, "at": at, "who": 1, "kind": kind})
			if game.sounds.play_counts.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0) == before:
				silent.append("%s %s" % [kind, what])
			if what == "windup":
				voices[game.sounds.last_played] = kind
	for event: Dictionary in [{"e": "tink"}, {"e": "panic"}, {"e": "thud"}, {"e": "rush"}, {"e": "batter"}, {"e": "loose"}, {"e": "crash"}, {"e": "clank"}, {"e": "throw"}, {"e": "miss"}, {"e": "dust"},
			{"e": "clang", "hit": true}, {"e": "gong"}, {"e": "boot", "way": Vector3.FORWARD, "far": 2.0}, {"e": "steam", "way": Vector3.FORWARD}, {"e": "splat"}, {"e": "blast"}, {"e": "crushed"}, {"e": "pounded"}, {"e": "leave"}, {"e": "jam"}, {"e": "freed"}]:
		event.merge({"at": at, "who": 2})
		game.sounds.last_played = ""
		game.creatures._show(event)
		if game.sounds.last_played == "":
			silent.append(event.e)
	suite.check(silent.is_empty(), "nothing in a fight is silent %s" % [silent])
	suite.check(voices.size() == Den.KINDS.size(), "each creature warns in its own voice")
