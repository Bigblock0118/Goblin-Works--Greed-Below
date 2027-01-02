extends RefCounted
## The light through the day, and that scenery stays out of the players' way. Called from run_tests.gd.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Ground := preload("res://ground.gd")


static func run_all(suite: SceneTree) -> void:
	print("-- Light and scenery")
	_day(suite)
	_works(suite)
	_undergrowth(suite)
	_rocks(suite)
	_site_walls(suite)
	_trees(suite)
	_forest_floor(suite)


static func _day(suite: SceneTree) -> void:
	var light := Daylight.new(true)
	suite.root.add_child(light)
	var low := true
	for i in 12:
		light.show_time(0.2 + i * 0.05, false, 1000.0)
		low = low and light.sun.rotation_degrees.x <= -18.0 and light.sun.rotation_degrees.x >= -36.0
		low = low and light.sun.light_color.r > light.sun.light_color.b
	suite.check(low, "the sun stays low and warm through the working day")
	light.show_time(0.98, false, 1000.0)
	suite.check(light.sun.light_energy > 1.0 and light.env.ambient_light_energy * light.env.ambient_light_color.get_luminance() > 0.5, "night keeps moonlight to see by")
	light.show_time(0.5, true, 1000.0)
	suite.check(light.sun.light_energy < 0.6 and light.env.ambient_light_energy < 0.2, "caves are dark at noon")
	for quality: String in ["low", "medium", "high"]:
		light.set_quality(quality)
		suite.check(light.env.ssr_enabled == (quality == "high") and light.env.ssao_enabled == (quality != "low"), "%s quality pays for what it says" % quality)
	light.set_quality("medium")
	light.free()


static func _works(suite: SceneTree) -> void:
	var holder := Node3D.new()
	suite.root.add_child(holder)
	Works.raise(holder, "quarry", Callable())
	var o := Geo.origin("quarry")
	# The ore floor, the face, the rim behind it and the middle of the brook belong to the players,
	# but for the brook's last 10 m, where the great works' wheel stands.
	var kept := [AABB(o + Vector3(-16, -1, -16), Vector3(32, 30, 27)), AABB(o + Vector3(-22, -2, -11), Vector3(4, 5, 35))]
	var clear := true
	for body in holder.get_children():
		for shape in body.find_children("*", "CollisionShape3D", true, false):
			var at: Transform3D = body.transform * shape.transform
			var half: Vector3 = shape.shape.size / 2.0
			for space: AABB in kept:
				clear = clear and not space.intersects(at * AABB(-half, half * 2.0))
	suite.check(holder.get_child_count() == 8 and clear, "old works leave the ore floor, the face, the rim and the brook clear")
	holder.free()


static func _undergrowth(suite: SceneTree) -> void:
	var world: World = suite.new_world()
	var grown := 0
	var on_road := 0
	for chunk: Vector3i in world.valley_chunks_around(Vector3(130, 0, 47), 3):
		var surface := world.land_surface(chunk)
		if surface.is_empty():
			continue
		var body := Node3D.new()
		Undergrowth.strew(body, surface[0], chunk)
		for node: MultiMeshInstance3D in body.get_children():
			for i in node.multimesh.instance_count:
				grown += 1
				var at := node.position + node.multimesh.get_instance_transform(i).origin
				var near := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(70, 45), Vector2(205, 50))
				on_road += 1 if near.distance_to(Vector2(at.x, at.z)) < 1.9 else 0
		body.free()
	var made := Ground.REACH * Ground.SIDE
	suite.check(Undergrowth.SEEN.max() < made and Cave.SEEN.max() + 7.0 <= made + 1.0 and Forest.SHOWN + 4.0 <= Forest.REACH, "nothing is seen so far off that it snaps in with the land it stands on")
	suite.check(grown > 500 and on_road == 0, "turf and stones grow beside the road, not on it (%d, %d on it)" % [grown, on_road])


