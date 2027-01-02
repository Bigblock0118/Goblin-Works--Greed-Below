extends Node
## Times the game on this computer. Start it with "-- --benchmark": it visits the heavy places by
## itself, measures every frame and writes a report, with a picture of each place as this computer
## draws it. It plays in a sandbox and never saves, so the player's saves and settings stay as they were.
##
## More flags: --seconds=<per place>, --quality=low|medium|high (high if left out), --windowed,
## --only=<places, with commas between>, and --pictures, which times nothing: it takes a picture of
## each place and of the things close up.

signal finished(report: Dictionary)

const Geo := preload("res://geo.gd")
const Examples := preload("res://examples.gd")
const Creatures := preload("res://creatures/creatures.gd")
const Watch := preload("res://benchmark_watch.gd")
const LightCosts := preload("res://light_costs.gd")

const SAVE := "user://goblinworks_benchmark.json"
const BUILD_INFO := "res://build_info.json"  # Written when a playtest copy is made.
const NOON := 0.45
const TARGET_FPS := 60.0
const SLOW_LOAD := 1000.0  # Milliseconds.
const LONGEST := 8  # Long frames of each place that the report explains.

const Cargo := preload("res://cargo.gd")
const BELT_ROWS := 4
const BELT_PARTS := 15  # Loaded slat belts in a row. One more at the end takes what they feed on.
const BELT_LOAD := 4  # Goods on each.
const IRON_INGOT := 2
const BELT_VIEW := [Vector3(201, 0.4, 38), Vector3(201, -2, 22)]

## Where each measurement looks from: the player's feet and what they look at, moved through in turn.
const PLACES := [
	{"name": "Yard", "path": [[Vector3(0, 0.1, 10), Vector3(0, 1, -8)], [Vector3(8, 0.1, 4), Vector3(-8, 1, -6)], [Vector3(-8, 0.1, -2), Vector3(14, 2, 2)]]},
	{"name": "Quarry", "path": [[Vector3(200, 0.1, 14), Vector3(200, 8, -14)], [Vector3(208, 0.1, 4), Vector3(176, 2, -8)], [Vector3(192, 0.1, 2), Vector3(224, 6, 20)]]},
	{"name": "Road to the marsh", "time": 2.0, "path": [[Vector3(200, 0.1, 12), Vector3(205, 1, 50)], [Vector3(205, 0, 50), Vector3(198, -6, 120)], [Vector3(198, -7, 120), Vector3(178, -13, 196)], [Vector3(178, -14.5, 194), Vector3(168, -12, 231)], [Vector3(168, -13.4, 231), Vector3(160, -12, 248)]]},
	{"name": "Marsh", "spot": "marsh"},
	{"name": "Grove", "spot": "grove"},
	{"name": "Mountain", "spot": "mountain"},
	{"name": "Cavern", "spot": "cavern"},
	{"name": "Gorge and water", "path": [[Vector3(392, 18.2, -152), Vector3(412, 2, -175)], [Vector3(392, 18.2, -152), Vector3(420, 14, -152)], [Vector3(392, 18.2, -152), Vector3(412, 2, -125)]]},
	{"name": "Workshop", "spot": "workshop"},
	{"name": "Busy quarry", "build": "factory", "path": [[Vector3(200, 0.1, 18), Vector3(196, 6, -10)], [Vector3(208, 0.1, 6), Vector3(196, 4, -9)], [Vector3(192, 0.1, 8), Vector3(206, 1, 30)]]},
	{"name": "Busy yard", "path": [[Vector3(4, 0.1, 12), Vector3(6, 3, 0)], [Vector3(-2, 0.1, 6), Vector3(-6, 2, -8)]]},
	# The wider valley. "hide" leaves one thing out of the picture, to show what it costs.
	{"name": "Forest", "path": [[Vector3(-236, 5.1, 4), Vector3(-270, 9, -50)], [Vector3(-236, 5.1, 4), Vector3(-270, 9, -50)]]},
	{"name": "Forest without trees", "hide": "_forest", "path": [[Vector3(-236, 5.1, 4), Vector3(-270, 9, -50)], [Vector3(-236, 5.1, 4), Vector3(-270, 9, -50)]]},
	{"name": "River crossing", "path": [[Vector3(-98, 2.1, 36), Vector3(-160, 3, 14)], [Vector3(-98, 2.1, 36), Vector3(-160, 3, 14)]]},
	{"name": "Boulder field", "path": [[Vector3(304, 36.6, -472), Vector3(293, 39, -500)], [Vector3(304, 36.6, -472), Vector3(293, 39, -500)]]},
	{"name": "Creature fight", "build": "creatures", "path": [[Vector3(396.5, -8.8, 4), Vector3(392, -8.5, -1)], [Vector3(394, -8.8, 3.5), Vector3(396, -8.5, -3)]]},
	# The same packed belts three times: the gaps between them are the cost of the goods and of mixing
	# them. These come last, since building them clears away everything built above.
	{"name": "Belts, mixed goods", "build": "belts", "goods": "mixed", "path": [BELT_VIEW, BELT_VIEW]},
	{"name": "Belts, iron only", "build": "belts", "goods": "iron", "path": [BELT_VIEW, BELT_VIEW]},
	{"name": "Belts, empty", "build": "belts", "goods": "none", "path": [BELT_VIEW, BELT_VIEW]},
]

