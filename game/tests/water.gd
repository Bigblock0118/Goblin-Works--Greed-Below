extends RefCounted
## The shapes of running water. Called from run_tests.gd.


static func run_all(suite: SceneTree) -> void:
	print("-- Water")
	var level := Water.strip([[Vector3.ZERO, 4.0, 0.2], [Vector3(0, 0, 5), 4.0, 0.2]], 4)
	var flat := level.surface_get_arrays(0)
	suite.check(flat[Mesh.ARRAY_VERTEX].size() == 10 and flat[Mesh.ARRAY_TANGENT].size() == 40, "level water is one sheet that waves can lean")
	suite.check(is_equal_approx(flat[Mesh.ARRAY_TEX_UV][9].y, 5.0) and is_equal_approx(flat[Mesh.ARRAY_TEX_UV2][9].y, 4.0), "its measures are metres, so waves are the same size on every stream")
	var fall := Water.strip([[Vector3.ZERO, 2.0, 0.2], [Vector3(0, 0, 1), 2.0, 0.9], [Vector3(0, -4, 1.5), 2.0, 0.9]], 4)
	suite.check(fall.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == 25, "a fall has a second sheet in front")
	var bank := Node3D.new()
	Water.wet_banks(bank, [[Vector3.ZERO, 4.0, 0.2], [Vector3(0, 0, 20), 4.0, 0.2], [Vector3(0, -9, 21), 4.0, 0.9]])
	suite.check(bank.get_child_count() == 2, "banks are wet along level water and not down a fall")
	bank.free()
