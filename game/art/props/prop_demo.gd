extends Node3D
class_name PropDemo

@onready var lib = PropsLib.new()

func _ready() -> void:
	# We need to add the library to the tree or just use it if it's a resource,
	# but here it's a Node. 
	# Actually, it's easier if PropsLib is just a static class or a Singleton.
	# For now, let's assume it's a script we can use.
	add_child(lib)
	
	spawn_props()

func spawn_props() -> void:
	var types = [
		PropsLib.Type.CRATE,
		PropsLib.Type.BARREL,
		PropsLib.Type.SIGN,
		PropsLib.Type.LANTERN,
		PropsLib.Type.RUINED_CONVEYOR,
		PropsLib.Type.RUINED_GEAR,
		PropsLib.Type.RUINED_MACHINE
	]
	
	var grid = [
		Vector3(0, 0, 0),
		Vector3(2, 0, 0),
		Vector3(4, 0, 0),
		Vector3(0, 0, 2),
		Vector3(2, 0, 2),
		Vector3(4, 0, 2),
		Vector3(0, 0, 4),
		Vector3(2, 0, 4),
		Vector3(4, 0, 4)
	]
	
	for i in range(types.size()):
		var prop = lib.create_prop(types[i])
		if prop:
			prop.position = grid[i]
