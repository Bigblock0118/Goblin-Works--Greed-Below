extends Node3D
class_name PropRuinedMachine

@onready var shapes = Shapes.new()

func _ready() -> void:
	build()

func build() -> void:
	var mat_iron = "iron_bar"
	var mat_wood = "oak_beam"
	
	# Main structure (broken beam)
	var frame = MeshInstance3D.new()
	frame.mesh = shapes.bar(Vector3(0, 0, 0), Vector3(1.2, 0, 0.1), 0.15, 0.15, Vector3.UP, mat_iron, 0.04)
	add_child(frame)
	
	# Bent support
	var support = MeshInstance3D.new()
	support.mesh = shapes.bar(Vector3(0.5, 0, 0.05), Vector3(0.7, -0.4, 0), 0.1, 0.1, Vector3.UP, mat_iron, 0.05)
	add_child(support)
	
	# Wooden plank part
	var plank = MeshInstance3D.new()
	plank.mesh = shapes.bar(Vector3(0.1, 0, 0.05), Vector3(0.8, 0, 0.2), 0.4, 0.05, Vector3.UP, mat_wood, 0.02)
	add_child(plank)
	
	# A gear segment (just a ring for now)
	var gear_segment = MeshInstance3D.new()
	gear_segment.mesh = shapes.hoop(Vector3(0.5, 0.3, 0), Vector3.UP, 0.25, 0.03, mat_iron)
	add_child(gear_segment)
