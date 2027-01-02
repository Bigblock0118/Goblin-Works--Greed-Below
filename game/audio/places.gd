extends Node3D
## The sound of wherever the listener is: looping stereo beds, and calls, drips and rockfalls at
## random moments from random directions. The mix is in places/places.json, and the sounds are
## built by tools/audio/places.py.

const FOLDER := "res://audio/places/%s.ogg"
const FADE_SECONDS := 2.5
## Ambience sits a little under the sounds the player makes.
const UNDER_DB := -3.0
const OFF_DB := -60.0
const THUNDER := ["thunder_0", "thunder_1", "thunder_2"]

var place := ""
var night := false
## How hard it rains here, from 0 to 1, and whether there is a roof over the listener.
var rain := 0.0
var roofed := false
## Beds that are playing or fading out, by name.
var beds: Dictionary = {}

var _mix: Dictionary = {}
var _gain: Dictionary = {}  # bed name -> how far it has faded in, 0 to 1
var _bed_db: Dictionary = {}
var _waits: Array[float] = []
var _thunder := 20.0  # Seconds until the next roll.
var _shots: Array[AudioStreamPlayer3D] = []
var _streams: Dictionary = {}
var _asked: Dictionary = {}  # Those that were asked for, and may still be loading.
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	_luck.randomize()
	_mix = JSON.parse_string(FileAccess.get_file_as_string("res://audio/places/places.json"))
	for i in 6:
		var voice := AudioStreamPlayer3D.new()
		# The distance is already in each recording, so only the direction comes from where it stands.
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.max_polyphony = 1
		add_child(voice)
		_shots.append(voice)


func stop() -> void:
	for voice in _shots:
		voice.stop()
	for bed: AudioStreamPlayer in beds.values():
		bed.stop()
		bed.queue_free()
	beds.clear()
	_gain.clear()
	_streams.clear()
	_asked.clear()
	place = ""


## Call every tick. An empty place is silence. Volume is 0 to 1.
func update(delta: float, where: String, is_night: bool, ears: Vector3, volume: float) -> void:
	if where != place or is_night != night:
		var moved := where != place
		place = where
		night = is_night
		if moved:
			_waits.clear()
			# Have its calls loaded before they are wanted.
			for group: Dictionary in _mix.get(place, {}).get("shots", []):
				for sound: String in group.names:
					_stream(sound)
	var wanted: Dictionary = {}
	var spec: Dictionary = _mix.get(place, {})
	for entry: Array in spec.get("beds", []):
		if _now(entry[2]):
			wanted[entry[0]] = float(entry[1])
	if rain > 0.02 and place != "" and place != "cave":
		wanted["rain_roof" if roofed else "rain"] = linear_to_db(rain) - 1.0
	var started := false  # One a tick, because finding the place to start from takes a while.
	for bed_name: String in wanted:
		_bed_db[bed_name] = wanted[bed_name]
		if not beds.has(bed_name) and not started:
			started = _start(bed_name)
	var base := -80.0 if volume <= 0.0001 else linear_to_db(volume) + UNDER_DB
	for bed_name: String in beds.keys():
		var gain := move_toward(float(_gain[bed_name]), 1.0 if wanted.has(bed_name) else 0.0, delta / FADE_SECONDS)
		_gain[bed_name] = gain
		var bed: AudioStreamPlayer = beds[bed_name]
		if gain <= 0.0 and not wanted.has(bed_name):
			bed.stop()
			bed.queue_free()
			beds.erase(bed_name)
			_gain.erase(bed_name)
			continue
		bed.volume_db = maxf(base + float(_bed_db[bed_name]) + linear_to_db(maxf(sin(gain * PI / 2.0), 0.001)), -80.0)
	_one_offs(delta, spec.get("shots", []), ears, base)
	if rain > 0.6 and place != "" and place != "cave":
		_thunder -= delta
		if _thunder <= 0.0:
			_thunder = _luck.randf_range(25.0, 80.0)
			_call_out(THUNDER, -3.0, ears, base)


func _now(when: String) -> bool:
	return when == "any" or (when == "night") == night


## False while it is still loading.
func _start(bed_name: String) -> bool:
	var stream := _stream(bed_name)
	if stream == null:
		return false
	(stream as AudioStreamOggVorbis).loop = true
	var bed := AudioStreamPlayer.new()
	bed.name = "Bed_" + bed_name
	bed.stream = stream
	bed.volume_db = OFF_DB
	add_child(bed)
	# Starting somewhere new each time keeps a short walk from always sounding the same.
	bed.play(_luck.randf_range(0.0, stream.get_length() * 0.8))
	beds[bed_name] = bed
	_gain[bed_name] = 0.0
	return true


func _one_offs(delta: float, groups: Array, ears: Vector3, base: float) -> void:
	while _waits.size() < groups.size():
		_waits.append(_luck.randf_range(0.5, float(groups[_waits.size()].every[0])))
	for i in groups.size():
		var group: Dictionary = groups[i]
		if not _now(group.when):
			continue
		_waits[i] -= delta
		if _waits[i] > 0.0:
			continue
		_waits[i] = _luck.randf_range(group.every[0], group.every[1])
		_call_out(group.names, float(group.db), ears, base)


## Plays one of these from somewhere around the listener.
func _call_out(names: Array, db: float, ears: Vector3, base: float) -> void:
	for voice in _shots:
		if not voice.playing:
			var turn := _luck.randf_range(0.0, TAU)
			voice.stream = _stream(names[_luck.randi() % names.size()])
			if voice.stream == null:
				return
			voice.position = ears + Vector3(cos(turn), _luck.randf_range(0.1, 0.5), sin(turn)) * 12.0
			voice.volume_db = base + db - _luck.randf_range(0.0, 5.0)
			voice.pitch_scale = _luck.randf_range(0.96, 1.04)
			voice.play()
			return


## For others that play one of these sounds. Null until it has loaded.
func fetch(sound: String) -> AudioStream:
	return _stream(sound)


## Null while it loads in the background, or if there is no such sound.
func _stream(sound: String) -> AudioStream:
	if _streams.has(sound):
		return _streams[sound]
	var path := FOLDER % sound
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_LOADED:
			_streams[sound] = ResourceLoader.load_threaded_get(path)
			return _streams[sound]
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return null
	if not ResourceLoader.exists(path):
		_streams[sound] = null
	elif _asked.has(sound):
		_streams[sound] = load(path)  # Another listener fetched it first, so it's loaded already.
	else:
		_asked[sound] = true
		ResourceLoader.load_threaded_request(path)
	return _streams.get(sound)
