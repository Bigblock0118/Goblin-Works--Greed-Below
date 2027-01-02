extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://tests/run_audio_tests.gd

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Examples := preload("res://examples.gd")
const Library := preload("res://audio/library.gd")
const GameSounds := preload("res://audio/game_sounds.gd")
const PATH := "user://test_audio_save.json"
const LOOK_PATH := "user://test_audio_goblin.json"
const TICK := 1.0 / 60.0

var failures := 0


class ScriptErrors extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _why: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			count += 1


var script_errors := ScriptErrors.new()


func _initialize() -> void:
	OS.add_logger(script_errors)
	root.gui_disable_input = true
	root.unfocusable = true
	auto_accept_quit = false
	root.close_requested.connect(func() -> void:
		print("AUDIO RESULT: FAIL (window closed before the tests finished)")
		quit(1))
	_run()


func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func frames(count: int) -> void:
	for i in count:
		await physics_frame
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func sim(w: World, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		w.step(TICK)


func _run() -> void:
	library_loads()
	await gameplay()
	await missing_audio_is_safe()
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(LOOK_PATH)
	check(script_errors.count == 0, "no script errors")
	print("AUDIO RESULT: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)


func library_loads() -> void:
	print("-- Sound library")
	check(Library.NAMES.size() == 11, "library lists eleven sounds")
	var missing: PackedStringArray = []
	for sound_name in Library.NAMES:
		var stream := Library.stream(sound_name)
		if stream == null or stream.get_length() <= 0.05:
			missing.append(sound_name)
	check(missing.is_empty(), "every library clip loads %s" % [missing])
	var sounds := GameSounds.new()
	root.add_child(sounds)
	sounds.set_master_volume(1.4)
	sounds.set_effects_volume(-0.2)
	sounds.set_machine_volume(0.35)
	check(sounds.volume("master") == 1.0 and sounds.volume("effects") == 0.0 and sounds.volume("machines") == 0.35, "volume channels clamp to 0..1")
	sounds.set_volume("master", 0.8)
	check(sounds.volume("master") == 0.8, "set_volume writes the named channel")
	check(sounds.stream_for("not_a_sound") == null, "a missing clip returns nothing")
	check(sounds.play_named("not_a_sound") == false, "a missing clip does not start playback")
	sounds.queue_free()


func gameplay() -> void:
	print("-- In-game sounds")
	var yard: Node3D = load("res://main.tscn").instantiate()
	yard.world.save_path = PATH
	yard.look_path = LOOK_PATH
	root.add_child(yard)
	await frames(20)
	var sounds = yard.sounds
	check(sounds != null and sounds.world == yard.world, "the game scene owns the sound player")

	yard.world.execute({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3)})
	await frames(4)
	check(sounds.heard("placing_part") >= 1, "placing a part plays placing_part")
	var placed: int = sounds.heard("placing_part")
	await frames(8)
	check(sounds.heard("placing_part") == placed, "the same place is not played twice")
	await create_timer(0.8).timeout
	check(not sounds.oneshot_playing(), "a placing one-shot ends after the clip")

	var quarry := Geo.origin("quarry")
	yard.player.position = quarry + Vector3(3, 0.1, 15)
	await frames(20)
	var stone_before: int = int(yard.world.stock().stone)
	yard.world.execute({"c": "dig", "p": quarry + Vector3(3, 0, 13.5), "size": 1.25})
	await frames(4)
	check(int(yard.world.stock().stone) > stone_before and sounds.heard("digging") >= 1, "digging plays digging")
	var dug: int = sounds.heard("digging")
	await frames(30)
	yard.world.execute({"c": "dig", "p": quarry + Vector3(4.2, 0, 13.5), "size": 1.25})
	await frames(4)
	check(sounds.heard("digging") == dug + 1, "a second scoop plays digging again")
	dug = sounds.heard("digging")
	yard.world.execute({"c": "fill", "p": quarry + Vector3(0, 0.5, 12), "size": 1.0})
	await frames(4)
	check(sounds.heard("digging") == dug, "filling a hole does not play the digging sound")
	yard.world.execute({"c": "level", "p": quarry + Vector3(0, 0.5, 12), "size": 1.0})
	await frames(4)
	check(sounds.heard("digging") == dug, "levelling does not play the digging sound")

	yard.player.position = Geo.SPAWNS[0]
	yard.player.set_physics_process(false)
	await frames(10)
	yard.player.velocity = Vector3(3.2, 0, 0)
	for i in 20:
		yard.player._walk_bob += 0.16
		await frames(1)
	check(sounds.heard("footsteps_grass") + sounds.heard("footsteps_stone") + sounds.heard("footsteps_wood") >= 1, "walking plays footsteps")
	var steps: int = sounds.heard("footsteps_grass") + sounds.heard("footsteps_stone") + sounds.heard("footsteps_wood")
	await frames(4)
	check(sounds.heard("footsteps_grass") + sounds.heard("footsteps_stone") + sounds.heard("footsteps_wood") <= steps + 1, "footsteps do not stack on top of themselves")
	for i in 40:
		yard.player._walk_bob += 0.16
		await frames(1)
	var later: int = sounds.heard("footsteps_grass") + sounds.heard("footsteps_stone") + sounds.heard("footsteps_wood")
	check(later > steps, "walking keeps a step cadence instead of one long clip")
	yard.player.velocity = Vector3.ZERO
	yard.player.set_physics_process(true)

	yard.world.execute({"c": "place", "k": "wheel", "p": Vector3(0, 1.5, 4)})
	var wheel: int = yard.world.last_id
	await frames(8)
	check(yard.world.speed(wheel) != 0.0 and sounds.looping(wheel), "a turning waterwheel loops")
	await create_timer(2.7).timeout
	check(sounds.looping(wheel), "the waterwheel loop keeps playing while it turns")
	var blocked_before: int = sounds.heard("blocked_machine")
	yard.world.execute({"c": "power"})
	await frames(8)
	check(yard.world.speed(wheel) == 0.0 and not sounds.looping(wheel), "the waterwheel loop stops when power is off")
	check(sounds.heard("blocked_machine") == blocked_before, "turning power off does not play blocked_machine")
	yard.world.execute({"c": "power"})
	await frames(4)

	var line := Examples.ramp(yard.world)
	yard.player.position = Geo.SPAWNS[1]
	await frames(20)
	var crushed := false
	var smelted := false
	for i in 60 * 40:
		yard.world.step(TICK)
		await physics_frame
		if yard.world.state(line.crusher).status == "crushing" and sounds.looping(line.crusher):
			crushed = true
		if yard.world.state(line.smelter).status == "smelting" and sounds.looping(line.smelter):
			smelted = true
		if crushed and smelted:
			break
	check(crushed, "a working crusher loops")
	check(smelted, "a working furnace loops")
	await create_timer(2.9).timeout
	check(yard.world.speed(line.crusher) == 0.0 or sounds.looping(line.crusher), "the crusher loop keeps playing while it turns")
	check(yard.world.state(line.smelter).status != "smelting" or sounds.looping(line.smelter), "the furnace loop keeps playing while it smelts")
	yard.world.execute({"c": "power"})
	await frames(8)
	check(not sounds.looping(line.crusher), "the crusher loop stops when the machine is inactive")
	# The smelter fire follows smelting, which stops when power stops the crusher feed or the job ends.
	for i in 60 * 20:
		yard.world.step(TICK)
		await physics_frame
		if yard.world.state(line.smelter).status != "smelting":
			break
	await frames(4)
	check(yard.world.state(line.smelter).status != "smelting" and not sounds.looping(line.smelter), "the furnace loop stops when smelting stops")

	yard.world.execute({"c": "power"})
	var bridge := Examples.drawbridge(yard.world)
	yard.player.position = Geo.SPAWNS[0]
	await frames(10)
	yard.world.execute({"c": "toggle", "id": bridge.hinge})
	sim(yard.world, 4)
	yard.world.execute({"c": "place", "k": "beam", "p": Vector3(-1.5, 4.5, -8), "yaw": 90})
	yard.world.execute({"c": "toggle", "id": bridge.hinge})
	var blocked := 0
	for i in 60 * 6:
		yard.world.step(TICK)
		await physics_frame
		blocked = sounds.heard("blocked_machine")
		if str(yard.world.state(bridge.hinge).status).begins_with("jammed") and blocked >= 1:
			break
	check(str(yard.world.state(bridge.hinge).status).begins_with("jammed") and blocked >= 1, "a jammed machine plays blocked_machine")
	var again: int = sounds.heard("blocked_machine")
	for i in 30:
		yard.world.step(TICK)
		await physics_frame
	check(sounds.heard("blocked_machine") == again, "a still-jammed machine does not spam blocked_machine")

	var loops_before: int = sounds.loop_count()
	yard.world.execute({"c": "remove", "ids": [wheel]})
	await frames(6)
	check(not sounds.looping(wheel) and sounds.loop_count() <= loops_before, "removing a machine frees its loop")

	# Two listeners on the same world each keep their own voices; neither doubles a single event.
	var other := GameSounds.new()
	other.world = yard.world
	other.player = yard.player
	root.add_child(other)
	await frames(4)
	var heard_before: int = other.heard("placing_part")
	yard.world.execute({"c": "place", "k": "deck", "p": Vector3(2, 0.075, -3)})
	await frames(4)
	check(other.heard("placing_part") == heard_before + 1, "a second listener plays a remote place once")
	other.queue_free()

	var spoken = yard.voices
	spoken.fall(true)
	check(yard.builder.hud._dialogue_box.visible, "a hard fall shows its line")
	var spoken_at := Time.get_ticks_msec()
	while Time.get_ticks_msec() - spoken_at < 5200:
		await frames(1)
	check(not yard.builder.hud._dialogue_box.visible, "and the line clears itself")

	sounds.play_chop(yard.player.position, true)
	check(sounds.heard("chop") == 1 and sounds.heard("tree_fall") == 1, "a felling blow chops and crashes")

	sounds.music.wait = 0.0
	await frames(4)
	check(sounds.music.playing_name != "", "a music loop starts once the quiet is over")
	sounds.set_volume("music", 0.0)
	await frames(4)
	check(sounds.music.get_node("Loop").volume_db <= -79.0, "the music volume setting silences it")

	var guard: Node = sounds.get_node("Guard")
	paused = true
	var met: int = guard.met
	await process_frame
	await process_frame
	paused = false
	check(guard.met > met, "the sound thread is met every frame, also while the game is paused")

	root.remove_child(yard)
	yard.queue_free()
	await frames(2)
	check(true, "leaving the scene does not crash")


func missing_audio_is_safe() -> void:
	print("-- Missing audio")
	var sounds := GameSounds.new()
	var world := World.new()
	world.save_path = PATH
	sounds.world = world
	root.add_child(sounds)
	await frames(2)
	world.execute({"c": "place", "k": "wheel", "p": Vector3(0, 1.5, 4)})
	sounds.play_named("goblin_grunts")
	sounds.stream_for("also_missing")
	await frames(4)
	check(sounds.stream_for("also_missing") == null, "unknown names stay silent")
	sounds.world = null
	await frames(2)
	check(sounds.loop_count() == 0, "losing the world stops leftover loops")
	sounds.queue_free()
	check(true, "missing audio does not crash gameplay")
