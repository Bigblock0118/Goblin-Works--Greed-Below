extends SceneTree
## Takes the flat pictures that stand in for trees far away. Run it after changing Trees.pine() or Trees.oak():
##   godot --path game --script ../art/trees/bake_far.gd
## It needs a window, and writes far_pine_color.png and far_oak_color.png in game/art/textures.

const WIDE := 256
const HIGH := 512


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(WIDE, HIGH) * 4
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	view.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12.0
	camera.position = Vector3(0, 6, 20)
	view.add_child(camera)
	var tree := MeshInstance3D.new()
	view.add_child(tree)
	await _bake(view, camera, tree, "pine", Trees.PINES, Vector2i(WIDE, HIGH), 12.0)
	# An oak is cut off at its stump, so both are needed.
	var foot := MeshInstance3D.new()
	foot.mesh = Trees.stump(0)
	view.add_child(foot)
	await _bake(view, camera, tree, "oak", Trees.OAKS, Vector2i(HIGH, HIGH), 8.0)
	quit()


func _bake(view: SubViewport, camera: Camera3D, tree: MeshInstance3D, kind: String, count: int, size: Vector2i, tall: float) -> void:
	view.size = size * 4 if kind == "pine" else size * 3
	camera.size = tall
	camera.position.y = tall / 2.0
	var sheet := Image.create_empty(size.x * count, size.y, false, Image.FORMAT_RGBA8)
	for i in count:
		tree.mesh = Trees.pine(i) if kind == "pine" else Trees.oak(i)
		for frame in 4:
			await RenderingServer.frame_post_draw
		var picture := view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * i, 0))
	sheet.save_png("res://art/textures/far_%s_color.png" % kind)
	print("Took %d pictures" % count)
