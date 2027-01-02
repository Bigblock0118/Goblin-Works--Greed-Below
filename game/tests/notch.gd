class_name NotchTests
## A trunk shows the axe's work: a notch that grows with each blow and goes when the tree does.

const Geo := preload("res://geo.gd")


## In a game that is running.
static func run_all(suite: SceneTree, game: Node3D) -> void:
	var world: RefCounted = game.world
	game.player.position = Geo.SPAWNS[Geo.SITES.find("quarry")]
	game.player.velocity = Vector3.ZERO
	await suite.frames(30)
	var oaks: Array = game.view._scenery.get_children().filter(func(n: Node) -> bool: return str(n.get_meta("tag", "")).begins_with("tree:") and n.has_node("Canopy") and not world.tree_felled(int(str(n.get_meta("tag")).get_slice(":", 1))))
	suite.check(oaks.size() >= 1, "there is an oak to cut a notch in")
	if oaks.is_empty():
		return
	var oak: Node3D = oaks[0]
	var idx := int(str(oak.get_meta("tag")).get_slice(":", 1))
	var strike := {"c": "strike_tree", "tree": idx, "p": oak.position}
	suite.check(oak.get_node_or_null("Notch") == null, "a whole trunk has no notch")
	var sizes: Array[Vector3] = []
	var facing := Vector3.ZERO
	for blow in Notch.needed(world.stock()) - 1:
		world.execute(strike)
		await suite.frames(10)
		var notch := oak.get_node_or_null("Notch") as Decal
		sizes.append(Vector3.ZERO if notch == null else notch.size)
		if notch != null and blow == 0:
			facing = (oak.transform * notch.position) - oak.position
	suite.check(sizes[0].x > 0.0 and range(1, sizes.size()).all(func(i: int) -> bool: return sizes[i].x > sizes[i - 1].x and sizes[i].z > sizes[i - 1].z), "the notch grows with every blow")
	var to_player: Vector3 = game.player.position - oak.position
	suite.check(Vector2(facing.x, facing.z).angle_to(Vector2(to_player.x, to_player.z)) < 0.1, "it is cut on the chopper's side")
	world.execute({"c": "undo"})
	await suite.frames(10)
	suite.check((oak.get_node("Notch") as Decal).size == sizes[sizes.size() - 2], "undoing a blow shrinks it")
	world.execute(strike)
	world.execute(strike)
	await suite.frames(10)
	suite.check(world.tree_felled(idx) and oak.get_node_or_null("Notch") == null, "a felled tree has none")
	world.execute({"c": "undo"})
	await suite.frames(10)

	# And on a tree of the woods.
	var forest: Node = game.view._forest
	var tree: Vector3 = Forest._places[0]
	game.player.position = tree + Vector3(2.0, 0.5, 0.0)
	game.player.velocity = Vector3.ZERO
	await suite.frames(20)
	var near: Array = forest._near.keys().filter(func(id: int) -> bool: return not forest._gone.has(id) and world.tree_hit_count(id) == 0 and not world.tree_felled(id))
	if near.is_empty():
		suite.check(false, "a tree of the woods is near")
		return
	var id: int = near[0]
	var refused: String = world.execute({"c": "strike_tree", "tree": id, "p": game.player.position})
	suite.check(refused == "", "a tree of the woods can be struck %s" % refused)
	await suite.frames(10)
	suite.check(forest._near[id].get_node_or_null("Notch") != null, "a tree of the woods shows it too")
	world.execute({"c": "undo"})
	await suite.frames(10)
	suite.check(forest._near[id].get_node_or_null("Notch") == null, "and loses it on undo")
