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

## Creatures and weapons. make_creature_sounds.py makes these.
const DEEP: PackedStringArray = [
	"deep_rumble",
	"rock_burst",
	"slam",
	"grub_chitter",
	"grub_gnaw",
	"grub_squeal",
	"stalker_hiss",
	"stalker_shriek",
	"stalker_silk",
	"delver_snort",
	"delver_roar",
	"delver_grunt",
	"thwack",
	"plate_clank",
	"skillet_clang",
	"lid_gong",
	"boot_spring",
	"kettle_scream",
	"jar_splat",
	"keg_blast",
	"throw_whoosh",
	"oak_crack",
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
