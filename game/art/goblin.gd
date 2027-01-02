class_name Goblin extends Node3D
## A goblin that moves itself. Call `go` with where it is now, as often as you know it,
## and it walks, stands or flails to match. Bone scale is never touched here, so it is
## free for changing a goblin's proportions.

const TURN_RATE := 8.0  # The fastest it swings round, in radians a second.
const HARD_LANDING := 1.1  # Metres it has to drop to land badly. A plain jump is less.
const HARD_SPEED := 3.8  # And how fast. Ladders and lifts are slower.
const SEAT_TOP := 0.335  # The top of a hauler's bench, above where its driver's feet go.
const EDGE := 0.2  # From a seat on a mine cart to the edge that its knees go over.
const RIM := 0.19  # How high the rim of a full bin is above the ore that it sits on,
const RIM_OUT := 0.37  # and how far out.
const CATCH_UP := 14.0  # How quickly it closes the gap to its latest position.
const DUCK_DROP := 0.17  # How far the hips sink in a crouch, in metres.
const DUCK_LEAN := 0.6
const BLEND := 0.28  # Seconds to ease from one thing it is doing into the next.

const Basket := preload("res://art/basket.gd")

var body: MeshInstance3D
var skeleton: Skeleton3D
var kind := GoblinBody.PLAIN
var _bones: Dictionary = {}
var _hips: Vector3
var _goal: Vector3
var _yaw := 0.0
var _placed := false
var _walk := 0.0  # 0 standing, 1 at full walking speed.
var _air := 0.0  # 0 on its feet, 1 falling or jumping.
var _speed := 0.0  # Metres a second over the ground, smoothed.
var _lean := 0.0  # Forward while it gets going, back while it pulls up.
var _bank := 0.0  # Into a turn.
var _squat := 0.0  # How far its knees have given under it, in metres. A spring.
var _squat_speed := 0.0
var _rising := 0.0  # 1 on the way up in a jump, -1 on the way down.
var _doing := ""  # What it was last seen doing, to ease out of it.
var _mix := 1.0
var _from: Array[Quaternion] = []
var _from_hips := Vector3.ZERO
var _step := 0.0
var _time := randf() * 20.0
var _gag := ""  # A pose from `GoblinGags`, laid over the usual one.
var _gag_time := 0.0
var _drop := 0.0
var _drop_speed := 0.0
var climbing := false  # On a ladder: it reaches hand over hand instead of falling.
var driving := false  # Sitting on a hauler, pedalling.
var aboard := false  # Sitting on a mine cart. riding.gd keeps it in its seat.
var thrill := 0.0  # How fast that goes: at 1 its arms are in the air.
var sway := 0  # Which way it leans there: -1 left, 1 right.
var perch := "flat"  # How it sits there: "edge" with its legs over one, "tub" on a full barrel, or "flat".
var waves := "right"  # The hand that it lets go with. The other one holds on.
var heading := 0.0  # The way it was last said to look. Its seat turns the rest of it.
var _swayed := 0.0
var crouched := false  # Ducking: bent knees and head down.
var airborne := false  # Known to be off the ground, as for another player's jump.
var _duck := 0.0  # Eases towards `crouched`.
var _line := ""
var _said := 0.0  # How far into the line it is, and how long the line is.
var _saying := 0.0
var _mouth := 0.0  # How far open, from 0 to 1.
var job := ""  # A pose from `GoblinJobs`, held while it stands. "haul" holds on the move too.
var lifting: Node3D  # Something heavy that it has hold of.
var glance := Vector3.INF  # Somewhere in the world to turn its head to.
var _neck := 0.0
var _tool: MeshInstance3D
var _load: MeshInstance3D
var _bowl: MeshInstance3D
var _blink_in := randf_range(0.5, 4.0)  # Seconds until the next blink.
var animate := true  # Set false for first-person arm rigs posed externally.


func _init() -> void:
	var model: Node3D = load(Models.FILE % "goblin").instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	body = model.find_children("*", "MeshInstance3D", true, false)[0]
	for i in skeleton.get_bone_count():
		_bones[skeleton.get_bone_name(i)] = i
	_hips = skeleton.get_bone_rest(_bones.hips).origin


