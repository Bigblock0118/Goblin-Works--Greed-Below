extends Node
## Plays quarry sounds from real gameplay. Missing clips stay silent.
## Volume setters are 0 to 1, for the later menu.
## Channels: master, effects, machines. Read with volume(channel).

const Geo := preload("res://geo.gd")
const Library := preload("res://audio/library.gd")
const Places := preload("res://audio/places.gd")
const Music := preload("res://audio/music.gd")
const SoundGuard := preload("res://audio/sound_guard.gd")

const STEP_SPEED := 0.6
const STEP_GAP := 0.15
const STEP_LEN := 0.40
## Where each take starts in its file. tools/audio/actions.py lays them out this way.
const STEP_AT := [0.0, 0.45, 0.9, 1.35, 1.8, 2.25]
const DIG_GAP := 0.25
const DIG_LEN := 0.85
const DIG_AT := [0.0, 0.95, 1.9]
const PLACE_GAP := 0.12
const BLOCK_GAP := 2.4
const MANY_PARTS := 3
const WOOD_PARTS := ["deck", "beam"]
const WOOD_TAGS := ["ledge", "steps"]
const BLOCKED := ["output full", "full", "no belt", "ground dug away", "seam empty", "out of charcoal"]

var world
var player: CharacterBody3D
var net
## Whatever has a time_of_day, from 0.0 at midnight. Without one it is always day.
var clock

var master_volume := 1.0
var effects_volume := 1.0
var machine_volume := 1.0
var voices_volume := 1.0
var music_volume := 0.5
var _reverb_bus := "Master"
var _bus_now := "Master"

## Last sound started, and how many times each name started. Tests read these.
var last_played := ""
var play_counts: Dictionary = {}

var _streams: Dictionary = {}
var _oneshots: Array[AudioStreamPlayer] = []
var _oneshot_until: Array[float] = []
var places := Places.new()
var music := Music.new()
var _loops: Dictionary = {}  # part id -> AudioStreamPlayer3D
var _loop_names: Dictionary = {}  # part id -> sound name
var _blocked_until: Dictionary = {}  # part id -> clock time
var _was_blocked: Dictionary = {}
var _known_ids: Dictionary = {}
var _was_at: Dictionary = {}  # rolling part id -> where it was last tick
var _pace: Dictionary = {}  # rolling part id -> how fast it goes, smoothed
var _land := ""
var _stone := 0
var _epoch := -1
var _clock := 0.0
var _air_time := 0.0
var _step_phase := 0
var _chop_i := 0
var _ready_world := false
var _guest_synced := false
var _pending_dig := false
var _step_wait := 0.0
var _step_i := 0
var _dig_i := 0
var _dig_wait := 0.0
var _place_wait := 0.0


func _ready() -> void:
	for i in 4:
		var one := AudioStreamPlayer.new()
		one.name = "OneShot%d" % i
		add_child(one)
		_oneshots.append(one)
		_oneshot_until.append(0.0)
	places.name = "Places"
	add_child(places)
	music.name = "Music"
	add_child(music)
	var guard := SoundGuard.new()
	guard.name = "Guard"
	add_child(guard)
	_ensure_reverb_bus()
	_apply_volumes()


func _ensure_reverb_bus() -> void:
	if AudioServer.get_bus_index("CaveReverb") < 0:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "CaveReverb")
		AudioServer.set_bus_send(idx, "Master")
		var fx := AudioEffectReverb.new()
		fx.room_size = 0.62
		fx.wet = 0.28
		fx.damping = 0.45
		AudioServer.add_bus_effect(idx, fx)
	_reverb_bus = "CaveReverb"


func _exit_tree() -> void:
	_stop_all_loops()
	places.stop()
	music.stop()
	for one in _oneshots:
		one.stop()
	for i in _oneshot_until.size():
		_oneshot_until[i] = 0.0
	for child in get_children():
		if child is AudioStreamPlayer3D:
			(child as AudioStreamPlayer3D).stop()
			child.queue_free()
	_streams.clear()


func set_master_volume(linear: float) -> void:
	master_volume = clampf(linear, 0.0, 1.0)
	_apply_volumes()


func set_effects_volume(linear: float) -> void:
	effects_volume = clampf(linear, 0.0, 1.0)
	_apply_volumes()


func set_machine_volume(linear: float) -> void:
	machine_volume = clampf(linear, 0.0, 1.0)
	_apply_volumes()


