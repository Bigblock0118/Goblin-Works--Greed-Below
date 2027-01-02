extends Node3D
## Connects the world state to the view, the player's tools and co-op.
## Start co-op with "-- --host" or "-- --join=<address>".

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Examples := preload("res://examples.gd")
const View := preload("res://view.gd")
const Builder := preload("res://builder.gd")
const Player := preload("res://player.gd")
const Net := preload("res://net.gd")
const GameSounds := preload("res://audio/game_sounds.gd")
const Voices := preload("res://audio/voices.gd")
const SettingsManager := preload("res://menus/settings_manager.gd")
const PauseMenu := preload("res://menus/pause_menu.gd")

var world := World.new()
var player := Player.new()
var view := View.new()
var builder := Builder.new()
var net := Net.new()
var sounds := GameSounds.new()
var voices := Voices.new()
var settings_manager := SettingsManager.new()
var pause_menu := PauseMenu.new()
var _last_iron := -1
var _last_raw_ore := 0
var _was_jammed := false
var _skip_next_ingot_bark := false
var _jam_checked_rev := -1
var _jam_check_wait := 0.0
var look_path := GoblinLook.SAVE
var _avatars: Dictionary = {}
var _looks: Dictionary = {}
var _creator: GoblinCreator


func _ready() -> void:
	Art.light(self)
	player.position = Geo.SPAWNS[0]
	add_child(player)
	sounds.name = "Sounds"
	sounds.world = world
	sounds.player = player
	add_child(sounds)
	view.world = world
	view.player = player
	view.builder = builder
	add_child(view)
	builder.world = world
	builder.player = player
	builder.voices = voices
	builder.send = send
	add_child(builder)  # After the player, so it sees clicks before the mouse is recaptured.
	voices.subtitle_changed.connect(builder.hud.show_subtitle)
	add_child(voices)
	net.name = "Net"
	net.main = self
	net.refused.connect(func(reason: String) -> void: builder.message = reason)
	net.peer_moved.connect(_on_peer_moved)
	net.peer_left.connect(_on_peer_left)
	net.peer_dressed.connect(_on_peer_dressed)
	net.look = GoblinLook.load_saved(look_path)
	builder.set_look(net.look)
	add_child(net)
	sounds.net = net
	settings_manager.add_to_group("settings_manager")
	settings_manager.settings_changed.connect(_apply_settings)
	add_child(settings_manager)
	pause_menu.settings_manager = settings_manager
	pause_menu.resumed.connect(func() -> void: _pause_player(false))
	pause_menu.save_requested.connect(func() -> void:
		builder.message = send.call({"c": "save"})
		if builder.message == "": builder.message = "Saved."
		pause_menu.set_open(false)
		_pause_player(false))
	pause_menu.load_requested.connect(func() -> void:
		_skip_next_ingot_bark = true
		builder.message = send.call({"c": "load"})
		if builder.message == "": builder.message = "Loaded."
		pause_menu.set_open(false)
		_pause_player(false))
	add_child(pause_menu)
	_apply_settings()
	for arg in OS.get_cmdline_user_args():
		var error := OK
		if arg == "--host":
			error = net.host()
			builder.message = "Hosting on port %d." % Net.PORT
		elif arg.begins_with("--join="):
			error = net.join(arg.get_slice("=", 1))
			builder.message = "Joining..."
		if error != OK:
			builder.message = "Could not start co-op (error %d)." % error


	if get_tree().current_scene == self:
		player.position = Vector3(16.0, 0.1, 15.0)
		builder.start_tutorial()
		if not FileAccess.file_exists(look_path):
			open_creator()  # The first time anyone plays.
		get_tree().create_timer(0.7).timeout.connect(func() -> void:
			if is_instance_valid(view) and view.get("_yard_grizzle") != null and is_instance_valid(view._yard_grizzle):
				view._yard_grizzle.speak("tut_grizzle_start"))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F7:
		open_creator()
	elif key.physical_keycode == KEY_ESCAPE and _creator == null and not builder.hud.is_open():
		var open := not pause_menu.is_open()
		pause_menu.set_open(open)
		_pause_player(open)
		get_viewport().set_input_as_handled()


func _apply_settings() -> void:
	var s: Dictionary = settings_manager.settings
	var vol: float = clampf(float(s.audio.volume), 0.0, 1.0)
	AudioServer.set_bus_mute(0, vol <= 0.001)
	if vol > 0.001:
		AudioServer.set_bus_volume_db(0, linear_to_db(vol))
	player.sensitivity_scale = float(s.input.mouse_sensitivity)
	if player.camera != null:
		player.camera.fov = float(s.input.fov)
	var vp := get_viewport()
	if vp != null:
		match str(s.video.quality):
			"low":
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.scaling_3d_scale = 0.75
			"medium":
				vp.msaa_3d = Viewport.MSAA_2X
				vp.scaling_3d_scale = 1.0
			"high":
				vp.msaa_3d = Viewport.MSAA_4X
				vp.scaling_3d_scale = 1.0


