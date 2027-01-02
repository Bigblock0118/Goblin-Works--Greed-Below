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
const MusicCues := preload("res://audio/music_cues.gd")
const Voices := preload("res://audio/voices.gd")
const SettingsManager := preload("res://menus/settings_manager.gd")
const PauseMenu := preload("res://menus/pause_menu.gd")
const MainMenu := preload("res://menus/main_menu.gd")
const WorkbenchMenu := preload("res://menus/workbench_menu.gd")
const OrderBoard := preload("res://menus/order_board.gd")
const Creatures := preload("res://creatures/creatures.gd")
const Driving := preload("res://driving.gd")
const Birds := preload("res://wildlife/birds.gd")
const Insects := preload("res://wildlife/insects.gd")
const Critters := preload("res://wildlife/critters.gd")
const Benchmark := preload("res://benchmark.gd")
const LightCosts := preload("res://light_costs.gd")
const WarmUp := preload("res://warm_up.gd")
const GoblinSaves := preload("res://goblin_saves.gd")
const DAY_LENGTH := 1500.0  # 25-minute full day/night cycle (~19.5 min daylight).

var world := World.new()
var player := Player.new()
var view := View.new()
var builder := Builder.new()
var net := Net.new()
var sounds := GameSounds.new()
var music_cues := MusicCues.new()
var voices := Voices.new()
var _daylight: Daylight
var _cave := Cave.new()
var settings_manager := SettingsManager.new()
var pause_menu := PauseMenu.new()
var main_menu := MainMenu.new()
var workbench_menu := WorkbenchMenu.new()
var craft_show := CraftShow.new()
var order_board := OrderBoard.new()
var creatures := Creatures.new()
var driving := Driving.new()
var birds := Birds.new()
var warm_up := WarmUp.new()
var insects := Insects.new()
var critters := Critters.new()
var time_of_day := 0.34  # 0.0 midnight, 0.25 dawn, 0.50 noon, 0.75 dusk.
var days_without_incident := 0
var _orders_done := -1  # As last seen, or -1 before the first look at a world.
var _last_milestone := 0
var _last_tod := 0.34
var _time_sync_wait := 0.0
var _menu_cam: Camera3D = null
var _menu_active := false
var _started_game := false
var _last_iron := -1
var _last_raw_ore := 0
var _was_jammed := false
var _skip_next_ingot_bark := false
var _jam_checked_rev := -1
var _jam_check_wait := 0.0
var _crew_sync_wait := 0.0
var look_path := GoblinLook.SAVE
var campaign_path := "user://goblinworks.json"  # What New Campaign saves to and Continue loads.
var game_id := GoblinSaves.new_game_id()  # Saved with the game, and told to guests.
var _greet_waiting := false
var _avatars: Dictionary = {}
var _at_work: Dictionary = {}  # Player -> seconds left of the work their goblin is shown at.
var _wading := Wading.new()
var _looks: Dictionary = {}
var _creator: GoblinCreator
var _headlamp: SpotLight3D = null
var _headlamp_fill: OmniLight3D = null
var _reverb_idx := -1


