extends Node3D
class_name PropSign

@onready var shapes = Shapes.new()

func _ready() -> void:
	build()

func build() -> void:
	var mat_wood = "oak_beam"
	var mat_iron = "iron_bar"
	
	# Post
	var post = MeshInstance3D.new()
	post.mesh = shapes.bar(Vector3(0, 0, 0), Vector3(0, 1.2, 0), 0.1, 0.1, Vector3.RIGHT, mat_wood)
	add_child(post)
	
	# Sign board
	var sign_board = MeshInstance3D.new()
	sign_board.mesh = shapes.bar(Vector3(0, 0.8, 0), Vector3(0.4, 0.4, 0.05), Vector3.UP, 0.05, Vector3.LEFT, mat_wood)
	add_child(sign_board)
	
	# Brackets
	var bracket = MeshInstance3D.new()
	bracket.mesh = shapes.bar(Vector3(0, 0.6, 0), Vector3(0.2, 0, 0), 0.05, 0.05, Vector3.UP, mat_iron)
	add_child(bracket)
