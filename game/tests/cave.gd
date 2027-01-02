extends RefCounted
## The look of the underground. Called from run_tests.gd.


static func run_all(suite: SceneTree) -> void:
	print("-- Underground")
	var world: RefCounted = suite.new_world()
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
	var lawn: Array = world.land_surface(open)[0]
	suite.check(Cave.shelter(world, lawn, open).is_empty(), "open ground keeps its grass")
	var whole := Node3D.new()
	var steps := Node3D.new()
	Undergrowth.strew(whole, lawn, open)
	var job := Undergrowth.begin(steps, lawn, open)
	var took := 1
	while not Undergrowth.grow(job, 0) and took < 1000:
		took += 1
	var same := whole.get_child_count() > 0 and whole.get_child_count() == steps.get_child_count()
	for i in whole.get_child_count() if same else 0:
		same = same and whole.get_child(i).multimesh.buffer == steps.get_child(i).multimesh.buffer
	suite.check(same and took > 1, "grass that grows a little at a time stands where it always did (%d steps)" % took)
	whole.free()
	steps.free()