func _ready() -> void:
	_daylight = Art.light(self, true)
	add_child(_cave)
	player.position = Geo.SPAWNS[0]
	player.fall_knockdown.connect(func(pot_helmet: bool) -> void:
		voices.fall(pot_helmet)
		sounds.play_fall(pot_helmet))
	player.zipline_spark.connect(func(at: Vector3) -> void:
		view._spawn_jam_sparks(at))
	add_child(player)
	_setup_headlamp_and_reverb()
	sounds.name = "Sounds"
	sounds.world = world
	sounds.player = player
	sounds.clock = self
	add_child(sounds)
	_wading.name = "Wading"
	_wading.player = player
	_wading.world = world
	_wading.sounds = sounds
	_wading.others = _avatars
	add_child(_wading)
	music_cues.name = "MusicCues"
	add_child(music_cues)
	view.world = world
	view.player = player
	view.builder = builder
	view.main_time = func() -> float: return time_of_day
	add_child(view)
	builder.world = world
	builder.player = player
	builder.view = view
	builder.voices = voices
	builder.sounds = sounds
	builder.send = send
	builder.send_ping = func(at: Vector3, label_text: String) -> void: net.send_ping(at, label_text)
	builder.editor_of = func(id: int) -> int:
		var peer: int = net.active_lock_peer(id)
		return peer if peer != multiplayer.get_unique_id() else 0
	builder.game_waits = func() -> bool: return _creator != null
	builder.open_workbench = open_workbench
	builder.open_orders = open_orders
	builder.open_crafting = open_crafting
	builder.turn_to_recipes = workbench_menu.show_uses
	add_child(builder)  # After the player, so it sees clicks before the mouse is recaptured.
	voices.subtitle_changed.connect(builder.hud.show_subtitle)
	add_child(voices)
	net.name = "Net"
	net.main = self
	net.refused.connect(func(reason: String) -> void: builder.message = reason)
	net.peer_moved.connect(_on_peer_moved)
	net.peer_left.connect(_on_peer_left)
	net.peer_dressed.connect(_on_peer_dressed)
	net.peer_working.connect(_on_peer_working)
	net.welcome_completed.connect(_on_welcome_completed)
	net.resynced.connect(func() -> void: player.frozen = _in_a_menu())
	net.join_failed.connect(func(reason: String) -> void:
		main_menu.set_coop_status(reason)
		builder.message = reason)
	net.pinged.connect(func(at: Vector3, label_text: String) -> void:
		view.show_ping(at)
		builder.message = "Look: %s" % label_text
		sounds.play_named("placing_part"))
	GoblinSaves.keep_old(look_path)
	net.look = GoblinLook.load_saved(look_path)
	builder.set_look(net.look)
	add_child(net)
	creatures.name = "Creatures"
	creatures.game = self
	add_child(creatures)
	driving.name = "Driving"
	driving.game = self
	add_child(driving)
	birds.name = "Birds"
	birds.game = self
	add_child(birds)
	warm_up.name = "WarmUp"
	warm_up.game = self
	add_child(warm_up)
	insects.name = "Insects"
	insects.game = self
	add_child(insects)
	critters.name = "Critters"
	critters.game = self
	add_child(critters)
	_bind_world_session(world)
	sounds.net = net
	settings_manager.add_to_group("settings_manager")
	settings_manager.settings_changed.connect(_apply_settings)
	add_child(settings_manager)
	pause_menu.settings_manager = settings_manager
	pause_menu.creatures = creatures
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
	pause_menu.main_menu_requested.connect(_open_main_menu)
	add_child(pause_menu)
	workbench_menu.world = world
	workbench_menu.builder = builder
	workbench_menu.on_unlock = func(kit_id: int) -> String:
		var err: String = send.call({"c": "unlock_kit", "kit": kit_id})
		if err == "":
			sounds.play_named("placing_part")
			music_cues.play_cue("milestone")
		return err
	workbench_menu.on_craft = func(recipe_id: String, has_bench: bool, has_anvil: bool) -> String:
		var err: String = send.call({"c": "craft", "recipe": recipe_id, "workbench": has_bench, "anvil": has_anvil, "p": player.global_position})
		if err == "":
			_equip_crafted_gear(recipe_id)
			_show_crafting(recipe_id)
		return err
	workbench_menu.on_pick_station = func(station_kind: String) -> void:
		builder.hold(station_kind)
	workbench_menu.closed.connect(func() -> void:
		craft_show.stop()
		_pause_player(false))
	workbench_menu.turned_away.connect(func(page: String) -> void:
		_pause_player(false, true)
		builder.show_inventory(true, page))
	add_child(workbench_menu)
	craft_show.name = "CraftShow"
	craft_show.builder = builder
	craft_show.sounds = sounds
	craft_show.again = workbench_menu.make_again
	craft_show.on_turn = func(on: bool) -> void:
		workbench_menu.step_aside(on)
		builder.hud.step_aside(on)
	craft_show.on_made = _crafted
	builder.craft_show = craft_show
	add_child(craft_show)  # After the menu, so that it hears a key first.
	order_board.world = world
	order_board.on_take = func(id: int) -> String: return send.call({"c": "take_order", "order": id})
	order_board.send = send
	order_board.closed.connect(func() -> void: _pause_player(false))
	add_child(order_board)
	main_menu.settings_manager = settings_manager
	main_menu.continue_pressed.connect(_continue_game)
	main_menu.new_game_pressed.connect(_begin.bind(start_new_game))
	main_menu.skip_tutorial_pressed.connect(_begin.bind(start_past_tutorial))
	main_menu.sandbox_pressed.connect(_begin.bind(start_sandbox_game))
	main_menu.creatures_pressed.connect(_begin.bind(start_creature_practice))
	main_menu.load_slot_pressed.connect(_load_slot)
	main_menu.save_slot_pressed.connect(_save_slot)
	main_menu.host_pressed.connect(func() -> void:
		var err := net.host()
		main_menu.set_coop_status("Hosting on port %d!" % Net.PORT if err == OK else "Host failed (%d)" % err)
		if err == OK:
			_begin(start_new_game))
	main_menu.join_pressed.connect(func(addr: String) -> void:
		var err := net.join(addr)
		main_menu.set_coop_status("Connecting to %s..." % addr if err == OK else "Join failed (%d)" % err))
	add_child(main_menu)
	_apply_settings()
	var has_net_arg := false
	for arg in OS.get_cmdline_user_args():
		var error := OK
		if arg == "--host":
			has_net_arg = true
			error = net.host()
			builder.message = "Hosting on port %d." % Net.PORT
		elif arg.begins_with("--join="):
			has_net_arg = true
			error = net.join(arg.get_slice("=", 1))
			builder.message = "Joining..."
		if error != OK:
			builder.message = "Could not start co-op (error %d)." % error

	if get_tree().current_scene == self:
		if "--benchmark" in OS.get_cmdline_user_args():
			var benchmark := Benchmark.new()
			benchmark.game = self
			add_child(benchmark)
		elif "--costs" in OS.get_cmdline_user_args():
			var costs := LightCosts.new()
			costs.game = self
			add_child(costs)
		elif has_net_arg:
			_started_game = true
			player.position = TutorialLand.START
			builder.start_tutorial()
			if not net.is_guest:  # A guest is asked once the host's game has arrived.
				open_creator()
		else:
			_open_main_menu()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F7:
		open_creator()
	elif key.physical_keycode == KEY_ESCAPE and not main_menu.is_open() and not workbench_menu.is_open() and not order_board.is_open() and _creator == null and not builder.hud.is_open():
		var open := not pause_menu.is_open()
		pause_menu.set_open(open)
		_pause_player(open)
		get_viewport().set_input_as_handled()


