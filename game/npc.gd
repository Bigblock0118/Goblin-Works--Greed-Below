class_name GoblinNpc
extends StaticBody3D
## An animated goblin NPC that patrols its area with full walk animation,
## turns to face nearby players, and plays recorded .ogg voice lines & barks.

const VOICE_DIR := "res://audio/voices/%s.ogg"

const BARKS := {
	"grizzle": [
		"\"My back hurts just watching you.\"",
		"\"Dig faster! Lunch was three hours ago!\"",
		"\"That rock looked at me funny.\"",
		"\"I'm supervising. Very important work.\"",
	],
	"splinter": [
		"\"I only dropped the shovel TWICE today!\"",
		"\"Dirt goes down, dirt goes up. Easy!\"",
		"\"Don't tell Grizzle I ate the blueprint.\"",
		"\"Watch your toes—this rake bites.\"",
	],
	"clank": [
		"\"If it wobbles, add another beam!\"",
		"\"I measured it with my thumb. Twice!\"",
		"\"Zero explosions so far! New record!\"",
		"\"Gears go spinny, ingots go clinky.\"",
	],
}

const TALK_LINES := {
	"grizzle": ["qm_intro", "qm_steam", "qm_complete"],
	"splinter": ["scout_camp", "scout_marsh", "scout_deep"],
	"clank": ["tinker_tools", "tinker_lift", "tinker_water"],
}

const BARK_CLIPS := ["bark_ore", "bark_wood", "bark_ingot", "bark_jam", "bark_leak"]

var npc_id := ""
var player: Node3D
var goblin: Goblin
var _shape: CollisionShape3D
var _bubble: Label3D
var _voice: AudioStreamPlayer3D
var _waypoints: Array[Vector3] = []
var _wp_idx := 0
var _wait := 0.4
var _talk_pause := 0.0
var _bark_timer := 3.0
var _bark_idx := 0
var _talk_idx := 0
var _pos := Vector3.ZERO
var _yaw := 0.0


func setup(id: String, home: Vector3, yaw: float, look: Dictionary, target_player: Node3D, patrol: Array[Vector3] = []) -> void:
	npc_id = id
	player = target_player
	position = home
	_yaw = yaw
	set_meta("tag", "npc:" + id)

	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.75, 1.45, 0.75)
	_shape.shape = box
	_shape.position = Vector3(0, 0.72, 0)
	add_child(_shape)

	goblin = Goblin.new()
	GoblinLook.dress(goblin, GoblinLook.plain().merged(look, true))
	goblin.go(Vector3.ZERO, yaw)
	add_child(goblin)

	_bubble = Label3D.new()
	_bubble.position = Vector3(0, 1.65, 0)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.pixel_size = 0.0042
	_bubble.modulate = Color(1.0, 0.92, 0.72)
	_bubble.outline_size = 8
	_bubble.visibility_range_end = 12.0
	_bubble.text = ""
	add_child(_bubble)

	_voice = AudioStreamPlayer3D.new()
	_voice.max_distance = 18.0
	_voice.unit_size = 4.0
	add_child(_voice)

	if not patrol.is_empty():
		_waypoints = patrol
	else:
		_waypoints = [
			Vector3.ZERO,
			Vector3(1.8, 0.0, 0.8),
			Vector3(0.4, 0.0, 2.0),
			Vector3(-1.4, 0.0, 1.0),
		]
	_bark_idx = abs(id.hash()) % BARKS.get(id, [""]).size()


func speak(clip_override := "") -> void:
	_talk_pause = 3.5
	var clip := clip_override
	if clip == "":
		var list: Array = TALK_LINES.get(npc_id, [])
		if not list.is_empty():
			clip = list[_talk_idx % list.size()]
			_talk_idx += 1
	_play_voice(clip)


func _play_voice(clip_name: String) -> void:
	if clip_name == "" or _voice == null:
		return
	var path := VOICE_DIR % clip_name
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream != null:
		_voice.stream = stream
		_voice.pitch_scale = randf_range(0.95, 1.06)
		_voice.play()


func _process(delta: float) -> void:
	if goblin == null or player == null:
		return
	var gob_world := global_position + _pos
	var to_player := player.global_position - gob_world
	to_player.y = 0.0
	var dist := to_player.length()

	if _talk_pause > 0.0:
		_talk_pause -= delta

	# Stop and turn to face player only when talking or standing very close (< 1.8 m).
	if (_talk_pause > 0.0 or dist < 1.8) and dist > 0.1:
		_yaw = atan2(-to_player.x, -to_player.z)
		goblin.go(_pos, _yaw)
	else:
		if _wait > 0.0:
			_wait -= delta
			goblin.go(_pos, _yaw)
		else:
			var target: Vector3 = _waypoints[_wp_idx]
			var step := target - _pos
			step.y = 0.0
			if step.length() < 0.08:
				_wp_idx = (_wp_idx + 1) % _waypoints.size()
				_wait = randf_range(0.8, 2.0)
			else:
				_yaw = atan2(-step.x, -step.z)
				_pos = _pos.move_toward(target, delta * 1.65)
				goblin.go(_pos, _yaw)

	# Keep hitbox, speech bubble, and 3D voice synced to the walking goblin.
	_shape.position = Vector3(goblin.position.x, 0.72, goblin.position.z)
	_bubble.position = Vector3(goblin.position.x, 1.68, goblin.position.z)
	_voice.position = Vector3(goblin.position.x, 1.2, goblin.position.z)

	# Speech bubble + ambient voice barks when player is within earshot.
	if dist < 6.5:
		_bark_timer -= delta
		if _bark_timer <= 0.0:
			var lines: Array = BARKS.get(npc_id, [])
			if not lines.is_empty():
				_bubble.text = lines[_bark_idx % lines.size()]
				_bark_idx += 1
			if not _voice.playing:
				_play_voice(BARK_CLIPS[randi() % BARK_CLIPS.size()])
			_bark_timer = randf_range(5.5, 8.5)
	else:
		_bubble.text = ""
		_bark_timer = 1.2