## Extra views for --pictures: ground, rock and trees from where a player stands, and the light early
## and late in the day. Each is the feet and what they look at.
const CLOSE_UPS := [
	{"name": "Quarry west cliff", "at": [Vector3(186, 0.1, 2), Vector3(172, 3, 0)]},
	{"name": "Quarry north cliff close", "at": [Vector3(194, 0.1, -6), Vector3(193, 2, -12)]},
	{"name": "Quarry ground close", "at": [Vector3(200, 0.1, 6), Vector3(200.6, 0, 4.4)]},
	{"name": "Yard grass close", "at": [Vector3(0, 0.1, 6), Vector3(0.6, 0, 4.4)]},
	{"name": "Oak", "at": [Vector3(190, 0.1, 18), Vector3(184.5, 2.5, 18)]},
	{"name": "Oak bark close", "at": [Vector3(186.2, 0.1, 18.6), Vector3(184.5, 1.2, 18)]},
	{"name": "Pines", "at": [Vector3(-10, 0.1, -9), Vector3(-15.5, 3, -14.5)]},
	{"name": "Coldrush above the ford", "at": [Vector3(268, 28.1, -206), Vector3(222, 42, -262)]},
	{"name": "Waterfall into the gorge", "at": [Vector3(540, 11.7, -36), Vector3(570, -4, -94)]},
	{"name": "Far crag woods", "at": [Vector3(700, 26.1, -215), Vector3(735, 40, -260)]},
	{"name": "Cavern rock close", "at": [Vector3(360, -45.7, 88), Vector3(356, -44.5, 84)]},
	{"name": "Quarry early", "time_of_day": 0.28, "at": [Vector3(200, 0.1, 14), Vector3(192, 5, -12)]},
	{"name": "Quarry late", "time_of_day": 0.74, "at": [Vector3(200, 0.1, 14), Vector3(192, 5, -12)]},
]

var game: Node  # main.gd
var pictures_only := false
var quit_when_done := false  # For running one thing after another.
var step := ""  # "2/5" when "Run all measurements.bat" runs this as one of several steps.
var _stamp := ""
var _began := 0
var seconds := 15.0  # Measured in each place.
var settle := 3.0  # Let a place load before measuring it.
var quality := "high"
var windowed := false
var only := ""
var _watch := Watch.new()
var results: Array[Dictionary] = []
var report: Dictionary = {}