func open_workbench() -> void:
	open_crafting("workbench")


func open_orders() -> void:
	order_board.world = world
	_pause_player(true)
	order_board.pictures = builder.hud.pictures()
	order_board.open()


func open_crafting(mode := "pocket") -> void:
	if workbench_menu.is_open():
		workbench_menu.close()
		return
	var has_bench: bool = mode in ["workbench", "anvil"]
	var has_anvil: bool = mode == "anvil"
	for id: int in world.ids():
		var pk: String = str(world.part(id).get("k", ""))
		if pk in ["workbench", "anvil"] and world.pose(id).origin.distance_to(player.global_position) <= 6.5:
			if pk == "workbench":
				has_bench = true
			elif pk == "anvil":
				has_anvil = true
				has_bench = true
	workbench_menu.world = world
	workbench_menu.builder = builder
	_pause_player(true)
	workbench_menu.wanted = builder.tutorial.wanted()
	workbench_menu.open_mode(mode, has_bench, has_anvil)


## Is a field workbench and is an anvil within reach of somebody here? [bench, anvil]
func stations_near(at: Vector3, reach := 6.5) -> Array[bool]:
	var out: Array[bool] = [false, false]
	for bench: String in Geo.BENCHES:
		out[0] = out[0] or at.distance_to(Geo.origin(bench) + Geo.BENCHES[bench]) <= reach
	for id: int in world.ids():
		var kind: String = world.part(id).get("k", "")
		if kind in ["workbench", "anvil"] and world.pose(id).origin.distance_to(at) <= reach:
			out[0] = true
			out[1] = out[1] or kind == "anvil"
	return out


func _in_a_menu() -> bool:
	return _menu_active or pause_menu.is_open() or workbench_menu.is_open() or order_board.is_open() or _creator != null or builder.hud.is_open()


func _ensure_menu_cam() -> Camera3D:
	if _menu_cam == null:
		_menu_cam = Camera3D.new()
		_menu_cam.name = "MenuCamera"
		add_child(_menu_cam)
	var qo: Vector3 = Geo.origin("quarry")
	_menu_cam.position = qo + Vector3(11.0, 15.5, 19.0)
	_menu_cam.look_at(qo + Vector3(-10.0, 5.5, -14.0), Vector3.UP)
	return _menu_cam


