extends Node
## Finds what each part of the picture costs on this computer. Start it with "-- --costs", and with
## --quality=low|medium|high (high if left out) or --windowed if you like. In a few places it switches one
## thing off at a time, holds the view still and compares the graphics card's time with everything on.
## It plays in a sandbox and never saves.

signal finished(report: Dictionary)

const SAVE := "user://goblinworks_benchmark.json"
const NOON := 0.45
const PLACES := [
	{"name": "Yard", "feet": Vector3(0, 0.1, 10), "look": Vector3(0, 1, -8)},
	{"name": "Quarry", "feet": Vector3(200, 0.1, 14), "look": Vector3(200, 8, -14)},
	{"name": "Cliff close", "feet": Vector3(194, 0.1, -6), "look": Vector3(193, 2, -12)},
	{"name": "River", "feet": Vector3(256, 31.7, -232), "look": Vector3(240, 34.5, -238)},
	{"name": "Valley road", "feet": Vector3(130, 0.3, 47), "look": Vector3(128, 1, 38)},
]

var game: Node  # main.gd
var quality := "high"
var windowed := false
var step := ""  # "2/5" when "Run all measurements.bat" runs this as one of several steps.
var _stamp := ""
var settle := 0.5  # Seconds to wait after each switch.
var seconds := 1.2  # Measured for each switch.
var arrive := 4.0  # Let a place load first.
var report: Dictionary = {}

var _label := Label.new()
var _hidden: Array[Node] = []
var _plain: Array[MeshInstance3D] = []
var _roads := 0
var _soft := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality=") and arg.get_slice("=", 1) in ["low", "medium", "high"]:
			quality = arg.get_slice("=", 1)
		elif arg == "--windowed":
			windowed = true
		elif arg.begins_with("--step="):
			step = arg.get_slice("=", 1)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_label.position = Vector2(24, 12)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	layer.add_child(_label)
	process_physics_priority = -10
	_run.call_deferred()


func _physics_process(_delta: float) -> void:
	game.time_of_day = NOON
	game._last_tod = NOON


## Everything that can be left out: a name, then what turns it off. Setting the quality again turns it back on.
func switches() -> Array:
	var light: Node3D = game._daylight
	var env: Environment = light.env
	var vp := get_viewport()
	var hide := func(wanted: Callable) -> void:
		for node: Node in game.find_children("*", "GeometryInstance3D", true, false):
			if node.visible and wanted.call(node):
				node.visible = false
				_hidden.append(node)
	return [
		["Smooth edges (MSAA) off", func() -> void: vp.msaa_3d = Viewport.MSAA_DISABLED],
		["Smooth edges (MSAA) 2x", func() -> void: vp.msaa_3d = Viewport.MSAA_2X],
		["Shade in corners (SSAO)", func() -> void: env.ssao_enabled = false],
		["Bounced light (SSIL)", func() -> void: env.ssil_enabled = false],
		["Reflections (SSR)", func() -> void: env.ssr_enabled = false],
		["Light shafts (volumetric fog)", func() -> void: env.volumetric_fog_enabled = false],
		["Glow", func() -> void: env.glow_enabled = false],
		["Haze", func() -> void: light._mist.visible = false],
		["Sun shadows", func() -> void: light.sun.shadow_enabled = false],
		["Soft-edged sun (0.5 degrees)", func() -> void: light.sun.light_angular_distance = 0.0],
		["Shadow map 8192, finest blur", func() -> void:
			RenderingServer.directional_shadow_atlas_set_size(8192, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)],
		["Shadows only to 80 m", func() -> void: light.sun.directional_shadow_max_distance = 80.0],
		["Grass and stones", func() -> void: hide.call(func(n: Node) -> bool: return n is MultiMeshInstance3D)],
		["Water", func() -> void: hide.call(func(n: Node) -> bool: return n.layers == Water.LAYER)],
		["Cracks with depth", func() -> void: Land.material().set_shader_parameter("crack_deep", 0.0)],
		["Fallen leaves and needles", func() -> void: Land.material().set_shader_parameter("litter_on", false)],
		["Scanned road mud", func() -> void: Land.material().set_shader_parameter("mud_on", false)],
		["Ground edges by height", func() -> void: Land.material().set_shader_parameter("edges_on", false)],
		["Roads in the ground", func() -> void: Land.material().set_shader_parameter("road_count", 0)],
		["Plain grey land", func() -> void: _plain_land()],
		["Everything solid hidden", func() -> void: hide.call(func(n: Node) -> bool: return n != light._mist)],
	]


## Shows what the ground and cliffs cost, by drawing them without their textures.
func _plain_land() -> void:
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.2, 0.2, 0.2)
	for node: MeshInstance3D in game.find_children("*", "MeshInstance3D", true, false):
		if node.mesh != null and node.mesh.get_surface_count() > 0 and node.material_override == null:
			var look := node.mesh.surface_get_material(0) as ShaderMaterial
			if look != null and look.shader == Land.material().shader:
				node.material_override = grey
				_plain.append(node)