## Changes to another body from GoblinBody.KINDS. The skeleton stays and only its joints move,
## so anything attached to it or posing it carries on. GoblinLook.dress puts the new mesh on.
func become(new_kind: String) -> void:
	kind = new_kind
	var model: Node3D = load(Models.FILE % kind).instantiate()
	var joints: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for bone: String in _bones:
		skeleton.set_bone_rest(_bones[bone], joints.get_bone_rest(joints.find_bone(bone)))
		skeleton.reset_bone_pose(_bones[bone])
	body.skin = model.find_children("*", "MeshInstance3D", true, false)[0].skin
	_hips = skeleton.get_bone_rest(_bones.hips).origin
	model.free()


func go(at: Vector3, yaw: float) -> void:
	heading = yaw
	if aboard and _placed:
		return  # Its seat says where it is.
	if rotation.x != 0.0 or rotation.z != 0.0:
		rotation = Vector3(0, rotation.y, 0)
	_goal = at
	_yaw = yaw
	if not _placed or position.distance_to(at) > 4.0:
		position = at
		rotation.y = yaw
		_placed = true


## Starts a gag from `GoblinGags`. "" stops the one it is doing.
func act(gag: String) -> void:
	_gag = gag
	_gag_time = 0.0


func acting() -> String:
	return _gag


## Its mouth follows this recording, `seconds` long, from now.
func say(line_id: String, seconds: float) -> void:
	_line = line_id
	_said = 0.0
	_saying = seconds


func hush() -> void:
	_saying = 0.0


func talking() -> bool:
	return _said < _saying


func _speak(delta: float) -> void:
	# Counted here, as the audio only says where it has got to in lumps.
	var want := GoblinMouth.loudness(_line, _said) if talking() else 0.0
	_said += delta
	if want == 0.0 and _mouth == 0.0:
		return
	_mouth = move_toward(_mouth, want, delta * 14.0)
	GoblinMouth.open(self, _mouth)


## Now and then the lids close, each goblin in its own time.
func _blink(delta: float) -> void:
	var lids := body.material_override as ShaderMaterial
	if lids == null:
		return
	_blink_in -= delta
	lids.set_shader_parameter("blink", GoblinEyes.shut(-_blink_in))
	if _blink_in < -GoblinEyes.BLINK:
		_blink_in = randf_range(1.8, 5.5)


