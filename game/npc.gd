class_name GoblinNpc
extends StaticBody3D
## Unified animated goblin NPC: patrols waypoints, leads players when requested,
## turns to face nearby players, and speaks through the shared Voices 3D system.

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

var npc_id := ""
var voice_role := ""
var voices: Node = null
var player: Node3D
var goblin: Goblin
var _shape: CollisionShape3D
var _bubble: Label3D
var _waypoints: Array[Vector3] = []
var _wp_idx := 0
var _wait := 0.4
var _talk_pause := 0.0
var _bark_timer := 3.0
var _bark_idx := 0
var _pos := Vector3.ZERO
var _yaw := 0.0
var _lead_target := Vector3.INF
var _led_arrived := false
var _trip_in := -1.0  # Metres left to walk before it trips, or -1 for no trip.
var _beats: Array[Dictionary] = []  # What it is acting out. See `perform`.


func setup(id: String, home: Vector3, yaw: float, look: Dictionary, target_player: Node3D, patrol: Array[Vector3] = [], role := "", voice_sys: Node = null) -> void:
	npc_id = id
	voice_role = role
	voices = voice_sys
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
	_bubble.position = Vector3(0, 1.68, 0)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font = Art.ui_font()
	_bubble.pixel_size = 0.0040
	_bubble.modulate = Color(0.95, 0.89, 0.74)
	_bubble.outline_modulate = Color(0.13, 0.08, 0.04)
	_bubble.outline_size = 10
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.width = 260.0
	_bubble.visibility_range_end = 12.0
	_bubble.text = ""
	add_child(_bubble)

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


func lead_to(local_offset: Vector3) -> void:
	if _lead_target != local_offset:
		_lead_target = local_offset
		_led_arrived = false


## Trips once, this far into its next walk to where it leads the player.
func trip_after(metres: float) -> void:
	_trip_in = metres


## Acts out a few beats in a row: {"secs": how long, "look": world point to face, "gag": pose}.
## Talking to the goblin stops them.
func perform(beats: Array[Dictionary]) -> void:
	_beats = beats.duplicate(true)


func performing() -> bool:
	return not _beats.is_empty()


func _perform(delta: float) -> void:
	var beat := _beats[0]
	if beat.has("look"):
		var way: Vector3 = beat.look - to_global(_pos)
		if Vector2(way.x, way.z).length() > 0.1:
			_yaw = atan2(-way.x, -way.z)
	if beat.has("gag"):
		goblin.act(beat.gag)
		beat.erase("gag")
	goblin.go(_pos, _yaw)
	beat.secs -= delta
	if beat.secs <= 0.0:
		_beats.pop_front()


func speak(line_id := "") -> void:
	_talk_pause = 4.0
	if performing():
		_beats.clear()
		goblin.act("")
	_bubble.text = ""
	if voices == null:
		return
	if line_id != "":
		voices.play_npc(self, line_id)
	elif voice_role != "":
		voices.talk_to(voice_role, self)


func _process(delta: float) -> void:
	if goblin == null or player == null:
		return
	var gob_world := global_position + _pos
	var to_player := player.global_position - gob_world
	to_player.y = 0.0
	var dist := to_player.length()

	if _talk_pause > 0.0:
		_talk_pause -= delta

	if _talk_pause > 0.0 and dist > 0.1:
		_yaw = atan2(-to_player.x, -to_player.z)
		goblin.go(_pos, _yaw)
	elif performing():
		_perform(delta)
	elif _lead_target != Vector3.INF:
		var step := _lead_target - _pos
		step.y = 0.0
		if step.length() < 0.18:
			_led_arrived = true
			if dist > 0.1:
				_yaw = atan2(-to_player.x, -to_player.z)
			goblin.go(_pos, _yaw)
		elif goblin.acting() == "":
			_yaw = atan2(-step.x, -step.z)
			_pos = _pos.move_toward(_lead_target, delta * 1.9)
			if _trip_in >= 0.0:
				_trip_in -= delta * 1.9
				if _trip_in < 0.0:
					goblin.act("stumble")
			goblin.go(_pos, _yaw)
	elif dist < 1.8 and dist > 0.1:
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

	_shape.position = Vector3(goblin.position.x, 0.72, goblin.position.z)
	_bubble.position = Vector3(goblin.position.x, 1.68, goblin.position.z)

	# Keep Voice3D synced to walking goblin if present.
	var v3d := get_node_or_null("Voice3D") as Node3D
	if v3d != null:
		v3d.position = Vector3(goblin.position.x, 1.2, goblin.position.z)

	# Silent floating goofy idle barks (no random player bark audio).
	if dist < 6.5 and _talk_pause <= 0.0:
		_bark_timer -= delta
		if _bark_timer <= 0.0:
			var lines: Array = BARKS.get(npc_id, [])
			if not lines.is_empty():
				_bubble.text = lines[_bark_idx % lines.size()]
				_bark_idx += 1
			_bark_timer = randf_range(5.5, 8.5)
	elif dist >= 6.5:
		_bubble.text = ""
		_bark_timer = 1.2