static func _rocks(suite: SceneTree) -> void:
	var solid := true
	for i in Rocks.COUNT:
		var boulder := Rocks.boulder(i)
		var bulk: ConvexPolygonShape3D = boulder.get_child(1).shape
		var box := Rocks.mesh(i).get_aabb()
		solid = solid and bulk.points.size() >= 8 and absf(maxf(box.size.x, box.size.z) - Rocks.WIDE[i]) < 0.01 and box.position.y < 0.0
		boulder.free()
	suite.check(solid, "every boulder is as wide as it says, a little sunk, and can be bumped into")
	var light := true
	for i in Rocks.STONES:
		light = light and Rocks.stone(i).surface_get_array_index_len(0) / 3 < 300
	suite.check(light, "loose stones have under 300 triangles")


static func _trees(suite: SceneTree) -> void:
	var cheap := true
	var rooted := true
	var meshes: Array[Mesh] = []
	for i in Trees.PINES:
		meshes.append(Trees.pine(i))
	for i in Trees.OAKS:
		meshes.append(Trees.oak(i))
	for mesh in meshes:
		var corners := 0
		for surface in mesh.get_surface_count():
			corners += mesh.surface_get_array_len(surface)
		cheap = cheap and corners / 3 < 3000 and mesh.get_surface_count() == 2
		rooted = rooted and mesh.get_aabb().position.y < Trees.STUMP_HIGH and mesh.get_aabb().size.y > 4.0
	suite.check(cheap, "a tree stays under 3000 triangles and two materials")
	suite.check(rooted, "trees stand on the ground or on their stump")
	var node := Trees.pine_node(1)
	var far: GeometryInstance3D = node.get_child(0)
	suite.check(node.visibility_range_end > Trees.FAR and far.visibility_range_begin < Trees.FAR - Trees.SWAP and far.mesh.surface_get_array_len(0) <= 18, "far pines turn into flat pictures")
	node.free()


static func _forest_floor(suite: SceneTree) -> void:
	var world: World = suite.new_world()
	var woods := Forest.new(world)
	var under := 0
	var of := 0
	for i in Forest._places.size():
		var at := Forest._places[i]
		if Forest._kinds[i] < BiomeTrees.SNOWY and Biomes.mix(at.x, at.z)[2] > 0.99 and Biomes.at(at.x, at.z) == Biomes.PINEWOOD:
			of += 1
			under += int(ForestFloor.at(at.x, at.z) > 0.6)
	suite.check(of > 100 and under > of * 0.95, "needles lie under the pines (%d of %d)" % [under, of])
	var bare := true
	for spot: Array in Forest.OPEN:
		bare = bare and ForestFloor.at(spot[0], spot[1]) == 0.0
	suite.check(bare, "no leaves lie on the open ground for factories")
	var light := Daylight.new(true)
	suite.root.add_child(light)
	for quality: String in ["low", "medium", "high"]:
		light.set_quality(quality)
		var on := quality != "low"
		suite.check(Land.material().get_shader_parameter("litter_on") == on and Land.material().get_shader_parameter("mud_on") == on, "%s quality has %s forest floor and road mud" % [quality, "scanned" if on else "no scanned"])
	light.set_quality("medium")
	light.free()
	woods.free()


## The coarse far land must not cover a site's walls while the land around it is still being made.
static func _site_walls(suite: SceneTree) -> void:
	var world := World.new()
	var ground := Ground.new(world)
	suite.root.add_child(ground)
	ground.enter("quarry", Geo.SPAWNS[1])
	var left_out: Vector4 = ground._far.get_shader_parameter("near_site")
	suite.check(left_out.x == Geo.origin("quarry").x and left_out.z > 0.0, "the quarry's walls show in full as soon as you are there")
	suite.check(Land.material().get_shader_parameter("worked_zone").z > 0.0 and ground._far.get_shader_parameter("worked_zone").z == 0.0, "only the near quarry shows its iron and drill marks")
	ground.free()