func _process(delta: float) -> void:
	if not animate or delta <= 0.0:
		return
	var before := position
	var faced := rotation.y
	if not aboard:
		position = position.lerp(_goal, 1.0 - exp(-CATCH_UP * delta))
	var swing := angle_difference(rotation.y, _yaw) * (1.0 - exp(-CATCH_UP * delta))
	if not aboard:
		rotation.y += clampf(swing, -TURN_RATE * delta, TURN_RATE * delta)
	var moved := (position - before) / delta
	var flat := Vector2(moved.x, moved.z)
	var turned := angle_difference(faced, rotation.y) / delta
	var ahead := -1.0 if flat.dot(Vector2(-sin(rotation.y), -cos(rotation.y))) < -0.1 else 1.0
	_walk = lerpf(_walk, clampf(flat.length() / 3.0, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
	var was := _speed
	# Turning on the spot takes little steps too.
	_speed = lerpf(_speed, maxf(flat.length(), minf(absf(turned) * 0.12, 0.7)), 1.0 - exp(-10.0 * delta))
	_lean = lerpf(_lean, clampf((_speed - was) / delta * 0.016, -0.16, 0.2), 1.0 - exp(-7.0 * delta))
	_bank = lerpf(_bank, clampf(turned * _speed * 0.012, -0.14, 0.14), 1.0 - exp(-6.0 * delta))
	# Stairs and ramps also lift it, but never this fast for how far it goes along.
	var falls := not climbing and not aboard and (airborne or (absf(moved.y) > 1.2 and absf(moved.y) > flat.length() * 1.2))
	_duck = lerpf(_duck, float(crouched), 1.0 - exp(-12.0 * delta))
	_air = lerpf(_air, float(falls), 1.0 - exp(-12.0 * delta))
	_rising = lerpf(_rising, clampf(moved.y / 3.0, -1.0, 1.0) if falls else 0.0, 1.0 - exp(-10.0 * delta))
	# Up a ladder, one turn of the hands is two rungs, about 0.7 m.
	var covered := absf(moved.y) / 0.7 if climbing else _speed / _cycle()
	_step = fposmod(_step + ahead * covered * delta * TAU, TAU)
	_time += delta
	_land(delta, falls, moved.y)
	var doing := job if not climbing and not driving and not aboard and not falls and (job == "haul" or _walk < 0.15) else ""
	var changed := "climb" if climbing else "drive" if driving else "aboard" if aboard else doing
	if changed != _doing:
		_doing = changed
		_start_blend()
	pose(_step, clampf(_speed / 3.0, 0.0, 1.0) * (1.0 - _air), _air, _time)
	if climbing:
		_climb(_step)
	elif driving:
		_sit(_step)
	elif aboard:
		_swayed = lerpf(_swayed, float(sway), 1.0 - exp(-9.0 * delta))
		_sit_aboard()
	if doing != "":
		GoblinJobs.apply(self, doing, _time)
	_hold_tool(GoblinJobs.TOOLS.get(doing, ""))
	if _bowl != null and doing != "sup":
		_bowl.visible = false
	_blend(delta)
	_look_round(delta)
	_speak(delta)
	_blink(delta)
	if _gag != "":
		_gag_time += delta
		if not GoblinGags.apply(self, _gag, _gag_time):
			_gag = ""
			_start_blend()


## Knees give under a landing and spring back. A long, fast drop is a gag instead.
func _land(delta: float, falls: bool, rise: float) -> void:
	if falls and rise < 0.0:
		_drop -= rise * delta
		_drop_speed = maxf(_drop_speed, -rise)
	elif _drop > 0.0:
		if _drop > HARD_LANDING and _drop_speed > HARD_SPEED:
			act("landing")
		elif _drop > 0.08:
			_squat_speed += minf(_drop_speed, 4.0) * 0.3
		_drop = 0.0
		_drop_speed = 0.0
	# Small steps keep the spring steady at any frame rate.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var bit := minf(left, 1.0 / 120.0)
		_squat_speed += (-180.0 * _squat - 20.0 * _squat_speed) * bit
		_squat = clampf(_squat + _squat_speed * bit, -0.02, 0.14)
		left -= bit


## Remembers the pose it is in, to ease from.
func _start_blend() -> void:
	_from.resize(skeleton.get_bone_count())
	for i in _from.size():
		_from[i] = skeleton.get_bone_pose_rotation(i)
	_from_hips = skeleton.get_bone_pose_position(_bones.hips)
	_mix = 0.0


func _blend(delta: float) -> void:
	if _mix >= 1.0:
		return
	_mix = minf(_mix + delta / BLEND, 1.0)
	var along := smoothstep(0.0, 1.0, _mix)
	for i in _from.size():
		skeleton.set_bone_pose_rotation(i, _from[i].slerp(skeleton.get_bone_pose_rotation(i), along))
	var hips: int = _bones.hips
	skeleton.set_bone_pose_position(hips, _from_hips.lerp(skeleton.get_bone_pose_position(hips), along))


func _running() -> float:
	return smoothstep(2.4, 4.2, _speed)


## Metres covered by a left and a right step: short when it creeps, long when it runs.
func _cycle() -> float:
	return lerpf(clampf(0.45 + _speed * 0.23, 0.45, 0.95), 1.85, _running())


## Where a foot is in its step, from its hip: x forward, y off the ground, z its tilt, toe up.
## While it is down it goes back exactly as fast as the goblin goes on, so it does not slide.
func _foot(phase: float) -> Vector3:
	var run := _running()
	var down := lerpf(0.58, 0.3, run)  # How much of the step the foot is on the ground.
	var travel := _cycle() * down
	if phase < down:
		var along := phase / down
		var tilt := 0.28 * (1.0 - smoothstep(0.0, 0.2, along)) - 0.5 * smoothstep(0.65, 1.0, along)
		return Vector3(travel * (0.5 - along), 0.0, tilt)
	var swung := (phase - down) / (1.0 - down)
	var lift := lerpf(0.08, 0.2, run) * sin(PI * pow(swung, 0.8))
	return Vector3(travel * (smoothstep(0.0, 1.0, swung) - 0.5), lift, lerpf(-0.5, 0.28, smoothstep(0.0, 0.8, swung)))


## Bends a leg so that its ankle is `forward` and `below` from the hip. Returns the thigh's
## and the shin's turn from how they stand at rest.
func _reach_leg(side: String, forward: float, below: float) -> Vector2:
	var hip := skeleton.get_bone_global_rest(_bones[side + "_leg"]).origin
	var knee := skeleton.get_bone_global_rest(_bones[side + "_shin"]).origin
	var ankle := skeleton.get_bone_global_rest(_bones[side + "_foot"]).origin
	var thigh := knee - hip
	var shin := ankle - knee
	var a := Vector2(thigh.y, thigh.z).length()
	var b := Vector2(shin.y, shin.z).length()
	var whole := ankle - hip
	var to := Vector2(-whole.z + forward, -whole.y - below)  # Forward, and down.
	var far := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.001)
	var aim := atan2(to.x, to.y)
	var at_hip := acos(clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0))
	var at_knee := acos(clampf((a * a + b * b - far * far) / (2.0 * a * b), -1.0, 1.0))
	# The same sums for the leg at rest, so that no change gives no turn.
	var rest := Vector2(-whole.z, -whole.y)
	var rest_far := clampf(rest.length(), absf(a - b) + 0.01, a + b - 0.001)
	var rest_hip := acos(clampf((a * a + rest_far * rest_far - b * b) / (2.0 * a * rest_far), -1.0, 1.0))
	var rest_knee := acos(clampf((a * a + b * b - rest_far * rest_far) / (2.0 * a * b), -1.0, 1.0))
	var upper := aim + at_hip - (atan2(rest.x, rest.y) + rest_hip)
	return Vector2(upper, at_knee - rest_knee)


