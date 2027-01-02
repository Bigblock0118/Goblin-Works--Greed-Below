extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://tests/run_audio_tests.gd
## Focused sound checks. Leaves the existing run_tests.gd suite unchanged.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Examples := preload("res://examples.gd")
const Library := preload("res://audio/library.gd")
const Sounds := preload("res://audio/sounds.gd")
const PATH := "user://test_audio_save.json"
const LOOK_PATH := "user://test_audio_goblin.json"
const TICK := 1.0 / 60.0

var failures := 0


func _initialize() -> void:
	root.gui_disable_input = true
	root.unfocusable = true
	auto_accept_quit = false
	_run()


func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func frames(count: int) -> void:
	for i in count:
		await physics_frame
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _run() -> void:
	library_loads()
	await missing_audio_is_safe()
	volume_controls()
	await gameplay_events()
	await scene_smoke()
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(LOOK_PATH)
	print("AUDIO RESULT: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)


func library_loads() -> void:
	print("-- Library")
	check(Library.NAMES.size() == 11, "library lists eleven sounds")
	var missing: PackedStringArray = []
	for sound_name in Library.NAMES:
		var stream := Library.stream(sound_name)
		if stream == null or stream.get_length() <= 0.05:
			missing.append(sound_name)
	check(missing.is_empty(), "every library clip loads %s" % [missing])
	for sound_name in Library.LOOPS:
		var wav := Library.stream(sound_name) as AudioStreamWAV
		check(wav != null and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s is a loop" % sound_name)


func missing_audio_is_safe() -> void:
	print("-- Missing audio")
	var sounds := Sounds.new()
	root.add_child(sounds)
	await frames(1)
	check(sounds.play_oneshot("not_a_real_sound") == false, "a missing clip does not play")
	check(sounds.play_count("not_a_real_sound") == 0, "a missing clip is not counted")
	sounds.world = World.new()
	sounds.follow(TICK)
	check(true, "following a world with no player does not crash")
	sounds.queue_free()
	await frames(1)


func volume_controls() -> void:
	print("-- Volume")
	var sounds := Sounds.new()
	root.add_child(sounds)
	sounds.set_master_volume(0.4)
	sounds.set_sfx_volume(0.5)
	sounds.set_machine_volume(1.5)
	var got := sounds.volumes()
	check(is_equal_approx(got.master, 0.4) and is_equal_approx(got.sfx, 0.5) and is_equal_approx(got.machines, 1.0), "volume setters clamp and report 0 to 1")
	sounds.set_master_volume(-2.0)
	check(sounds.volumes().master == 0.0, "volume cannot go below silence")
	sounds.queue_free()


func gameplay_events() -> void:
	print("-- Gameplay events")
	var world := World.new()
	world.save_path = PATH
	var sounds := Sounds.new()
	sounds.world = world
	root.add_child(sounds)
	await frames(2)
	sounds.follow(TICK)

	check(world.execute({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3)}) == "", "place a deck for the place sound")
	sounds.follow(TICK)
	check(sounds.play_count("placing_part") == 1, "placing a part plays once")
	sounds.follow(TICK)
	check(sounds.play_count("placing_part") == 1, "the same place is not played again")

	var quarry := Geo.origin("quarry")
	check(world.execute({"c": "dig", "p": quarry + Vector3(3, 0, 12), "size": 1.25}) == "", "dig for the digging sound")
	sounds.follow(TICK)
	check(sounds.play_count("digging") == 1, "digging plays once")
	sounds.follow(TICK)
	check(sounds.play_count("digging") == 1, "the same dig is not played again")

	world = World.new()
	world.save_path = PATH
	sounds.world = world
	sounds._heard = false
	var lift := Examples.lift(world)
	sounds.follow(TICK)
	sounds.follow(TICK)
	var wheel_on := false
	for id in world.ids():
		if world.part(int(id)).get("k") == "wheel" and sounds.looping(int(id)):
			wheel_on = true
	check(wheel_on, "a turning waterwheel loops")

	var crushing := false
	var smelting := false
	for i in 60 * 40:
		world.step(TICK)
		sounds.follow(TICK)
		if world.state(lift.crusher).status == "crushing":
			crushing = crushing or sounds.looping(lift.crusher)
		if world.state(lift.smelter).status == "smelting":
			smelting = smelting or sounds.looping(lift.smelter)
		if crushing and smelting:
			break
	check(crushing, "the crusher loops while it is crushing")
	check(smelting, "the furnace loops while it is smelting")

	world.execute({"c": "power"})
	world.step(TICK)
	sounds.follow(TICK)
	var wheel_still := false
	for id in world.ids():
		if world.part(int(id)).get("k") == "wheel" and sounds.looping(int(id)):
			wheel_still = true
	check(not wheel_still, "waterwheel loops stop when power is cut")
	check(not sounds.looping(lift.crusher), "crusher loop stops when it is inactive")

	world.execute({"c": "power"})
	for i in 20:
		world.execute({"c": "adjust", "id": lift.chest, "dir": -1})
	var blocked := false
	for i in 60 * 80:
		world.step(TICK)
		sounds.follow(TICK)
		var chest_full: bool = world.state(lift.chest).status == "full"
		var crusher_full: bool = world.state(lift.crusher).status == "output full"
		var smelter_full: bool = world.state(lift.smelter).status == "output full"
		if chest_full or crusher_full or smelter_full:
			blocked = sounds.play_count("blocked_machine") > 0
			if blocked:
				break
	check(blocked, "a blocked machine plays the blocked sound")
	var blocked_plays: int = sounds.play_count("blocked_machine")
	for i in 30:
		world.step(TICK)
		sounds.follow(TICK)
	check(sounds.play_count("blocked_machine") == blocked_plays, "blocked sound does not spam every frame")

	var gone: int = lift.crusher
	world.execute({"c": "remove", "ids": [gone]})
	sounds.follow(TICK)
	check(not sounds.looping(gone), "removing a machine frees its loop")

	var placed_before_load: int = sounds.play_count("placing_part")
	var dug_before_load: int = sounds.play_count("digging")
	check(world.save_game(), "save the noisy line")
	world.execute({"c": "remove", "ids": [lift.smelter]})
	sounds.follow(TICK)
	check(world.load_game(), "reload the noisy line")
	sounds.follow(TICK)
	check(sounds.play_count("placing_part") == placed_before_load, "reload does not replay place sounds")
	check(sounds.play_count("digging") == dug_before_load, "reload does not replay digging")

	sounds.queue_free()
	await frames(1)


func scene_smoke() -> void:
	print("-- In-game smoke")
	GoblinLook.save(GoblinLook.plain(), LOOK_PATH)
	var yard: Node3D = load("res://main.tscn").instantiate()
	yard.world.save_path = PATH
	yard.look_path = LOOK_PATH
	root.add_child(yard)
	await frames(20)
	check(yard.sounds != null and yard.sounds.world == yard.world, "the game scene owns the sound player")

	var before_place: int = yard.sounds.play_count("placing_part")
	yard.player.camera.rotation.x = -0.4
	await frames(4)
	yard.builder.try_place()
	await frames(4)
	check(yard.world.data.parts.size() >= 1, "smoke click places a part")
	check(yard.sounds.play_count("placing_part") > before_place, "placing in the scene plays the place sound")

	var quarry := Geo.origin("quarry")
	yard.player.position = quarry + Vector3(3, 0.1, 15)
	await frames(20)
	yard.player.camera.rotation.x = -0.9
	await frames(4)
	yard.builder.aim()
	var before_dig: int = yard.sounds.play_count("digging")
	if yard.builder.aimed_tag == "land":
		yard.builder.press(KEY_X)
		await frames(4)
		check(yard.sounds.play_count("digging") > before_dig, "digging in the scene plays the digging sound")
	else:
		check(false, "smoke could aim at quarry land to dig")

	yard.player.position = Geo.SPAWNS[0]
	yard.player.velocity = Vector3(0, 0, -4)
	await frames(8)
	# Drive a short walk so footsteps can start even with the test window unfocused.
	for i in 20:
		yard.player.velocity.x = 0.0
		yard.player.velocity.z = -4.0
		yard.player.move_and_slide()
		yard.sounds.follow(TICK)
		await physics_frame
	check(yard.sounds.play_count("footsteps_grass") + yard.sounds.play_count("footsteps_wood") + yard.sounds.play_count("footsteps_stone") > 0, "walking plays footsteps")
	yard.player.velocity = Vector3.ZERO
	await frames(4)
	yard.sounds.follow(TICK)
	check(not yard.sounds.footsteps_playing(), "footsteps stop when the goblin stands still")

	var lift := Examples.lift(yard.world)
	yard.player.position = Geo.origin("quarry") + Vector3(-4, 12.2, -12)
	await frames(10)
	yard.sounds.follow(TICK)
	var wheel_heard := false
	for id in yard.world.ids():
		if yard.world.part(int(id)).get("k") == "wheel" and yard.sounds.looping(int(id)):
			wheel_heard = true
	check(wheel_heard, "scene waterwheels loop while turning")
	yard.world.execute({"c": "power"})
	await frames(4)
	yard.sounds.follow(TICK)
	check(not yard.sounds.looping(lift.crusher), "scene crusher is silent with no power")

	yard.sounds.play_oneshot("not_a_real_sound")
	check(yard.player != null, "missing audio does not crash the running scene")

	root.remove_child(yard)
	yard.queue_free()
	await frames(2)
