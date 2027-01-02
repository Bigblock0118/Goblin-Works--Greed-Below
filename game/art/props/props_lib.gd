extends Node
class_name PropsLib

enum Type {
	CRATE,
	BARREL,
	SIGN,
	LANTERN,
	RUINED_CONVEYOR,
	RUINED_GEAR,
	RUINED_MACHINE
}

func create_prop(type: Type) -> Node3D:
	var prop: Node3D
	match type:
		Type.CRATE:
			prop = PropCrate.new()
		Type.BARREL:
			prop = PropBarrel.new()
		Type.SIGN:
			prop = PropSign.new()
		Type.LANTERN:
			prop = PropLantern.new()
		Type.RUINED_CONVEYOR:
			prop = PropRuinedConveyor.new()
		Type.RUINED_GEAR:
			prop = PropRuinedGear.new()
		Type.RUINED_MACHINE:
			prop = PropRuinedMachine.new()
		_:
			return Node3D.new()
	
	add_child(prop)
	return prop
