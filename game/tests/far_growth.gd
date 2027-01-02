extends RefCounted
## Bushes and grass on the far land. Called from run_valley_tests.gd.

const World := preload("res://world.gd")
const Geo := preload("res://geo.gd")


static func run_all(suite: SceneTree) -> void:
	print("-- Growth on the far land")
	var world := World.new()
	var ground := Ground.new(world)
	var growth := FarGrowth.new(world, Ground._far_mesh)
	var here := Vector2i((Vector2(112, 60) / FarGrowth.TILE).floor())
	var bushes: Array[PackedFloat32Array] = []
	var tufts := 0
	var open := true
	var standing := 0
	for x in range(-3, 4):
		for z in range(-3, 4):
			var mine := FarGrowth._bushes(here + Vector2i(x, z))
			bushes.append_array(mine)
			tufts += FarGrowth._tufts(here + Vector2i(x, z), 1.0).size() / 16
	for bush in bushes:
		open = open and not FarGrowth._on_road(bush[0], bush[1]) and not FarGrowth._kept_open(bush[0], bush[1])
		standing += int(absf(FarGrowth._ground(bush[0], bush[1])[0] - world.land_top(bush[0], bush[1])) < 1.0)
	suite.check(bushes.size() > 300 and bushes.size() < 2600, "the meadow has bushes, but not everywhere (%d)" % bushes.size())
	suite.check(tufts > 4000 and tufts < 16000, "and grass beyond the near grass (%d tufts)" % tufts)
	suite.check(open, "no bush stands on a road, at a site or on ground kept for factories")
	suite.check(standing > bushes.size() * 0.95, "the far land and the real land agree on where the ground is (%d of %d)" % [standing, bushes.size()])
	var again := FarGrowth._bushes(here)
	suite.check(again == FarGrowth._bushes(here), "a place always grows the same")

	# One tile, as it is when the player stands on it.
	growth._plant(here, [again, PackedFloat32Array()])
	var held: Dictionary = growth._tiles[here]
	growth._clear(held)
	suite.check(held.gone.is_empty(), "bushes stand on untouched ground (%d of %d do not)" % [held.gone.size(), again.size()])
	growth._built[1] = held.roots[0] + Vector3(1, 0.5, 0)
	growth._clear(held)
	suite.check(held.gone.has(0) and held.gone.size() < again.size(), "one makes way for what is built on it")
	growth._built.clear()
	growth._clear(held)
	suite.check(held.gone.is_empty(), "and comes back when that is taken down")
	growth._near_by(Vector3(here.x + 0.5, 0, here.y + 0.5) * FarGrowth.TILE)
	var near_by: Mesh = held.bushes.multimesh.mesh
	growth._near_by(Vector3(here.x + 5, 0, here.y) * FarGrowth.TILE)
	var far_off: Mesh = held.bushes.multimesh.mesh
	suite.check(far_off.get_faces().size() * 2 == near_by.get_faces().size() and far_off.get_aabb().grow(0.2).encloses(near_by.get_aabb()), "far off it is the same bush with half the triangles")
	growth.free()
	ground.free()
