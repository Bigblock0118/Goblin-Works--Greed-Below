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
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60, 60)
	floor_mesh.material = Art.material("gallery_floor") if ResourceLoader.exists(Art.FOLDER % "gallery_floor") else StandardMaterial3D.new()
	if floor_mesh.material is BaseMaterial3D:  # Gravel at its real size across the whole floor.
		var ground: BaseMaterial3D = floor_mesh.material.duplicate()
		ground.uv1_scale = Vector3(floor_mesh.size.x * ground.uv1_scale.x, floor_mesh.size.y * ground.uv1_scale.y, 1)
		floor_mesh.material = ground
	_show(floor_mesh, Vector3.ZERO, "")
	var names := Array(DirAccess.get_files_at("res://art/materials")).map(func(file: String) -> String: return file.get_slice(".", 0))
	for i in names.size():
		var ball := SphereMesh.new()
		ball.radius = 0.6
		ball.height = 1.2
		ball.material = Art.material(names[i])
		_show(ball, Vector3((i % 8 - 3.5) * 1.5, 0.7 + (i / 8) * 1.55, -5), names[i])
	var kinds: Array = World.KINDS.keys()
	for i in kinds.size():
		var size: Vector3 = World.KINDS[kinds[i]].size
		_show(Models.part(kinds[i], size), Vector3((i % 6 - 2.5) * 2.1, size.y / 2.0, 5 + (i / 6) * 2.2), kinds[i])
	for i in GoblinBody.KINDS.size():
		var kind: String = GoblinBody.KINDS.keys()[i]
		_show(Models.goblin(kind), Vector3(i * 1.3, 0, 11.5), kind).rotation.y = PI
	_look(Vector3(0, 2.6, 4.2), Vector3(0, 2.1, -5))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_save(arg.get_slice("=", 1))


func _show(mesh: Mesh, at: Vector3, title: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)
	var label := Label3D.new()
	label.text = title
	label.pixel_size = 0.003
	label.outline_size = 10
	label.position = at + Vector3(0, mesh.get_aabb().end.y + 0.1, 0)
	add_child(label)
	return node


func _look(from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)


func _save(folder: String) -> void:
	await _shot(folder + "/materials.png")
	_look(Vector3(0, 3.2, 14), Vector3(0, 0.5, 6))
	await _shot(folder + "/parts.png")
	_look(Vector3(-2.4, 1.9, 10.2), Vector3(-2.6, 0.4, 7))
	await _shot(folder + "/close_left.png")
	_look(Vector3(2.6, 1.9, 10), Vector3(2.6, 0.5, 6))
	await _shot(folder + "/close_right.png")
	_look(Vector3(0.9, 1.1, 13.3), Vector3(0, 0.68, 11.5))
	await _shot(folder + "/goblin.png")
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
