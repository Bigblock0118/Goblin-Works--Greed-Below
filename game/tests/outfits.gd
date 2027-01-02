extends RefCounted
## Each of the crew wears its own things below the neck. Called from run_tests.gd.


static func run_all(suite: SceneTree) -> void:
	print("-- Outfits")
	var bodies := {"grizzle": "goblin_grumpy", "splinter": "goblin_scout", "clank": "goblin_tinker"}
	for outfit: String in GoblinOutfit.KINDS:
		var goblin := Goblin.new()
		GoblinLook.dress(goblin, GoblinLook.plain().merged({"body": bodies[outfit]}, true))
		suite.root.add_child(goblin)
		GoblinOutfit.dress(goblin, outfit)
		var pieces := goblin.skeleton.find_children("Outfit_*", "BoneAttachment3D", true, false)
		var size := 0.0
		for piece: Node in pieces:
			size = maxf(size, (piece.get_child(0) as MeshInstance3D).mesh.get_aabb().size.x)
		suite.check(not pieces.is_empty() and size > 0.1 and size < 0.9, "%s has an outfit that fits round it (%.2f m)" % [outfit, size])
		goblin.free()