## The world keeps running behind the creator, so a friend can carry on.
func open_creator() -> void:
	if _creator != null:
		return
	_creator = GoblinCreator.new()
	_creator.look = net.look.duplicate()
	_creator.closed.connect(_on_creator_closed)
	_pause_player(true)
	add_child(_creator)


func _on_creator_closed(look: Dictionary) -> void:
	_creator.queue_free()
	_creator = null
	_pause_player(false)
	if not GoblinLook.save(look, look_path):
		builder.message = "Could not save your goblin."
	builder.set_look(look)
	net.wear(look)


func _pause_player(paused: bool) -> void:
	player.frozen = paused
	player.set_process_unhandled_input(not paused)
	builder.set_process_unhandled_input(not paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


## Used by the local player's tools.
func send(command: Dictionary) -> String:
	return net.request(command) if net.is_guest else run(command)


## Applies a command to the authoritative world.
func run(command: Dictionary) -> String:
	if command.get("c") != "example":
		return world.execute(command)
	var before: int = world.data.parts.size()
	var site: String = command.get("site", "")
	if site == "yard":
		if Examples.has_bridge(world):
			Examples.gearbox(world)
		else:
			Examples.drawbridge(world)
	elif site == "quarry":
		Examples.lift(world)
	else:
		return "No example for this site."
	return "" if world.data.parts.size() > before else "No room: clear the area first."


func _physics_process(delta: float) -> void:
	world.step(delta)  # Guests predict between updates; the host's state overrides.
	net.send_position(player.position, player.rotation.y)
	var st := world.stock()
	var raw_now := int(st.get("raw_ore", 0))
	if raw_now > _last_raw_ore:
		voices.trigger_bark("on_ore_mined")
	_last_raw_ore = raw_now
	var iron_now := int(st.get("iron", 0))
	if _skip_next_ingot_bark:
		_skip_next_ingot_bark = false
		_last_iron = iron_now
	elif _last_iron >= 0 and iron_now > _last_iron:
		voices.trigger_bark("on_ingot_delivered")
	_last_iron = iron_now
	var jammed := false
	if world.revision != _jam_checked_rev or _jam_check_wait <= 0.0:
		_jam_checked_rev = world.revision
		_jam_check_wait = 0.5
		for id: int in world.ids():
			var status: String = str(world.state(id).get("status", ""))
			if status in ["output full", "full", "no belt", "ground dug away", "seam empty", "out of charcoal"] \
					or status.begins_with("blocked") or status.begins_with("stalled") or status.begins_with("stuck") \
					or status.begins_with("too slow") or status.begins_with("too fast"):
				jammed = true
				break
		if jammed and not _was_jammed:
			voices.trigger_bark("on_machine_jammed")
		_was_jammed = jammed
	else:
		_jam_check_wait -= delta
	# Ground that was filled in around the player lifts them out.
	if world.land_distance(player.position + Vector3.UP * 0.5) < 0.0:
		player.position.y += 0.15
		player.velocity.y = 0.0
	if player.position.y < -20.0:
		if Geo.site_at(player.position) == "yard" and builder.tutorial_step >= 0:
			player.position = Vector3(16.0, 0.1, 15.0)
		else:
			player.position = Geo.SPAWNS[Geo.SITES.find(Geo.site_at(player.position))]
		player.velocity = Vector3.ZERO
	# Darken sunlight and sky ambient while inside the collapsed mine cave.
	var in_cave := Geo.site_at(player.position) == "yard" and player.position.x >= 10.5 and player.position.x <= 21.5 and player.position.z >= 9.2 and player.position.z <= 20.5 and player.position.y < 3.1
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.light_energy = lerpf(sun.light_energy, 0.18 if in_cave else 1.7, 1.0 - exp(-6.0 * delta))
	var world_env := get_node_or_null("WorldEnv") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		world_env.environment.ambient_light_energy = lerpf(world_env.environment.ambient_light_energy, 0.12 if in_cave else 1.0, 1.0 - exp(-6.0 * delta))
	player.sprint_blocked = builder.build_mode


func _on_peer_moved(id: int, at: Vector3, yaw: float) -> void:
	if not _avatars.has(id):
		var avatar := Goblin.new()
		add_child(avatar)
		_avatars[id] = avatar
		GoblinLook.dress(avatar, _looks.get(id, GoblinLook.plain()))
	_avatars[id].go(at, yaw)


func _on_peer_dressed(id: int, look: Dictionary) -> void:
	_looks[id] = GoblinLook.checked(look)
	if _avatars.has(id):
		GoblinLook.dress(_avatars[id], _looks[id])


func _on_peer_left(id: int) -> void:
	_looks.erase(id)
	if _avatars.has(id):
		_avatars[id].queue_free()
		_avatars.erase(id)
