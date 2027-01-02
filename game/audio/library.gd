extends RefCounted
## Named sounds for the quarry. Streams live next to this script.

const FOLDER := "res://audio/%s.wav"

const NAMES: PackedStringArray = [
	"footsteps_grass",
	"footsteps_stone",
	"footsteps_wood",
	"digging",
	"placing_part",
	"wood_creaking",
	"waterwheel",
	"crusher",
	"furnace",
	"blocked_machine",
	"goblin_grunts",
]

const AMBIENT: PackedStringArray = [
	"ambient_cave",
	"ambient_yard",
	"ambient_quarry",
	"ambient_grove",
]

const LOOPS: PackedStringArray = [
	"waterwheel",
	"crusher",
	"furnace",
	"ambient_cave",
	"ambient_yard",
	"ambient_quarry",
	"ambient_grove",
]


static func path_for(sound_name: String) -> String:
	return FOLDER % sound_name


static func stream(sound_name: String) -> AudioStream:
	var path := path_for(sound_name)
	if not ResourceLoader.exists(path):
		push_error("No sound called '%s' in res://audio." % sound_name)
		return null
	var loaded := load(path) as AudioStream
	if loaded is AudioStreamWAV and sound_name in LOOPS:
		var wav := (loaded as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		# Imported clips may be QOA, so count samples from length, not raw bytes.
		wav.loop_end = maxi(1, int(round(wav.get_length() * float(wav.mix_rate))))
		return wav
	return loaded