func set_voices_volume(linear: float) -> void:
	voices_volume = clampf(linear, 0.0, 1.0)


func set_music_volume(linear: float) -> void:
	music_volume = clampf(linear, 0.0, 1.0)


func volume(channel: String) -> float:
	match channel:
		"master": return master_volume
		"effects": return effects_volume
		"machines": return machine_volume
		"voices": return voices_volume
		"music": return music_volume
	return 0.0


func set_volume(channel: String, linear: float) -> void:
	match channel:
		"master": set_master_volume(linear)
		"effects": set_effects_volume(linear)
		"machines": set_machine_volume(linear)
		"voices": set_voices_volume(linear)
		"music": set_music_volume(linear)


func looping(id: int) -> bool:
	var voice: AudioStreamPlayer3D = _loops.get(id)
	return voice != null and is_instance_valid(voice) and voice.playing


func loop_count() -> int:
	var n := 0
	for id: int in _loops:
		if looping(id):
			n += 1
	return n


func heard(sound_name: String) -> int:
	return int(play_counts.get(sound_name, 0))


func oneshot_playing() -> bool:
	for one in _oneshots:
		if one.playing:
			return true
	return false


func stream_for(sound_name: String) -> AudioStream:
	if _streams.has(sound_name):
		return _streams[sound_name]
	var path := Library.path_for(sound_name)
	if sound_name == "" or not ResourceLoader.exists(path):
		_streams[sound_name] = null
		return null
	var loaded := Library.stream(sound_name)
	_streams[sound_name] = loaded
	return loaded


## Starts a named one-shot if the clip exists and that name is not already playing.
func play_named(sound_name: String, gap := 0.0) -> bool:
	if sound_name.begins_with("footsteps"):
		return _play_step(sound_name)
	if sound_name == "digging":
		return _play_dig(gap)
	if sound_name in Library.LOOPS:
		return false
	return _play_once(sound_name, gap)


func _physics_process(delta: float) -> void:
	_clock += delta
	_step_wait = maxf(_step_wait - delta, 0.0)
	_dig_wait = maxf(_dig_wait - delta, 0.0)
	_place_wait = maxf(_place_wait - delta, 0.0)
	_update_ambient(delta)
	_update_reverb_bus()
	_cut_slices()
	if not is_inside_tree() or world == null:
		_stop_all_loops()
		return
	_watch_world()
	_footsteps(delta)
	_machines()
	_rides(delta)


func _update_reverb_bus() -> void:
	if player == null or world == null:
		return
	var in_cave: bool = (Geo.site_at(player.position) == "yard" and player.position.z > 11.2) or world.land_distance(player.position + Vector3.UP * 3.2) < 0.4
	_bus_now = _reverb_bus if in_cave else "Master"
	for one: AudioStreamPlayer in _oneshots:
		if one.bus != _bus_now:
			one.bus = _bus_now
	for child in get_children():
		if child is AudioStreamPlayer3D and child.bus != _bus_now:
			child.bus = _bus_now

func _watch_world() -> void:
	var ids: Array = world.ids()
	var stone: int = int(world.stock().get("stone", 0))
	var land: String = world.land_checksum()
	var epoch: int = int(world.land_epoch)
	if not _ready_world or epoch != _epoch or _guest_waiting():
		_pending_dig = false
		_remember(ids, stone, land, epoch)
		_stop_missing(ids)
		return
	var added: Array[int] = []
	for id: int in ids:
		if not _known_ids.has(id):
			added.append(id)
	if added.size() > 0 and added.size() <= MANY_PARTS and _place_wait <= 0.0 and _placed_here(added):
		_stop_named("placing_part")
		_play_once("placing_part", PLACE_GAP)
		_place_wait = PLACE_GAP
	var dug := false
	if land != _land:
		if stone > _stone:
			dug = true
			_pending_dig = false
		elif stone == _stone:
			_pending_dig = true
		else:
			_pending_dig = false
	elif _pending_dig and stone > _stone:
		dug = true
		_pending_dig = false
	elif stone != _stone:
		_pending_dig = false
	if dug and _dig_wait <= 0.0:
		_stop_named("digging")
		_play_dig(DIG_GAP)
		_dig_wait = DIG_GAP
	_remember(ids, stone, land, epoch)
	_stop_missing(ids)


func _guest_waiting() -> bool:
	if net == null or not bool(net.is_guest):
		return false
	if int(world.revision) <= 0:
		return true
	if not _guest_synced:
		_guest_synced = true
		return true
	return false


