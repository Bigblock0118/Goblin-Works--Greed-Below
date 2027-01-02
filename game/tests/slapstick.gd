extends RefCounted
## Goblins may clown about, but the joke must not hide or change what the factory did.
## Called from run_tests.gd.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Examples := preload("res://examples.gd")
const SAVE := "user://test_slapstick.json"
const LOOK := "user://test_slapstick_look.json"


static func run_all(suite: SceneTree) -> void:
	print("-- Slapstick")
	_poses(suite)
	_landings(suite)
	await _tutorial_trip(suite)
	await _jam_and_digging(suite)
	await _first_ingot(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK]:
		DirAccess.remove_absolute(path)


static func _game(suite: SceneTree) -> Node3D:
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = LOOK
	suite.root.add_child(game)
	await suite.frames(3)
	return game


static func _close(suite: SceneTree, game: Node3D) -> void:
	suite.root.remove_child(game)
	game.queue_free()


static func _poses(suite: SceneTree) -> void:
	var goblin := Goblin.new()
	goblin.animate = false
	suite.root.add_child(goblin)
	for gag: String in GoblinGags.GAGS:
		var real := true
		for moment: Array in GoblinGags.GAGS[gag]:
			for bone: String in moment[2]:
				real = real and goblin.skeleton.find_bone(bone) >= 0
		var grounded := true
		for i in 20:
			goblin.pose(0.0, 0.0, 0.0, 1.0)
			grounded = grounded and GoblinGags.apply(goblin, gag, GoblinGags.length(gag) * i / 20.0) and absf(goblin.sole()) < 0.01
		suite.check(real and grounded and not GoblinGags.apply(goblin, gag, GoblinGags.length(gag)), "%s keeps a boot on the ground, then ends" % gag)
	goblin.free()


## Moves a friend's goblin down at a steady speed, or in free fall, and reports what it does.
static func _drop(suite: SceneTree, height: float, speed: float) -> String:
	var goblin := Goblin.new()
	suite.root.add_child(goblin)
	goblin.go(Vector3(0, height, 0), 0.0)
	var y := height
	var fall := 0.0
	var did := ""
	for i in 240:
		fall = speed if speed > 0.0 else fall + 9.8 / 60.0
		y = maxf(0.0, y - fall / 60.0)
		goblin.go(Vector3(0, y, 0), 0.0)
		goblin._process(1.0 / 60.0)
		if goblin.acting() != "":
			did = goblin.acting()
	suite.check(goblin.acting() == "" and absf(goblin.position.y) < 0.01, "a friend's goblin ends up standing where it landed")
	goblin.free()
	return did


static func _landings(suite: SceneTree) -> void:
	suite.check(_drop(suite, 2.0, 0.0) == "landing", "a friend who drops 2 m lands badly")
	suite.check(_drop(suite, 0.9, 0.0) == "", "a hop does not")
	suite.check(_drop(suite, 3.5, 3.4) == "", "climbing down a ladder does not")


