extends Node
## Sparse cues for dawn, dusk, crafting and ingot milestones. A bell for dawn and dusk and an anvil
## for the rest (tools/audio/foley_sounds.py), with soft synthesized chords if a file is missing.

const RATE := 22050

var _player := AudioStreamPlayer.new()
var _cues: Dictionary = {}
var _volume := 0.5


func _ready() -> void:
	_player.name = "MusicCuePlayer"
	add_child(_player)
	_cues["dawn"] = _make_chord([220.0, 277.2, 329.6, 440.0], 2.2, 0.20)
	_cues["dusk"] = _make_chord([196.0, 233.1, 293.7, 392.0], 2.6, 0.18)
	_cues["milestone"] = _make_arpeggio([261.6, 329.6, 392.0, 523.3], 0.14, 1.4, 0.22)
	_cues["craft"] = _make_arpeggio([329.6, 440.0], 0.08, 0.55, 0.18)
	for cue: String in _cues.keys():
		var recorded := "res://audio/cue_%s.wav" % cue
		if ResourceLoader.exists(recorded):
			_cues[cue] = load(recorded)


func set_volume(linear: float) -> void:
	_volume = clampf(linear, 0.0, 1.0)
	_player.volume_db = -80.0 if _volume <= 0.001 else linear_to_db(_volume)


func play_cue(cue_name: String) -> void:
	if _volume <= 0.001 or not _cues.has(cue_name) or _player.playing:
		return
	_player.stream = _cues[cue_name]
	_player.play()


func _make_chord(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var samples: int = int(RATE * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t: float = float(i) / float(RATE)
		var env: float = minf(t / 0.18, 1.0) * pow(maxf(0.0, 1.0 - t / dur), 1.8)
		var v: float = 0.0
		for f_v: Variant in freqs:
			var f: float = float(f_v)
			v += sin(TAU * f * t) * 0.65 + sin(TAU * f * 2.0 * t) * 0.25
		v = v / float(freqs.size()) * amp * env
		data.encode_s16(i * 2, clampi(int(v * 32767.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav


func _make_arpeggio(freqs: Array, spacing: float, dur: float, amp: float) -> AudioStreamWAV:
	var samples: int = int(RATE * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t: float = float(i) / float(RATE)
		var v: float = 0.0
		for ni in freqs.size():
			var nt: float = t - float(ni) * spacing
			if nt >= 0.0:
				var f: float = float(freqs[ni])
				var env: float = minf(nt / 0.015, 1.0) * exp(-nt * 4.0)
				v += (sin(TAU * f * nt) * 0.72 + sin(TAU * f * 2.0 * nt) * 0.22) * env
		v = v / maxf(1.0, float(freqs.size()) * 0.65) * amp
		data.encode_s16(i * 2, clampi(int(v * 32767.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