func _placed_here(added: Array[int]) -> bool:
	if player == null or not is_instance_valid(player) or not player.is_inside_tree():
		return false
	var here: String = Geo.site_at(player.global_position)
	for id: int in added:
		if Geo.site_at(world.pose(id).origin) == here:
			return true
	return false


func _stop_named(sound_name: String) -> void:
	var stream := stream_for(sound_name)
	if stream == null:
		return
	for i in _oneshots.size():
		if _oneshots[i].stream == stream:
			_oneshots[i].stop()
			_oneshot_until[i] = 0.0


func _remember(ids: Array, stone: int, land: String, epoch: int) -> void:
	_known_ids.clear()
	for id: int in ids:
		_known_ids[id] = true
	_stone = stone
	_land = land
	_epoch = epoch
	_ready_world = true


## One step each time a foot comes down in the head's bob, and one on landing from the air.
func _footsteps(delta: float) -> void:
	if player == null or not is_instance_valid(player) or not player.is_inside_tree() or player.frozen:
		return
	if not player.is_on_floor():
		_air_time += delta
		return
	var landed := _air_time > 0.2
	_air_time = 0.0
	var phase := int(floor(float(player.get("_walk_bob")) / PI))
	var stepped := phase != _step_phase and Vector3(player.velocity.x, 0.0, player.velocity.z).length() >= STEP_SPEED
	_step_phase = phase
	if not (landed or stepped) or _step_wait > 0.0:
		return
	var level := -9.0 if bool(player.get("crouched")) else (2.0 if landed else 0.0)
	if _play_step(_step_sound(), level):
		_step_wait = STEP_GAP


func _step_sound() -> String:
	if player == null or not is_instance_valid(player) or not player.is_inside_tree():
		return "footsteps_grass"
	if player.water_deep > 0.05:
		return "footsteps_water"
	var space := player.get_world_3d().direct_space_state
	if space == null:
		return "footsteps_grass"
	var from := player.global_position + Vector3.UP * 0.25
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.2)
	ray.exclude = [player.get_rid()]
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return "footsteps_grass"
	var body: Object = hit.collider
	var part_id: int = int(body.get_meta("part_id", 0))
	if part_id != 0 and world != null:
		var kind: String = str(world.part(part_id).get("k", ""))
		return "footsteps_wood" if kind in WOOD_PARTS else "footsteps_stone"
	var tag: String = str(body.get_meta("tag", ""))
	if tag in WOOD_TAGS:
		return "footsteps_wood"
	if tag == "ramp" or tag == "bench":
		return "footsteps_stone"
	if tag == "land" and Geo.site_at(player.global_position) == "quarry":
		var local: Vector3 = player.global_position - Geo.origin("quarry")
		if local.z < -8.0 or player.global_position.y > 1.2:
			return "footsteps_stone"
	return "footsteps_grass"


func _machines() -> void:
	var here := ""
	if player != null and is_instance_valid(player) and player.is_inside_tree():
		here = Geo.site_at(player.global_position)
	if here == "":
		_stop_all_loops()
		return
	var live: Dictionary = {}
	for id: int in world.ids():
		var spec: Dictionary = world.part(id)
		if spec.is_empty():
			continue
		var at: Vector3 = world.pose(id).origin
		if here != "" and Geo.site_at(at) != here:
			continue
		var kind: String = str(spec.get("k", ""))
		var status: String = str(world.state(id).get("status", ""))
		var loop_name := _loop_for(kind, id, status)
		if loop_name != "":
			live[id] = true
			_keep_loop(id, loop_name, at)
		if _is_blocked(status):
			if not bool(_was_blocked.get(id, false)):
				_maybe_block(id, at)
			_was_blocked[id] = true
		else:
			_was_blocked[id] = false
	for id: int in _loops.keys():
		if not live.has(id) and not _pace.has(id):
			_stop_loop(id)
	for id: int in _was_blocked.keys():
		if world.part(id).is_empty():
			_was_blocked.erase(id)
			_blocked_until.erase(id)


