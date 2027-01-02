extends Node3D
class_name PropRuinedConveyor

@onready var shapes = Shapes.new()

func _ready() -> void:
	build()

func build() -> void:
	var mat_iron = "iron_bar"
	var mat_wood = "oak_beam"
	
	# Side rail 1 (broken)
	var rail1 = MeshInstance3D.new()
	rail1.mesh = shapes.bar(Vector3(0, 0, 0), Vector3(1.5, 0, 0), 0.1, 0.1, Vector3.UP, mat_iron, 0.02)
	add_child(rail1)
	
	# Side rail 2 (broken/bent)
	var rail2 = MeshInstance3D.new()
	rail2.mesh = shapes.bar(Vector3(0, 0.1, 0.3), Vector3(1.4, 0.05, 0), 0.1, 0.1, Vector3.UP, mat_iron, 0.05)
	add_child(rail2)
	
	# Broken cross-member
	var cross = MeshInstance3D.new()
	cross.mesh = shapes.bar(Vector3(0.5, 0.05, 0.15), Vector3(1.0, -0.1, 0.2), 0.08, 0.08, Vector3.RIGHT, mat_iron, 0.03)
	add_child(cross)
	
	# A dented sheet (using a thin bar as a strip)
	var strip = MeshInstance3D.new()
	strip.mesh = shapes.bar(Vector3(0.1, 0.05, 0.1), Vector3(1.4, 0.01, 0.1), 0.4, 0.01, Vector3.UP, mat_iron, 0.04)
	add_child(strip)
