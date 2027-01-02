extends RefCounted
## Shadows are most of what the graphics card draws, so parts and trees carry a bare copy of
## themselves for it. Call run_all() with the test runner, which has check() and new_world().

const Examples := preload("res://examples.gd")
const RailsView := preload("res://rails_view.gd")


static func run_all(t: SceneTree) -> void:
	for made: Array in [["a gear", Models.part("gear", Vector3(1, 1, 0.3))], ["a pine", Trees.pine(1)], ["an oak", Trees.oak(1)]]:
		var mesh: ArrayMesh = made[1]
		var bare: ArrayMesh = mesh.shadow_mesh
		var alike := bare != null and bare.get_surface_count() == mesh.get_surface_count()
		var fewer := 0
		if alike:
			for i in mesh.get_surface_count():
				alike = alike and _corners(mesh, i) == _corners(bare, i)
				fewer += mesh.surface_get_array_len(i) - bare.surface_get_array_len(i)
		t.check(alike and fewer > 0, "%s throws the same shadow from %d fewer corners" % [made[0], fewer])
	var world: RefCounted = t.new_world()
	Examples.railway(world)
	var rails := RailsView.new()
	rails.world = world
	rails.refresh()
	var longest := 0.0
	for stretch in rails.get_children():
		var many := (stretch as MultiMeshInstance3D).multimesh
		var box := AABB(many.get_instance_transform(0).origin, Vector3.ZERO)
		for i in many.instance_count:
			box = box.expand(many.get_instance_transform(i).origin)
		longest = maxf(longest, box.size[box.size.max_axis_index()])
	t.check(rails.get_child_count() > 3 and longest <= RailsView.STRETCH, "a long track is drawn in %d short stretches" % rails.get_child_count())
	rails.free()


## Where each corner of each triangle is, in order.
static func _corners(mesh: ArrayMesh, surface: int) -> PackedVector3Array:
	var arrays := mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		out.append(points[i])
	return out