## Carts and wagons rumble as fast as they go, and fall quiet when they stand.
func _rides(delta: float) -> void:
	var seen: Dictionary = {}
	for id: int in world.ids():
		var kind: String = str(world.part(id).get("k", ""))
		if not Library.RIDES.has(kind):
			continue
		seen[id] = true
		var at: Vector3 = world.pose(id).origin
		var moved: float = at.distance_to(_was_at.get(id, at))
		_was_at[id] = at
		# A jump is a thing being put somewhere, not rolling there.
		var speed := moved / delta if moved < 2.0 else 0.0
		var pace: float = lerpf(float(_pace.get(id, 0.0)), speed, 1.0 - exp(-delta * 8.0))
		if pace < 0.15:
			if _pace.erase(id):
				_stop_loop(id)
			continue
		_pace[id] = pace
		_keep_loop(id, Library.RIDES[kind], at)
		var voice: AudioStreamPlayer3D = _loops.get(id)
		if voice != null:
			voice.volume_db = _db(master_volume * machine_volume * clampf(pace / 2.5, 0.15, 1.0))
			voice.pitch_scale = clampf(0.75 + pace * 0.1, 0.75, 1.25 if pace < 5.0 else 1.25 + (pace - 5.0) * 0.05)
	for id: int in _was_at.keys():
		if not seen.has(id):
			_was_at.erase(id)
			_pace.erase(id)


func _loop_for(kind: String, id: int, status: String) -> String:
	match kind:
		"wheel":
			return "waterwheel" if world.speed(id) != 0.0 else ""
		"crusher":
			return "crusher" if world.speed(id) != 0.0 else ""
		"smelter":
			return "furnace" if status == "smelting" else ""
	return ""


func _is_blocked(status: String) -> bool:
	if status.begins_with("jammed") or status.begins_with("belt blocked"):
		return true
	if status.begins_with("stuck") or status.begins_with("too slow") \
			or status.begins_with("too fast") or status.begins_with("too heavy"):
		return true
	return status in BLOCKED


func _maybe_block(id: int, at: Vector3) -> void:
	var until: float = float(_blocked_until.get(id, 0.0))
	if _clock < until:
		return
	if _play_at("blocked_machine", at):
		_blocked_until[id] = _clock + BLOCK_GAP


func _keep_loop(id: int, sound_name: String, at: Vector3) -> void:
	var stream := stream_for(sound_name)
	if stream == null:
		_stop_loop(id)
		return
	var voice: AudioStreamPlayer3D = _loops.get(id)
	if voice == null or not is_instance_valid(voice):
		voice = AudioStreamPlayer3D.new()
		voice.name = "Loop%d" % id
		voice.max_distance = 42.0
		voice.unit_size = 6.0
		voice.bus = _bus_now
		add_child(voice)
		_loops[id] = voice
	if voice.is_inside_tree():
		voice.global_position = at
	else:
		voice.position = at
	voice.volume_db = _db(master_volume * machine_volume)
	if _loop_names.get(id) != sound_name or voice.stream != stream:
		voice.stop()
		voice.stream = stream
		_loop_names[id] = sound_name
	if not voice.playing:
		voice.play()


func _stop_loop(id: int) -> void:
	var voice: AudioStreamPlayer3D = _loops.get(id)
	_loops.erase(id)
	_loop_names.erase(id)
	if voice != null and is_instance_valid(voice):
		voice.stop()
		voice.queue_free()


func _stop_missing(ids: Array) -> void:
	var keep: Dictionary = {}
	for id: int in ids:
		keep[id] = true
	for id: int in _loops.keys():
		if not keep.has(id):
			_stop_loop(id)


func _stop_all_loops() -> void:
	for id: int in _loops.keys():
		_stop_loop(id)


func _play_step(sound_name: String, level := 0.0) -> bool:
	# Any footfall but the one just heard. It cuts off the last, so that none is ever dropped.
	_stop_named(sound_name)
	var take := (_step_i + randi_range(1, STEP_AT.size() - 1)) % STEP_AT.size()
	if _play_once(sound_name, 0.0, float(STEP_AT[take]), STEP_LEN):
		_step_i = take
		for one in _oneshots:
			if one.playing and one.stream == stream_for(sound_name):
				one.volume_db += level
		return true
	return false


## The ring of a pot helmet, or the thump of a body.
func play_fall(pot_helmet: bool) -> void:
	_play_once("lid_gong" if pot_helmet else "slam", 0.0)


## An axe biting into wood, and the whole tree coming down on the last blow.
func play_chop(at: Vector3, felled: bool) -> void:
	_chop_i = (_chop_i + randi_range(1, Library.CHOPS.size() - 1)) % Library.CHOPS.size()
	if _play_at(Library.CHOPS[_chop_i], at, randf_range(0.93, 1.07)):
		_mark("chop")
	if felled:
		_play_at("tree_fall", at)


