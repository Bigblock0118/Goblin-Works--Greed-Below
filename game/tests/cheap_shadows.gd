extends RefCounted
## Shadows are most of what the graphics card draws, so parts and trees carry a bare copy of
## themselves for it. Call run_all() with the test runner, which has check() and new_world().

const Examples := preload("res://examples.gd")
const World := preload("res://world.gd")
const RailsView := preload("res://rails_view.gd")


static func run_all(t: SceneTree) -> void:
	for made: Array in [["a stump", Trees.stump()], ["a long beam", Models.part("beam", Vector3(3.3, 0.2, 0.2))], ["a kiln", Models._model("kiln", World.KINDS.kiln.size, false)], ["a pine", Trees.pine(1)], ["an oak", Trees.oak(1)]]:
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
	var valley: Array = world.valley_far(32.0)
	var points: PackedVector3Array = valley[Mesh.ARRAY_VERTEX]
	var across := 1
	while points[across].z == points[0].z:
		across += 1
	Horizon.make(whole_valley(valley)).free()
	var widest := 0.0
	for piece in Horizon._peaks:
		var at := _corners(piece, 0)
		for i in range(0, at.size(), 3):
			widest = maxf(widest, Vector2(at[i].x - at[i + 1].x, at[i].z - at[i + 1].z).length())
	t.check(Horizon._peaks.size() == 14 and widest < 60.0, "the mountains keep their shape in pieces (%.0f m at most across a triangle)" % widest)
	var whole := whole_valley(valley)
	var wanted: Dictionary = {}
	_triangles(whole, wanted, 1)
	var pieces := Slices.grid(valley, across, Vector2i(7, 9))
	for piece in pieces:
		_triangles(piece, wanted, -1)
	t.check(pieces.size() > 4 and wanted.values().all(func(left: int) -> bool: return left == 0), "the far valley in %d pieces is the whole valley" % pieces.size())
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


static func whole_valley(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _triangles(mesh: ArrayMesh, count: Dictionary, by: int) -> void:
	var at := _corners(mesh, 0)
	for i in range(0, at.size(), 3):
		var key := [at[i], at[i + 1], at[i + 2]]
		count[key] = int(count.get(key, 0)) + by


## Where each corner of each triangle is, in order.
static func _corners(mesh: ArrayMesh, surface: int) -> PackedVector3Array:
	var arrays := mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		out.append(points[i])
	return out
