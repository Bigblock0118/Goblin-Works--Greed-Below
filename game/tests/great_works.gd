extends RefCounted
## The great works by the quarry: they stand clear of where players build, and they turn.

const Geo := preload("res://geo.gd")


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
