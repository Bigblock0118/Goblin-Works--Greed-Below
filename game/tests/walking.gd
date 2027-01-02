extends RefCounted
## Goblins walk on the ground with moving legs. Called from run_tests.gd.
## The routes themselves are tested in factory/rules/tests/walk.rs.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const SAVE := "user://test_walking.json"
const LOOK := "user://test_walking_look.json"


static func run_all(suite: SceneTree) -> void:
	print("-- Walking")
	await _worker_and_foreman(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK]:
		DirAccess.remove_absolute(path)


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
	# Dig under the foreman, and it comes down with the ground.
	game.player.position = o + Vector3(0, 12.1, -14)
	await suite.frames(10)
	var grizzle: Node = game.view._npcs["grizzle"]
	# Stood still, or it can stroll out of the crater again before it is measured.
	grizzle._wait = 10.0
	var before: float = grizzle.to_global(grizzle._pos).y
	var dug := w.execute({"c": "dig", "p": grizzle.to_global(grizzle._pos), "size": 2.0})
	await suite.frames(90)
	var after: float = grizzle.to_global(grizzle._pos).y
	suite.check(dug == "" and after < before - 0.5, "the foreman drops when the ground goes from under it (%s, %.2f to %.2f)" % [dug, before, after])
	suite.root.remove_child(game)
	game.queue_free()
