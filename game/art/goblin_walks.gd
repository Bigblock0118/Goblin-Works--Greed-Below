class_name GoblinWalks
## Walking and standing captured from people (100STYLE, Ian Mason, CC BY 4.0), laid over a goblin's
## own pose. art/animation/make_walks.py writes them as directions and turns from rest, so they fit
## every body. Ears, nose and the gags stay hand-made.

const FILE := "res://art/walks.json"
const TURNS: Array[String] = ["hips", "spine", "chest", "head"]  # Parents first, as are the limbs.
const LIMBS: Array[String] = ["left_arm", "left_forearm", "left_hand", "right_arm", "right_forearm", "right_hand",
		"left_leg", "left_shin", "left_foot", "right_leg", "right_shin", "right_foot"]
## How much of each style's stoop a goblin takes on, and of the head's tip whatever the style: a big
## head on a short neck has to stay up to see where it is going.
const STOOP := {"plain": 1.0, "old": 0.55, "heavy": 1.0, "rushed": 0.8}
const HEAD := 0.35
const ARMS_OUT := 0.16  # Goblins are broader in the belly than the people captured.
const FOOT_AT_REST := Vector3(0.0, -0.45, -0.893)  # Ankle to toe, on the capture's own skeleton.

static var _styles: Dictionary = {}


static func _style(name: String) -> Dictionary:
	if _styles.is_empty():
		_styles = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _styles[name]


## Metres a left and a right step cover, for a goblin with legs this long.
static func stride(name: String, leg: float) -> float:
	return float(_style(name).walk.stride) * leg


static func leg(goblin: Goblin) -> float:
	var bones := goblin.skeleton
	var knee := bones.get_bone_global_rest(bones.find_bone("left_shin")).origin
	return (knee.distance_to(bones.get_bone_global_rest(bones.find_bone("left_leg")).origin)
			+ knee.distance_to(bones.get_bone_global_rest(bones.find_bone("left_foot")).origin))


## Moves the goblin's pose `walking` of the way to the captured step, `step` running from 0 to TAU,
## and `standing` of the way to the captured idle at `time`. Returns how far the hips go sideways.
static func apply(goblin: Goblin, name: String, step: float, walking: float, standing: float, time: float) -> float:
	var style := _style(name)
	var sway := 0.0
	if walking > 0.001:
		var walk: Dictionary = style.walk
		var at := fposmod(step / TAU, 1.0) * (walk.bob as Array).size()
		_lay(goblin, walk, STOOP[name], at, walking)
		sway = _number(walk.sway, at) * leg(goblin) * walking
	if standing > 0.001:
		var idle: Dictionary = style.idle
		_lay(goblin, idle, STOOP[name], time * float(idle.rate), standing)
	return sway


static func _number(values: Array, at: float) -> float:
	var i := int(at) % values.size()
	return lerpf(values[i], values[(i + 1) % values.size()], at - floorf(at))


static func _lay(goblin: Goblin, clip: Dictionary, stoop: float, at: float, weight: float) -> void:
	var bones := goblin.skeleton
	var count: int = (clip.bob as Array).size()
	var i := int(at) % count
	var j := (i + 1) % count
	var part := at - floorf(at)
	for bone: String in TURNS:
		var a: Array = clip.turns[bone][i]
		var b: Array = clip.turns[bone][j]
		var turn := Quaternion(a[0], a[1], a[2], a[3]).normalized().slerp(Quaternion(b[0], b[1], b[2], b[3]).normalized(), part)
		turn = Quaternion.IDENTITY.slerp(turn, HEAD if bone == "head" else stoop)
		var index := bones.find_bone(bone)
		_set_global(bones, index, turn * bones.get_bone_global_rest(index).basis.get_rotation_quaternion(), weight)
	for bone: String in LIMBS:
		var a: Array = clip.limbs[bone][i]
		var b: Array = clip.limbs[bone][j]
		var way := Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), part).normalized()
		var index := bones.find_bone(bone)
		var rest := bones.get_bone_global_rest(index)
		var from: Vector3
		if bone.ends_with("_foot"):
			from = FOOT_AT_REST
		else:
			# A hand carries on the line of its forearm.
			var tip := bone.replace("_arm", "_forearm") if bone.ends_with("_arm") else bone.replace("_forearm", "_hand") \
					if bone.ends_with("_forearm") else bone.replace("_leg", "_shin") if bone.ends_with("_leg") else bone.replace("_shin", "_foot")
			if bone.ends_with("_hand"):
				from = (rest.origin - bones.get_bone_global_rest(bones.find_bone(bone.replace("_hand", "_forearm"))).origin).normalized()
			else:
				from = (bones.get_bone_global_rest(bones.find_bone(tip)).origin - rest.origin).normalized()
			if bone.contains("arm") or bone.ends_with("_hand"):
				var out := -1.0 if bone.begins_with("left") else 1.0
				way = way.rotated(Vector3.BACK, out * ARMS_OUT)
		_set_global(bones, index, Quaternion(from, way) * rest.basis.get_rotation_quaternion(), weight)


static func _set_global(bones: Skeleton3D, index: int, turn: Quaternion, weight: float) -> void:
	var above := bones.get_bone_global_pose(bones.get_bone_parent(index)).basis.get_rotation_quaternion() \
			if bones.get_bone_parent(index) >= 0 else Quaternion.IDENTITY
	bones.set_bone_pose_rotation(index, bones.get_bone_pose_rotation(index).slerp(above.inverse() * turn, weight))
