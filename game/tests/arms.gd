extends RefCounted
## The first-person arms: forearms filled out, and a whole sleeve on each.


static func run(suite: SceneTree) -> void:
	var goblin := Goblin.new()
	suite.root.add_child(goblin)
	GoblinLook.dress_arms(goblin, GoblinLook.plain())
	var arrays := goblin.body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var marks: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var cloth := {-1.0: 0, 1.0: 0}
	var thinnest := INF
	for side: float in [-1.0, 1.0]:
		var name := "left" if side < 0.0 else "right"
		var elbow := goblin.skeleton.get_bone_global_rest(goblin.skeleton.find_bone(name + "_forearm")).origin
		var wrist := goblin.skeleton.get_bone_global_rest(goblin.skeleton.find_bone(name + "_hand")).origin
		var section := GoblinLook._section(arrays, elbow.lerp(wrist, 0.25), (wrist - elbow).normalized())
		thinnest = minf(thinnest, maxf(section.size.x, maxf(section.size.y, section.size.z)))
		for i in indices:
			if marks[i * 4 + 3] < -0.5 and signf(points[i].x) == side:
				cloth[side] += 1
	suite.check(cloth[-1.0] > 0 and cloth[1.0] > 0, "each first-person arm ends in a sleeve")
	suite.check(thinnest > 0.07, "and has a forearm to match its hands (%.3f m across)" % thinnest)
	goblin.free()
