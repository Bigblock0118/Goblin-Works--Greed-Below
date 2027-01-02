extends Node3D
class_name PropBarrel

@onready var shapes = Shapes.new()

func _ready() -> void:
	build()

func build() -> void:
	var mat_wood = "oak_board"
	var mat_iron = "iron_bar"
	
	# Barrel body (turned shape)
	var body = MeshInstance3D.new()
	# Profile: bottom (0.4, 0.4), middle (0.5, 0.45), top (0.4, 0.4)
	var profile = [
		Vector2(0.0, 0.4),
		Vector2(0.45, 0.45),
		Vector2(0.0, 0.4)
	]
	body.mesh = shapes.turned(Vector3.ZERO, Vector3.UP, profile, mat_wood)
	add_child(body)
	
	# Two hoops
	for h in [0.3, 0.7]:
		var hoop = MeshInstance3D.new()
		hoop.mesh = shapes.hoop(Vector3(0, h, 0), Vector3.UP, 0.45, 0.03, mat_iron)
		add_child(hoop)
	
	# Add some rivets on the side
	for i in range(4):
		var angle = i * PI / 2.0
		var pos = Vector3(cos(angle) * 0.45, 0.5, sin(angle) * 0.45)
		var rivet = MeshInstance3D.new()
		rivet.mesh = shapes.rivet(pos, pos + Vector3(0.02, 0.02, 0), mat_iron, 0.01)
		add_child(rivet)
