extends RefCounted
## Goblins at hard work stop now and then to wipe their brows, whatever their build.
## Called from run_tests.gd.


static func run_all(suite: SceneTree) -> void:
	print("-- Breathers")
	suite.check(GoblinJobs.resting(1.0) == 0.0 and GoblinJobs.resting(11.6) == 1.0, "work is broken off now and then")
	for kind: String in GoblinBody.KINDS:
		var goblin := Goblin.new()
		GoblinLook.dress(goblin, GoblinLook.plain().merged({"body": kind}, true))
		suite.root.add_child(goblin)
		goblin.set_process(false)
		var bones := goblin.skeleton
		goblin.pose(0.0, 0.0, 0.0, 11.6)
		GoblinJobs.apply(goblin, "hammer", 11.6)
		var hand := bones.get_bone_global_pose(bones.find_bone("left_hand")).origin
		var head := bones.get_bone_global_pose(bones.find_bone("head")).origin
		suite.check(hand.y > head.y and hand.distance_to(head) < 0.3, "%s gets a hand to its forehead (%.2f)" % [kind, hand.distance_to(head)])
		goblin.free()
