class_name GoblinNpc
extends StaticBody3D
## An animated goblin NPC that paces its spot, turns to face nearby players, and
## shows goofy speech barks above its head.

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
var player: Node3D
var goblin: Goblin
var _home := Vector3.ZERO
var _waypoints: Array[Vector3] = []
var _wp_idx := 0
var _wait := 1.0
var _bark_timer := 2.5
var _bark_idx := 0
var _bubble: Label3D


func setup(id: String, home: Vector3, yaw: float, look: Dictionary, target_player: Node3D) -> void:
	npc_id = id
	_home = home
	player = target_player
	position = home
	set_meta("tag", "npc:" + id)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.4, 0.7)
	shape.shape = box
	shape.position.y = 0.7
	add_child(shape)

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
	_bubble.visibility_range_end = 10.0
	_bubble.text = ""
	add_child(_bubble)

	_waypoints = [
		Vector3.ZERO,
		Vector3(0.7, 0.0, 0.4),
		Vector3(-0.6, 0.0, 0.5),
	]
	_bark_idx = abs(id.hash()) % BARKS.get(id, [""]).size()


func _process(delta: float) -> void:
	if goblin == null or player == null:
		return
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	if dist < 4.5 and dist > 0.1:
		var look_yaw := atan2(-to_player.x, -to_player.z)
		goblin.go(goblin.position, look_yaw)
		_bark_timer -= delta
		if _bark_timer <= 0.0:
			var lines: Array = BARKS.get(npc_id, [])
			if not lines.is_empty():
				_bubble.text = lines[_bark_idx % lines.size()]
				_bark_idx += 1
			_bark_timer = 4.5
	else:
		_bubble.text = ""
		_bark_timer = 0.6
		if _wait > 0.0:
			_wait -= delta
		else:
			var target: Vector3 = _waypoints[_wp_idx]
			var step := target - goblin.position
			step.y = 0.0
			if step.length() < 0.08:
				_wp_idx = (_wp_idx + 1) % _waypoints.size()
				_wait = randf_range(1.5, 3.5)
			else:
				var move_yaw := atan2(-step.x, -step.z)
				var next_pos := goblin.position.move_toward(target, delta * 1.1)
				goblin.go(next_pos, move_yaw)