func _open_main_menu() -> void:
	_menu_active = true
	# The menu looks at the quarry. The player stays put, so that a save made now keeps their place,
	# and holds still, since the ground under them may not be shown.
	view.look_from = Geo.origin("quarry") + Vector3(0.0, 0.1, 12.0)
	player.set_physics_process(false)
	if view.has_method("refresh"):
		view.refresh()
	_ensure_menu_cam().current = true
	builder.hud.visible = false
	_pause_player(true)
	main_menu.open(_started_game)


func _leave_menu_to_player() -> void:
	_menu_active = false
	_started_game = true
	view.look_from = Vector3.INF
	view.refresh()  # The ground has to be there before the player can fall.
	player.set_physics_process(true)
	main_menu.close()
	if _menu_cam != null:
		_menu_cam.current = false
	if player.camera != null:
		player.camera.current = true
	builder.hud.visible = true
	_pause_player(false)


func _bind_world_session(w: World) -> void:
	w.write_session = func() -> Dictionary:
		var meta: Dictionary = builder.export_session()
		meta["pos"] = [player.position.x, player.position.y, player.position.z]
		meta["yaw"] = player.rotation.y
		meta["pitch"] = player.camera.rotation.x if player.camera != null else 0.0
		meta["time_of_day"] = time_of_day
		meta["days_without_incident"] = days_without_incident
		meta["creatures"] = creatures.den.save()
		meta["crew"] = view.crew.feelings.save()
		meta["goblin"] = net.look.duplicate()
		meta["game_id"] = game_id
		return meta
	w.apply_session = func(meta: Dictionary) -> void:
		net.new_world = true
		game_id = str(meta.get("game_id", GoblinSaves.old_game_id(w.save_path)))
		_wear(GoblinSaves.of_session(meta, look_path))
		creatures.den.restore(meta.get("creatures"))
		view.crew.feelings.restore(meta.get("crew"))
		if meta.has("pos") and meta.pos is Array and (meta.pos as Array).size() == 3:
			var p: Array = meta.pos
			player.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
			player.velocity = Vector3.ZERO
		if meta.has("yaw"):
			player.rotation.y = float(meta.yaw)
		if meta.has("pitch") and player.camera != null:
			player.camera.rotation.x = float(meta.pitch)
		if meta.has("time_of_day"):
			time_of_day = clampf(float(meta.time_of_day), 0.0, 1.0)
			_last_tod = time_of_day
		if meta.has("days_without_incident"):
			days_without_incident = maxi(0, int(meta.days_without_incident))
			view.set_incident_days(days_without_incident)
		builder.restore_session(meta, bool(w.stock().get("gated", false)))
		if TutorialLand.is_old(meta) and builder.tutorial.leave_gorge():
			player.position = TutorialLand.CAMP


func _on_welcome_completed(host_meta: Dictionary) -> void:
	var is_gated: bool = bool(world.stock().get("gated", false))
	builder.restore_session(host_meta, is_gated)
	if _menu_active:
		_leave_menu_to_player()
	else:
		player.frozen = false
	# Only the first welcome names the game. A later resync of the land doesn't.
	if host_meta.has("game_id"):
		if builder.tutorial.active() and builder.tutorial_step < Tutorial.CAMP:
			player.position = TutorialLand.START  # In the canyon with the host, not on the far side of its gates.
			player.velocity = Vector3.ZERO
		game_id = str(host_meta.game_id)
		var mine := GoblinSaves.coop_look(game_id, look_path)
		if mine.is_empty():
			open_creator()
		else:
			_wear(mine)


## A guest who starts or loads a world of their own leaves the host's.
func _leave_hosts_world() -> void:
	if net.is_guest:
		net.leave()
		net.is_guest = false


func _rebind_world(new_world: World) -> void:
	_leave_hosts_world()
	net.new_world = true
	world = new_world
	_bind_world_session(world)
	view.world = world
	builder.world = world
	sounds.world = world
	_wading.world = world
	creatures.bind(world)
	workbench_menu.world = world
	workbench_menu.builder = builder
	order_board.world = world
	_orders_done = -1
	view.crew.feelings.reset()
	view.forget_ground()
	view.site = ""
	view._built_revision = -1


func _continue_game() -> void:
	if _load_game(campaign_path, world.load_game):
		builder.message = "Welcome back!"
	else:
		_offer_recovery("Your saved campaign could not be loaded. Nothing has been changed.")


## Loads into the world, from the menu. If it fails, the game saves where it did before.
func _load_game(path: String, load_it: Callable) -> bool:
	_skip_next_ingot_bark = true
	var before := world.save_path
	world.save_path = path
	if not load_it.call():
		world.save_path = before
		return false
	_leave_hosts_world()
	_leave_menu_to_player()
	return true


