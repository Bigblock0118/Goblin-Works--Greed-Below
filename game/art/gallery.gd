extends Node3D
## Every material and part side by side, in the game's own light.
## Run it from the editor (F6), or save pictures with
## godot --path game res://art/gallery.tscn -- --shots=<folder>

const World := preload("res://world.gd")

var _camera := Camera3D.new()


func _ready() -> void:
	Art.light(self)
	_camera.fov = 45.0
	add_child(_camera)
	_show(Art.box(Vector3(40, 1, 40), {"face": "gravel"}, Vector3.ZERO, 0.0), Vector3(0, -0.5, 0), "")
	var names := Array(DirAccess.get_files_at("res://art/materials")).map(func(file: String) -> String: return file.get_slice(".", 0))
	for i in names.size():
		var at := Vector3((i % 8 - 3.5) * 1.5, 0.5 + (2 - i / 8) * 1.45, -5)
		_show(Art.box(Vector3.ONE, {"face": names[i]}), at, names[i])
	var kinds: Array = World.KINDS.keys()
	for i in kinds.size():
		var size: Vector3 = World.KINDS[kinds[i]].size
		_show(Art.part(kinds[i], size), Vector3((i % 6 - 2.5) * 2.6, size.y / 2.0, 5 + (i / 6) * 2.8), kinds[i])
	_look(Vector3(0, 2.6, 4.2), Vector3(0, 1.95, -5))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_save(arg.get_slice("=", 1))


func _show(mesh: Mesh, at: Vector3, title: String) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)
	var label := Label3D.new()
	label.text = title
	label.pixel_size = 0.004
	label.outline_size = 10
	label.position = at + Vector3(0, mesh.get_aabb().size.y / 2.0 + 0.12, mesh.get_aabb().size.z / 2.0)
	add_child(label)


func _look(from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)


func _save(folder: String) -> void:
	await _shot(folder + "/materials.png")
	_look(Vector3(0, 6.5, 19), Vector3(0, 0.4, 6.2))
	await _shot(folder + "/parts.png")
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
