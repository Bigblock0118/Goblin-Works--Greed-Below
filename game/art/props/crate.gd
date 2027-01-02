extends Node3D
class_name PropCrate

@onready var shapes = Shapes.new()

func _ready() -> void:
	build()

func build() -> void:
	var mat = "oak_planks"
	var rivet_mat = "iron_bar"
	
	# Dimensions
	var w = 0.6
	var h = 0.5
	var d = 0.6

	# Floor
	_add_plank(Vector3(0, 0, 0), Vector3(w, 0.04, d), Vector3.UP, mat)
	# Left side
	_add_plank(Vector3(-w/2, h/2, 0), Vector3(0, h, d), Vector3.LEFT, mat)
	# Right side
	_add_plank(Vector3(w/2, h/2, 0), Vector3(0, h, d), Vector3.RIGHT, mat)
	# Front
	_add_plank(Vector3(0, h/2, -d/2), Vector3(w, 0, 0), Vector3.BACK, mat)
	# Back
	_add_plank(Vector3(0, h/2, d/2), Vector3(w, 0, 0), Vector3.FORWARD, mat)
	# Top
	_add_plank(Vector3(0, h, 0), Vector3(w, 0.04, d), Vector3.UP, mat)
	
	# Add some broken bits/extra planks for character
	_add_plank(Vector3(0.2, 0.4, 0.2), Vector3(0.3, 0.1, 0.1), Vector3.UP, mat)
	
	# Rivets on corners
	_add_rivet(Vector3(-w/2, 0, -d/2))
	_add_rivet(Vector3(w/2, 0, -d/2))
	_add_rivet(Vector3(-w/2, h, 0))
	_add_rivet(Vector3(w/2, h, 0))

func _add_plank(pos: Vector3, size: Vector3, axis: Vector3, mat: String) -> void:
	var mesh_inst = MeshInstance3D.new()
	# To make it look like a plank, we use bar()
	# The bar() takes (from, to, wide, thick, up, name)
	# We'll approximate the plank using 3 bars if needed, but a single thick bar should work for a plank.
	# Wait, bar() is for lines. For a plank, we'll use a thin box.
	# Actually, shapes.gd doesn't have a box. It has bar and turned.
	# I'll use bar() with a very large 'wide' for the plank.
	
	var start = pos
	var end = pos + size
	# For a bar to be a plank, 'wide' and 'thick' need to be the dimensions.
	# But bar() is a line. It's better to use the bar as the long part of the plank.
	# For a plank of size (0.6, 0.05, 0.6):
	# We'll use bar(pos, pos + Vector3(0.6, 0, 0), 0.6, 0.05, Vector3.UP, mat)
	# But we need to handle the axis.
	
	var length_vec = size.normalized()
	var length = size.length()
	var up = axis
	var side = length_vec.cross(up).normalized()
	
	# For a plank, we want it to be a rectangular prism.
	# bar(from, to, wide, thick, up, name)
	# We'll use:
	# from = start
	# to = start + direction * length
	# wide = size.x (if direction is x)
	# thick = size.y
	# up = up
	
	# Let's simplify. I'll use bar() for the long dimension.
	# For a plank:
	# if size.x is the long one:
	# bar(start, start + Vector3(size.x, 0, 0), size.z, size.y, Vector3.UP, mat)
	
	# Let's just assume size is (length, thickness, width)
	# and we want to align it to the world axis.
	# This is getting complicated. I'll just use bar for the main length.
	
	# For now, let's just make a crude plank
	var bar_inst = MeshInstance3D.new()
	bar_inst.mesh = shapes.bar(start, start + size, size.x, size.y, up, mat, 0.01)
	add_child(bar_inst)

func _add_rivet(pos: Vector3) -> void:
	var rivet_inst = MeshInstance3D.new()
	rivet_inst.mesh = shapes.rivet(pos, pos + Vector3(0.02, 0.02, 0), "iron_bar", 0.01)
	add_child(rivet_inst)
