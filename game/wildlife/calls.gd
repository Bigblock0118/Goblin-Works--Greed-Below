extends RefCounted
## Animal calls. Recordings where there are some (built by tools/audio/places.py), and otherwise
## synthesized when first wanted.

const RATE := 22050
## The recording for each call; variants take them in turn.
const RECORDED := {
	"chirp": ["robin_0", "robin_1"],
	"caw": ["crow_0", "crow_1"],
	"hoot": ["owl_0", "owl_1"],
	"cricket": ["cricket_0", "cricket_1", "cricket_2"],
	"cry": ["cry"],
	"flutter": ["flutter"],
}

static var _made: Dictionary = {}


## "chirp" (three songs), "caw", "cry" (a hawk), "hoot" (an owl) or "flutter" (wings taking off).
static func stream(sound: String, variant := 0) -> AudioStream:
	if RECORDED.has(sound):
		var takes: Array = RECORDED[sound]
		return load("res://audio/places/%s.ogg" % takes[variant % takes.size()])
	var key := "%s%d" % [sound, variant]
	if not _made.has(key):
		var luck := RandomNumberGenerator.new()
		luck.seed = hash(key)
		var samples: PackedFloat32Array
		match sound:
			"chirp": samples = _chirp(luck)
			"caw": samples = _caw(luck)
			"cry": samples = _cry(luck)
			"hoot": samples = _hoot(luck)
			_: samples = _flutter(luck)
		var bytes := PackedByteArray()
		bytes.resize(samples.size() * 2)
		for i in samples.size():
			bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.data = bytes
		_made[key] = wav
	return _made[key]


## Adds one whistled note that slides from one pitch to another.
static func _note(out: PackedFloat32Array, at: float, long: float, from: float, to: float, loud: float, wobble := 0.0) -> void:
	var first := int(at * RATE)
	var count := int(long * RATE)
	var phase := 0.0
	for i in count:
		if first + i >= out.size():
			return
		var u := float(i) / count
		phase += (lerpf(from, to, u) + sin(u * long * TAU * 32.0) * wobble) / RATE
		out[first + i] += (sin(phase * TAU) + sin(phase * TAU * 2.0) * 0.12) * pow(sin(u * PI), 1.4) * loud


static func _silence(long: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(long * RATE))
	return out


static func _chirp(luck: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _silence(1.1)
	var at := 0.02
	var pitch := luck.randf_range(2800.0, 4400.0)
	for i in luck.randi_range(3, 7):
		var long := luck.randf_range(0.035, 0.1)
		var from := pitch * luck.randf_range(0.8, 1.25)
		_note(out, at, long, from, from * luck.randf_range(0.7, 1.4), 0.45, luck.randf_range(0.0, 220.0))
		at += long + luck.randf_range(0.02, 0.09)
	return out


## A rough bark: a low buzzing tone with noise on it.
static func _caw(luck: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _silence(1.15)
	var at := 0.02
	for call in luck.randi_range(2, 3):
		var count := int(0.24 * RATE)
		var phase := 0.0
		var rasp := 0.0
		for i in count:
			var u := float(i) / count
			phase += lerpf(610.0, 470.0, u) / RATE
			rasp = lerpf(rasp, luck.randf_range(-1.0, 1.0), 0.35)
			var buzz := 0.0
			for h in range(1, 7):
				buzz += sin(phase * TAU * h) * (1.0 if h == 2 or h == 3 else 0.35) / 2.4
			var shape := minf(u * 14.0, 1.0) * pow(1.0 - u, 0.7)
			out[int(at * RATE) + i] += (buzz * (0.65 + rasp * 0.9) + rasp * 0.25) * shape * 0.5
		at += luck.randf_range(0.32, 0.42)
	return out


static func _cry(_luck: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _silence(1.3)
	_note(out, 0.02, 0.18, 2300.0, 3100.0, 0.35)
	_note(out, 0.2, 1.0, 3100.0, 1900.0, 0.35, 90.0)
	return out


static func _hoot(_luck: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _silence(2.2)
	_note(out, 0.05, 0.5, 390.0, 370.0, 0.5, 4.0)
	_note(out, 0.95, 0.16, 360.0, 360.0, 0.3)
	_note(out, 1.2, 0.8, 385.0, 340.0, 0.5, 7.0)
	return out


static func _flutter(luck: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _silence(0.9)
	var soft := 0.0
	var at := 0.0
	for beat in 12:
		var count := int(0.035 * RATE)
		for i in count:
			var u := float(i) / count
			soft = lerpf(soft, luck.randf_range(-1.0, 1.0), 0.22)
			if int(at * RATE) + i < out.size():
				out[int(at * RATE) + i] += soft * sin(u * PI) * (1.0 - beat / 14.0) * 1.3
		at += 0.05 + beat * 0.003
	return out
