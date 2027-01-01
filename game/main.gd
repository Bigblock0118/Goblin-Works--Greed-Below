extends Node3D
## The build test yard: connects the build model to the world and the player.

const BuildModel := preload("res://build_model.gd")
const Builder := preload("res://builder.gd")
const Player := preload("res://player.gd")

var model := BuildModel.new()
var player := Player.new()
var builder := Builder.new()
var _nodes: Dictionary = {}


func _ready() -> void:
	_add_light()
	_add_box(Vector3(60, 1, 60), Vector3(0, -0.5, 0), Color(0.3, 0.34, 0.22))
	# Two stone ledges with a gap between them: something to bridge.
	_add_box(Vector3(6, 2, 4), Vector3(-7, 1, -8), Color(0.42, 0.41, 0.4))
	_add_box(Vector3(6, 2, 4), Vector3(3, 1, -8), Color(0.42, 0.41, 0.4))
	model.part_added.connect(_on_part_added)
	model.part_removed.connect(_on_part_removed)
	player.position = Vector3(0, 0.1, 0)
	add_child(player)
	builder.model = model
	builder.player = player
	builder.camera = player.camera
	add_child(builder)  # After the player, so it sees clicks before the mouse is recaptured.


func _on_part_added(id: int, part: Dictionary) -> void:
	var body := _add_box(BuildModel.KINDS[part.kind].size, part.position,
			Color(0.55, 0.36, 0.17) if part.kind == "deck" else Color(0.42, 0.26, 0.12))
	body.basis = BuildModel.part_basis(part.yaw, part.upright)
	body.set_meta("part_id", id)
	_nodes[id] = body


func _on_part_removed(id: int) -> void:
	var body: StaticBody3D = _nodes[id]
	_nodes.erase(id)
	remove_child(body)  # Leave the physics world now, not at the end of the frame.
	body.queue_free()


func _add_box(size: Vector3, at: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var visual := BoxMesh.new()
	visual.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	visual.material = material
	mesh.mesh = visual
	body.add_child(mesh)
	add_child(body)
	return body


func _add_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.5, 0.65, 0.8)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	add_child(world)
