extends Node
## Plays quarry sounds from the live world. Does not change commands, saves or co-op authority.
## Volume setters take 0 to 1 and are ready for a later settings menu.

const Geo := preload("res://geo.gd")
const Library := preload("res://audio/library.gd")

const WALK_SPEED := 0.45
const HEAR := 32.0
const DIG_GAP := 0.22
const PLACE_GAP := 0.12
const BLOCKED_GAP := 2.4
const SYNC_PARTS := 6  # More new parts than this is a load, example or join, not one click.
const SETTLE_FRAMES := 20  # Guest join/reconnect: swallow the first snapshot.

var world  # World, set by main.
var player: CharacterBody3D
var net: Node

var master_volume := 1.0
var sfx_volume := 1.0
var machine_volume := 1.0

## How many times each sound has started. Tests read this; gameplay does not.
var plays: Dictionary = {}

var _heard := false
var _known_ids: Dictionary = {}
var _known_land := ""
var _known_epoch := 0
var _guest_ready := false
var _settle := 0
var _steps := AudioStreamPlayer.new()
var _step_name := ""
var _oneshots: Dictionary = {}  # sound name -> AudioStreamPlayer
var _loops: Dictionary = {}  # part id -> AudioStreamPlayer3D
var _loop_names: Dictionary = {}  # part id -> sound name
var _last_dig := -10.0
var _last_place := -10.0
var _blocked_until: Dictionary = {}  # part id -> next allowed time
var _was_blocked: Dictionary = {}  # part id -> true while that blocked spell lasts
var _clock := 0.0


func _ready() -> void:
	_steps.name = "Footsteps"
	add_child(_steps)
	_apply_volumes()


func _physics_process(delta: float) -> void:
	follow(delta)


## Reads the world and player and starts or stops sounds. Safe to call from tests.
func follow(delta: float) -> void:
	_clock += delta
	if world == null:
		return
	if _waiting_for_guest():
		_remember()
		_stop_steps()
		_stop_all_loops()
		return
	if _settle > 0:
		_settle -= 1
		_remember()
		_sync_machines()
		_sync_steps()
		return
	if not _heard:
		_remember()
		_heard = true
		_sync_machines()
		_sync_steps()
		return
	_hear_build()
	_hear_dig()
	_sync_machines()
	_sync_steps()
	_apply_volumes()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_volumes()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_volumes()


func set_machine_volume(value: float) -> void:
	machine_volume = clampf(value, 0.0, 1.0)
	_apply_volumes()


func volumes() -> Dictionary:
	return {
		"master": master_volume,
		"sfx": sfx_volume,
		"machines": machine_volume,
	}


func play_count(sound_name: String) -> int:
	return int(plays.get(sound_name, 0))


func loop_count() -> int:
	var n := 0
	for id: int in _loops:
		var voice: AudioStreamPlayer3D = _loops[id]
		if is_instance_valid(voice) and voice.playing:
			n += 1
	return n


func looping(part_id: int) -> bool:
	var voice: AudioStreamPlayer3D = _loops.get(part_id)
	return voice != null and is_instance_valid(voice) and voice.playing


func footsteps_playing() -> bool:
	return _steps.playing


func footstep_sound() -> String:
	return _step_name


## Plays a named clip if it exists. Missing audio is ignored so the game keeps running.
func play_oneshot(sound_name: String, machine := false) -> bool:
	var stream := _stream(sound_name)
	if stream == null:
		return false
	var voice: AudioStreamPlayer = _oneshots.get(sound_name)
	if voice == null:
		voice = AudioStreamPlayer.new()
		voice.name = sound_name
		add_child(voice)
		_oneshots[sound_name] = voice
	if voice.playing:
		return false
	voice.stream = stream
	voice.volume_db = _db(_gain(machine))
	voice.play()
	_count(sound_name)
	return true


func _waiting_for_guest() -> bool:
	if net == null or not net.is_guest:
		return false
	if not net.connected():
		_guest_ready = false
		_heard = false
		return true
	if not _guest_ready:
		_guest_ready = true
		_heard = false
		_settle = SETTLE_FRAMES
		return true
	return false


func _remember() -> void:
	_known_ids.clear()
	if world == null:
		return
	for id in world.ids():
		_known_ids[int(id)] = true
	_known_land = world.land_checksum()
	_known_epoch = world.land_epoch
	_was_blocked.clear()


func _hear_build() -> void:
	if world.land_epoch != _known_epoch:
		_remember()
		_stop_all_loops()
		_settle = SETTLE_FRAMES
		return
	var fresh: Array[int] = []
	var now: Dictionary = {}
	for id in world.ids():
		var n := int(id)
		now[n] = true
		if not _known_ids.has(n):
			fresh.append(n)
	_known_ids = now
	if fresh.is_empty():
		return
	if fresh.size() > SYNC_PARTS:
		return
	if _clock - _last_place < PLACE_GAP:
		return
	if play_oneshot("placing_part"):
		_last_place = _clock


func _hear_dig() -> void:
	var land: String = world.land_checksum()
	if land == _known_land:
		return
	_known_land = land
	if _clock - _last_dig < DIG_GAP:
		return
	if play_oneshot("digging"):
		_last_dig = _clock


func _sync_steps() -> void:
	if player == null or not is_instance_valid(player):
		_stop_steps()
		return
	if player.frozen or not player.is_on_floor():
		_stop_steps()
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if speed < WALK_SPEED:
		_stop_steps()
		return
	var sound_name := _surface()
	var stream := _stream(sound_name)
	if stream == null:
		_stop_steps()
		return
	if _steps.playing and _step_name == sound_name:
		_steps.volume_db = _db(_gain(false))
		return
	_steps.stop()
	_steps.stream = _looped(stream)
	_steps.volume_db = _db(_gain(false))
	_steps.play()
	_step_name = sound_name
	_count(sound_name)