## Sets every bone. `step` runs from 0 to TAU over a left and a right step.
func pose(step: float, walk: float, air: float, time: float) -> void:
	var going := clampf(walk * 3.75, 0.0, 1.0)  # Short of full steps only when it barely moves.
	var run := _running() * going
	var still := 1.0 - maxf(going, air)
	var breath := sin(time * 1.9)
	var glance := smoothstep(0.55, 0.8, sin(time * 0.37)) - smoothstep(0.55, 0.8, sin(time * 0.37 + 2.6))
	var swing := cos(step)  # 1 as the left foot comes down in front.
	var bob := -cos(step * 2.0 - 0.5)  # Twice a step: down as a foot takes the weight.
	# Its weight goes over the foot that is down, and drifts from one to the other at rest.
	var shift := -sin(step) * going * (1.0 - run * 0.6) + sin(time * 0.43) * 0.7 * still
	var give := _squat + (0.02 + run * 0.045) * going + bob * lerpf(0.012, 0.03, run) * going
	var duck := _duck * (1.0 - air)
	give += DUCK_DROP * duck
	var lean := 0.09 * going + 0.2 * run + _lean * (1.0 - air) + DUCK_LEAN * _duck * (1.0 - air)
	_turn("hips", -lean * 0.3, swing * 0.16 * going, shift * -0.045 + _bank)
	_turn("spine", -lean * 0.5 + breath * 0.012 * still - _squat * 1.6, swing * -0.12 * going, shift * 0.03)
	_turn("chest", -lean * 0.3 + breath * 0.022 * still - _squat * 0.8, swing * (-0.16 - run * 0.08) * going, shift * 0.018)
	# The head rides steady over all of that.
	_turn("head", lean * 0.75 + bob * 0.03 * going + 0.15 * air + _squat - _mouth * 0.09, swing * 0.11 * going + glance * 0.5 * still,
			shift * -0.012 + glance * 0.08 * still - _bank * 0.5)
	_turn("nose", bob * 0.09 * going + breath * 0.02, 0.0, sin(step - 0.6) * 0.07 * going)
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		var phase := fposmod(step / TAU + (0.0 if side == "left" else 0.5), 1.0)
		var foot := _foot(phase) * Vector3(going, going, going)
		# The hips twist as it goes, which the leg has to make up for or the boot would skate.
		var twisted := skeleton.get_bone_global_rest(_bones[side + "_leg"]).origin.x * sin(swing * 0.16 * going)
		var legs := _reach_leg(side, foot.x - twisted, give + foot.y)
		if air > 0.01:
			# Knees come up on the way up, and the legs reach for the ground on the way down.
			var up := clampf(_rising * 0.5 + 0.5, 0.0, 1.0)
			var tucked := Vector2(lerpf(0.3, 0.9, up) + out * 0.18, lerpf(-0.45, -1.3, up))
			legs = legs.lerp(tucked, air)
		_turn(side + "_leg", legs.x + lean * 0.3, 0.0, shift * 0.045 * (1.0 - going * 0.5) - _bank)
		_turn(side + "_shin", legs.y, 0.0, 0.0)
		_turn(side + "_foot", -(legs.x + legs.y) + foot.z * (1.0 - air) - 0.25 * air, 0.0, 0.0)
		# Arms swing against the legs, a beat behind, and pump when it runs. In the air they
		# swing up with the jump and spread for balance coming down.
		var late := cos(step - 0.35 + (0.0 if side == "left" else PI))
		var flail := sin(time * 11.0 + out) * 0.2 * air * maxf(0.0, -_rising)
		var raise := air * lerpf(1.0, 0.55, clampf(_rising * 0.5 + 0.5, 0.0, 1.0))
		_turn(side + "_arm", -late * lerpf(0.5, 0.95, run) * going + air * maxf(0.0, _rising) * 0.9, 0.0,
				out * (-0.2 - 0.05 * going + breath * 0.018 * still + raise + flail))
		_turn(side + "_forearm", 0.14 * still + (lerpf(0.3, 1.35, run) - late * 0.25) * going + 0.35 * air, 0.0, out * (-0.08 + flail))
		_turn(side + "_hand", cos(step - 0.9 + (0.0 if side == "left" else PI)) * -0.2 * going, 0.0, out * (-0.1 + flail))
		# Ears flop a little after the bounce. Now and then one twitches.
		var twitch := pow(maxf(0.0, sin(time * 0.9 + out * 1.7)), 60.0) * sin(time * 38.0) * 0.16 * still
		_turn(side + "_ear", 0.0, out * 0.12 * going, out * (sin(step * 2.0 - 1.4) * 0.17 * going + breath * 0.02 + twitch
				+ 0.4 * air * -_rising + _squat * 3.0))
	# Lower or raise the whole body until the lowest boot is on the ground.
	var sway := Vector3(shift * 0.028, breath * 0.003 * still, 0)
	skeleton.set_bone_pose_position(_bones.hips, _hips + sway)
	var lift := maxf(0.0, -cos(step * 2.0 - TAU * 0.6)) * 0.07 * run  # Both feet off the ground.
	skeleton.set_bone_pose_position(_bones.hips, _hips + sway + Vector3.DOWN * (sole() * (1.0 - air) - lift))