var _place := -1
var _clock := 0.0
var _last_usec := 0
var _frames := PackedFloat32Array()
var _long: Array[Dictionary] = []  # What happened in the frames that missed the target.
var _draws := 0.0
var _gpu := 0.0
var _cpu := 0.0
var _load_ms := 0.0
var _load: Dictionary = {}  # What happened in the longest frame while it loaded.
var _hidden: Node3D
var _bare: Dictionary = {}  # The world before the benchmark built anything in it.
var _label := Label.new()
var _backdrop := ColorRect.new()
var _done := false
var _folder := ""
var _pictures: Dictionary = {}  # File name -> Image, written out at the end so as not to disturb the timing.


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = maxf(0.1, float(arg.get_slice("=", 1)))
			settle = minf(settle, seconds)
		elif arg.begins_with("--quality=") and arg.get_slice("=", 1) in ["low", "medium", "high"]:
			quality = arg.get_slice("=", 1)
		elif arg.begins_with("--only="):
			only = arg.get_slice("=", 1)
		elif arg == "--windowed":
			windowed = true
		elif arg.begins_with("--step="):
			step = arg.get_slice("=", 1)
		elif arg == "--quit":
			quit_when_done = true
		elif arg == "--pictures":
			pictures_only = true
	process_physics_priority = -10  # Before the game reads the time of day.
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_backdrop.color = Color(0.05, 0.04, 0.03, 0.88)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.visible = false
	layer.add_child(_backdrop)
	_label.position = Vector2(24, 12)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	layer.add_child(_label)
	add_child(_watch)
	_start.call_deferred()


## The places to visit, in order.
func views() -> Array:
	if not pictures_only:
		return PLACES
	var out: Array = PLACES.duplicate()
	for view: Dictionary in CLOSE_UPS:
		var stand: Array = view.at
		out.append(view.merged({"path": [stand, stand]}))
	return out


func _start() -> void:
	game.look_path = "user://benchmark_goblin.json"  # The player's own goblin stays as it is.
	game.start_sandbox_game()
	game.world.save_path = SAVE
	_bare = game.world.data.duplicate(true)
	game.player.set_physics_process(false)
	game.player.set_process_unhandled_input(false)
	game.builder.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if windowed else DisplayServer.WINDOW_MODE_FULLSCREEN)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport()
	vp.msaa_3d = {"low": Viewport.MSAA_DISABLED, "medium": Viewport.MSAA_2X, "high": Viewport.MSAA_4X}[quality]
	vp.scaling_3d_scale = 0.75 if quality == "low" else 1.0
	game._daylight.set_quality(quality)  # Its effects too, not only how sharp the edges are.
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	game.warm_up.again()
	_began = Time.get_ticks_msec()
	_next_place()


func _next_place() -> void:
	_place += 1
	if _place >= views().size():
		_finish()
		return
	var place: Dictionary = views()[_place]
	if only != "" and not place.name in only.split(","):
		_next_place()
		return
	if _hidden != null:
		_hidden.visible = true
	_hidden = game.view.get(str(place.get("hide", ""))) as Node3D
	match str(place.get("build", "")):
		"factory": _build_factory()
		"creatures": _build_creatures()
		"belts": _build_belts(str(place.goods))
	_clock = 0.0
	_last_usec = 0
	_frames.clear()
	_long.clear()
	_draws = 0.0
	_gpu = 0.0
	_cpu = 0.0
	_load_ms = 0.0
	_load = {}
	_move(0.0)


## The starter designs in the yard and the quarry, all running at once.
func _build_factory() -> void:
	var w: RefCounted = game.world
	Examples.drawbridge(w)
	Examples.gearbox(w)
	Examples.lift(w)
	Examples.railway(w)


## Rows of slat belts on the quarry floor, each feeding the next. Nothing turns them, so the goods
## stay put and every one is drawn in every frame.
func _build_belts(goods: String) -> void:
	var w: RefCounted = game.world
	w.restore(_bare.duplicate(true))
	var rows: Array = []
	for row in BELT_ROWS:
		var ids: Array[int] = []
		for i in BELT_PARTS + 1:
			var at := Geo.origin("quarry") + Vector3(-15.0 + i * 2.0, 0.0, 17.0 + row * 3.5)
			at.y = w.land_top(at.x, at.z) + 0.2
			var problem: String = w.execute({"c": "place", "k": "slat_belt", "p": at, "len": 2.0})
			if problem == "":
				ids.append(w.get_last_id())
			else:
				push_warning("Benchmark could not place a belt: " + problem)
		for i in ids.size() - 1:
			if w.part(ids[i]).to != ids[i + 1]:
				w.execute({"c": "link", "from": ids[i], "to": ids[i + 1]})
		rows.append(ids)
	if goods == "none":
		return
	var data: Dictionary = w.data.duplicate(true)
	var kinds: Array = Cargo.MODELS.keys()
	var count := 0
	for ids: Array[int] in rows:
		for id: int in ids.slice(0, BELT_PARTS):
			var line: Array = []
			for i in BELT_LOAD:
				line.append(kinds[count % kinds.size()] if goods == "mixed" else IRON_INGOT)
				count += 1
			var key: Variant = str(id) if data.state.has(str(id)) else id
			data.state[key].merge({"cargo": line[0], "line": line, "belt": [0.25, 0.75, 1.25, 1.75]}, true)
	if not w.restore(data):
		push_warning("Benchmark could not load its belts")


