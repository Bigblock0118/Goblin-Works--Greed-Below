class_name Goblin extends Node3D
## A goblin that moves itself. Call `go` with where it is now, as often as you know it,
## and it walks, stands or flails to match. Bone scale is never touched here, so it is
## free for changing a goblin's proportions.

const STRIDE := 1.15  # Metres covered by two steps.
const HARD_LANDING := 1.1  # Metres it has to drop to land badly. A plain jump is less.
const HARD_SPEED := 3.8  # And how fast. Ladders and lifts are slower.
const SEAT_TOP := 0.335  # The top of a hauler's bench, above where its driver's feet go.
const CATCH_UP := 14.0  # How quickly it closes the gap to its latest position.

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
var _step := 0.0
var _time := randf() * 20.0
var _gag := ""  # A pose from `GoblinGags`, laid over the usual one.
var _gag_time := 0.0
var _drop := 0.0
var _drop_speed := 0.0
var climbing := false  # On a ladder: it reaches hand over hand instead of falling.
var driving := false  # Sitting on a hauler, pedalling.
var job := ""  # A pose from `GoblinJobs`, held while it stands. "haul" holds on the move too.
var _tool: MeshInstance3D
var _load: MeshInstance3D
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


func _process(delta: float) -> void:
	if not animate:
		return
	var before := position
	position = position.lerp(_goal, 1.0 - exp(-CATCH_UP * delta))
	rotation.y = lerp_angle(rotation.y, _yaw, 1.0 - exp(-CATCH_UP * delta))
	var moved := (position - before) / maxf(delta, 0.001)
	var flat := Vector2(moved.x, moved.z)
	var ahead := -1.0 if flat.dot(Vector2(-sin(rotation.y), -cos(rotation.y))) < -0.1 else 1.0
	_walk = lerpf(_walk, clampf(flat.length() / 3.0, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
	# Stairs and ramps also lift it, but never this fast for how far it goes along.
	var falls := not climbing and absf(moved.y) > 1.2 and absf(moved.y) > flat.length() * 1.2
	_air = lerpf(_air, float(falls), 1.0 - exp(-9.0 * delta))
	var covered := absf(moved.y) if climbing else flat.length()
	_step = fposmod(_step + ahead * covered * delta / STRIDE * TAU, TAU)
	_time += delta
	pose(_step, 0.7 if climbing else _walk * (1.0 - _air), _air, _time)
	if climbing:
		_reach_up(_step)
	if driving:
		_sit(_step)
	var doing := job if not climbing and not driving and not falls and (job == "haul" or _walk < 0.15) else ""
	if doing != "":
		GoblinJobs.apply(self, doing, _time)
	_hold_tool(GoblinJobs.TOOLS.get(doing, ""))
	if falls and moved.y < 0.0:
		_drop -= moved.y * delta
		_drop_speed = maxf(_drop_speed, -moved.y)
	elif _drop > 0.0:
		if _drop > HARD_LANDING and _drop_speed > HARD_SPEED:
			act("landing")
		_drop = 0.0
		_drop_speed = 0.0
	if _gag != "":
		_gag_time += delta
		if not GoblinGags.apply(self, _gag, _gag_time):
			_gag = ""


## Sets every bone. `step` runs from 0 to TAU over a left and a right step.
func pose(step: float, walk: float, air: float, time: float) -> void:
	var still := 1.0 - maxf(walk, air)
	var breath := sin(time * 1.9)
	var glance := smoothstep(0.55, 0.8, sin(time * 0.37)) - smoothstep(0.55, 0.8, sin(time * 0.37 + 2.6))
	var twist := sin(step) * walk
	var waddle := cos(step) * walk  # Leans over the planted foot.
	_turn("hips", 0.0, twist * -0.2, waddle * -0.09)
	_turn("spine", -0.1 * walk + breath * 0.012 * still, twist * 0.16, waddle * 0.03)
	_turn("chest", -0.06 * walk + breath * 0.018 * still, twist * 0.2, waddle * -0.03)
	_turn("head", 0.14 * walk + sin(step * 2.0) * 0.05 * walk + 0.25 * air, twist * -0.14 + glance * 0.5 * still,
			waddle * 0.12 + glance * 0.08 * still)
	_turn("nose", sin(step * 2.0 - 0.9) * 0.1 * walk + breath * 0.02, 0.0, sin(step - 0.6) * 0.1 * walk)
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		var phase := step if side == "left" else step + PI
		var swing := sin(phase)
		var lift := maxf(0.0, cos(phase))  # The foot is off the ground while it swings forward.
		_turn(side + "_leg", swing * 0.62 * walk + lift * 0.3 * walk + 0.35 * air, 0.0, 0.0)
		_turn(side + "_shin", -(lift * 1.05 + 0.12) * walk - 0.7 * air, 0.0, 0.0)
		_turn(side + "_foot", (lift * 0.25 - minf(swing, 0.0) * 0.25 - maxf(swing, 0.0) * 0.35) * walk - 0.3 * air, 0.0, 0.0)
		# Arms hang, swing against the legs, and fly up when it falls.
		var flail := sin(time * 19.0 + out) * 0.35 * air
		_turn(side + "_arm", -swing * 0.6 * walk, 0.0, out * (-0.22 - 0.06 * walk + breath * 0.015 * still + 1.5 * air + flail))
		_turn(side + "_forearm", 0.12 * still + (0.55 - swing * 0.3) * walk, 0.0, out * (-0.08 + flail))
		_turn(side + "_hand", sin(phase - 0.8) * -0.25 * walk, 0.0, out * (-0.1 + flail))
		# Ears flop a little after the bounce. Now and then one twitches.
		var twitch := pow(maxf(0.0, sin(time * 0.9 + out * 1.7)), 60.0) * sin(time * 38.0) * 0.16 * still
		_turn(side + "_ear", 0.0, out * 0.12 * walk, out * (sin(step * 2.0 - 1.1) * 0.24 * walk + breath * 0.02 + twitch + 0.5 * air))
	# Lower or raise the whole body until the lowest boot is on the ground.
	var sway := Vector3(waddle * 0.03, breath * 0.003 * still, 0)
	skeleton.set_bone_pose_position(_bones.hips, _hips + sway)
	skeleton.set_bone_pose_position(_bones.hips, _hips + sway + Vector3.DOWN * sole() * (1.0 - air))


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
	_tool.mesh = Models.tool(kind)
	_tool.visible = true


## Puts something in its arms to carry, or takes it away with null.
func carry(mesh: Mesh) -> void:
	if _load == null:
		if mesh == null:
			return
		_load = MeshInstance3D.new()
		_load.position = Vector3(0.0, 0.82, -0.34)
		_load.scale = Vector3.ONE * 1.5
		add_child(_load)
	_load.mesh = mesh
	_load.visible = mesh != null


## Arms overhead, taking the rungs in turn.
func _reach_up(step: float) -> void:
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		var pull := sin(step) * out
		_turn(side + "_arm", 0.5 + pull * 0.4, 0.0, out * -2.5)
		_turn(side + "_forearm", 0.4 - pull * 0.3, 0.0, 0.0)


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
