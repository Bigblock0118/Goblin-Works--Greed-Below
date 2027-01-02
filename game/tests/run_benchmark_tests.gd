extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://tests/run_benchmark_tests.gd
## Runs the whole benchmark quickly. The frame times mean nothing here; that it gets through every
## place and writes a report is what is checked.

const Benchmark := preload("res://benchmark.gd")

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
	_run()


func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func _run() -> void:
	# A hundred frames at 100 fps with one of 100 ms.
	var frames := PackedFloat32Array()
	frames.resize(99)
	frames.fill(10.0)
	frames.append(100.0)
	var s: Dictionary = Benchmark.summary(frames)
	check(absf(s.avg_fps - 100000.0 / 1090.0) < 0.01 and absf(s.low1_fps - 10.0) < 0.01 and absf(s.slow_percent - 1.0) < 0.01, "one slow frame shows in the slowest 1%, not in the average")

	var frame := {"ms": 120.0, "physics_ms": 4.0, "scripts_ms": 2.0, "drawing_ms": 110.0, "other_ms": 4.0, "shaders": {"surface": 3}, "pictures_kb": 0, "nodes": 1, "added": {"CPUParticles3D": 1}}
	var said := Benchmark.Watch.text_of(frame)
	check("110 of it drawing" in said and "3 shaders" in said and "CPUParticles3D" in said, "a long frame is explained:%s" % said)

	frame.merge({"drawing_ms": 20.0, "other_ms": 94.0, "after": {"physics_ms": 80.0, "scripts_ms": 9.0, "drawing_ms": 5.0}}, true)
	check("mostly collisions" in Benchmark.Watch.text_of(frame), "and so is one that the game's own code had no part in")

	var saves := ["user://goblinworks.json", "user://goblinworks_sandbox.json", "user://settings.cfg"]
	var before := saves.map(func(path: String) -> String: return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "")
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	var benchmark := Benchmark.new()
	benchmark.game = game
	benchmark.seconds = 0.2
	benchmark.settle = 0.1
	game.add_child(benchmark)
	var report: Dictionary = await benchmark.finished
	check(report.results.size() == Benchmark.PLACES.size(), "every place is measured (%d)" % report.results.size())
	benchmark._build_belts("mixed")
	var goods: Array = []
	for id: int in game.world.ids():
		if game.world.part(id).k == "slat_belt":
			goods.append_array(Array(game.world.loads(id)))
	var kinds := {}
	for cargo: int in goods:
		kinds[cargo] = true
	check(goods.size() == Benchmark.BELT_ROWS * Benchmark.BELT_PARTS * Benchmark.BELT_LOAD and kinds.size() == Benchmark.Cargo.MODELS.size(), "the long belts are packed with every good (%d, %d kinds)" % [goods.size(), kinds.size()])
	benchmark._build_factory()
	check(game.world.data.parts.size() > 100, "the busy factory can be built (%d parts)" % game.world.data.parts.size())
	check(game.creatures.den.beasts.size() >= 3, "the creatures came")
	check(saves.map(func(path: String) -> String: return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "") == before, "the player's saves and settings are left alone")
	check(Benchmark.text_of(report).contains("Weakest place"), "the report names the weakest place")
	check(report.results.all(func(r: Dictionary) -> bool: return r.has("long_frames")), "and what happened in the long frames")
	check(game.warm_up.is_done() and game.warm_up.get_node_or_null("delver") != null and not game.warm_up.visible, "the examples of what comes later are shown, then hidden")
	var puffs: Array = game.warm_up.find_children("*", "CPUParticles3D", true, false)
	check(puffs.size() >= 8 and puffs.all(func(puff: CPUParticles3D) -> bool: return puff.local_coords), "and their puffs stay as small as they are")
	await process_frame
	benchmark.queue_free()
	var costs := preload("res://light_costs.gd").new()
	costs.game = game
	costs.settle = 0.0
	costs.seconds = 0.0
	costs.arrive = 0.1
	game.add_child(costs)
	var parts: Dictionary = await costs.finished
	check(parts.places.size() == costs.SHORT_PLACES.size() and parts.places[0].parts.size() == costs.SHORT_SWITCHES.size(), "the short cost run times each of its places and switches (%d, %d)" % [parts.places.size(), parts.places[0].parts.size()])
	check(game._daylight.sun.shadow_enabled and game._daylight._mist.visible, "everything is switched back on")
	await process_frame  # The report is sent from inside the benchmark, which this frees.
	root.remove_child(game)
	game.queue_free()
	await process_frame
	var second: Node3D = load("res://main.tscn").instantiate()
	root.add_child(second)
	var album := Benchmark.new()
	album.game = second
	album.pictures_only = true
	album.settle = 0.1
	second.add_child(album)
	var pictures: Dictionary = await album.finished
	check(pictures.results.is_empty() and album.views().size() == Benchmark.PLACES.size() + Benchmark.CLOSE_UPS.size(), "the picture run visits every place and close-up and times nothing")
	await _arrive(second)
	check(script_errors.count == 0, "no script errors (%d)" % script_errors.count)
	print("RESULT: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


## Walking into the marsh's half of the road builds the marsh bit by bit. Being put in it doesn't.
func _arrive(game: Node3D) -> void:
	var view: Node3D = game.view
	game.player.set_physics_process(false)
	game.player.position = game.Geo.SPAWNS[3]
	await physics_frame
	await physics_frame
	var all: int = view._scenery.get_child_count()
	check(view.site == "marsh" and all > 10 and view._steps.is_empty(), "a player put in the marsh finds all of it (%d)" % all)
	game.player.position = game.Geo.SPAWNS[1]
	await physics_frame
	await physics_frame
	game.player.position = Vector3(197, -7.3, 123.5)
	await physics_frame
	await physics_frame
	check(view.site == "marsh" and view._scenery.get_child_count() < all, "one who walks there finds it still being built, far off")
	for i in 90:  # A few pieces a tick, and the last two places have hundreds.
		await physics_frame
	check(view._scenery.get_child_count() == all and view._gone.is_empty(), "and a moment later it is all there, and the last place is gone (%d of %d, %d left)" % [view._scenery.get_child_count(), all, view._gone.size()])