func _offer_recovery(why: String) -> void:
	main_menu.ask("Continue", why, [
		["Try Again", _continue_game],
		["Restore Backup", _restore_backup, FileAccess.file_exists(campaign_path + ".bak")],
		["Cancel"]])


func _restore_backup() -> void:
	if not _load_game(campaign_path, world.load_backup):
		_offer_recovery("The backup could not be loaded either. Nothing has been changed.")
		return
	builder.message = "Restored the backup. Save to keep it."
	# The next save replaces the damaged file, so keep a copy in case it can be repaired.
	if FileAccess.file_exists(campaign_path) and DirAccess.copy_absolute(campaign_path, campaign_path + ".damaged") != OK:
		builder.message = "Restored the backup, but could not keep a copy of the damaged file."


func _load_slot(path: String) -> void:
	if _load_game(path, world.load_game):
		builder.message = "Loaded save slot."
	else:
		main_menu.report("Could not load that slot. Nothing has been changed.")


## A slot is a copy. The game goes on saving where it did.
func _save_slot(path: String) -> void:
	var before := world.save_path
	world.save_path = path
	var saved := world.save_game()
	world.save_path = before
	main_menu.report("Saved to the slot." if saved else "Could not save to that slot.")


## Starting a game from the menu: set it up, then make its goblin before playing.
func _begin(setup: Callable) -> void:
	setup.call()
	open_creator()


func start_new_game() -> void:
	game_id = GoblinSaves.new_game_id()
	_rebind_world(World.new())
	world.save_path = campaign_path
	world.execute({"c": "start_campaign"})
	_last_iron = 0
	_last_raw_ore = 0
	_last_milestone = 0
	days_without_incident = 0
	view.set_incident_days(0)
	time_of_day = 0.24
	_last_tod = 0.24
	player.position = TutorialLand.START
	player.velocity = Vector3.ZERO
	_leave_menu_to_player()
	builder.start_tutorial()
	get_tree().create_timer(0.7).timeout.connect(_greet)


## A new campaign from the quarry on, with the tools and the kit that the tutorial leads to.
func start_past_tutorial() -> void:
	start_new_game()
	builder.tutorial.skip()
	player.position = Geo.SPAWNS[Geo.SITES.find("quarry")]
	var left := world.components_left()
	builder.message = "You start with what the camp could spare: %d timber and %d flint. Every machine uses some up." % [left.timber, left.flint]


## Grizzle's first words wait until the creator is closed.
func _greet() -> void:
	_greet_waiting = _creator != null
	if not _greet_waiting and builder.tutorial.step_id() == "gather":
		builder.tutorial._say("grizzle", "tut_wake")


func start_sandbox_game() -> void:
	game_id = GoblinSaves.new_game_id()
	_rebind_world(World.new())
	world.save_path = "user://goblinworks_sandbox.json"
	_last_iron = 0
	_last_raw_ore = 0
	time_of_day = 0.34
	player.position = Geo.SPAWNS[0]
	player.velocity = Vector3.ZERO
	_leave_menu_to_player()
	builder.unlock_sandbox_tools()
	builder.message = "Free-Build Sandbox: building is free and every machine is unlocked. In Build Mode (B), a sheet shows what it would cost in a campaign."


## A small burrow to try creatures in, apart from the campaign and the scored quarry.
func start_creature_practice() -> void:
	start_sandbox_game()
	world.save_path = Creatures.PRACTICE_SAVE
	creatures.build_practice()
	player.position = Geo.origin("grove") + Creatures.PRACTICE_START
	player.rotation.y = PI * 0.5
	builder.message = "Creature Test Burrow: go down the ramp, load ore into the crusher (E) or dig. Noise wakes what lives here: a grub first, then a Silk-Stalker, then a Delver. Left click hits. The lever starts a hammer that lures it, and Backspace sets the fallen gate again."


