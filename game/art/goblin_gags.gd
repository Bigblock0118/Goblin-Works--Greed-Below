class_name GoblinGags
## Short slapstick poses laid over a goblin's normal standing and walking. Only the
## goblin moves: nothing here touches machines, land, cargo or the player's controls.
## Each gag is a list of moments: when it happens, how hard the arms flail, and the bones
## it bends. Bones it leaves out keep doing whatever `Goblin.pose` gave them.

const GAGS := {
	# Trips over its own boots, windmills, and carries on as if nothing happened.
	"stumble": [
		[0.0, 0.0, {}],
		[0.18, 1.0, {"spine": Vector3(-0.5, 0, 0), "chest": Vector3(-0.3, 0, 0), "head": Vector3(0.5, 0, 0),
			"left_arm": Vector3(0.5, 0, -1.7), "right_arm": Vector3(-0.3, 0, 1.4),
			"left_leg": Vector3(0.75, 0, 0), "left_shin": Vector3(-0.5, 0, 0), "right_leg": Vector3(-0.6, 0, 0), "right_shin": Vector3(-0.5, 0, 0)}],
		[0.5, 1.0, {"spine": Vector3(0.3, 0, 0.12), "chest": Vector3(0.15, 0, 0), "head": Vector3(-0.2, 0, 0),
			"left_arm": Vector3(-0.3, 0, -1.3), "right_arm": Vector3(0.5, 0, 1.8),
			"left_leg": Vector3(0.3, 0, 0), "left_shin": Vector3(-0.6, 0, 0), "right_leg": Vector3(0.5, 0, 0), "right_shin": Vector3(-0.3, 0, 0)}],
		[0.8, 0.3, {"spine": Vector3(-0.15, 0, 0), "left_arm": Vector3(0, 0, -0.7), "right_arm": Vector3(0, 0, 0.7)}],
		[1.1, 0.0, {}],
	],
	# Lands hard: knees fold, arms and ears keep falling for a beat, then it stands.
	"landing": [
		[0.0, 0.6, {}],
		[0.1, 1.0, {"spine": Vector3(-0.35, 0, 0), "head": Vector3(0.35, 0, 0),
			"left_leg": Vector3(1.0, 0, -0.15), "left_shin": Vector3(-1.7, 0, 0), "left_foot": Vector3(0.7, 0, 0),
			"right_leg": Vector3(1.0, 0, 0.15), "right_shin": Vector3(-1.7, 0, 0), "right_foot": Vector3(0.7, 0, 0),
			"left_arm": Vector3(0, 0, -1.7), "right_arm": Vector3(0, 0, 1.7)}],
		[0.45, 0.8, {"spine": Vector3(0.1, 0, 0.1), "left_arm": Vector3(0, 0, -1.2), "right_arm": Vector3(0, 0, 1.4),
			"left_leg": Vector3(0.4, 0, 0), "left_shin": Vector3(-0.7, 0, 0), "left_foot": Vector3(0.3, 0, 0),
			"right_leg": Vector3(0.4, 0, 0), "right_shin": Vector3(-0.7, 0, 0), "right_foot": Vector3(0.3, 0, 0)}],
		[0.85, 0.0, {}],
	],
	# Can't bear to look, then points at the trouble.
	"cover_and_point": [
		[0.0, 0.0, {}],
		[0.25, 0.0, {"spine": Vector3(-0.15, 0, 0), "head": Vector3(-0.25, 0, 0),
			"left_arm": Vector3(1.85, -0.81, 0.29), "left_forearm": Vector3(0.44, -0.1, 0), "right_arm": Vector3(1.85, 0.81, -0.29), "right_forearm": Vector3(0.44, 0.1, 0)}],
		[1.5, 0.0, {"spine": Vector3(-0.15, 0, 0), "head": Vector3(-0.25, 0, 0),
			"left_arm": Vector3(1.85, -0.81, 0.29), "left_forearm": Vector3(0.44, -0.1, 0), "right_arm": Vector3(1.85, 0.81, -0.29), "right_forearm": Vector3(0.44, 0.1, 0)}],
		[1.85, 0.0, {"right_arm": Vector3(1.6, 0, 0.1), "right_forearm": Vector3.ZERO, "right_hand": Vector3.ZERO}],
		[3.1, 0.0, {"right_arm": Vector3(1.6, 0, 0.1), "right_forearm": Vector3.ZERO, "right_hand": Vector3.ZERO}],
		[3.5, 0.0, {}],
	],
	# Jumps at a bang.
	"flinch": [
		[0.0, 0.0, {}],
		[0.1, 0.8, {"spine": Vector3(0.2, 0, 0), "head": Vector3(0.25, 0, 0),
			"left_arm": Vector3(0.9, 0, -1.4), "right_arm": Vector3(0.9, 0, 1.4),
			"left_leg": Vector3(0.5, 0, 0), "left_shin": Vector3(-0.9, 0, 0), "right_leg": Vector3(0.5, 0, 0), "right_shin": Vector3(-0.9, 0, 0)}],
		[0.45, 0.4, {"spine": Vector3(-0.2, 0, 0), "left_arm": Vector3(0.4, 0, -0.9), "right_arm": Vector3(0.4, 0, 0.9)}],
		[0.8, 0.0, {}],
	],
	# Bends over the edge with a hand above the eyes.
	"lean": [
		[0.0, 0.0, {}],
		[0.35, 0.0, {"spine": Vector3(-0.45, 0, 0), "chest": Vector3(-0.2, 0, 0), "head": Vector3(0.2, 0, 0),
			"right_arm": Vector3(2.68, 0.95, -0.78), "right_forearm": Vector3(0.08, -0.42, 0.36), "left_arm": Vector3(-0.5, 0, -0.5)}],
		[1.3, 0.0, {"spine": Vector3(-0.45, 0, 0), "chest": Vector3(-0.2, 0, 0), "head": Vector3(0.2, 0, 0),
			"right_arm": Vector3(2.68, 0.95, -0.78), "right_forearm": Vector3(0.08, -0.42, 0.36), "left_arm": Vector3(-0.5, 0, -0.5)}],
		[1.6, 0.0, {}],
	],
}


