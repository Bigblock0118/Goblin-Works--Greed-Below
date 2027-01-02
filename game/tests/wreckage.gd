extends RefCounted
## The broken works nobody has placed yet: they build, stand on the ground and have something solid.
## Called from run_valley_tests.gd.


static func run_all(suite: SceneTree) -> void:
	print("-- Wreckage")
	for piece_name in Wreckage.NAMES:
		var mesh := Wreckage.mesh(piece_name)
		var box := mesh.get_aabb()
		suite.check(mesh.get_surface_count() > 0 and box.position.y < 0.1 and box.end.y > 0.4, "%s builds and stands on the ground" % piece_name)
		var body := Wreckage.piece(piece_name)
		suite.check(body.get_child_count() > 1, "%s is solid" % piece_name)
		body.free()