func _build_creatures() -> void:
	game.creatures.build_practice()
	var room := Geo.origin("grove") + Creatures.PRACTICE_ROOM
	var at := Vector3(-2.0, 0.4, 0.0)
	for kind: String in ["grub", "stalker", "delver"]:
		game.creatures.den.put_beast(kind, room + at)
		at += Vector3(2.0, 0.0, -1.0)


## Puts the player a share of the way (0 to 1) along this place's path.
func _move(share: float) -> void:
	var place: Dictionary = views()[_place]
	var feet: Vector3
	var target: Vector3
	if place.has("spot"):
		var index := Geo.SITES.find(place.spot)
		feet = Geo.SPAWNS[index]
		var angle := share * TAU  # One full turn on the spot.
		target = feet + Vector3(sin(angle) * 10.0, 1.6, -cos(angle) * 10.0)
	else:
		var path: Array = place.path
		var along := clampf(share, 0.0, 1.0) * (path.size() - 1)
		var from := mini(int(along), path.size() - 2)
		var part := along - from
		feet = (path[from][0] as Vector3).lerp(path[from + 1][0], part)
		target = (path[from][1] as Vector3).lerp(path[from + 1][1], part)
	var player: CharacterBody3D = game.player
	player.position = feet
	player.velocity = Vector3.ZERO
	var way: Vector3 = target - (feet + Vector3.UP * player.STAND_EYE)
	player.rotation.y = atan2(-way.x, -way.z)
	player.camera.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())


func _physics_process(_delta: float) -> void:
	if not _done and _place >= 0:
		var light: float = views()[_place].get("time_of_day", NOON) if _place < views().size() else NOON
		game.time_of_day = light  # The same light every time.
		Weather.clock = 0.0
		game._last_tod = light


func _process(_delta: float) -> void:
	if _done or _place < 0:
		return
	var now := Time.get_ticks_usec()
	var ms := 0.0 if _last_usec == 0 else (now - _last_usec) / 1000.0
	_last_usec = now
	var what := _watch.take(ms)
	var place: Dictionary = views()[_place]
	var length: float = seconds * float(place.get("time", 1.0))
	_clock += minf(ms, 100.0) / 1000.0  # A long stall mustn't skip past what comes after it.
	_label.text = "%s%s, place %d of %d: %s. %s left. Leave the mouse and keyboard alone. Esc stops." % [
		"" if step == "" else "Step %s. " % step.replace("/", " of "), "Pictures" if pictures_only else "Benchmark",
		_place + 1, views().size(), place.name, LightCosts.about(_time_left())]
	if pictures_only:
		game.builder.hud.visible = false
		_label.visible = _clock < settle - 0.5  # Out of the way before the picture.
	if not game.warm_up.is_done():
		_clock = minf(_clock, settle - 0.1)
	if _hidden != null:
		_hidden.visible = false
	if _clock < settle:
		if ms > _load_ms:
			_load_ms = ms
			_load = what
		_move(0.0)
		return
	var picture := "%02d_%s.png" % [_place + 1, str(place.name).to_lower().replace(" ", "_")]
	if not _pictures.has(picture) and DisplayServer.get_name() != "headless":
		_pictures[picture] = get_viewport().get_texture().get_image()
		if pictures_only:
			_write_pictures()  # Nothing is being timed, so keep each one as it is taken.
		_last_usec = 0  # Taking it stalls the graphics card, which is not the game's doing.
		return
	if pictures_only:
		_next_place()
		return
	if ms > 0.0:
		if ms > 1000.0 / TARGET_FPS:
			what["at"] = _clock - settle
			_long.append(what)
		var vp := get_viewport().get_viewport_rid()
		_frames.append(ms)
		_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	_move((_clock - settle) / length)
	if _clock >= settle + length and not _frames.is_empty():
		var result := summary(_frames)
		result.merge({"place": place.name, "load_ms": _load_ms, "draw_calls": _draws / _frames.size(),
			"gpu_ms": _gpu / _frames.size(), "render_cpu_ms": _cpu / _frames.size(), "long_frames": worst_of(_long), "longest_load": _load})
		results.append(result)
		# Kept after every place, so that stopping early loses nothing. The stall is not timed.
		report = {"computer": _computer(), "results": results}
		_write(text_of(report))
		_write_pictures()
		_next_place()


