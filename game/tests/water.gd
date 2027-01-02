extends RefCounted
## The shapes of running water. Called from run_tests.gd.

const Geo := preload("res://geo.gd")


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
	_rivers(suite)


static func _rivers(suite: SceneTree) -> void:
	var world: RefCounted = suite.new_world()
	var down := true
	var inside := true
	var held := true
	for stream: Dictionary in Geo.streams():
		var rows := ValleyWater.rows(stream.points, stream.width, world)
		for i in rows.size() - 1:
			down = down and rows[i + 1][0].y <= rows[i][0].y + 0.01
		if not stream.has("name"):
			continue
		for row: Array in rows:
			if row[2] >= 0.6:
				continue
			# Banks stand 0.7 above the water that the land was cut for.
			var line: Vector3 = row[0]
			var near := INF
			for i in stream.points.size() - 1:
				var on := Geometry3D.get_closest_point_to_segment(line, stream.points[i], stream.points[i + 1])
				near = minf(near, on.distance_to(line))
			inside = inside and (row.size() == 3 or near < 0.6)  # Only the steps on slopes have four parts.
			held = held and world.land_top(line.x, line.z) > line.y - 4.0
	suite.check(down, "every stream runs downhill all the way")
	suite.check(inside, "its steps stay between its bed and its banks")
	suite.check(held, "no river hangs in the air before it falls")
	var far: Array = []
	far.resize(Mesh.ARRAY_MAX)
	var spot: Vector3 = Geo.streams().filter(func(s: Dictionary) -> bool: return s.get("name", "") == "Blackwater")[0].points[10]
	var cell := Vector3(roundf(spot.x / 4.0) * 4.0, 90.0, roundf(spot.z / 4.0) * 4.0)
	far[Mesh.ARRAY_VERTEX] = PackedVector3Array([cell, cell + Vector3(60, 0, 0)])
	River.open_beds(far, 4.0)
	suite.check(far[Mesh.ARRAY_VERTEX][0].y < spot.y and far[Mesh.ARRAY_VERTEX][1].y == 90.0, "far land never covers a river, and keeps its height elsewhere")
