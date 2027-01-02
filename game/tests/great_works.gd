extends RefCounted
## The great works by the quarry: they stand clear of where players build, and they turn.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")


static func run_all(suite: SceneTree) -> void:
	var holder := Node3D.new()
	suite.root.add_child(holder)
	var lamps := Works.raise(holder, "quarry", Callable())
	var works: GreatWorks = holder.get_node("GreatWorks")
	suite.check(works._wheel.mesh != null and lamps.size() >= 4, "the great works stand by the quarry, with their lamps lit")
	var clear := true
	for shape: CollisionShape3D in works.find_children("*", "CollisionShape3D", true, false):
		clear = clear and shape.global_position.x + shape.shape.size.x / 2.0 < Geo.origin("quarry").x - 17.4
	suite.check(clear, "they stay on the far side of the brook, off the quarry floor")
	var eye := Camera3D.new()
	holder.add_child(eye)
	eye.make_current()
	eye.global_position = works.global_position + Vector3(20, 2, 0)
	works._process(0.5)
	var turned := works._wheel.rotation.x
	suite.check(turned < 0.0 and works._pinion.rotation.x > 0.0, "the wheel turns with the brook, and the small cog against it")
	eye.global_position = works.global_position + Vector3(GreatWorks.MOVES + 10.0, 2, 0)
	works._process(0.5)
	suite.check(works._wheel.rotation.x == turned, "they stand still when nobody is near enough to see")
	holder.free()
	# A game from before it was built keeps the machines that stand there.
	var world := World.new()
	var spot := Geo.origin("quarry") + Vector3(-20.0, 0.9, 30.0)
	var wheel := {"c": "place", "k": "wheel", "p": spot}
	suite.check(GreatWorks.stands(world) and world.execute(wheel) == World.IN_THE_WAY and world.why_not(wheel) == World.IN_THE_WAY, "nobody builds into the great works")
	suite.check(world.run_command_as(wheel, 1) == "", "a wheel stood in the brook before (%s)" % world.why_not(wheel))
	world.save_path = "user://great_works_test.json"
	suite.check(world.save_game() and world.load_game() and world.ids().size() == 1, "its game still loads, with the wheel")
	suite.check(not GreatWorks.stands(world), "the great works leave room for it")
	holder = Node3D.new()
	suite.root.add_child(holder)
	Works.raise(holder, "quarry", Callable(), GreatWorks.stands(world))
	suite.check(holder.get_node_or_null("GreatWorks") == null and world.execute({"c": "place", "k": "wheel", "p": spot + Vector3(0, 0, -5)}) != World.IN_THE_WAY, "and players go on building there")
	holder.free()
