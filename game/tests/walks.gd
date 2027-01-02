extends RefCounted
## Captured walking and standing, laid over a goblin.


static func run(suite: SceneTree) -> void:
	var goblin := Goblin.new()
	suite.root.add_child(goblin)
	GoblinLook.dress(goblin, GoblinLook.plain())
	var grounded := true
	var moved := true
	for style: String in ["plain", "old", "heavy", "rushed"]:
		goblin.gait = style
		var knees := []
		for i in 40:
			goblin.pose(TAU * i / 40.0, 1.0, 0.0, 1.0)
			grounded = grounded and absf(goblin.sole()) < 0.01
			knees.append(goblin.skeleton.get_bone_pose_rotation(goblin.skeleton.find_bone("left_leg")))
		moved = moved and (knees[0] as Quaternion).angle_to(knees[20]) > 0.12
		goblin.pose(0.0, 0.0, 0.0, 3.0)
		grounded = grounded and absf(goblin.sole()) < 0.01
	suite.check(moved, "every captured walk swings its legs")
	suite.check(grounded, "and keeps a boot on the ground, walking and standing")
	goblin.free()