## Turns toward `yaw` where it stands.
func face(yaw: float) -> void:
	_yaw = yaw


func is_still() -> bool:
	return _walk < 0.15 and _air < 0.1 and not climbing


func _look_round(delta: float) -> void:
	var want := 0.0
	if aboard:
		want = clampf(angle_difference(rotation.y, heading), -1.5, 1.5) * 0.72
	elif glance.is_finite():
		var way := to_local(glance)
		var turn := atan2(-way.x, -way.z)
		# Not over its own shoulder.
		if absf(turn) < 1.9:
			want = clampf(turn, -1.1, 1.1)
	_neck = lerp_angle(_neck, want, 1.0 - exp(-6.0 * delta))
	var head: int = _bones.head
	skeleton.set_bone_pose_rotation(head, Quaternion(Vector3.UP, _neck) * skeleton.get_bone_pose_rotation(head))


## Puts the tool for the job in its right hand, or puts it away.
func _hold_tool(kind: String) -> void:
	if kind == "":
		if _tool != null:
			_tool.visible = false
		return
	if _tool == null:
		var hand := BoneAttachment3D.new()
		hand.bone_name = "right_hand"
		skeleton.add_child(hand)
		_tool = MeshInstance3D.new()
		_tool.position = Vector3(0.035, -0.085, -0.015)  # The middle of the palm.
		_tool.rotation.x = -PI / 2.0
		hand.add_child(_tool)
	_tool.mesh = GoblinJobs.crockery(kind) if kind == "spoon" else Models.tool(kind)
	_tool.visible = true


