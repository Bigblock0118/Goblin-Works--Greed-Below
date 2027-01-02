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

## What they say over supper: the things goblins hold to, and what each would rather not.
const SUPPER := {
	"grizzle": [
		"\"Last spoon's for the deep. Go on, tip it.\"",
		"\"Don't you count those ingots out loud.\"",
		"\"I've had this pot a long time. Longer than some.\"",
	],
	"splinter": [
		"\"Saved the last spoon. The deep likes mushroom.\"",
		"\"Hat on. A bare head gets flattened.\"",
		"\"Third tunnel on the left drips. Anyway. Good soup.\"",
	],
	"clank": [
		"\"My own recipe. Entirely my own.\"",
		"\"I wasn't counting. I was looking at them in order.\"",
		"\"Last spoon, down it goes. Don't tell me it's waste.\"",
	],
}

const STROLL := 1.15  # Their everyday pace, in metres a second.
const FALL := 6.0  # Metres a second, when the ground goes from under it.
const DROP := 0.6  # A fall further than this makes it look for a new way.
const LOOKS := 200  # Places looked at in one frame for a way round things. Most ways take fewer.
const CLOSE := 0.4  # Near enough to a place, on the rules' half-metre grid.

var world  # The rules, for what is underfoot and the way round things. Null walks straight.
## What each of the crew gets up to when it stops, one job to a stop in turn.
const JOBS := {"grizzle": ["boss", "watch", "boss", "doze"], "splinter": ["dig", "watch", "dig", "ponder"], "clank": ["hammer", "ponder", "hammer", "wait"]}

var routine := ""  # "supper" or "sleep" once the day is done, or "" for its rounds.
var gather := Vector3.INF  # Where it sits of an evening. INF means its own spot.
var pot := Vector3.INF  # The cauldron it sits by.
var npc_id := ""
var voice_role := ""
var voices: Node = null
var player: Node3D
var goblin: Goblin
var _shape: CollisionShape3D
var muttering := ""  # What it says to itself. The HUD shows it to whoever looks at the goblin.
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
var _path := PackedVector3Array()  # The way to `_path_to`, in the goblin's own space.
var _path_to := Vector3.INF
var _search: WaySearch  # Still looking for the way to `_search_to`.
var _search_to := Vector3.INF
var _path_at := 0
var _no_way_to := Vector3.INF  # Where there was no way to when it last looked,
var _look_again := 0.0  # and how long until it looks again. In a big cave one look takes many frames.
var _speed := 0.0
var _trip_in := -1.0  # Metres left to walk before it trips, or -1 for no trip.
var _beats: Array[Dictionary] = []  # What it is acting out. See `perform`.
var mood := ""  # How it is, for the HUD, such as "Hungry." crew_mind.gd says.
var errand_job := ""  # What it does once it is where `run_errand` sent it.
var _errand := Vector3.INF  # Where it has been sent, in its own space. crew_mind.gd decides.
var _errand_look := Vector3.INF
var _errand_pace := 0.0
var _errand_state := ""  # "", "go", "there" or "lost".
var _remark_for := 0.0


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
	goblin.gait = {"grizzle": "old", "splinter": "rushed", "clank": "heavy"}.get(id, "plain")  # Each walks their own way.
	GoblinLook.dress(goblin, GoblinLook.plain().merged(look, true))
	goblin.go(Vector3.ZERO, yaw)
	add_child(goblin)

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


## Where its feet are, in the world.
func feet() -> Vector3:
	return to_global(_pos)


## Goes somewhere and stands there facing `look`, until `end_errand`. A pace of 0 stays put.
func run_errand(to: Vector3, look: Vector3, pace: float) -> void:
	_errand = to_local(to)
	_errand_look = look
	_errand_pace = pace
	_errand_state = "go" if pace > 0.0 else "there"
	errand_job = ""


func end_errand() -> void:
	_errand = Vector3.INF
	_errand_state = ""
	_wait = randf_range(0.5, 1.5)


func errand_there() -> bool:
	return _errand_state == "there"


## There is no way to where it was sent.
func errand_lost() -> bool:
	return _errand_state == "lost"


## The player has its attention.
func spoken_to() -> bool:
	return _talk_pause > 0.0


