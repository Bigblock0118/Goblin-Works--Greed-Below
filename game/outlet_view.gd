class_name OutletView
extends RefCounted
## Turns a machine's chute towards whatever takes what it makes, and shows what nothing takes lying in it.

const World := preload("res://world.gd")
const Cargo := preload("res://cargo.gd")
## Where the waiting lumps lie: how far down the chute, how far aside and how high over it.
const LUMPS := [[0.85, 0.06, 0.075], [0.78, -0.06, 0.07], [0.48, 0.03, 0.08], [0.76, 0.0, 0.16]]
const LUMP := 0.19
const LONG := 0.3  # Metres, for planks and bars.


static func add(body: Node3D, kind: String) -> void:
	var chute: Dictionary = Ports.OUT[kind]
	var spout := MeshInstance3D.new()
	spout.name = "Spout"
	spout.mesh = Models.piece(kind + "_outlet")
	spout.transform = Ports.stand(kind, Ports.first_face(kind))
	body.add_child(spout)
	for i in LUMPS.size():
		var lump := MeshInstance3D.new()
		var on: Vector2 = chute.back.lerp(chute.lip, LUMPS[i][0])
		lump.name = "Lump%d" % i
		lump.position = Vector3(LUMPS[i][1], on.y + LUMPS[i][2], -on.x)
		lump.visible = false
		spout.add_child(lump)


static func step(body: Node3D, world: World, id: int, delta: float) -> void:
	var spout: Node3D = body.get_node("Spout")
	var spec := world.part(id)
	var to: int = spec.to
	if to != 0 and not world.part(to).is_empty():
		var goal := Ports.stand(spec.k, Ports.facing(spec.k, world.pose(id), world.pose(to).origin))
		if Ports.OUT[spec.k].has("faces"):  # It is hung on another side. Others turn round.
			spout.transform = goal
		else:
			spout.rotation.y = lerp_angle(spout.rotation.y, goal.basis.get_euler().y, 1.0 - exp(-6.0 * delta))
	# What a belt takes lies on the belt.
	var waiting := 0 if to != 0 else int(world.state(id).get("out", 0))
	var cargo := world.out_cargo(id) if waiting > 0 else -1
	for i in LUMPS.size():
		var lump: MeshInstance3D = spout.get_node("Lump%d" % i)
		lump.visible = i < waiting
		if lump.visible and lump.get_meta("cargo", -1) != cargo:
			lump.set_meta("cargo", cargo)
			lump.mesh = Models.cargo(Cargo.model(cargo))
			var size := lump.mesh.get_aabb().size
			var longest := size[size.max_axis_index()]
			var bar := longest > 1.9 * minf(size.x, size.z)
			lump.basis = Basis(Vector3.UP, i * 1.9 if not bar else i * 0.12 + (PI / 2 if size.x > size.z else 0.0)).scaled(Vector3.ONE * (LONG if bar else LUMP) / longest)
