extends Control
## Hear every sound in the library. Open this scene and press F6.
## Keys 1-9, 0 and - play the eleven sounds. Space stops a loop. Esc leaves.

const Library := preload("res://audio/library.gd")

const LABELS := {
	"footsteps_grass": "Footsteps on grass",
	"footsteps_stone": "Footsteps on stone",
	"footsteps_wood": "Footsteps on wood",
	"digging": "Digging",
	"placing_part": "Placing a part",
	"wood_creaking": "Wood creaking",
	"waterwheel": "Turning waterwheel",
	"crusher": "Crusher",
	"furnace": "Furnace",
	"blocked_machine": "Blocked machine",
	"goblin_grunts": "Goblin grunts",
}

var player := AudioStreamPlayer.new()
var status := Label.new()
var last_name := ""


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	player.name = "Player"
	add_child(player)
	_build()
	for arg in OS.get_cmdline_user_args():
		if arg == "--check":
			_check_and_quit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		get_tree().quit()
		return
	if key.keycode == KEY_SPACE:
		_stop()
		return
	var index := _key_index(key.keycode)
	if index >= 0 and index < Library.NAMES.size():
		_play(Library.NAMES[index])


func play_sound(sound_name: String) -> void:
	_play(sound_name)


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.22, 0.2, 0.16)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Goblinworks sound library"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.86, 0.8, 0.68))
	column.add_child(title)
	var hint := Label.new()
	hint.text = "Click a sound, or press 1-9, 0, -. Space stops a loop."
	hint.add_theme_color_override("font_color", Color(0.7, 0.64, 0.52))
	column.add_child(hint)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for i in Library.NAMES.size():
		var sound_name: String = Library.NAMES[i]
		var button := Button.new()
		button.text = "%s  %s" % [_key_label(i), LABELS[sound_name]]
		button.custom_minimum_size = Vector2(280, 40)
		button.pressed.connect(_play.bind(sound_name))
		grid.add_child(button)
	var stop := Button.new()
	stop.text = "Stop"
	stop.pressed.connect(_stop)
	column.add_child(stop)
	status.add_theme_color_override("font_color", Color(0.78, 0.72, 0.58))
	status.text = "Ready."
	column.add_child(status)


func _play(sound_name: String) -> void:
	var stream := Library.stream(sound_name)
	if stream == null:
		status.text = "Missing %s." % sound_name
		return
	player.stop()
	player.stream = stream
	player.play()
	last_name = sound_name
	var looped := sound_name in Library.LOOPS
	status.text = "Playing %s%s." % [LABELS[sound_name], " (loop)" if looped else ""]


func _stop() -> void:
	player.stop()
	status.text = "Stopped."


func _key_index(keycode: Key) -> int:
	if keycode >= KEY_1 and keycode <= KEY_9:
		return keycode - KEY_1
	if keycode == KEY_0:
		return 9
	if keycode == KEY_MINUS:
		return 10
	return -1


func _key_label(index: int) -> String:
	if index < 9:
		return str(index + 1)
	if index == 9:
		return "0"
	return "-"


func _check_and_quit() -> void:
	var missing: PackedStringArray = []
	for sound_name in Library.NAMES:
		var stream := Library.stream(sound_name)
		if stream == null or stream.get_length() <= 0.05:
			missing.append(sound_name)
			continue
		if sound_name in Library.LOOPS:
			var wav := stream as AudioStreamWAV
			if wav == null:
				missing.append(sound_name)
			else:
				var samples := int(round(wav.get_length() * float(wav.mix_rate)))
				if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD or wav.loop_end < samples - 2:
					missing.append(sound_name)
	if missing.is_empty() and Library.NAMES.size() == 11:
		print("AUDIO DEMO: PASS")
		get_tree().quit(0)
	else:
		print("AUDIO DEMO: FAIL %s" % [missing])
		get_tree().quit(1)