static func length(gag: String) -> float:
	return GAGS[gag][-1][0]


## Lays one gag over the pose the goblin already has. False once the gag is over.
static func apply(goblin: Goblin, gag: String, time: float) -> bool:
	if time >= length(gag):
		return false
	var moments: Array = GAGS[gag]
	var next := 1
	while moments[next][0] <= time:
		next += 1
	var from: Array = moments[next - 1]
	var to: Array = moments[next]
	var along := smoothstep(float(from[0]), float(to[0]), time)
	var bends: Dictionary = (from[2] as Dictionary).merged(to[2])
	var skeleton := goblin.skeleton
	for bone: String in bends:
		var i := skeleton.find_bone(bone)
		var usual := skeleton.get_bone_pose_rotation(i)
		var before := Quaternion.from_euler(from[2][bone]) if from[2].has(bone) else usual
		var after := Quaternion.from_euler(to[2][bone]) if to[2].has(bone) else usual
		skeleton.set_bone_pose_rotation(i, before.slerp(after, along))
	var flail := lerpf(from[1], to[1], along)
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		var wave := sin(time * 19.0 + out) * 0.35 * flail
		_add(skeleton, side + "_arm", Vector3(0, 0, out * wave))
		_add(skeleton, side + "_forearm", Vector3(0, 0, out * wave))
		_add(skeleton, side + "_ear", Vector3(0, 0, out * 0.5 * flail))
	# Keep the lowest boot on the ground, so a friend can still see where it stands.
	var hips := skeleton.find_bone("hips")
	skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) + Vector3.DOWN * goblin.sole())
	return true


static func _add(skeleton: Skeleton3D, bone: String, turn: Vector3) -> void:
	var i := skeleton.find_bone(bone)
	skeleton.set_bone_pose_rotation(i, skeleton.get_bone_pose_rotation(i) * Quaternion.from_euler(turn))