func _everything_on() -> void:
	var light: Node3D = game._daylight
	light.set_quality(quality)
	light.env.glow_enabled = true
	light._mist.visible = true
	light.sun.shadow_enabled = true
	light.sun.light_angular_distance = _soft
	Land.material().set_shader_parameter("road_count", _roads)
	for node in _hidden:
		if is_instance_valid(node):
			node.visible = true
	_hidden.clear()
	for node in _plain:
		if is_instance_valid(node):
			node.material_override = null
	_plain.clear()
	var vp := get_viewport()
	vp.msaa_3d = {"low": Viewport.MSAA_DISABLED, "medium": Viewport.MSAA_2X, "high": Viewport.MSAA_4X}[quality]
	vp.scaling_3d_scale = 0.75 if quality == "low" else 1.0


func _run() -> void:
	game.look_path = "user://benchmark_goblin.json"
	game.start_sandbox_game()
	game.world.save_path = SAVE
	game.player.set_physics_process(false)
	game.player.set_process_unhandled_input(false)
	game.builder.set_process_unhandled_input(false)
	game.builder.hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if windowed else DisplayServer.WINDOW_MODE_FULLSCREEN)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_roads = Land.material().get_shader_parameter("road_count")
	_soft = game._daylight.sun.light_angular_distance
	var places: Array = []
	var began := Time.get_ticks_msec()
	var total := PLACES.size() * switches().size()
	var done := 0
	var said := "%sLighting costs on %s quality. The same places and switches are timed again at each quality." % [
		"" if step == "" else "Step %s. " % step.replace("/", " of "), quality.to_upper()]
	for place: Dictionary in PLACES:
		var where := "Place %d of %d: %s" % [places.size() + 1, PLACES.size(), place.name]
		_everything_on()
		var player: CharacterBody3D = game.player
		player.position = place.feet
		player.velocity = Vector3.ZERO
		var way: Vector3 = place.look - (place.feet + Vector3.UP * player.STAND_EYE)
		player.rotation.y = atan2(-way.x, -way.z)
		player.camera.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())
		_label.text = "%s\n%s, loading. Esc stops." % [said, where]
		await get_tree().create_timer(arrive).timeout
		var rows: Array = []
		var full := await _time()
		var on := full
		var items := switches()
		for i in items.size():
			var item: Array = items[i]
			var left := ""
			if done > 0:
				left = " About %d min left in this step." % ceili((Time.get_ticks_msec() - began) / 60000.0 * (total - done) / done)
			_label.text = "%s\n%s, switch %d of %d (%s off).%s Esc stops." % [said, where, i + 1, items.size(), item[0], left]
			item[1].call()
			var without := await _time()
			_everything_on()
			# The card warms up and slows down, so compare with the time just before and just after.
			var after := await _time()
			rows.append({"part": item[0], "ms": (on + after) / 2.0 - without})
			on = after
			done += 1
		places.append({"place": place.name, "gpu_ms": full, "parts": rows})
		report = {"graphics_card": RenderingServer.get_video_adapter_name(), "quality": quality,
			"resolution": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y], "places": places}
		_save()  # After every place, so that stopping early keeps what is done.
	finished.emit(report)
	if get_tree().current_scene == game:
		get_tree().quit(0)


## The graphics card's average time for a frame, in milliseconds.
func _time() -> float:
	await get_tree().create_timer(settle).timeout
	var vp := get_viewport().get_viewport_rid()
	var total := 0.0
	var frames := 0
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end or frames == 0:
		await get_tree().process_frame
		total += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		frames += 1
	return total / frames


static func text_of(data: Dictionary) -> String:
	var lines := PackedStringArray(["What each part costs the graphics card, in ms a frame",
		"%s, %s, %s quality" % [data.graphics_card, data.resolution, data.quality], ""])
	var head := "%-32s" % "Everything on"
	var names := "%-32s" % ""
	for place: Dictionary in data.places:
		names += "%13s" % place.place
		head += "%13.2f" % place.gpu_ms
	lines.append_array([names, head, ""])
	for i in data.places[0].parts.size():
		var line := "%-32s" % data.places[0].parts[i].part
		for place: Dictionary in data.places:
			line += "%13.2f" % place.parts[i].ms
		lines.append(line)
	return "\n".join(lines) + "\n"


func _save() -> void:
	var text := text_of(report)
	if _stamp == "":
		_stamp = Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var folders := [ProjectSettings.globalize_path("user://benchmark-results")]
	if OS.has_feature("template"):
		folders.push_front(OS.get_executable_path().get_base_dir().path_join("benchmark-results"))
	for folder: String in folders:
		DirAccess.make_dir_recursive_absolute(folder)
		var file := FileAccess.open(folder.path_join("costs_%s_%s.txt" % [quality, _stamp]), FileAccess.WRITE)
		if file != null:
			file.store_string(text)
			print(text, "Saved to ", folder)
			return


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().quit(1)  # Stops "Run all measurements.bat" too.