func _apply_settings() -> void:
	var s: Dictionary = settings_manager.settings
	var vol: float = clampf(float(s.audio.volume), 0.0, 1.0)
	AudioServer.set_bus_mute(0, vol <= 0.001)
	if vol > 0.001:
		AudioServer.set_bus_volume_db(0, linear_to_db(vol))
	sounds.set_volume("master", vol)
	sounds.set_volume("effects", float(s.audio.get("effects_volume", 0.9)))
	sounds.set_volume("machines", float(s.audio.get("machines_volume", 0.85)))
	sounds.set_volume("voices", float(s.audio.get("voices_volume", 0.95)))
	sounds.set_volume("music", float(s.audio.get("music_volume", 0.5)))
	music_cues.set_volume(vol * float(s.audio.get("music_volume", 0.5)))
	player.sensitivity_scale = float(s.input.mouse_sensitivity)
	player.lift_comfort = bool(s.input.get("lift_comfort", true))
	builder.dev_shortcuts = bool(s.input.get("dev_shortcuts", true))
	if player.camera != null:
		player.camera.fov = float(s.input.view)
	_daylight.set_quality(str(s.video.quality))
	builder.hud.set_size_factor(float(s.video.hud_size))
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
		warm_up.again()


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
	_wear(look)
	var kept := GoblinLook.save(look, look_path)  # The next new game starts from this one.
	if net.is_guest:
		kept = GoblinSaves.keep_coop_look(game_id, look, look_path) and kept
	else:
		kept = GoblinSaves.update_save(world.save_path, game_id, look) and kept
	if not kept:
		builder.message = "Could not save your goblin."
	if _greet_waiting:
		_greet()


func _wear(look: Dictionary) -> void:
	builder.set_look(look)
	net.wear(look)


## `keep_mouse` leaves the pointer free and where it is, for going from one menu to the next.
func _pause_player(paused: bool, keep_mouse := false) -> void:
	player.frozen = paused
	player.set_process_unhandled_input(not paused)
	builder.set_process_unhandled_input(not paused)
	if not keep_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


## Used by the local player's tools.
func send(command: Dictionary) -> String:
	builder.tutorial.settle(command)
	var not_yet: String = builder.tutorial.refusal(command)
	if not_yet != "":
		return not_yet
	return net.request(command) if net.is_guest else run(command, 1)


## Applies a command to the authoritative world.
func run(command: Dictionary, actor := 1) -> String:
	var answer: Variant = creatures.handle(command, actor)
	if answer != null:
		return answer
	if command.get("c") == "morning":
		time_of_day = 0.28
		days_without_incident += 1
		view.set_incident_days(days_without_incident)
		music_cues.play_cue("dawn")
		net.send_time(time_of_day)
		return ""
	if command.get("c") == "steer":
		var taken: String = driving.refusal(command, actor)
		return taken if taken != "" else world.execute(command, actor)
	if net != null and not net.is_guest and net.online:
		var lock_err: String = net.claim_edit_lock(actor, command)
		if lock_err != "":
			return lock_err
	if command.get("c") != "example":
		var refusal: String = world.execute(command, actor)
		if refusal == "":
			creatures.heard(command)
		return refusal
	if bool(world.stock().get("gated", false)):
		return "Examples (F6) are only available in Free-Build Sandbox mode."
	var before: int = world.data.parts.size()
	var site: String = command.get("site", "")
	if site == "yard":
		if Examples.has_bridge(world):
			Examples.gearbox(world)
		else:
			Examples.drawbridge(world)
	elif site == "quarry":
		if Examples.has_lift(world):
			Examples.railway(world)
		else:
			Examples.lift(world)
	else:
		return "No example for this site."
	return "" if world.data.parts.size() > before else "No room: clear the area first."


