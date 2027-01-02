class_name GoblinAxe
## How a lumberjack swings an axe and carries a log. GoblinJobs lays these over the goblin's usual pose.

const CHOP := 1.25  # Seconds from one blow at a trunk to the next.
const SPLIT := 1.7  # And at a log on the block.
const LANDS := 0.68  # How far into a swing the axe lands.


## How many blows have landed by now.
static func blows(job: String, time: float) -> int:
	return floori(time / (SPLIT if job == "split" else CHOP) - LANDS)


static func bends(job: String, time: float) -> Dictionary:
	match job:
		"chop":  # Both feet planted, wound up over the right shoulder and down across into the trunk.
			var up := _up(time / CHOP)
			return {"hips": Vector3(0, 0.1 - up * 0.3, 0), "spine": Vector3(-0.28 + up * 0.3, 0.3 - up * 0.65, 0), "chest": Vector3(0, 0.15 - up * 0.3, 0), "head": Vector3(0.05, up * 0.75 - 0.35, 0),
				"right_arm": Vector3(0.75 + up * 1.35, 0, 0.1 + up * 0.45), "right_forearm": Vector3(0.15 + up * 1.15, 0, 0),
				"left_leg": Vector3(0.38, 0, -0.1), "left_shin": Vector3(-0.3, 0, 0), "right_leg": Vector3(-0.22, 0, 0.14), "right_shin": Vector3(-0.12, 0, 0)}
		"split":  # Straight up over the head and down.
			var up := _up(time / SPLIT)
			return {"spine": Vector3(-0.5 + up * 0.68, 0, 0), "head": Vector3(0.1 - up * 0.2, 0, 0),
				"right_arm": Vector3(0.7 + up * 1.95, 0, -0.12), "right_forearm": Vector3(0.1 + up * 0.8, 0, 0),
				"left_leg": Vector3(0.1, 0, -0.22), "left_shin": Vector3(-0.15, 0, 0), "right_leg": Vector3(0.1, 0, 0.22), "right_shin": Vector3(-0.15, 0, 0)}
		"heave":  # Bends to the log and gets it up.
			var down := 0.5 + 0.5 * cos(minf(fposmod(time, 1.5) / 1.5, 1.0) * TAU)
			return {"spine": Vector3(-0.5 - down * 0.45, 0, 0), "head": Vector3(0.2, 0, 0),
				"left_arm": Vector3(0.9, 0, -0.1), "left_forearm": Vector3(0.3, 0, 0), "right_arm": Vector3(0.9, 0, 0.1), "right_forearm": Vector3(0.3, 0, 0),
				"left_leg": Vector3(0.7, 0, -0.1), "left_shin": Vector3(-1.1, 0, 0), "right_leg": Vector3(0.5, 0, 0.1), "right_shin": Vector3(-0.9, 0, 0)}
		"shoulder":  # Leaning away from the weight. The legs keep walking.
			return {"spine": Vector3(-0.06, 0, -0.1), "head": Vector3(0.02, 0.0, -0.16), "left_arm": Vector3(0.1, 0, -0.35)}
	return {}


## 1 with the axe drawn back, 0 as it lands. Slow up, fast down, and a moment stuck in the wood.
static func _up(swing: float) -> float:
	var at := fposmod(swing, 1.0)
	return smoothstep(0.1, 0.5, at) * (1.0 - pow(smoothstep(0.55, LANDS, at), 1.5))


## Puts the hands where the axe or the log is, after the body has been bent.
static func hold(goblin: Goblin, job: String) -> void:
	var bones := goblin.skeleton
	if job in ["chop", "split"]:
		var hand := bones.get_bone_global_pose(bones.find_bone("right_hand"))
		var handle := hand * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.035, -0.085, -0.015))
		var along := handle.basis.y.normalized()
		var at := handle * Vector3(0, -0.17, 0)
		GoblinGrip.reach(goblin, "left", at, Vector3(0.9, 0.0, -0.3) - along * along.dot(Vector3(0.9, 0.0, -0.3)), -handle.basis.z if handle.basis.z.y > 0 else handle.basis.z, Vector3(-1.0, -0.5, 0.2))
	elif job == "shoulder":
		var log: Node3D = goblin.get_node_or_null("Log")
		if log == null:
			return
		var arm := bones.find_bone("right_arm")
		var chest := bones.get_bone_global_pose(bones.find_bone("chest")) * bones.get_bone_global_rest(bones.find_bone("chest")).affine_inverse()
		var top := chest * bones.get_bone_global_rest(arm).origin
		var middle := top + Vector3(0.05, 0.13, 0.08)
		log.transform = Transform3D(Basis(Vector3.RIGHT, 0.1) * Basis(Vector3.UP, PI / 2.0 + 0.08) * Basis.from_scale(Vector3(0.72, 0.4, 0.4)), middle - Vector3.UP * 0.07)
		GoblinGrip.reach(goblin, "right", middle + Vector3(0.1, 0.03, -0.27), Vector3(-0.35, 1.0, 0.1), Vector3(-1.0, -0.2, 0.0), Vector3(0.6, -1.0, -0.3))
