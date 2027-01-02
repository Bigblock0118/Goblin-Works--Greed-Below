extends SceneTree
## Writes the Goblinworks sound library as 16-bit mono WAV files.
## godot --headless --path game --script res://audio/make_sounds.gd

const RATE := 22050
const PEAK := 0.86

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var folder := ProjectSettings.globalize_path("res://audio")
	DirAccess.make_dir_recursive_absolute(folder)
	_write(folder.path_join("footsteps_grass.wav"), _footsteps_grass())
	_write(folder.path_join("footsteps_stone.wav"), _footsteps_stone())
	_write(folder.path_join("footsteps_wood.wav"), _footsteps_wood())
	_write(folder.path_join("digging.wav"), _digging())
	_write(folder.path_join("placing_part.wav"), _placing_part())
	_write(folder.path_join("wood_creaking.wav"), _wood_creaking())
	_write(folder.path_join("waterwheel.wav"), _waterwheel())
	_write(folder.path_join("crusher.wav"), _crusher())
	_write(folder.path_join("furnace.wav"), _furnace())
	_write(folder.path_join("blocked_machine.wav"), _blocked_machine())
	_write(folder.path_join("goblin_grunts.wav"), _goblin_grunts())
	_write(folder.path_join("ambient_cave.wav"), _ambient_cave())
	_write(folder.path_join("ambient_yard.wav"), _ambient_yard())
	_write(folder.path_join("ambient_quarry.wav"), _ambient_quarry())
	_write(folder.path_join("ambient_grove.wav"), _ambient_grove())
	print("Wrote 15 sounds to ", folder)
	quit()


func _footsteps_grass() -> PackedFloat32Array:
	rng.seed = 11
	var out := _silence(1.15)
	for i in 3:
		var step := _grass_step()
		_mix(out, step, int((0.06 + i * 0.36) * RATE), 1.0 if i != 1 else 0.92)
	return _normalize(out)


func _footsteps_stone() -> PackedFloat32Array:
	rng.seed = 22
	var out := _silence(1.15)
	for i in 3:
		var step := _stone_step()
		_mix(out, step, int((0.06 + i * 0.36) * RATE), 1.0 if i != 1 else 0.9)
	return _normalize(out)


func _footsteps_wood() -> PackedFloat32Array:
	rng.seed = 33
	var out := _silence(1.15)
	for i in 3:
		var step := _wood_step()
		_mix(out, step, int((0.06 + i * 0.36) * RATE), 1.0 if i != 1 else 0.88)
	return _normalize(out)


func _digging() -> PackedFloat32Array:
	rng.seed = 44
	var out := _silence(1.7)
	_mix(out, _shovel_bite(0.0), int(0.04 * RATE), 1.0)
	_mix(out, _shovel_bite(0.7), int(0.58 * RATE), 0.95)
	_mix(out, _dirt_toss(), int(1.12 * RATE), 0.9)
	return _normalize(out)


func _placing_part() -> PackedFloat32Array:
	rng.seed = 55
	var out := _silence(0.55)
	_mix(out, _wood_thunk(), 0, 1.0)
	_mix(out, _iron_tap(), int(0.07 * RATE), 0.55)
	return _normalize(out)


