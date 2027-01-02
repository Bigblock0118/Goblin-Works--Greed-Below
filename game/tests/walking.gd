extends RefCounted
## Goblins walk on the ground with moving legs. Called from run_tests.gd.
## The routes themselves are tested in factory/rules/tests/walk.rs.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const SAVE := "user://test_walking.json"
const LOOK := "user://test_walking_look.json"


static func run_all(suite: SceneTree) -> void:
	print("-- Walking")
	_planted_feet(suite)
	await _worker_and_foreman(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK]:
		DirAccess.remove_absolute(path)


## While a boot is down it should stay where it is, not skate along under the goblin.
static func _planted_feet(suite: SceneTree) -> void:
	for kind: String in GoblinBody.KINDS:
		for speed: float in [1.6, 3.0, 6.0]:
			var goblin := Goblin.new()
			goblin.become(kind)
			suite.root.add_child(goblin)
			goblin.set_process(false)
			var slid := 0.0
			var seen := 0
			var was := Vector3.INF
			for i in 180:
				goblin.go(Vector3(0, 0, -speed * i / 60.0), 0.0)
				goblin._process(1.0 / 60.0)
				var down: float = lerpf(0.58, 0.3, goblin._running())
				var phase := fposmod(goblin._step / TAU, 1.0)
				var foot: int = goblin.skeleton.find_bone("left_foot")
				var at: Vector3 = goblin.transform * goblin.skeleton.get_bone_global_pose(foot).origin
				# The middle of the time it is down, once it is up to speed.
				if i > 60 and phase > down * 0.25 and phase < down * 0.75:
					if was.is_finite():
						slid += Vector2(at.x - was.x, at.z - was.z).length() * 60.0
						seen += 1
					was = at
				else:
					was = Vector3.INF
			var share := slid / maxi(seen, 1) / speed
			suite.check(seen > 5 and share < 0.25, "%s plants its feet at %.1f m/s (slides %d%% of its speed)" % [kind, speed, roundi(share * 100.0)])
			goblin.free()


static func _noticing(suite: SceneTree, game: Node3D, o: Vector3) -> void:
	var social: Node = game.view.social
	var a := Goblin.new()
	var b := Goblin.new()
	for g: Goblin in [a, b]:
		suite.root.add_child(g)
	a.go(o + Vector3(-8, 0, 8), 0.0)
	b.go(o + Vector3(-6.5, 0, 8), 0.0)
	var pair: Array[Goblin] = [a, b]
	var chatted := false
	for i in 60 * 12:
		social.update(1.0 / 60.0, pair, o + Vector3(0, 0, -50))
		chatted = chatted or (a.job == "chat" and b.job == "listen")
	suite.check(chatted, "two goblins with nothing to do stop for a natter")
	a.job = "crank"
	social.update(1.0 / 60.0, pair, a.global_position + Vector3(2, 0, 0))
	suite.check(a.job == "crank" and a.glance.is_finite(), "a working goblin keeps working, and looks at you as you pass")
	social.happened(a.global_position + Vector3(0, 0, 3), true, pair)
	suite.check(a.acting() == "flinch", "a jam makes it jump")
	for g: Goblin in pair:
		g.free()
	await suite.frames(1)


static func _jobs(suite: SceneTree) -> void:
	var goblin := Goblin.new()
	goblin.animate = false
	suite.root.add_child(goblin)
	for job: String in GoblinJobs.JOBS:
		var grounded := true
		for i in 20:
			goblin.pose(0.0, 0.0, 0.0, 1.0)
			GoblinJobs.apply(goblin, job, i * 0.37)
			grounded = grounded and absf(goblin.sole()) < 0.01
		suite.check(grounded, "%s keeps a boot on the ground" % job)
	goblin.free()


static func _worker_and_foreman(suite: SceneTree) -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	suite.root.add_child(game)
	await suite.frames(3)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	var o := Geo.origin("quarry")
	game.player.position = o + Vector3(0, 0.1, 12)
	await suite.frames(5)
	var w: World = game.world
	w.execute({"c": "place", "k": "crusher", "p": o + Vector3(4, 0.5, 4)})
	var crusher: int = w.last_id
	w.execute({"c": "rescue_worker", "id": 0, "p": o + Vector3(-4, 0, 4)})
	var worker: int = int(w.workers_list()[0].id)
	w.execute({"c": "assign_worker", "worker": worker, "role": 1, "src": 0, "dst": crusher})
	var stride := 0.0
	var jobs := {}
	var apart := 0.0
	for i in 60 * 7:
		await suite.physics_frame
		var body: Node3D = game.view._worker_nodes.get(worker)
		if body == null:
			continue
		var goblin := body.get_node("Goblin") as Goblin
		stride = maxf(stride, goblin._walk)
		jobs[goblin.job] = true
		apart = maxf(apart, Vector2(goblin.global_position.x - body.position.x, goblin.global_position.z - body.position.z).length())
	var arrived: Array = w.workers_list()[0].pos
	suite.check(Vector2(arrived[0] - o.x - 4, arrived[2] - o.z - 4).length() < 1.6, "a worker walks to its post")
	suite.check(stride > 0.3, "its legs move as it goes")
	suite.check(apart < 0.6, "the goblin you see stays with the one the rules move")
	suite.check(jobs.has("crank"), "at its post it turns the crank")
	_jobs(suite)
	await _noticing(suite, game, o)
	# Dig under the foreman, and it comes down with the ground.
	game.player.position = o + Vector3(0, 12.1, -14)
	await suite.frames(10)
	var grizzle: Node = game.view._npcs["grizzle"]
	# Night falls: the crew turns in by the soup, and is up again in the morning.
	var cooked := w.execute({"c": "place", "k": "soup_cauldron", "p": o + Vector3(1, 12.55, -13)})
	# You sit just past his place, and he comes at it from the same side every run.
	game.player.position = o + Vector3(3.4, 12.1, -13.6)
	grizzle._pos = grizzle.to_local(o + Vector3(1.0, 12.0, -11.0))
	game.time_of_day = 0.9
	var slept := false
	for i in 60 * 20:
		await suite.physics_frame
		slept = grizzle.goblin.job == "doze"
		if slept:
			break
	var pot: Vector3 = w.pose(w.last_id).origin
	var from_pot: float = grizzle.to_global(grizzle._pos).distance_to(pot)
	suite.check(cooked == "" and slept and from_pot < 2.5, "at night the foreman dozes off by the soup (%s, %.1f m)" % [cooked, from_pot])
	game.time_of_day = 0.79
	var supped := false
	for i in 60 * 10:
		await suite.physics_frame
		supped = grizzle.goblin.job == "sup"
		if supped:
			break
	suite.check(supped, "at supper he takes his spoon to the pot")
	game.time_of_day = 0.4
	await suite.frames(30)
	suite.check(grizzle.routine == "" and grizzle.goblin.job != "doze", "and is back on his rounds by day")
	# Stood still, or it can stroll out of the crater again before it is measured.
	grizzle._wait = 10.0
	var before: float = grizzle.to_global(grizzle._pos).y
	var dug := w.execute({"c": "dig", "p": grizzle.to_global(grizzle._pos), "size": 2.0})
	await suite.frames(90)
	var after: float = grizzle.to_global(grizzle._pos).y
	suite.check(dug == "" and after < before - 0.5, "the foreman drops when the ground goes from under it (%s, %.2f to %.2f)" % [dug, before, after])
	suite.root.remove_child(game)
	game.queue_free()
