extends SceneTree
## Makes the parts in models.gd beforehand and saves them in models/baked/: with shade worked out in
## every corner, and simpler shapes for when they are far away. Run it after changing models.gd,
## shapes.gd or worn.gd:
##   godot --headless --path game --script res://art/bake_models.gd
## Add names after `--` to make only the files that start with them, such as `-- crusher tool_dig`.

const World := preload("res://world.gd")
const RAYS := 64


## Every file name, and how its mesh is made.
static func all() -> Dictionary:
	var list: Dictionary = {}
	for kind: String in World.KINDS:
		var size: Vector3 = World.KINDS[kind].size
		if not ResourceLoader.exists(Models.FILE % kind):
			list[Models.file_name(kind, size)] = Models._model.bind(kind, size, false)
	for title: String in Models.PIECES:
		list[title] = Models._piece.bind(title)
	list[Models.file_name("windmill_still", World.KINDS.windmill.size)] = Models._piece.bind("windmill_still", World.KINDS.windmill.size)
	for kind: String in Ports.OUT:
		list[kind + "_outlet"] = Models._piece.bind(kind + "_outlet")
	for kind: String in Models.WITH_CHUTE:
		var size: Vector3 = World.KINDS[kind].size
		list[Models.file_name(kind + "_still", size)] = Models._piece.bind(kind + "_still", size)
	for kind: String in LaterModels.MOVING:
		var size: Vector3 = World.KINDS[kind].size
		list[Models.file_name(kind + "_still", size)] = Models._piece.bind(kind + "_still", size)
		for each: Array in LaterModels.MOVING[kind]:
			list[kind + "_" + each[0]] = Models._piece.bind(kind + "_" + each[0])
	for kind: String in Models.FITTINGS:
		list["fitting_" + kind] = Models._fitting.bind(kind)
	for kind: String in Models.TOOLS:
		list["tool_" + kind] = Models._tool.bind(kind)
	return list


## What tells one shape from another, whatever its shade: compared by the game's test.
static func print_of(mesh: Mesh) -> Array:
	var found: Array = []
	for i in mesh.get_surface_count():
		var points: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var middle := Vector3.ZERO
		for p in points:
			middle += p / points.size()
		found.append([points.size(), middle, mesh.surface_get_material(i).resource_path])
	return found


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Worn.baking = RAYS
	DirAccess.make_dir_recursive_absolute("res://art/models/baked")
	var wanted := OS.get_cmdline_user_args()
	var list := all()
	for title: String in list:
		if not wanted.is_empty() and not Array(wanted).any(func(start: String) -> bool: return title.begins_with(start)):
			continue
		var made: Mesh = list[title].call()
		var lean := ImporterMesh.new()
		for i in made.get_surface_count():
			var format: int = made.surface_get_format(i) & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			lean.add_surface(Mesh.PRIMITIVE_TRIANGLES, made.surface_get_arrays(i), [], {}, made.surface_get_material(i), "", format | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		lean.generate_lods(25.0, 60.0, [])
		var mesh := lean.get_mesh()
		mesh.set_meta("print", print_of(made))
		var problem := ResourceSaver.save(mesh, Models.BAKED % title, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d corners, %d simpler shapes%s" % [title, made.surface_get_array_len(0), lean.get_surface_lod_count(0), "" if problem == OK else ", NOT SAVED"])
	quit()