static func _tutorial_trip(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	game.start_new_game()
	game.world.save_path = SAVE
	await suite.frames(3)
	var grizzle: Node = game.view._yard_grizzle
	game.builder.unlocked_tools.append("dig")
	game.builder.tutorial_step = 2
	var trips := 0
	var was := ""
	for i in 60 * 14:
		await suite.physics_frame
		var now: String = grizzle.goblin.acting()
		if now == "stumble" and was != now:
			trips += 1
		was = now
		if grizzle._led_arrived:
			break
	suite.check(trips == 1 and grizzle._led_arrived, "Grizzle trips once on the way out and still gets there")
	suite.check(game.builder.tutorial_step == 2, "his trip does not move the tutorial on")
	# Coming back to the yard later is not a second break-out.
	game.view.site = ""
	await suite.frames(3)
	suite.check(game.view._yard_grizzle._trip_in < 0.0, "he does not trip again on a later visit")
	_close(suite, game)


static func _jam_and_digging(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	await suite.frames(5)
	var w: World = game.world
	var bridge := Examples.drawbridge(w)
	w.execute({"c": "toggle", "id": bridge.hinge})
	suite.sim(w, 4)
	w.execute({"c": "place", "k": "beam", "p": Vector3(-1.5, 4.5, -8), "yaw": 90})
	var beam: int = w.last_id
	w.execute({"c": "toggle", "id": bridge.hinge})
	var clank: Node = game.view._npcs["clank"]
	var jammed_at := -1
	var acted_at := -1
	for i in 60 * 10:
		await suite.physics_frame
		if jammed_at < 0 and str(w.state(bridge.hinge).status) == "jammed by beam":
			jammed_at = i
		if acted_at < 0 and clank.goblin.acting() == "cover_and_point":
			acted_at = i
		if jammed_at >= 0 and i > jammed_at + 60 * 3:
			break
	suite.check(jammed_at >= 0 and acted_at > jammed_at + 30, "the bridge says it is jammed before Clank covers his eyes")
	var way: Vector3 = w.pose(beam).origin - clank.goblin.global_position
	way.y = 0.0
	suite.check((-clank.goblin.global_basis.z).dot(way.normalized()) > 0.95, "then he points at the beam")
	suite.check(str(w.state(bridge.hinge).status) == "jammed by beam" and w.iron_total() == World.ORE, "the jam and the iron are unchanged")
	clank.speak()
	suite.check(not clank.performing() and clank.goblin.acting() == "", "talking to him stops it")

	var builder: Node = game.builder
	var spot := Geo.origin("quarry") + Vector3(3, 0, 13.5)
	w.data.stone = 0
	w.revision += 1
	await suite.aim_from(game.player, spot + Vector3(0, 0.1, 1.5), spot)
	builder._overshoot = 0.0
	builder._execute_tool_impact("fill_place")
	suite.check(builder._overshoot == 0.0 and builder.message != "", "hands do not slip when a fill is refused")
	builder._execute_tool_impact("dig")
	suite.check(builder._overshoot == 1.0 and int(w.data.stone) > 0, "they do when a dig works")
	await suite.frames(90)
	suite.check(builder._overshoot == 0.0, "the hands come back")
	await _kicks_wear_off(suite, game.player)
	_close(suite, game)


static func _first_ingot(suite: SceneTree) -> void:
	var game: Node3D = await _game(suite)
	game.start_sandbox_game()
	game.world.save_path = SAVE
	game.player.position = Geo.origin("quarry") + Vector3(3, 0.1, 13.5)
	await suite.frames(5)
	var w: World = game.world
	var chest_at := Geo.origin("quarry") + Vector3(4, 12.4, -14)
	suite.check(w.execute({"c": "place", "k": "chest", "p": chest_at}) == "", "place a rim chest")
	var chest: int = w.last_id
	await suite.frames(5)
	var grizzle: Node = game.view._npcs["grizzle"]
	suite.check(int(w.quarry_report().delivered) == 0 and not grizzle.performing(), "Grizzle waits for the first ingot")
	w.state(chest)["in"] = 1
	await suite.frames(5)
	var score: int = int(w.quarry_report().delivered)
	suite.check(score == 1 and grizzle.goblin.acting() == "lean", "he leans over the rim at the first one")
	for i in 60 * 2 + 30:
		await suite.physics_frame
	var way: Vector3 = chest_at - grizzle.goblin.global_position
	way.y = 0.0
	suite.check((-grizzle.goblin.global_basis.z).dot(way.normalized()) > 0.95, "then looks at the chest")
	for i in 60 * 3:
		await suite.physics_frame
	suite.check(not grizzle.performing() and int(w.quarry_report().delivered) == score, "and never adds to the score")
	_close(suite, game)


## However often a tool kicks the view, the player ends up looking where they chose to look.
static func _kicks_wear_off(suite: SceneTree, player: CharacterBody3D) -> void:
	for pitch: float in [-0.6, -1.5]:
		player.camera.rotation.x = pitch
		for i in 5:
			player.add_kick(-2.4)
			await suite.frames(12)
		await suite.frames(60)
		suite.check(absf(player.camera.rotation.x - pitch) < 0.001, "five kicks leave the view where it was (%.3f, was %.3f)" % [player.camera.rotation.x, pitch])
	# Looking around during a kick counts in full, and nothing else does.
	player.camera.rotation.x = -0.6
	player.add_kick(-2.4)
	await suite.frames(2)
	player._look_pitch(player.camera.rotation.x - player._kick_shown - 0.1)  # As the mouse does. A test run can't capture it.
	await suite.frames(60)
	suite.check(absf(player.camera.rotation.x + 0.7) < 0.001, "turning the view during a kick still counts")
