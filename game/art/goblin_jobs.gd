class_name GoblinJobs
## What a goblin does with itself while it stands: work, rest and fidgeting. Like the gags,
## these only move the goblin. Unlike them they go round and round until the job changes.

## Work that is broken off now and then for a breather, and how often.
const HARD_WORK: Array[String] = ["crank", "stoke", "dig", "hammer"]
const BREATHER_EVERY := 13.0
const BREATHER := 2.8
const BROW := {"goblin": Vector3(0.0, 1.225, -0.12), "goblin_grumpy": Vector3(0.0, 1.235, -0.1),
		"goblin_scout": Vector3(0.0, 1.215, -0.075), "goblin_tinker": Vector3(0.0, 1.21, -0.125)}
## The tool each job is done with.
const TOOLS := {"stoke": "fill", "dig": "fill", "hammer": "mallet", "sup": "spoon"}
const JOBS: Array[String] = ["crank", "stoke", "dig", "hammer", "haul", "doze", "watch", "wait", "boss", "ponder", "shrug", "cower", "chat", "listen", "sup", "sort", "smith"]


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
			bends = {"spine": Vector3(0.1, 0, 0), "chest": Vector3.ZERO}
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
		"sort":  # Bent over the tray, turning with what it throws. `_toss` places its hands.
			var at := _tossed(goblin)
			bends = {"spine": Vector3(-0.3, clampf(-at.x * 1.1, -0.5, 0.5), 0), "head": Vector3(-0.1, clampf(-at.x * 1.2, -0.6, 0.6), 0)}
		"smith":  # Holds iron under a hammer, leans back from each blow and turns it over between them.
			var iron := iron(goblin)
			bends = {"spine": Vector3(-0.22 + iron.origin.z * 0.5 + 0.15, 0, 0), "head": Vector3(-0.15, sin(time * 0.7) * 0.15, 0),
				"left_leg": Vector3(0.3, 0, -0.1), "left_shin": Vector3(-0.35, 0, 0), "right_leg": Vector3(-0.2, 0, 0.1)}
		"sup":  # Over the pot. Its spoon hand is placed by `_spoon`.
			bends = {"spine": Vector3(-0.16, 0, 0), "head": Vector3(-0.08, sin(time * 0.6) * 0.2, 0)}
		_:
			return
	if job in HARD_WORK:
		_rest_a_moment(bends, time)
	for bone: String in bends:
		goblin._turn(bone, bends[bone].x, bends[bone].y, bends[bone].z)
	if job in HARD_WORK and resting(time) > 0.0 and _wiping(time):
		_wipe_brow(goblin, resting(time), time)
	if job == "sup":
		_spoon(goblin, time)
	elif job == "sort":
		_toss(goblin)
	elif job == "smith":
		for side: String in ["left", "right"]:
			var out := -1.0 if side == "left" else 1.0
			GoblinGrip.reach(goblin, side, iron(goblin) * Vector3(out * 0.05, 0.0, 0.27), Vector3(-out * 0.3, 0.1, -1.0), Vector3(-out, -0.1, 0.0), Vector3(out, -0.7, 0.3))
	# Whatever the legs are doing, the lowest boot stays on the ground.
	var hips := goblin.skeleton.find_bone("hips")
	goblin.skeleton.set_bone_pose_position(hips, goblin.skeleton.get_bone_pose_position(hips) + Vector3.DOWN * goblin.sole())
	if job == "haul":
		goblin.hold_load()


## The tongs with the hot iron in them, from a smith's feet. They turn over and shift a little on the anvil.
static func iron(goblin: Goblin) -> Transform3D:
	var beat := fposmod(goblin._time / 3.3, 1.0)
	var turn := floorf(goblin._time / 3.3) * PI / 2 + smoothstep(0.55, 0.75, beat) * PI / 2
	var shift := sin(floorf(goblin._time / 3.3) * 2.1) * 0.04
	return Transform3D(Basis(Vector3.RIGHT, -0.24) * Basis(Vector3.BACK, turn), Vector3(shift, 0.67, -0.41 + 0.03 * sin(beat * TAU)))


## Where the thing is that it sorts, as it sees it. SorterView says so in "sorts": where that is from its
## feet, and whether it still has hold of it.
static func _tossed(goblin: Goblin) -> Vector3:
	return Basis(Vector3.UP, goblin.rotation.y).inverse() * (goblin.get_meta("sorts", [Vector3.ZERO])[0] as Vector3)


## A hand on each side of it, and flung open once it is let go.
static func _toss(goblin: Goblin) -> void:
	var at := _tossed(goblin)
	var apart := 0.1 if goblin.get_meta("sorts", [Vector3.ZERO, false])[1] else 0.2
	for side: String in ["left", "right"]:
		var out := -1.0 if side == "left" else 1.0
		GoblinGrip.reach(goblin, side, at + Vector3(out * apart, 0.0, 0.03), Vector3(-out * 0.2, -0.25, -1.0), Vector3(-out, -0.1, 0.0), Vector3(out, -0.6, 0.3))


## How far into a breather it is: 0 while it works, 1 while it has stopped.
static func resting(time: float) -> float:
	var at := fposmod(time, BREATHER_EVERY) - (BREATHER_EVERY - BREATHER)
	return smoothstep(0.0, 0.55, at) - smoothstep(BREATHER - 0.55, BREATHER, at)


