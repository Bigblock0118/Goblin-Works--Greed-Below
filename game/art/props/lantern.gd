extends Node3D
class_name PropLantern

@onready var shapes = Shapes.new()

func _ready() -> void:
	build()

func build() -> void:
	var mat_iron = "iron_bar"
	var mat_glass = "embers" # Using embers for glow
	var mat_wood = "oak_beam"
	
	# Base (turned)
	var base = MeshInstance3D.new()
	var profile = [
		Vector2(0.0, 0.1),
		Vector2(0.15, 0.15),
		Vector2(0.1, 0.2)
	]
	base.mesh = shapes.turned(Vector3.ZERO, Vector3.UP, profile, mat_iron)
	add_child(base)
	
	# Glass (cylinder/turned)
	var glass = MeshInstance3D.new()
	var glass_profile = [
		Vector2(0.0, 0.2),
		Vector2(0.12, 0.2),
		Vector2(0.1, 0.4)
	]
	glass.mesh = shapes.turned(Vector3(0, 0.2, 0), Vector3.UP, glass_profile, mat_glass)
	add_child(glass)
	
	# Top Cap
	var cap = MeshInstance3D.new()
	var cap_profile = [
		Vector2(0.0, 0.05),
		Vector2(0.15, 0.05),
		Vector2(0.1, 0.1)
	]
	cap.mesh = shapes.turned(Vector3(0, 0.4, 0), Vector3.UP, cap_profile, mat_iron)
	add_child(cap)
	
	# Handle (bar)
	var handle = MeshInstance3D.new()
	handle.mesh = shapes.bar(Vector3(0, 0.4, 0), Vector3(0.3, 0.05, 0.05), 0.05, 0.05, Vector3.UP, mat_iron, 0.005)
	handle.rotation.z = deg_to_rad(90)
	handle.rotation.x = deg_to_rad(90)
	add_child(handle)
