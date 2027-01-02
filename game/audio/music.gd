extends Node
## Music now and then, under the ambience: one dark loop fades in, plays for about a minute and
## fades away, and a few minutes of quiet follow. What plays depends on where the listener is.
## Loops: Ironchest's dungeon music (CC0), see SOURCES.txt.

const FOLDER := "res://audio/music/%s.ogg"
const POOLS := {
	"day": ["day_1", "night_2"],
	"night": ["night_1", "night_2"],
	"deep": ["deep_1", "deep_2"],
}
const FIRST_WAIT := Vector2(20.0, 45.0)
const QUIET := Vector2(150.0, 300.0)
const PLAY_AT_LEAST := 70.0
const FADE_IN := 6.0
const FADE_OUT := 8.0

var pool := ""
var playing_name := ""
## Seconds of quiet left before the next loop. Tests set it to skip the wait.
var wait := 0.0

var _player := AudioStreamPlayer.new()
var _gain := 0.0
var _loading := ""  # The loop that is being loaded.
var _left := 0.0
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	_luck.randomize()
	_player.name = "Loop"
	add_child(_player)
	wait = _luck.randf_range(FIRST_WAIT.x, FIRST_WAIT.y)


func stop() -> void:
	_player.stop()
	_loading = ""
	playing_name = ""
	_gain = 0.0


## Call every tick. An empty place is silence. Volume is 0 to 1.
func update(delta: float, place: String, night: bool, volume: float) -> void:
	var now := "" if place == "" else "deep" if place == "cave" else "night" if night else "day"
	if now != pool:
		# Music belonging somewhere else fades away rather than following along.
		if playing_name != "":
			_left = minf(_left, FADE_OUT)
		pool = now
		wait = minf(wait, _luck.randf_range(FIRST_WAIT.x, FIRST_WAIT.y))
	if _loading != "":
		_play_loaded()
		return
	if playing_name == "":
		if pool == "" or volume <= 0.0001:
			return
		wait -= delta
		if wait <= 0.0:
			_start()
		return
	_left -= delta
	_gain = move_toward(_gain, 0.0 if _left <= FADE_OUT else 1.0, delta / (FADE_OUT if _left <= FADE_OUT else FADE_IN))
	_player.volume_db = -80.0 if volume <= 0.0001 else maxf(linear_to_db(volume * maxf(_gain, 0.001)), -80.0)
	if _left <= 0.0:
		stop()
		wait = _luck.randf_range(QUIET.x, QUIET.y)


func _start() -> void:
	var names: Array = POOLS[pool]
	var pick: String = names[_luck.randi() % names.size()]
	if ResourceLoader.load_threaded_request(FOLDER % pick) == OK:
		playing_name = pick
		_loading = pick


## Starts it once it has loaded in the background.
func _play_loaded() -> void:
	var path := FOLDER % _loading
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_loading = ""
	var stream := ResourceLoader.load_threaded_get(path) as AudioStreamOggVorbis
	if stream == null:
		playing_name = ""
		wait = QUIET.x
		return
	stream.loop = true
	_left = maxf(stream.get_length(), PLAY_AT_LEAST)
	_gain = 0.0
	_player.stream = stream
	_player.volume_db = -80.0
	_player.play()