## Straightens up from the work to wipe its brow, or to ease its back, and then gets on with it.
static func _rest_a_moment(bends: Dictionary, time: float) -> void:
	var share := resting(time)
	if share <= 0.0:
		return
	var pose: Dictionary
	if _wiping(time):  # Head up, and the free hand goes to its forehead (_wipe_brow).
		pose = {"spine": Vector3(0.05, 0, 0), "head": Vector3(-0.12, sin(time * 5.0) * 0.12, 0.08),
			"right_arm": Vector3(0.05, 0, 0.3), "right_forearm": Vector3(0.25, 0, 0)}
	else:  # Hands in the small of its back, and a long lean.
		pose = {"spine": Vector3(0.22, 0, 0), "chest": Vector3(0.12, 0, 0), "head": Vector3(0.3, sin(time * 2.0) * 0.1, 0),
			"left_arm": Vector3(-0.55, 0, -0.45), "left_forearm": Vector3(-0.2, 0, 0.9),
			"right_arm": Vector3(-0.55, 0, 0.45), "right_forearm": Vector3(-0.2, 0, -0.9)}
	for bone: String in pose:
		var from: Vector3 = bends.get(bone, Vector3.ZERO)
		bends[bone] = from.lerp(pose[bone], share)


static func _wiping(time: float) -> bool:
	return int(time / BREATHER_EVERY) % 2 == 0


## The back of the left hand, drawn across the forehead, wherever this body's forehead is.
static func _wipe_brow(goblin: Goblin, share: float, time: float) -> void:
	var bones := goblin.skeleton
	var arm: Array[int] = []
	var before: Array[Quaternion] = []
	for part: String in ["left_arm", "left_forearm", "left_hand"]:
		arm.append(bones.find_bone(part))
		before.append(bones.get_bone_pose_rotation(arm[-1]))
	var head := bones.find_bone("head")
	var brow: Vector3 = BROW[goblin.kind]
	var moved := bones.get_bone_global_pose(head) * bones.get_bone_global_rest(head).affine_inverse()
	var across := sin(time * 5.0) * 0.05
	GoblinGrip.reach(goblin, "left", moved * (brow + Vector3(-0.015 + across, 0, -0.015)),
			Vector3(1.0, 0.25, 0.1), Vector3(0.1, -0.3, -1.0), Vector3(-1.0, -0.35, -0.25))
	for i in arm.size():
		bones.set_bone_pose_rotation(arm[i], before[i].slerp(bones.get_bone_pose_rotation(arm[i]), share))


## Spoonful after spoonful to its mouth. Every so often the last one is tipped out for the deep instead.
static func _spoon(goblin: Goblin, time: float) -> void:
	var bones := goblin.skeleton
	var head := bones.find_bone("head")
	var moved := bones.get_bone_global_pose(head) * bones.get_bone_global_rest(head).affine_inverse()
	var mouth: Vector3 = moved * (GoblinMouth.ABOUT[goblin.kind][0] + Vector3(0.02, -0.01, -0.035))
	var shoulder := bones.get_bone_global_pose(bones.find_bone("right_arm")).origin
	# The other hand holds the bowl, from underneath.
	var dish := Vector3(-0.03, shoulder.y - 0.26, -0.27)
	GoblinGrip.reach(goblin, "left", dish + Vector3(-0.02, -0.035, 0), Vector3(0.7, 0.0, -0.7), Vector3.UP, Vector3(-1.0, -0.6, 0.2))
	goblin.hold_bowl(dish)
	var bowl := dish + Vector3(0.07, 0.07, 0.0)
	var tip := Vector3(0.3, shoulder.y - 0.42, -0.26)  # Out to the side, and down.
	var sip := fposmod(time, 2.6) / 2.6
	var up := smoothstep(0.1, 0.4, sip) - smoothstep(0.65, 0.95, sip)
	var last := smoothstep(0.0, 0.5, fposmod(time, 13.0) - 10.4) - smoothstep(2.1, 2.6, fposmod(time, 13.0) - 10.4)
	var at := bowl.lerp(mouth, up).lerp(tip, last)
	GoblinGrip.reach(goblin, "right", at, Vector3(-0.8, 0.15, -0.25), Vector3(0.1, 0.4 - last * 1.4, 1.0), Vector3(1.0, -0.6, 0.2))


static var _crockery: Dictionary = {}


## A wooden spoon or soup bowl, made once.
static func crockery(kind: String) -> ArrayMesh:
	if not _crockery.has(kind):
		var kit := Shapes.new(5)
		if kind == "spoon":  # It lies along the tools' own handle line, grip at the middle.
			kit.bar(Vector3(0, -0.035, 0), Vector3(0, 0.1, 0), 0.016, 0.01, Vector3(0, 0, 1), "oak_beam", 0.001)
			kit.turned(Vector3(0, 0.115, -0.006), Vector3(0, 0, 1), [Vector2(0, 0), Vector2(0.002, 0.022), Vector2(0.012, 0.026), Vector2(0.012, 0.02), Vector2(0.007, 0)], "oak_board", 14)
		else:
			kit.turned(Vector3.ZERO, Vector3.UP, [Vector2(0, 0), Vector2(0, 0.04), Vector2(0.02, 0.062), Vector2(0.05, 0.072), Vector2(0.05, 0.062), Vector2(0.03, 0.05), Vector2(0.032, 0)], "oak_board", 20, 0.002)
		_crockery[kind] = kit.build()
	return _crockery[kind]