## Seconds still to go: what is planned, scaled by how long the places so far really took.
func _time_left() -> float:
	var passed := 0.0
	var left := 0.0
	var all := views()
	for i in all.size():
		if only != "" and not all[i].name in only.split(","):
			continue
		var takes := settle + (0.0 if pictures_only else seconds * float(all[i].get("time", 1.0)))
		if i < _place:
			passed += takes
		else:
			left += takes
	if passed <= 0.0:
		return left
	return left * (Time.get_ticks_msec() - _began) / 1000.0 / passed


## The longest few, longest first.
static func worst_of(frames: Array[Dictionary]) -> Array[Dictionary]:
	var out := frames.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ms > b.ms)
	return out.slice(0, LONGEST)


## Frame times in milliseconds to the numbers in the report. The "low" figures are the frame rate of
## the slowest 1% and 0.1% of frames, which is what stutter feels like.
static func summary(frames: PackedFloat32Array) -> Dictionary:
	var sorted := frames.duplicate()
	sorted.sort()
	sorted.reverse()
	var total := 0.0
	var slow := 0
	for ms in sorted:
		total += ms
		if ms > 1000.0 / TARGET_FPS:
			slow += 1
	var low := func(share: float) -> float:
		var count := maxi(1, int(ceil(sorted.size() * share)))
		var sum := 0.0
		for i in count:
			sum += sorted[i]
		return 1000.0 / (sum / count)
	return {"frames": sorted.size(), "avg_fps": 1000.0 * sorted.size() / total, "low1_fps": low.call(0.01),
		"low01_fps": low.call(0.001), "worst_ms": sorted[0], "slow_percent": 100.0 * slow / sorted.size()}


func _computer() -> Dictionary:
	var build := "development copy"
	if FileAccess.file_exists(BUILD_INFO):
		var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUILD_INFO))
		if info is Dictionary:
			build = str(info.get("version", build))
	var window := DisplayServer.window_get_size()
	return {"game_version": build, "date": Time.get_datetime_string_from_system(false, true),
		"graphics_card": RenderingServer.get_video_adapter_name(), "graphics_api": RenderingServer.get_video_adapter_api_version(),
		"renderer": RenderingServer.get_current_rendering_method(), "processor": OS.get_processor_name(),
		"threads": OS.get_processor_count(), "memory_gb": snappedf(OS.get_memory_info().physical / 1073741824.0, 0.1),
		"system": "%s %s" % [OS.get_name(), OS.get_version()], "resolution": "%dx%d" % [window.x, window.y],
		"quality": quality, "engine": Engine.get_version_info().string}