func _play_dig(gap: float) -> bool:
	var take := (_dig_i + randi_range(1, DIG_AT.size() - 1)) % DIG_AT.size()
	if _play_once("digging", gap, float(DIG_AT[take]), DIG_LEN):
		_dig_i = take
		return true
	return false

func _cut_slices() -> void:
	for i in _oneshots.size():
		if _oneshot_until[i] > 0.0 and _clock >= _oneshot_until[i]:
			_oneshots[i].stop()
			_oneshot_until[i] = 0.0


func _play_once(sound_name: String, gap: float, from := 0.0, hold := 0.0) -> bool:
	var stream := stream_for(sound_name)
	if stream == null:
		return false
	if gap > 0.0:
		var wait := _place_wait if sound_name == "placing_part" else _dig_wait if sound_name == "digging" else 0.0
		if wait > 0.0:
			return false
	for one in _oneshots:
		if one.playing and one.stream == stream:
			return false
	for i in _oneshots.size():
		var one := _oneshots[i]
		if not one.playing:
			one.stream = stream
			one.volume_db = _db(master_volume * effects_volume)
			one.pitch_scale = randf_range(0.94, 1.06)
			one.play(from)
			var remain := maxf(stream.get_length() - from, 0.05)
			_oneshot_until[i] = _clock + (hold if hold > 0.0 else remain)
			_mark(sound_name)
			return true
	return false


func _play_at(sound_name: String, at: Vector3, pitch := 1.0) -> bool:
	var stream := stream_for(sound_name)
	if stream == null or not is_inside_tree():
		return false
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.max_distance = 42.0
	voice.pitch_scale = pitch
	voice.volume_db = _db(master_volume * effects_volume)
	add_child(voice)
	if voice.is_inside_tree():
		voice.global_position = at
	else:
		voice.position = at
	voice.finished.connect(voice.queue_free)
	voice.play()
	_mark(sound_name)
	return true


## The same sound from somebody else, a little way off.
func play_far(sound_name: String, at: Vector3) -> bool:
	var stream := stream_for(sound_name)
	if stream == null or not sound_name.begins_with("footsteps"):
		return _play_at(sound_name, at)
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.max_distance = 30.0
	voice.volume_db = _db(master_volume * effects_volume) - 4.0
	add_child(voice)
	voice.global_position = at
	voice.play(float(STEP_AT[randi() % STEP_AT.size()]))
	get_tree().create_timer(STEP_LEN).timeout.connect(voice.queue_free)
	_mark(sound_name)
	return true


## How loud a channel is now, in decibels.
func db(channel: String) -> float:
	return _db(master_volume * volume(channel))


func _mark(sound_name: String) -> void:
	last_played = sound_name
	play_counts[sound_name] = heard(sound_name) + 1


func _place_for_player() -> String:
	if player == null or not is_instance_valid(player) or world == null:
		return ""
	var p := player.position
	var site := Geo.site_at(p)
	if p.y < world.land_top(p.x, p.z) - 2.0 or (site == "yard" and p.x >= 9.5 and p.x <= 22.5 and p.z >= 8.5 and p.z <= 22.0 and p.y < 3.5):
		return "cave"
	match site:
		"cavern": return "cave"
		"workshop": return "mountain"
		_: return site


func _update_ambient(delta: float) -> void:
	var tod: float = clock.time_of_day if clock != null else 0.5
	var where := _place_for_player()
	var ears: Vector3 = player.position if where != "" else Vector3.ZERO
	places.rain = 0.0 if Rain.cold else Weather.much(Weather.Kind.RAIN)
	places.roofed = Rain.roofed
	places.update(delta, where, tod < 0.19 or tod > 0.82, ears, master_volume * effects_volume)
	music.update(delta, where, tod < 0.19 or tod > 0.82, master_volume * music_volume)

func _apply_volumes() -> void:
	var effects_db := _db(master_volume * effects_volume)
	var machine_db := _db(master_volume * machine_volume)
	for one in _oneshots:
		one.volume_db = effects_db
	for id: int in _loops:
		var voice: AudioStreamPlayer3D = _loops[id]
		if voice != null and is_instance_valid(voice):
			voice.volume_db = machine_db


func _db(linear: float) -> float:
	return -80.0 if linear <= 0.0001 else linear_to_db(linear)
