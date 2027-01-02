extends RefCounted
## The look of the underground. Called from run_tests.gd.


static func run_all(suite: SceneTree) -> void:
	print("-- Underground")
	var world: RefCounted = suite.new_world()
	world.reset()
	var deep := Vector3i(41, -6, 14)  # A corner of the great cavern's floor.
	var land: Array = world.land_surface(deep)[0]
	var covered := Cave.shelter(world, land, deep)
	suite.check(covered.size() == land[Mesh.ARRAY_VERTEX].size() and covered.count(1) > 0, "the cavern's floor has a roof over it")
	var green := 0
	for i in covered.size():
		if covered[i] == 1 and land[Mesh.ARRAY_COLOR][i].r > 0.0:
			green += 1
	suite.check(green == 0, "no grass under a roof of land")
	var body := Node3D.new()
	Undergrowth.strew(body, land, deep, covered)
	var plants := body.get_child_count()
	Cave.strew(body, land, deep, covered)
	suite.check(plants == 0 and body.get_child_count() > 0, "no undergrowth in the cavern, but dripstone and rubble")
	body.free()
	var open := Vector3i(25, -1, 6)  # The road outside the quarry.
	suite.check(Cave.shelter(world, world.land_surface(open)[0], open).is_empty(), "open ground keeps its grass")