func _wood_creaking() -> PackedFloat32Array:
	rng.seed = 66
	var n := int(1.45 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var grit := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / 1.45
		var freq := 92.0 + 38.0 * sin(u * TAU * 1.15) + 11.0 * sin(u * TAU * 3.4)
		phase += freq / RATE
		var stick := 0.55 + 0.45 * sin(u * TAU * 7.0 + sin(u * 18.0))
		var tone := sin(phase * TAU) * 0.55 + sin(phase * TAU * 2.03) * 0.18
		grit = grit * 0.86 + (rng.randf() * 2.0 - 1.0) * 0.14
		var body := (tone + grit * 0.22) * stick
		var env := _adsr(u, 0.08, 0.18, 0.72, 0.22)
		out[i] = body * env
	return _normalize(_lowpass(out, 0.28))


func _waterwheel() -> PackedFloat32Array:
	rng.seed = 77
	var seconds := 2.4
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var water := 0.0
	var rumble := 0.0
	for i in n:
		var t := float(i) / RATE
		water = water * 0.72 + (rng.randf() * 2.0 - 1.0) * 0.28
		rumble = rumble * 0.96 + (rng.randf() * 2.0 - 1.0) * 0.04
		var splash := 0.0
		for p in 4:
			# Four paddle dips, evenly spaced around one turn.
			var phase := fmod(t + float(p) * seconds / 4.0, seconds)
			if phase < 0.16:
				var e := 1.0 - phase / 0.16
				splash += water * e * e * 0.55
		var creak := sin(t * TAU * 1.7) * 0.04 * (0.6 + 0.4 * sin(t * TAU * 0.8))
		var axle := sin(t * TAU * 48.0) * 0.03
		out[i] = water * 0.18 + rumble * 0.35 + splash + creak + axle
	return _normalize(_loop_crossfade(out, int(0.08 * RATE)))


func _crusher() -> PackedFloat32Array:
	rng.seed = 88
	var seconds := 1.6
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var grind := 0.0
	for i in n:
		var t := float(i) / RATE
		grind = grind * 0.8 + (rng.randf() * 2.0 - 1.0) * 0.2
		var jaw := 0.0
		for k in 2:
			var phase := fmod(t + float(k) * seconds / 2.0, seconds)
			if phase < 0.22:
				var e := exp(-phase * 18.0)
				jaw += sin(phase * TAU * 70.0) * e * 0.7
				jaw += grind * e * 0.85
				jaw += sin(phase * TAU * 210.0) * e * 0.2
		var mill := grind * 0.16 * (0.7 + 0.3 * sin(t * TAU * 9.0))
		out[i] = jaw + mill + sin(t * TAU * 36.0) * 0.04
	return _normalize(_loop_crossfade(_lowpass(out, 0.42), int(0.06 * RATE)))


func _furnace() -> PackedFloat32Array:
	rng.seed = 99
	var seconds := 2.6
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var roar := 0.0
	var air := 0.0
	var crackle_wait := 0
	for i in n:
		var t := float(i) / RATE
		roar = roar * 0.985 + (rng.randf() * 2.0 - 1.0) * 0.015
		air = air * 0.6 + (rng.randf() * 2.0 - 1.0) * 0.4
		var crack := 0.0
		if crackle_wait <= 0 and rng.randf() < 0.012:
			crackle_wait = rng.randi_range(80, 280)
			crack = (rng.randf() * 2.0 - 1.0) * rng.randf_range(0.35, 0.8)
		elif crackle_wait > 0:
			crackle_wait -= 1
			crack = (rng.randf() * 2.0 - 1.0) * 0.08 * exp(-float(40 - mini(crackle_wait, 40)) * 0.02)
		var flicker := 0.75 + 0.25 * sin(t * TAU * 3.1 + sin(t * 11.0))
		out[i] = roar * 1.4 * flicker + air * 0.07 * flicker + crack
	return _normalize(_loop_crossfade(_lowpass(out, 0.22), int(0.1 * RATE)))


func _blocked_machine() -> PackedFloat32Array:
	rng.seed = 111
	var out := _silence(0.85)
	_mix(out, _clunk(), 0, 1.0)
	_mix(out, _rattle(), int(0.09 * RATE), 0.8)
	_mix(out, _hiss(), int(0.18 * RATE), 0.55)
	return _normalize(out)


func _goblin_grunts() -> PackedFloat32Array:
	rng.seed = 122
	var out := _silence(1.55)
	_mix(out, _grunt(118.0, 0.22, 0.0), int(0.05 * RATE), 1.0)
	_mix(out, _grunt(142.0, 0.16, 0.4), int(0.42 * RATE), 0.9)
	_mix(out, _grunt(96.0, 0.28, 0.8), int(0.78 * RATE), 1.0)
	_mix(out, _grunt(130.0, 0.18, 0.2), int(1.22 * RATE), 0.85)
	return _normalize(out)


func _grass_step() -> PackedFloat32Array:
	var n := int(0.22 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rustle := 0.0
	for i in n:
		var t := float(i) / RATE
		var thud := sin(t * TAU * 78.0) * exp(-t * 22.0) * 0.55
		rustle = rustle * 0.45 + (rng.randf() * 2.0 - 1.0) * 0.55
		var blades := rustle * exp(-t * 14.0) * 0.7
		out[i] = thud + blades
	return _highpass(_lowpass(out, 0.55), 0.08)


func _stone_step() -> PackedFloat32Array:
	var n := int(0.18 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var grit := 0.0
	for i in n:
		var t := float(i) / RATE
		var click := sin(t * TAU * 1900.0) * exp(-t * 70.0) * 0.45
		var knock := sin(t * TAU * 240.0) * exp(-t * 28.0) * 0.5
		grit = grit * 0.3 + (rng.randf() * 2.0 - 1.0) * 0.7
		out[i] = click + knock + grit * exp(-t * 40.0) * 0.35
	return out


func _wood_step() -> PackedFloat32Array:
	var n := int(0.24 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var hollow := sin(t * TAU * 165.0) * exp(-t * 16.0) * 0.62
		var board := sin(t * TAU * 410.0) * exp(-t * 22.0) * 0.28
		var heel := sin(t * TAU * 90.0) * exp(-t * 18.0) * 0.3
		var tap := (rng.randf() * 2.0 - 1.0) * exp(-t * 55.0) * 0.2
		out[i] = hollow + board + heel + tap
	return _lowpass(out, 0.5)


func _shovel_bite(offset: float) -> PackedFloat32Array:
	var n := int(0.42 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var scrape := 0.0
	for i in n:
		var t := float(i) / RATE
		var cut := 0.0
		if t < 0.08:
			cut = sin(t * TAU * (320.0 + offset * 40.0)) * (1.0 - t / 0.08) * 0.4
		scrape = scrape * 0.55 + (rng.randf() * 2.0 - 1.0) * 0.45
		var earth := scrape * sin(minf(t / 0.28, 1.0) * PI) * 0.7
		out[i] = cut + earth
	return _lowpass(out, 0.38)


func _dirt_toss() -> PackedFloat32Array:
	var n := int(0.4 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var dust := 0.0
	for i in n:
		var t := float(i) / RATE
		dust = dust * 0.5 + (rng.randf() * 2.0 - 1.0) * 0.5
		var fall := 0.0
		if t > 0.08:
			fall = dust * exp(-(t - 0.08) * 9.0)
		out[i] = fall * 0.8 + sin(t * TAU * 60.0) * exp(-t * 20.0) * 0.15
	return _lowpass(out, 0.45)


func _wood_thunk() -> PackedFloat32Array:
	var n := int(0.28 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(t * TAU * 140.0) * exp(-t * 18.0) * 0.7
		out[i] += sin(t * TAU * 280.0) * exp(-t * 26.0) * 0.25
		out[i] += (rng.randf() * 2.0 - 1.0) * exp(-t * 60.0) * 0.18
	return out


func _iron_tap() -> PackedFloat32Array:
	var n := int(0.16 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(t * TAU * 1450.0) * exp(-t * 32.0) * 0.4
		out[i] += sin(t * TAU * 2180.0) * exp(-t * 40.0) * 0.2
	return out


func _clunk() -> PackedFloat32Array:
	var n := int(0.2 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(t * TAU * 95.0) * exp(-t * 20.0) * 0.8
		out[i] += sin(t * TAU * 310.0) * exp(-t * 35.0) * 0.35
		out[i] += (rng.randf() * 2.0 - 1.0) * exp(-t * 80.0) * 0.25
	return out


func _rattle() -> PackedFloat32Array:
	var n := int(0.45 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var gate := 0.0
		var beat := fmod(t * 18.0, 1.0)
		if beat < 0.18:
			gate = (rng.randf() * 2.0 - 1.0) * (1.0 - beat / 0.18)
		out[i] = gate * exp(-t * 3.2) * 0.55 + sin(t * TAU * 760.0) * gate * 0.2
	return out


func _hiss() -> PackedFloat32Array:
	var n := int(0.4 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var air := 0.0
	for i in n:
		var t := float(i) / RATE
		air = air * 0.2 + (rng.randf() * 2.0 - 1.0) * 0.8
		out[i] = air * _adsr(t / 0.4, 0.05, 0.2, 0.4, 0.35) * 0.45
	return _highpass(out, 0.35)


func _grunt(base_hz: float, length: float, color: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var noise := 0.0
	var f1 := 420.0 + color * 80.0
	var f2 := 980.0 + color * 120.0
	var y1 := 0.0
	var y2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var freq := base_hz * (1.08 - 0.28 * u) + 8.0 * sin(t * TAU * 7.0)
		phase += freq / RATE
		var pulse := 0.0
		var p := fmod(phase, 1.0)
		if p < 0.18:
			pulse = sin(p / 0.18 * PI)
		noise = noise * 0.4 + (rng.randf() * 2.0 - 1.0) * 0.6
		var source := pulse * 0.85 + noise * 0.12
		y1 = _reson(y1, source * (0.7 + 0.3 * sin(t * TAU * f1)), 0.18)
		y2 = _reson(y2, source * (0.7 + 0.3 * sin(t * TAU * f2)), 0.12)
		var env := _adsr(u, 0.08, 0.2, 0.55, 0.28)
		out[i] = (y1 * 0.7 + y2 * 0.35 + pulse * 0.15) * env
	return _lowpass(out, 0.4)


func _reson(prev: float, x: float, q: float) -> float:
	return prev * (1.0 - q) + x * q


func _silence(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


func _mix(dst: PackedFloat32Array, src: PackedFloat32Array, at: int, gain: float) -> void:
	for i in src.size():
		var j := at + i
		if j >= 0 and j < dst.size():
			dst[j] += src[i] * gain


func _adsr(u: float, a: float, d: float, s: float, r: float) -> float:
	if u < a:
		return u / a
	if u < a + d:
		return 1.0 - (1.0 - s) * ((u - a) / d)
	if u < 1.0 - r:
		return s
	return s * (1.0 - (u - (1.0 - r)) / r)


func _lowpass(src: PackedFloat32Array, alpha: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(src.size())
	var y := 0.0
	for i in src.size():
		y += alpha * (src[i] - y)
		out[i] = y
	return out


func _highpass(src: PackedFloat32Array, alpha: float) -> PackedFloat32Array:
	var low := _lowpass(src, alpha)
	var out := PackedFloat32Array()
	out.resize(src.size())
	for i in src.size():
		out[i] = src[i] - low[i]
	return out


func _loop_crossfade(src: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var out := src.duplicate()
	var n := out.size()
	fade = mini(fade, n / 4)
	for i in fade:
		var w := float(i) / float(fade)
		var a := out[i]
		var b := out[n - fade + i]
		out[i] = b * (1.0 - w) + a * w
		out[n - fade + i] = a * (1.0 - w) + b * w
	return out


func _normalize(src: PackedFloat32Array) -> PackedFloat32Array:
	var peak := 0.0001
	for s in src:
		peak = maxf(peak, absf(s))
	var gain := PEAK / peak
	var out := PackedFloat32Array()
	out.resize(src.size())
	for i in src.size():
		out[i] = clampf(src[i] * gain, -1.0, 1.0)
	return out


func _write(path: String, samples: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(round(samples[i] * 32767.0)))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write %s" % path)
		return
	var data_size := data.size()
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data_size)
	file.store_buffer("WAVE".to_ascii_buffer())
	file.store_buffer("fmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1)
	file.store_16(1)
	file.store_32(RATE)
	file.store_32(RATE * 2)
	file.store_16(2)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data_size)
	file.store_buffer(data)


func _amb_loop(src: PackedFloat32Array) -> PackedFloat32Array:
	var n := src.size()
	var fade := mini(int(0.45 * RATE), n / 4)
	var out := src.duplicate()
	for i in fade:
		var w := float(i) / float(fade)
		var a := src[i]
		var b := src[n - fade + i]
		out[i] = b * (1.0 - w) + a * w
		out[n - fade + i] = a * (1.0 - w) + b * w
	return _normalize(out)


func _add_drip(out: PackedFloat32Array, start_sec: float, freq: float, vol: float) -> void:
	var start := int(start_sec * RATE)
	var dur := int(0.45 * RATE)
	var phase := 0.0
	for k in dur:
		var idx := start + k
		if idx >= out.size():
			break
		var t := float(k) / float(RATE)
		var env := exp(-t * 14.0) * (1.0 - exp(-t * 220.0))
		phase += TAU * (freq * (1.0 + 0.35 * exp(-t * 28.0))) / float(RATE)
		out[idx] += sin(phase) * env * vol
	# Faint echo.
	var echo_start := start + int(0.19 * RATE)
	phase = 0.0
	for k in int(0.32 * RATE):
		var idx := echo_start + k
		if idx >= out.size():
			break
		var t := float(k) / float(RATE)
		var env := exp(-t * 12.0) * (1.0 - exp(-t * 160.0))
		phase += TAU * (freq * 0.98) / float(RATE)
		out[idx] += sin(phase) * env * vol * 0.32


func _ambient_cave() -> PackedFloat32Array:
	rng.seed = 201
	var n := int(6.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.985 + white * 0.015
		lp2 = lp2 * 0.96 + lp1 * 0.04
		var draft := 0.75 + 0.25 * sin(t * TAU / 6.0)
		var hum := sin(t * TAU * 48.0) * 0.08 + sin(t * TAU * 72.0) * 0.04
		out[i] = lp2 * 1.8 * draft + hum * 0.25
	_add_drip(out, 0.75, 1180.0, 0.32)
	_add_drip(out, 2.20, 940.0, 0.24)
	_add_drip(out, 3.85, 1340.0, 0.28)
	_add_drip(out, 5.10, 1060.0, 0.20)
	return _amb_loop(out)


func _ambient_yard() -> PackedFloat32Array:
	rng.seed = 202
	var n := int(6.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var hp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.93 + white * 0.07
		hp = hp * 0.992 + lp * 0.008
		var breeze := 0.45 + 0.45 * sin(t * TAU / 6.0) + 0.15 * sin(t * TAU * 2.0 / 6.0 + 1.1)
		out[i] = (lp - hp) * breeze * 0.9
	# Three distant birdsong chirps.
	for chirp: Array in [[1.1, 2400.0, 0.16], [2.9, 2850.0, 0.13], [4.5, 2250.0, 0.15]]:
		var start := int(float(chirp[0]) * RATE)
		var base_f := float(chirp[1])
		var vol := float(chirp[2])
		var phase := 0.0
		for k in int(0.18 * RATE):
			var idx := start + k
			if idx >= n:
				break
			var t := float(k) / float(RATE)
			var env := sin(PI * t / 0.18)
			var f := base_f + 420.0 * sin(t * 42.0) + 280.0 * (t / 0.18)
			phase += TAU * f / float(RATE)
			out[idx] += sin(phase) * env * vol
	return _amb_loop(out)


func _ambient_quarry() -> PackedFloat32Array:
	rng.seed = 203
	var n := int(6.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp_stream := 0.0
	var lp_breeze := 0.0
	var hp_stream := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp_stream = lp_stream * 0.82 + white * 0.18
		hp_stream = hp_stream * 0.985 + lp_stream * 0.015
		lp_breeze = lp_breeze * 0.96 + white * 0.04
		var babble := 0.72 + 0.18 * sin(t * TAU * 3.0 / 6.0) + 0.10 * sin(t * TAU * 7.0 / 6.0 + 0.7)
		var wind := 0.4 + 0.35 * sin(t * TAU / 6.0 + 1.4)
		out[i] = (lp_stream - hp_stream) * babble * 0.85 + lp_breeze * wind * 0.6
	return _amb_loop(out)


func _ambient_grove() -> PackedFloat32Array:
	rng.seed = 204
	var n := int(6.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.97 + white * 0.03
		lp2 = lp2 * 0.94 + lp1 * 0.06
		var swell := 0.65 + 0.35 * sin(t * TAU / 6.0 + 0.8)
		var hum := sin(t * TAU * 62.0) * 0.05 + sin(t * TAU * 93.0) * 0.03
		out[i] = lp2 * 1.4 * swell + hum * 0.2
	_add_drip(out, 0.9, 880.0, 0.22)
	_add_drip(out, 2.7, 1120.0, 0.18)
	_add_drip(out, 4.4, 960.0, 0.24)
	return _amb_loop(out)