func _physics_process(delta: float) -> void:
	if not net.is_guest:
		world.step(delta)  # Host is authoritative; guests receive compact state/motion deltas.
	world.watch(delta)
	for id: int in _at_work.keys():
		_at_work[id] -= delta
		if _at_work[id] <= 0.0:
			_at_work.erase(id)
			if _avatars.has(id):
				_avatars[id].job = ""
	net.send_position(player.position, player.rotation.y, player.stance())
	var st := world.stock()
	world.who = multiplayer.get_unique_id() if net.is_guest and net.online else 1
	var raw_now := world.my_ore()
	# More than fits only comes from older saves, or a friend who left.
	player.encumbered = bool(st.get("gated", false)) and raw_now > World.ARMFUL
	player.has_rag_chute = int(st.get("rag_chute_tier", 0)) >= 1 or not bool(st.get("gated", false))
	player.has_pot_helmet = int(st.get("pot_hat_tier", 0)) >= 1 or str(net.look.get("hat", "")) in ["pot", "helmet"]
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
	var q_deliv: int = int(world.quarry_report().get("delivered", 0))
	var milestone: int = int(q_deliv / 5) * 5
	if milestone > _last_milestone and milestone > 0:
		var first_20: bool = _last_milestone < 20 and milestone >= 20
		_last_milestone = milestone
		music_cues.play_cue("milestone")
		if first_20:
			# From Grizzle himself when he is there to be seen saying it.
			var grizzle: Node3D = view._yard_grizzle
			if grizzle != null and grizzle.is_visible_in_tree() and grizzle.goblin.global_position.distance_to(player.position) < 20.0:
				voices.play_npc(grizzle, "qm_complete")
			else:
				voices.play_2d("qm_complete")
			builder.message = "CHARTER RANK 1! The buyer has all 20 ingots, and you have the Foreman's Top Hat. There are letters on the order board."
			_equip_crafted_gear("top_hat_trophy")
		else:
			voices.show_text("quartermaster", "Oi! %d ingots up the rim! Keep the steam flying, rookie!" % milestone)
	var filled := int(st.get("orders_done", 0))
	if _orders_done >= 0 and filled > _orders_done:
		for order: Dictionary in world.orders():
			if order.done and not _orders_done & (1 << int(order.id)):
				music_cues.play_cue("milestone")
				builder.message = "%s's order is filled! You get %s." % [Orders.letter(order.id).from, Orders.pay(order).left(1).to_lower() + Orders.pay(order).substr(1)]
	_orders_done = filled
	var jammed := false
	if world.revision != _jam_checked_rev or _jam_check_wait <= 0.0:
		_jam_checked_rev = world.revision
		_jam_check_wait = 0.5
		for id: int in world.ids():
			var cstate: String = str(world.machine_state(id))
			if cstate == "Blocked" or cstate == "Stalled":
				jammed = true
				break
		if jammed and not _was_jammed:
			voices.trigger_bark("on_machine_jammed")
			days_without_incident = 0
			view.set_incident_days(0)
		_was_jammed = jammed
	else:
		_jam_check_wait -= delta
	# Ground that was filled in around the player lifts them out.
	if world.land_distance(player.position + Vector3.UP * 0.5) < 0.0:
		player.position.y += 0.15
		player.velocity.y = 0.0
	# Caves go deep, so only somebody under the bedrock has fallen out of the world.
	if player.position.y < Geo.BEDROCK - 2.0:
		if Geo.site_at(player.position) == "yard" and builder.tutorial_step >= 1:
			player.position = TutorialLand.START
		else:
			player.position = Geo.SPAWNS[Geo.SITES.find(Geo.site_at(player.position))]
		player.velocity = Vector3.ZERO
	_crew_sync_wait -= delta
	if _crew_sync_wait <= 0.0:
		_crew_sync_wait = 5.0
		net.send_crew(view.crew.feelings.save())
	if not net.is_guest:
		_last_tod = time_of_day
		time_of_day = fposmod(time_of_day + delta / DAY_LENGTH, 1.0)
		# Keep daylight steady while player completes the tutorial.
		if builder.tutorial_step > 0:
			time_of_day = minf(time_of_day, 0.55)
		if _last_tod < 0.25 and time_of_day >= 0.25:
			days_without_incident += 1
			view.set_incident_days(days_without_incident)
			music_cues.play_cue("dawn")
		elif _last_tod < 0.75 and time_of_day >= 0.75:
			music_cues.play_cue("dusk")
		_time_sync_wait -= delta
		if _time_sync_wait <= 0.0:
			_time_sync_wait = 2.0
			net.send_time(time_of_day)
	if _menu_active and _menu_cam != null:
		var t: float = Time.get_ticks_msec() * 0.00022
		var qo: Vector3 = Geo.origin("quarry")
		_menu_cam.position = qo + Vector3(11.0 + sin(t) * 3.5, 15.5 + cos(t * 0.7) * 0.9, 19.0 + cos(t) * 2.5)
		_menu_cam.look_at(qo + Vector3(-10.0, 5.5, -14.0), Vector3.UP)
	# Wide daylight arc (~78% day, ~22% dusk + readable silver-blue moonlight night).
	var eye := view.eye()
	var in_cave := Geo.site_at(eye) == "yard" and TutorialLand.CAVE.has_point(eye)
	in_cave = in_cave or eye.y < world.land_top(eye.x, eye.z) - 4.0 or Cave.in_cavern(eye)
	var in_tunnel: bool = in_cave or world.land_distance(eye + Vector3.UP * 3.0) < 0.0
	if _reverb_idx >= 0 and _reverb_idx < AudioServer.get_bus_effect_count(0):
		AudioServer.set_bus_effect_enabled(0, _reverb_idx, in_tunnel)
	var candle_on: bool = int(st.get("candle_cap_tier", 0)) >= 1 or (not bool(st.get("gated", false)) and str(net.look.get("hat", "")) == "miner_cap")
	if _headlamp != null:
		var flick: float = 1.0 + sin(Time.get_ticks_msec() * 0.011) * 0.07
		_headlamp.visible = candle_on and not _menu_active
		_headlamp.light_energy = 1.45 * flick
		_headlamp_fill.visible = candle_on and not _menu_active
		_headlamp_fill.light_energy = 0.42 * flick
	_daylight.show_time(time_of_day, in_cave, delta, player.position)
	_cave.show_light(eye, in_cave, time_of_day, _daylight, delta)
	player.sprint_blocked = builder.build_mode


