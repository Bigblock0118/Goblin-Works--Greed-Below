class_name GoblinJobs
## What a goblin does with itself while it stands: work, rest and fidgeting. Like the gags,
## these only move the goblin. Unlike them they go round and round until the job changes.

## The tool each job is done with.
const TOOLS := {"stoke": "fill", "dig": "fill", "hammer": "mallet"}
const JOBS: Array[String] = ["crank", "stoke", "dig", "hammer", "haul", "doze", "watch", "wait", "boss", "ponder", "shrug", "cower", "chat", "listen"]


## Lays one moment of a job over the pose the goblin already has.
static func apply(goblin: Goblin, job: String, time: float) -> void:
	var bends := {}
	match job:
		"crank":  # Bent to the handle, winding it round with both hands.
			var turn := time * 5.0 + sin(time * 5.0) * 0.35  # Quicker on the way down.
			bends = {"spine": Vector3(-0.3 + sin(turn) * 0.1, 0, 0), "head": Vector3(0.25, 0, 0),
				"left_arm": Vector3(1.0 + sin(turn) * 0.45, 0, -0.25 - cos(turn) * 0.15), "left_forearm": Vector3(0.5 + cos(turn) * 0.3, 0, 0),
				"right_arm": Vector3(1.0 + sin(turn) * 0.45, 0, 0.25 - cos(turn) * 0.15), "right_forearm": Vector3(0.5 + cos(turn) * 0.3, 0, 0)}
		"stoke", "dig":  # Scoop low, then heave.
			var beat := fposmod(time / 2.3, 1.0)  # Push in, heave, throw, back for more.
			var heave := smoothstep(0.25, 0.55, beat) - smoothstep(0.7, 1.0, beat)
			bends = {"spine": Vector3(-0.55 + heave * 0.5, 0.35 * heave, 0), "head": Vector3(0.2, 0, 0),
				"right_arm": Vector3(0.5 + heave * 1.1, 0, 0.15), "right_forearm": Vector3(0.5, 0, 0),
				"left_arm": Vector3(0.7 + heave * 0.8, 0.5, 0.1), "left_forearm": Vector3(0.7, 0, 0),
				"left_leg": Vector3(0.35, 0, -0.08), "left_shin": Vector3(-0.5, 0, 0), "right_leg": Vector3(-0.2, 0, 0.08)}
		"hammer":  # Three taps and a look at the work.
			var beat := fposmod(time, 3.2)
			var stroke := fposmod(beat / 0.55, 1.0)  # Lifts slowly and comes down hard.
			var tap := smoothstep(0.0, 0.75, stroke) - smoothstep(0.78, 0.9, stroke) if beat < 1.65 else 0.15
			bends = {"spine": Vector3(-0.25, 0, 0), "head": Vector3(-0.15 if beat < 2.2 else 0.15, 0.3 if beat > 2.2 else 0.0, 0),
				"right_arm": Vector3(0.7 + tap * 0.5, 0, 0.2), "right_forearm": Vector3(0.4 + tap * 0.9, 0, 0),
				"left_arm": Vector3(0.8, 0, -0.2), "left_forearm": Vector3(0.6, 0, 0)}
		"haul":  # A hand on each side of the basket, leaning back against it. The legs keep walking.
			bends = {"spine": Vector3(0.12, 0, 0),
				"left_arm": Vector3(0.02, -1.33, -0.64), "left_forearm": Vector3(0.1, 0.38, -0.17), "left_hand": Vector3.ZERO,
				"right_arm": Vector3(0.02, 1.33, 0.64), "right_forearm": Vector3(0.1, -0.38, 0.17), "right_hand": Vector3.ZERO}
		"doze":  # Sat down, chin on chest, breathing slowly.
			var breathe := sin(time * 1.1)
			bends = {"spine": Vector3(-0.1 + breathe * 0.03, 0, 0), "head": Vector3(-0.55 - breathe * 0.06, 0, 0.15),
				"left_leg": Vector3(1.5, 0, -0.2), "left_shin": Vector3(-0.15, 0, 0), "right_leg": Vector3(1.45, 0, 0.25), "right_shin": Vector3(-0.35, 0, 0),
				"left_arm": Vector3(0.25, 0, -0.25), "right_arm": Vector3(0.3, 0, 0.25)}
		"watch":  # A hand above the eyes, looking one way and then the other.
			bends = {"head": Vector3(0.1, sin(time * 0.8) * 0.8, 0),
				"right_arm": Vector3(2.68, 0.95, -0.78), "right_forearm": Vector3(0.08, -0.42, 0.36)}
		"wait":  # Hands on hips, one boot tapping.
			var tapping := maxf(0.0, sin(time * 8.0)) * float(fposmod(time, 4.0) < 2.0)
			bends = {"left_arm": Vector3(-0.1, 0, -0.8), "left_forearm": Vector3(0.2, 0, 1.4),
				"right_arm": Vector3(-0.1, 0, 0.8), "right_forearm": Vector3(0.2, 0, -1.4),
				"right_leg": Vector3(0.18, 0, 0.1), "right_foot": Vector3(tapping * 0.35, 0, 0)}
		"boss":  # Hands behind the back, rocking, then a jab of the finger.
			var jab := float(fposmod(time, 5.0) > 3.6)
			bends = {"chest": Vector3(0.12, 0, 0), "spine": Vector3(sin(time * 1.6) * 0.05, 0, 0),
				"left_arm": Vector3(-0.55, 0, -0.2), "left_forearm": Vector3(-0.2, 0, 0.7),
				"right_arm": Vector3(1.6, 0, 0.1) if jab > 0.0 else Vector3(-0.55, 0, 0.2),
				"right_forearm": Vector3.ZERO if jab > 0.0 else Vector3(-0.2, 0, -0.7)}
		"ponder":  # Scratches its head.
			bends = {"head": Vector3(-0.05, 0, 0.22),
				"right_arm": Vector3(2.5, 0.5, 0.3), "right_forearm": Vector3(1.3 + sin(time * 14.0) * 0.12, 0, -0.5),
				"left_arm": Vector3(0.1, 0, -0.5)}
		"shrug":  # No way there.
			var lift := smoothstep(0.0, 0.6, sin(time * 2.2))
			bends = {"head": Vector3(0, sin(time * 1.1) * 0.35, 0.18 * lift),
				"left_arm": Vector3(0.3, 0, -0.5 - lift * 0.35), "left_forearm": Vector3(1.0, 0, -0.5),
				"right_arm": Vector3(0.3, 0, 0.5 + lift * 0.35), "right_forearm": Vector3(1.0, 0, 0.5)}
		"cower":  # Afraid of the dark.
			var shake := sin(time * 31.0) * 0.04
			bends = {"spine": Vector3(-0.35 + shake, 0, 0), "head": Vector3(-0.3, shake * 4.0, 0),
				"left_arm": Vector3(1.85, -0.81, 0.29), "left_forearm": Vector3(0.44, -0.1, 0),
				"right_arm": Vector3(1.85, 0.81, -0.29), "right_forearm": Vector3(0.44, 0.1, 0),
				"left_leg": Vector3(0.6, 0, 0), "left_shin": Vector3(-1.0, 0, 0), "right_leg": Vector3(0.6, 0, 0), "right_shin": Vector3(-1.0, 0, 0)}
		"chat":  # Talks with its hands.
			var wave := sin(time * 6.0)
			bends = {"head": Vector3(sin(time * 3.0) * 0.08, 0, wave * 0.06),
				"left_arm": Vector3(0.6 + wave * 0.25, 0, -0.5), "left_forearm": Vector3(0.9 - wave * 0.3, 0, -0.3),
				"right_arm": Vector3(0.6 - wave * 0.25, 0, 0.5), "right_forearm": Vector3(0.9 + wave * 0.3, 0, 0.3)}
		"listen":  # Nods along, one hand on a hip.
			bends = {"head": Vector3(-0.05 + maxf(0.0, sin(time * 7.0)) * -0.18, 0, 0.1),
				"left_arm": Vector3(-0.1, 0, -0.8), "left_forearm": Vector3(0.2, 0, 1.4)}
		_:
			return
	for bone: String in bends:
		goblin._turn(bone, bends[bone].x, bends[bone].y, bends[bone].z)
	# Whatever the legs are doing, the lowest boot stays on the ground.
	var hips := goblin.skeleton.find_bone("hips")
	goblin.skeleton.set_bone_pose_position(hips, goblin.skeleton.get_bone_pose_position(hips) + Vector3.DOWN * goblin.sole())