## Something for whoever looks at it to read, instead of its usual muttering.
func remark(line: String, seconds: float) -> void:
	muttering = line
	_remark_for = seconds


func _go_on_errand(delta: float) -> String:
	if _errand_state == "go":
		if Vector2(_errand.x - _pos.x, _errand.z - _pos.z).length() < CLOSE:
			_errand_state = "there"
		elif not _walk(_errand, _errand_pace, delta):
			_errand_state = "lost"
		return ""
	_speed = 0.0
	var way := _errand_look - feet()
	if Vector2(way.x, way.z).length() > 0.1:
		_yaw = atan2(-way.x, -way.z)
	return errand_job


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


## Heads for a place by a way that goes round walls. False if there is none.
func _walk(to: Vector3, speed: float, delta: float) -> bool:
	if world == null:
		_step_to(to, speed, delta)
		return true
	_look_again -= delta
	if _look_again > 0.0 and _no_way_to == to:
		return false
	if _path_to != to or _path_at >= _path.size():
		if _search == null or _search_to != to:
			var from := to_global(_pos)
			var goal := to_global(to)
			if to != _errand:  # An errand may be up or down a level, and says how high.
				goal.y = world.floor_under(Vector3(goal.x, from.y, goal.z))
			_search = world.start_walk(from, goal, CLOSE)
			_search_to = to
		if not world.look_for_way(_search, LOOKS):
			return true  # It stands and thinks about it for a moment.
		_path = _search.way
		_search = null
		_path_to = to
		_path_at = 0
		for i in _path.size():
			_path[i] = to_local(_path[i])
		if _path.is_empty():
			_path_to = Vector3.INF
			_no_way_to = to
			_look_again = 1.5
			return false
	_step_to(_path[_path_at], speed, delta)
	if Vector2(_path[_path_at].x - _pos.x, _path[_path_at].z - _pos.z).length() < 0.05:
		_path_at += 1
	return true


## Turns to a point and steps toward it, easing up to speed.
func _step_to(to: Vector3, speed: float, delta: float) -> void:
	var way := Vector3(to.x - _pos.x, 0.0, to.z - _pos.z)
	if way.length() < 0.001:
		return
	_yaw = atan2(-way.x, -way.z)
	# It turns to face the way before it gets up to speed, and slows as it gets there.
	var facing := clampf(1.0 - absf(angle_difference(goblin.rotation.y, _yaw)) / 2.0, 0.15, 1.0)
	var near := 1.0
	if _path_at >= _path.size() - 1:
		near = clampf(Vector2(_path_to.x - _pos.x, _path_to.z - _pos.z).length() / 0.6, 0.35, 1.0) if _path_to.is_finite() else 1.0
	_speed = move_toward(_speed, speed * facing * near, delta * 4.0)
	_pos = _pos.move_toward(Vector3(to.x, _pos.y, to.z), _speed * delta)


## Goes to supper or to bed, and says what it does once there.
func _evening(delta: float) -> String:
	var spot := to_local(gather) if gather.is_finite() else Vector3.ZERO
	if Vector2(spot.x - _pos.x, spot.z - _pos.z).length() >= CLOSE and _walk(spot, STROLL, delta):
		return ""
	_speed = 0.0
	if gather.is_finite():  # Round the pot, facing it.
		var way := to_local(pot) - _pos
		_yaw = atan2(-way.x, -way.z)
		goblin.face(_yaw)
	return "doze" if routine == "sleep" else "sup" if gather.is_finite() else "wait"


## Backs off from someone walking into it, if there is room behind.
func _make_way(toward: Vector3, delta: float) -> void:
	var from := to_global(_pos)
	for turn: float in [0.0, 1.2, -1.2]:
		var to := from - toward.rotated(Vector3.UP, turn) * 0.5
		if world == null or absf(world.floor_under(to) - from.y) < 0.4 and _step_is_clear(from, to):
			_pos = _pos.move_toward(to_local(to), delta * 1.8)
			return


## Whether it can get to a place right beside it. A way that takes long to find isn't a step back.
func _step_is_clear(from: Vector3, to: Vector3) -> bool:
	var search: WaySearch = world.start_walk(from, to, 0.4)
	return world.look_for_way(search, LOOKS) and not search.way.is_empty()


