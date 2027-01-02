extends SceneTree
## Takes the flat pictures that stand in for pines far away. Run it after changing Trees.pine():
##   godot --path game --script ../art/trees/bake_far.gd
## It needs a window, and writes game/art/textures/far_pine_color.png.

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
	var sheet := Image.create_empty(WIDE * Trees.PINES, HIGH, false, Image.FORMAT_RGBA8)
	for i in Trees.PINES:
		tree.mesh = Trees.pine(i)
		for frame in 4:
			await RenderingServer.frame_post_draw
		var picture := view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture.resize(WIDE, HIGH, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(0, 0, WIDE, HIGH), Vector2i(WIDE * i, 0))
	sheet.save_png("res://art/textures/far_pine_color.png")
	print("Took %d pictures" % Trees.PINES)
	quit()
