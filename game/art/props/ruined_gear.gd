extends Node3D
class_name PropRuinedGear

@onready var shapes = Shapes.new()

func _ready() -> void:
	build()

func build() -> void:
	var mat_iron = "iron_bar"
	
	# Main gear body (turned)
	var gear = MeshInstance3D.new()
	var profile = [
		Vector2(0.0, 0.05),
		Vector2(0.3, 0.35),
		Vector2(0.0, 0.05)
	]
	gear.mesh = shapes.turned(Vector3.ZERO, Vector3.UP, profile, mat_iron)
	add_child(gear)
	
	# Broken tooth
	var tooth = MeshInstance3D.new()
	tooth.mesh = shapes.bar(Vector3(0.25, 0.3, 0), Vector3(0.35, 0.35, 0), 0.1, 0.1, Vector3.UP, mat_iron, 0.01)
	add_child(tooth)
	
	# Axle stub
	var axle = MeshInstance3D.new()
	axle.mesh = shapes.bar(Vector3.ZERO, Vector3(0, 0.1, 0), 0.05, 0.05, Vector3.RIGHT, mat_iron, 0.004)
	add_child(axle)
