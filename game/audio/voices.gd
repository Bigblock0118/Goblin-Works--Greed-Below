extends Node
## Plays 3D-spatialized NPC voice lines and event-triggered player goblin barks.

const LINES_PATH := "res://audio/voices/lines.json"
const BARK_COOLDOWN := 15.0

signal subtitle_changed(speaker: String, text: String)

var _lines: Dictionary = {}  # id -> {speaker, text, event}
var _by_event: Dictionary = {}  # event -> Array[String]
var _npc_lines: Dictionary = {}  # speaker -> Array[String]
var _streams: Dictionary = {}  # id -> AudioStream
var _bark_player := AudioStreamPlayer.new()
var _cooldowns: Dictionary = {}  # event -> next_allowed_msec
var _npc_index: Dictionary = {}  # speaker -> int
var _sub_until := 0
var _quiet_from := 0  # When the last caption ends, in milliseconds.
var _speaker: AudioStreamPlayer3D
var _speaking: Goblin
var _falls := 0


func _ready() -> void:
	add_child(_bark_player)
	if not FileAccess.file_exists(LINES_PATH):
		return
	var text := FileAccess.get_file_as_string(LINES_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for entry: Dictionary in parsed.get("lines", []):
		var id: String = entry.get("id", "")
		if id == "":
			continue
		_lines[id] = entry
		var sp: String = entry.get("speaker", "")
		var ev: String = entry.get("event", "")
		var ctx: String = str(entry.get("context", ""))
		if ev != "":
			if not _by_event.has(ev):
				_by_event[ev] = []
			_by_event[ev].append(id)
		elif sp != "" and ctx != "tutorial":
			if not _npc_lines.has(sp):
				_npc_lines[sp] = []
			_npc_lines[sp].append(id)


func _process(_delta: float) -> void:
	if _sub_until > 0 and Time.get_ticks_msec() >= _sub_until:
		_sub_until = 0
		subtitle_changed.emit("", "")


## Whether somebody's recorded line is still going.
func is_speaking() -> bool:
	return _bark_player.playing or is_instance_valid(_speaker) and _speaker.playing


## Whether nobody has had a caption for a few seconds, so that small talk doesn't crowd out what matters.
func has_gone_quiet() -> bool:
	return not is_speaking() and Time.get_ticks_msec() > _quiet_from + 4000


func topic_count(speaker: String) -> int:
	return _npc_lines.get(speaker, []).size()


func talk_to(speaker: String, npc_node: Node3D) -> void:
	var list: Array = _npc_lines.get(speaker, [])
	if list.is_empty():
		return
	var idx: int = int(_npc_index.get(speaker, 0)) % list.size()
	_npc_index[speaker] = idx + 1
	play_npc(npc_node, list[idx])


func play_npc(npc_node: Node3D, line_id: String) -> void:
	if not _lines.has(line_id) or npc_node == null:
		return
	var entry: Dictionary = _lines[line_id]
	var player_3d := npc_node.get_node_or_null("Voice3D") as AudioStreamPlayer3D
	if player_3d == null:
		player_3d = AudioStreamPlayer3D.new()
		player_3d.name = "Voice3D"
		player_3d.position = Vector3(0, 1.15, 0)
		player_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player_3d.unit_size = 3.0
		player_3d.max_distance = 22.0
		npc_node.add_child(player_3d)
	var stream := _stream(line_id)
	if stream != null:
		# One goblin at a time, so that it is plain which of them has the floor.
		if is_instance_valid(_speaker) and _speaker != player_3d:
			_speaker.stop()
			if is_instance_valid(_speaking):
				_speaking.hush()
		_speaker = player_3d
		player_3d.stream = stream
		player_3d.play()
		var goblin := npc_node.get("goblin") as Goblin
		if goblin != null:
			_speaking = goblin
			goblin.say(line_id, stream.get_length())
	_show_sub(str(entry.get("speaker", "")).capitalize(), str(entry.get("text", "")), stream.get_length() if stream else 4.0)


func trigger_bark(event_name: String) -> void:
	var list: Array = _by_event.get(event_name, [])
	if list.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now < int(_cooldowns.get(event_name, 0)):
		return
	_cooldowns[event_name] = now + int(BARK_COOLDOWN * 1000.0)
	var line_id: String = list[randi() % list.size()]
	var stream := _stream(line_id)
	if stream != null:
		_bark_player.pitch_scale = randf_range(0.96, 1.04)
		_bark_player.stream = stream
		_bark_player.play()
	_show_sub("You", str(_lines[line_id].get("text", "")), stream.get_length() if stream else 2.5)


## A hard landing: the next of the lines about it, in turn, with no cooldown.
func fall(pot_helmet: bool) -> void:
	var list: Array = _by_event.get("on_fall_helmet" if pot_helmet else "on_fall", [])
	if list.is_empty():
		show_text("You", "OOF! My pot helmet rang like a dinner bell!" if pot_helmet else "WHUMP! Knees folded, nothing broken, nothing lost!")
		return
	play_2d(list[_falls % list.size()])
	_falls += 1


## A caption with no recording. It clears itself like a spoken one.
func show_text(speaker: String, text: String) -> void:
	_show_sub(speaker, text, 2.0 + text.length() * 0.05)


func play_2d(line_id: String) -> void:
	if not _lines.has(line_id):
		return
	var entry: Dictionary = _lines[line_id]
	var stream := _stream(line_id)
	if stream != null:
		_bark_player.pitch_scale = 1.0
		_bark_player.stream = stream
		_bark_player.play()
	var who := str(entry.get("speaker", ""))
	_show_sub("You" if who == "player" else who.capitalize(), str(entry.get("text", "")), stream.get_length() if stream else 4.5)


func _show_sub(speaker: String, text: String, duration: float) -> void:
	_sub_until = Time.get_ticks_msec() + int(maxf(duration, 2.5) * 1000.0)
	_quiet_from = _sub_until
	subtitle_changed.emit(speaker, text)


func _stream(line_id: String) -> AudioStream:
	if not _streams.has(line_id):
		var path := "res://audio/voices/%s.ogg" % line_id
		if ResourceLoader.exists(path):
			_streams[line_id] = load(path)
		elif FileAccess.file_exists(path):
			_streams[line_id] = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
		else:
			_streams[line_id] = null
	return _streams[line_id]