## Keeps its feet on whatever is under it.
func _stand(delta: float) -> void:
	if world == null:
		return
	var at := to_global(_pos)
	var floor_y: float = world.floor_under(at)
	if floor_y < at.y - DROP:
		# The ground is gone, and the way it had planned with it.
		_path.clear()
		_path_to = Vector3.INF
	_pos.y += maxf(floor_y - at.y, -FALL * delta)


func speak(line_id := "") -> void:
	_talk_pause = 4.0
	if performing():
		_beats.clear()
		goblin.act("")
	muttering = ""
	_remark_for = 0.0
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
	var job := ""

	if _talk_pause > 0.0 and dist > 0.1:
		_yaw = atan2(-to_player.x, -to_player.z)
		goblin.go(_pos, _yaw)
	elif performing():
		_perform(delta)
	elif _errand_state != "" and (dist >= 0.9 or _errand_state != "go"):
		job = _go_on_errand(delta)
		goblin.go(_pos, _yaw)
	elif _lead_target != Vector3.INF:
		var step := _lead_target - _pos
		step.y = 0.0
		if step.length() < CLOSE:
			_led_arrived = true
			if dist > 0.1:
				_yaw = atan2(-to_player.x, -to_player.z)
			goblin.go(_pos, _yaw)
		elif goblin.acting() == "":
			# The tutorial must go on, so with no way round it walks straight there.
			if not _walk(_lead_target, 1.9, delta):
				_step_to(_lead_target, 1.9, delta)
			if _trip_in >= 0.0:
				_trip_in -= delta * 1.9
				if _trip_in < 0.0:
					goblin.act("stumble")
			goblin.go(_pos, _yaw)
	# On its way to supper or bed it only stops for someone right in front of it.
	elif dist < (1.8 if routine == "" else 0.9) and dist > 0.1:
		_yaw = atan2(-to_player.x, -to_player.z)
		if dist < 0.9:
			_make_way(to_player / dist, delta)
		goblin.go(_pos, _yaw)
	elif routine != "":
		job = _evening(delta)
		goblin.go(_pos, _yaw)
	else:
		if _wait > 0.0:
			_wait -= delta
			var jobs: Array = JOBS.get(npc_id, [])
			if not jobs.is_empty() and goblin.acting() == "":
				job = jobs[_wp_idx % jobs.size()]
			goblin.go(_pos, _yaw)
		else:
			var target: Vector3 = _waypoints[_wp_idx]
			var flat := Vector2(target.x - _pos.x, target.z - _pos.z).length()
			# A place it can't get to, over a wall or a drop, is skipped.
			if flat < CLOSE or not _walk(target, STROLL, delta):
				_wp_idx = (_wp_idx + 1) % _waypoints.size()
				_wait = randf_range(3.5, 7.0)
				_speed = 0.0
			goblin.go(_pos, _yaw)

	# Whoever is talking turns to who it is talking to and uses its hands.
	if goblin.talking() and goblin.acting() == "" and goblin.is_still():
		job = "chat"
		if dist < 12.0 and dist > 0.1:
			_yaw = atan2(-to_player.x, -to_player.z)
			goblin.face(_yaw)
	goblin.job = job
	_stand(delta)
	_shape.position = goblin.position + Vector3(0, 0.72, 0)

	# Keep Voice3D synced to walking goblin if present.
	var v3d := get_node_or_null("Voice3D") as Node3D
	if v3d != null:
		v3d.position = goblin.position + Vector3(0, 1.2, 0)

	# It mutters to itself, without a sound.
	_remark_for = maxf(0.0, _remark_for - delta)
	if _remark_for > 0.0:
		_bark_timer = maxf(_bark_timer, 2.0)
	elif job == "doze":
		muttering = "Zzz..." if dist < 6.5 else ""
		_bark_timer = 1.2
	elif dist < 6.5 and _talk_pause <= 0.0:
		_bark_timer -= delta
		if _bark_timer <= 0.0:
			var lines: Array = (SUPPER if routine == "supper" else BARKS).get(npc_id, [])
			if not lines.is_empty():
				muttering = lines[_bark_idx % lines.size()]
				_bark_idx += 1
			_bark_timer = randf_range(5.5, 8.5)
	elif dist >= 6.5:
		muttering = ""
		_bark_timer = 1.2