static func text_of(data: Dictionary) -> String:
	var c: Dictionary = data.computer
	var lines := PackedStringArray([
		"Goblinworks benchmark, %s" % c.date,
		"Game %s, Godot %s" % [c.game_version, c.engine],
		"%s, %s threads, %s GB memory, %s" % [c.processor, c.threads, c.memory_gb, c.system],
		"%s (%s), %s renderer" % [c.graphics_card, c.graphics_api, c.renderer],
		"%s, %s quality, V-Sync off" % [c.resolution, c.quality],
		"",
		"Place                 Average   Slowest 1%   Worst frame   Over 16.7 ms   Loading",
	])
	var worst: Dictionary = {}
	for r: Dictionary in data.results:
		lines.append("%-20s %5.0f fps    %5.0f fps     %6.0f ms        %5.1f %%   %5.0f ms" % [r.place, r.avg_fps, r.low1_fps, r.worst_ms, r.slow_percent, r.load_ms])
		if worst.is_empty() or r.low1_fps < worst.low1_fps:
			worst = r
	if not worst.is_empty():
		var verdict := "Every place held 60 fps, slow frames included."
		var below: Array = data.results.filter(func(r: Dictionary) -> bool: return r.avg_fps < TARGET_FPS)
		var stutter: Array = data.results.filter(func(r: Dictionary) -> bool: return r.avg_fps >= TARGET_FPS and r.low1_fps < TARGET_FPS)
		var names := func(list: Array) -> String:
			return ", ".join(list.map(func(r: Dictionary) -> String: return r.place))
		if not below.is_empty():
			verdict = "Below 60 fps on average: %s." % names.call(below)
			if not stutter.is_empty():
				verdict += " Stutters under 60 fps: %s." % names.call(stutter)
		elif not stutter.is_empty():
			verdict = "60 fps on average everywhere, but with stutters under it: %s." % names.call(stutter)
		lines.append_array(["", verdict, "Weakest place: %s." % worst.place])
	var long := PackedStringArray()
	for r: Dictionary in data.results:
		for frame: Dictionary in r.get("long_frames", []).slice(0, 3):
			long.append("%-20s %5.1f s in: %s" % [r.place, frame.at, Watch.text_of(frame)])
	if not long.is_empty():
		lines.append_array(["", "The longest frames over %.1f ms, and what took the time:" % (1000.0 / TARGET_FPS)])
		lines.append_array(long)
	for r: Dictionary in data.results:
		if r.load_ms > SLOW_LOAD:
			lines.append_array(["", "Slow to load: %s,%s" % [r.place, Watch.text_of(r.longest_load)],
				"The first start of a new copy is slow, because the graphics card prepares everything once."])
	return "\n".join(lines) + "\n"


func _finish() -> void:
	_done = true
	report = {"computer": _computer(), "results": results}
	var text := "Pictures taken on %s.\n" % report.computer.graphics_card if pictures_only else text_of(report)
	_label.visible = true
	_write(text)
	_write_pictures()
	print(text)
	print("Saved to %s" % _folder)
	_backdrop.visible = true
	_label.add_theme_font_override("font", _fixed_width())
	_label.size.x = get_viewport().get_visible_rect().size.x - 2.0 * _label.position.x
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.text = "%s\nSaved to %s\n\nPress Enter to open that folder and close, or Esc to just close." % [text, _folder]
	finished.emit(report)
	if (quit_when_done or DisplayServer.get_name() == "headless") and get_tree().current_scene == game:
		get_tree().quit(0)


## Writes the report, under the same name each time it is called in one run.
func _write(text: String) -> void:
	if _stamp == "":
		_stamp = str(report.computer.date).replace(":", "-").replace(" ", "_")
		_folder = OS.get_executable_path().get_base_dir().path_join("benchmark-results") if OS.has_feature("template") \
			else ProjectSettings.globalize_path("user://benchmark-results")
	if not _save(_folder, _stamp, text):
		_folder = ProjectSettings.globalize_path("user://benchmark-results")  # The game's own folder is read-only.
		_save(_folder, _stamp, text)


## Writes the pictures taken so far, and lets go of them. The names stay, so none is taken twice.
func _write_pictures() -> void:
	if _stamp == "":
		if report.is_empty():
			report = {"computer": _computer(), "results": results}
		_write("Pictures taken on %s.\n" % report.computer.graphics_card)
	var album := _folder.path_join("pictures_" + _stamp)
	for file: String in _pictures:
		if _pictures[file] != null:
			DirAccess.make_dir_recursive_absolute(album)
			(_pictures[file] as Image).save_png(album.path_join(file))
			_pictures[file] = null


func _save(folder: String, stamp: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	var kind := "pictures" if pictures_only else "benchmark"
	var file := FileAccess.open(folder.path_join("%s_%s.txt" % [kind, stamp]), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	var json := FileAccess.open(folder.path_join("%s_%s.json" % [kind, stamp]), FileAccess.WRITE)
	if json != null:
		json.store_string(JSON.stringify(report, "\t"))
	return true


func _fixed_width() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"])
	return font


## Nothing the player presses reaches the game while it is being measured.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	get_viewport().set_input_as_handled()
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if _done and key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		OS.shell_open(_folder)
		get_tree().quit(0)
	elif key.keycode == KEY_ESCAPE:
		get_tree().quit(0 if _done else 1)