## Shows a soup bowl where its hand holds one.
func hold_bowl(at: Vector3) -> void:
	if _bowl == null:
		_bowl = MeshInstance3D.new()
		_bowl.mesh = GoblinJobs.crockery("bowl")
		add_child(_bowl)
	_bowl.position = at
	_bowl.visible = true


## Puts something in its arms to carry, or takes it away with null.
func carry(mesh: Mesh) -> void:
	if _load == null:
		if mesh == null:
			return
		_load = MeshInstance3D.new()
		add_child(_load)
	_load.mesh = mesh
	_load.visible = mesh != null
	if mesh != null:
		_load.position = GoblinGrip.basket_place(self)


## A palm on each side of what it carries, which rides up and down with its steps.
func hold_load() -> void:
	if is_instance_valid(lifting):
		# Both hands under its near edge, wherever that is.
		var middle := to_local(lifting.global_position)
		var way := Vector3(middle.x, 0, middle.z).normalized()
		var across := way.cross(Vector3.UP)
		for side: String in ["left", "right"]:
			var out := -1.0 if side == "left" else 1.0
			var near := 1.0 if way.z < 0.0 else -1.0  # Behind its back, left and right change places.
			GoblinGrip.reach(self, side, middle - way * 0.52 + across * out * near * 0.2 + Vector3.UP * 0.1, way + Vector3.DOWN * 0.3,
					Vector3(0, 1, 0), Vector3(out, -0.4, 0.3))
		return
	if _load == null or not _load.visible:
		return
	_load.position = GoblinGrip.basket_place(self) + Vector3.UP * (skeleton.get_bone_pose_position(_bones.hips).y - _hips.y)
	for side: String in ["left", "right"]:
		var out := Vector3.LEFT if side == "left" else Vector3.RIGHT
		GoblinGrip.reach(self, side, _load.position + Vector3(out.x * Basket.HAND.x, Basket.HAND.y, Basket.HAND.z),
				Vector3(-out.x * 0.4, -0.6, -0.7), Vector3(-out.x, 0.6, 0.0), Vector3(out.x * 0.7, -0.6, 0.5))


## Hand over hand and foot over foot, close in to the rungs.
func _climb(step: float) -> void:
	_turn("hips", -0.05, sin(step) * 0.12, sin(step) * 0.06)
	_turn("spine", -0.1, -sin(step) * 0.08, 0.0)
	_turn("head", 0.35, 0.0, 0.0)
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		# Each hand goes with the foot on the other side.
		var reach := sin(step) * out
		var high := smoothstep(-1.0, 1.0, reach)
		_turn(side + "_arm", 0.35 + high * 0.35, 0.0, out * lerpf(-1.7, -2.7, high))
		_turn(side + "_forearm", lerpf(1.0, 0.2, high), 0.0, 0.0)
		var knee := smoothstep(-1.0, 1.0, -reach)
		_turn(side + "_leg", 0.15 + knee * 0.95, 0.0, out * 0.08)
		_turn(side + "_shin", -0.2 - knee * 1.3, 0.0, 0.0)
		_turn(side + "_foot", 0.05 + knee * 0.3, 0.0, 0.0)


## On a hauler's bench (hauler_view.gd), hands on its handlebar and feet going round.
func _sit(step: float) -> void:
	skeleton.set_bone_pose_position(_bones.hips, Vector3(0, SEAT_TOP + 0.12, 0.14))
	_turn("hips", 0.0, 0.0, 0.0)
	_turn("spine", -0.16, 0.0, 0.0)
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		var phase := step if side == "left" else step + PI
		_turn(side + "_leg", 1.35 + sin(phase) * 0.15, 0.0, out * 0.02)
		_turn(side + "_shin", -1.35 + cos(phase) * 0.2, 0.0, 0.0)
		_turn(side + "_foot", 0.0, 0.0, 0.0)
		_turn(side + "_arm", 1.05, out * 0.35, out * -0.1)
		_turn(side + "_forearm", 0.35, 0.0, 0.0)
		_turn(side + "_hand", 0.0, 0.0, 0.0)