func _on_peer_moved(id: int, at: Vector3, yaw: float, stance := 0) -> void:
	if not _avatars.has(id):
		var avatar := Goblin.new()
		add_child(avatar)
		_avatars[id] = avatar
		GoblinLook.dress(avatar, _looks.get(id, GoblinLook.plain()))
	_avatars[id].crouched = stance & 1 != 0
	_avatars[id].airborne = stance & 2 != 0
	_avatars[id].go(at, yaw)


func _on_peer_dressed(id: int, look: Dictionary) -> void:
	_looks[id] = GoblinLook.checked(look)
	if _avatars.has(id):
		GoblinLook.dress(_avatars[id], _looks[id])


func _on_peer_left(id: int) -> void:
	_looks.erase(id)
	_at_work.erase(id)
	if _avatars.has(id):
		_avatars[id].queue_free()
		_avatars.erase(id)


func _setup_headlamp_and_reverb() -> void:
	if player.camera != null:
		_headlamp = SpotLight3D.new()
		_headlamp.name = "CandleHeadlamp"
		_headlamp.light_color = Color(1.0, 0.76, 0.40)
		_headlamp.spot_range = 13.0
		_headlamp.spot_angle = 48.0
		_headlamp.position = Vector3(0.0, 0.12, -0.08)
		_headlamp.visible = false
		player.camera.add_child(_headlamp)
		_headlamp_fill = OmniLight3D.new()
		_headlamp_fill.name = "CandleHeadlampFill"
		_headlamp_fill.light_color = Color(1.0, 0.74, 0.38)
		_headlamp_fill.omni_range = 3.4
		_headlamp_fill.visible = false
		player.camera.add_child(_headlamp_fill)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectReverb:
			_reverb_idx = i
			break
	if _reverb_idx < 0:
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.68
		rev.damping = 0.48
		rev.wet = 0.22
		rev.dry = 0.92
		AudioServer.add_bus_effect(0, rev)
		_reverb_idx = AudioServer.get_bus_effect_count(0) - 1
		AudioServer.set_bus_effect_enabled(0, _reverb_idx, false)


## The work on the bench, or just its sound if there is no bench here.
func _show_crafting(recipe_id: String) -> void:
	var entry: Dictionary = workbench_menu._entries[recipe_id]
	craft_show.world = world
	if craft_show.begin(entry.rec, entry.image, workbench_menu._recipe_cost(entry.rec).keys()):
		net.send_work(CraftShow.way_of(entry.rec, workbench_menu._recipe_cost(entry.rec).keys()))
	else:
		_crafted()


func _crafted() -> void:
	sounds.play_named("placing_part")
	music_cues.play_cue("craft")


## Another player is making something: their goblin hammers, and the blows are heard.
func _on_peer_working(id: int, way: String) -> void:
	if not _avatars.has(id):
		return
	var avatar: Goblin = _avatars[id]
	craft_show.hear(avatar.position + Vector3.UP * 0.6 - avatar.basis.z * 0.5, way)
	avatar.job = "hammer"
	_at_work[id] = CraftShow.END


func _equip_crafted_gear(recipe_id: String) -> void:
	var updated := net.look.duplicate()
	match recipe_id:
		"candle_cap": updated["hat"] = "miner_cap"
		"tinker_goggles": updated["eyewear"] = "goggles"
		"pot_helmet": updated["hat"] = "pot"
		"top_hat_trophy": updated["hat"] = "top_hat"
		_: return
	updated = GoblinLook.checked(updated)
	if bool(world.stock().get("gated", false)):
		GoblinLook.save(updated, look_path)
	builder.set_look(updated)
	net.wear(updated)
