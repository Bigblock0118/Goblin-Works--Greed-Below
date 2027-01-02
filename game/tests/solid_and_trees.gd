class_name SolidAndTrees
## Stones and scenery are in the way of the player but not of the aim, and site pines can be cut.

const Geo := preload("res://geo.gd")


static func run_all(suite: SceneTree) -> void:
	var holder := Node3D.new()
	suite.root.add_child(holder)
	var hard := Solid.body(holder)
	Solid.stone(hard, Rocks.stone(0), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.2), Vector3(0, -300, 0)))
	Solid.stone(hard, Rocks.stone(0), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.2), Vector3(5, -300, 0)))
	suite.check(hard.get_shape_owners().size() == 1, "a big stone is solid and a small one is walked over")
	await suite.physics_frame
	await suite.physics_frame
	var space := holder.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(0, -295, 0), Vector3(0, -305, 0))
	suite.check(not space.intersect_ray(ray).is_empty(), "the stone is there to be bumped into")
	ray.collision_mask = Solid.AIM
	suite.check(space.intersect_ray(ray).is_empty(), "the aim goes through it")
	holder.free()


## In a game that is running. The pines at a site are cut like the trees of the woods.
static func site_pines(suite: SceneTree, game: Node3D) -> void:
	var world: RefCounted = game.world
	for first: int in [game.view.YARD_PINES, game.view.QUARRY_PINES]:
		var site := "yard" if first == game.view.YARD_PINES else "quarry"
		game.player.position = Geo.SPAWNS[Geo.SITES.find(site)]
		game.player.velocity = Vector3.ZERO
		await suite.frames(30)
		var pines: Array = game.view._scenery.get_children().filter(func(n: Node) -> bool: return n.get_node_or_null("Stump") != null)
		suite.check(pines.size() >= 4, "pines stand in the %s (%d)" % [site, pines.size()])
		var pine: Node3D = pines[0]
		var idx := int(str(pine.get_meta("tag")).get_slice(":", 1))
		var wood: int = world.stock().wood
		var refused := ""
		for blow in 4:
			refused += world.execute({"c": "strike_tree", "tree": idx, "p": pine.position})
		await suite.frames(90)
		suite.check(refused == "" and world.stock().wood == wood + 6, "four blows fell a %s pine for 6 timber (%s)" % [site, refused])
		suite.check(pine.get_node("Stump").visible and not pine.get_node("Canopy").visible, "and its stump is left")
		world.execute({"c": "undo"})
		await suite.frames(5)
		suite.check(pine.get_node("Canopy").visible and not pine.get_node("Stump").visible and world.stock().wood == wood, "undo stands it up again")