func _stop_steps() -> void:
	if _steps.playing:
		_steps.stop()
	_step_name = ""


func _surface() -> String:
	var space := player.get_world_3d().direct_space_state if player.is_inside_tree() else null
	if space == null:
		return "footsteps_grass"
	var from := player.global_position + Vector3.UP * 0.4
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.2)
	ray.exclude = [player.get_rid()]
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return _land_surface(player.global_position)
	var collider: Object = hit.collider
	var part_id: int = collider.get_meta("part_id", 0)
	if part_id != 0 and world != null:
		var kind: String = world.part(part_id).get("k", "")
		if kind in ["beam", "deck", "hinge", "bin"]:
			return "footsteps_wood"
		return "footsteps_stone"
	var tag: String = collider.get_meta("tag", "")
	if tag in ["steps", "ledge", "ramp", "bench"]:
		return "footsteps_wood"
	return _land_surface(hit.position)


func _land_surface(at: Vector3) -> String:
	var site := Geo.site_at(at)
	var local := at - Geo.origin(site)
	if site == "quarry" and (local.z < -9.5 or local.y > 2.2):
		return "footsteps_stone"
	return "footsteps_grass"


func _sync_machines() -> void:
	var keep: Dictionary = {}
	var here := player.global_position if player != null and is_instance_valid(player) else Vector3.ZERO
	for id in world.ids():
		var n := int(id)
		var spec: Dictionary = world.part(n)
		if spec.is_empty():
			continue
		var at: Vector3 = world.pose(n).origin
		if player != null and at.distance_to(here) > HEAR:
			_hear_blocked(n, spec, false)
			continue
		var loop_name := _loop_for(n, spec)
		if loop_name != "":
			keep[n] = true
			_keep_loop(n, loop_name, at)
		_hear_blocked(n, spec, true)
	for id: int in _loops.keys():
		if not keep.has(id):
			_drop_loop(id)
	for id: int in _was_blocked.keys():
		if world.part(id).is_empty():
			_was_blocked.erase(id)
			_blocked_until.erase(id)


func _loop_for(id: int, spec: Dictionary) -> String:
	var kind: String = spec.get("k", "")
	var status: String = world.state(id).get("status", "")
	if kind == "wheel" and absf(world.speed(id)) > 0.01:
		return "waterwheel"
	if kind == "crusher" and status == "crushing":
		return "crusher"
	if kind == "smelter" and status == "smelting":
		return "furnace"
	return ""


func _keep_loop(id: int, sound_name: String, at: Vector3) -> void:
	var voice: AudioStreamPlayer3D = _loops.get(id)
	if voice == null or not is_instance_valid(voice):
		voice = AudioStreamPlayer3D.new()
		voice.name = "Machine%d" % id
		voice.max_distance = HEAR
		voice.unit_size = 6.0
		add_child(voice)
		_loops[id] = voice
	voice.global_position = at
	voice.volume_db = _db(_gain(true))
	if voice.playing and _loop_names.get(id) == sound_name:
		return
	var stream := _stream(sound_name)
	if stream == null:
		voice.stop()
		return
	voice.stream = stream
	voice.play()
	_loop_names[id] = sound_name
	_count(sound_name)


func _drop_loop(id: int) -> void:
	var voice: AudioStreamPlayer3D = _loops.get(id)
	if voice != null and is_instance_valid(voice):
		voice.stop()
		voice.queue_free()
	_loops.erase(id)
	_loop_names.erase(id)


func _stop_all_loops() -> void:
	for id: int in _loops.keys():
		_drop_loop(id)


func _hear_blocked(id: int, spec: Dictionary, near: bool) -> void:
	var blocked := _is_blocked(world.state(id).get("status", ""))
	if not blocked:
		_was_blocked.erase(id)
		return
	if not near:
		_was_blocked[id] = true
		return
	if _was_blocked.get(id, false):
		return
	if _clock < float(_blocked_until.get(id, 0.0)):
		_was_blocked[id] = true
		return
	play_oneshot("blocked_machine", true)
	_was_blocked[id] = true
	_blocked_until[id] = _clock + BLOCKED_GAP


func _is_blocked(status: String) -> bool:
	return status.begins_with("jammed") or status.begins_with("stuck") \
			or status == "output full" or status == "full"


func _stream(sound_name: String) -> AudioStream:
	var path := Library.path_for(sound_name)
	if not ResourceLoader.exists(path):
		return null
	return Library.stream(sound_name)


func _looped(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = maxi(1, int(round(wav.get_length() * float(wav.mix_rate))))
		return wav
	return stream


func _gain(machine: bool) -> float:
	return master_volume * (machine_volume if machine else sfx_volume)


func _db(gain: float) -> float:
	return -80.0 if gain <= 0.0001 else linear_to_db(gain)


func _apply_volumes() -> void:
	_steps.volume_db = _db(_gain(false))
	for sound_name: String in _oneshots:
		var voice: AudioStreamPlayer = _oneshots[sound_name]
		if is_instance_valid(voice):
			voice.volume_db = _db(_gain(sound_name == "blocked_machine"))
	for id: int in _loops:
		var voice: AudioStreamPlayer3D = _loops[id]
		if is_instance_valid(voice):
			voice.volume_db = _db(_gain(true))


func _count(sound_name: String) -> void:
	plays[sound_name] = play_count(sound_name) + 1


func _exit_tree() -> void:
	_stop_steps()
	_stop_all_loops()
	for sound_name: String in _oneshots:
		var voice: AudioStreamPlayer = _oneshots[sound_name]
		if is_instance_valid(voice):
			voice.stop()
