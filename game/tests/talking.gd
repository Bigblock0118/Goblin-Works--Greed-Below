extends RefCounted
## Whoever is talking can be seen to: every body has a jaw that follows the recording.
## Called from run_tests.gd.


static func run_all(suite: SceneTree) -> void:
	print("-- Talking")
	for kind: String in GoblinBody.KINDS:
		var goblin := Goblin.new()
		GoblinLook.dress(goblin, GoblinLook.plain().merged({"body": kind}, true))
		suite.root.add_child(goblin)
		goblin.set_process(false)
		var marks: PackedVector2Array = goblin.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		var lips := 0
		for mark in marks:
			lips += int(mark.x > 0.5)
		suite.check(goblin.skeleton.find_bone("jaw") >= 0 and lips > 0, "%s has a jaw and lips that part" % kind)
		var jaw := goblin.skeleton.find_bone("jaw")
		var shut := goblin.skeleton.get_bone_pose_rotation(jaw)
		goblin.say("no_such_line", 1.0)
		var widest := 0.0
		for i in 50:
			goblin._speak(0.02)
			widest = maxf(widest, shut.angle_to(goblin.skeleton.get_bone_pose_rotation(jaw)))
		suite.check(goblin.talking() or widest > 0.1, "%s opens its mouth to speak" % kind)
		for i in 30:
			goblin._speak(0.02)
		suite.check(not goblin.talking() and shut.angle_to(goblin.skeleton.get_bone_pose_rotation(jaw)) < 0.01,
				"%s shuts it when the line is over" % kind)
		goblin.free()
	var heard: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GoblinMouth.ENVELOPES))
	suite.check(heard.size() >= 20 and GoblinMouth.loudness("tut_grizzle_start", 999.0) == 0.0, "the voice lines have been measured")