## Puts it in its seat at once, as it moves with that and tips with it.
func sit(at: Transform3D) -> void:
	transform = at
	_goal = at.origin
	_yaw = rotation.y
	_placed = true


## Where the seat ends, its knees go over the edge. Every body has other legs, so each slides
## back or forth until they do. Hands hold the barrel's rim or its knees. Going fast, one lets go.
func _sit_aboard() -> void:
	var sits: Vector3 = GoblinBody.ABOUT[kind].sits
	var thigh := skeleton.get_bone_rest(_bones.left_shin).origin
	var back := {"edge": Vector2(thigh.y, thigh.z).length() - EDGE - sits.z, "tub": 0.07}.get(perch, 0.1) as float
	skeleton.set_bone_pose_position(_bones.hips, Vector3(0, sits.x, back))
	# The head turns the way it looks, and the back helps.
	var ahead := clampf(angle_difference(rotation.y, heading), -1.5, 1.5)
	_turn("hips", 0.0, 0.0, -_swayed * 0.1)
	_turn("spine", lerpf(-0.14, 0.05, thrill), ahead * 0.14, -_swayed * 0.2)
	_turn("chest", -0.04, ahead * 0.14, -_swayed * 0.1)
	_turn("head", 0.1, 0.0, _swayed * 0.15)
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		var jolt := sin(_time * 7.0 + out) * (0.03 + 0.1 * thrill)
		match perch:
			"edge":
				_turn(side + "_leg", 1.5, 0.0, out * 0.1)
				_turn(side + "_shin", -1.25 + jolt * 2.0, 0.0, 0.0)
				_turn(side + "_foot", -0.15 - jolt, 0.0, 0.0)
			"tub":
				_turn(side + "_leg", 1.95, 0.0, out * 0.12)
				_turn(side + "_shin", -0.5 + jolt, 0.0, 0.0)
				_turn(side + "_foot", 0.1, 0.0, 0.0)
			_:
				_turn(side + "_leg", 1.45, 0.0, out * 0.14)
				_turn(side + "_shin", -0.2, 0.0, 0.0)
				_turn(side + "_foot", 0.1, 0.0, 0.0)
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		if perch == "tub":
			GoblinGrip.reach(self, side, Vector3(out * RIM_OUT, RIM, -0.04), Vector3(out, -0.5, -0.5), Vector3(-out * 0.5, -1, 0), Vector3(out, 0.2, 0.9))
		else:
			var knee := skeleton.get_bone_global_pose(_bones[side + "_shin"]).origin
			if sits.y > 0.15:  # Around the belly, to the sides of its legs.
				GoblinGrip.reach(self, side, knee + Vector3(out * 0.13, 0.07, 0.02), Vector3(0, -0.6, -1), Vector3(-out, -0.5, 0), Vector3(out, 0, 0.6))
			else:
				GoblinGrip.reach(self, side, knee + Vector3(-out * 0.02, sits.y, 0.03), Vector3(-out * 0.3, -0.35, -1), Vector3(0, -1, 0), Vector3(out, -0.2, 0.5))
		if side == waves and thrill > 0.0:
			var wave := sin(_time * 9.0) * 0.16
			for bone: Array in [["_arm", Vector3(2.75 + wave, 0, out * 0.2)], ["_forearm", Vector3(0.2, 0, 0)], ["_hand", Vector3(0, 0, wave)]]:
				var held := skeleton.get_bone_pose_rotation(_bones[side + bone[0]])
				skeleton.set_bone_pose_rotation(_bones[side + bone[0]], held.slerp(Quaternion.from_euler(bone[1]), smoothstep(0.0, 1.0, thrill)))


## Height of the lowest heel or toe above the goblin's origin.
func sole() -> float:
	var low := INF
	var about: Dictionary = GoblinBody.ABOUT[kind]
	for side: String in ["left", "right"]:
		var foot := skeleton.get_bone_global_pose(_bones[side + "_foot"])
		for point: Vector3 in [about.toe, about.heel]:
			low = minf(low, (foot * point).y)
	return low


func _turn(bone: String, x: float, y: float, z: float) -> void:
	skeleton.set_bone_pose_rotation(_bones[bone], Quaternion.from_euler(Vector3(x, y, z)))
