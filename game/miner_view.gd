class_name MinerView
extends RefCounted
## What shows how a miner is getting on: its spout points at whatever takes the ore, ore that nothing
## takes lies in the spout, and dust rises round the drill while it digs.

const World := preload("res://world.gd")
const Cargo := preload("res://cargo.gd")
## Where the waiting lumps lie, from the spout's pivot. The rules stop a miner at four.
const LUMPS := [Vector3(0.06, -0.09, -0.4), Vector3(-0.06, -0.07, -0.36), Vector3(0.03, -0.02, -0.22), Vector3(0.0, 0.01, -0.36)]
const LUMP := 0.19


static func add(body: Node3D) -> void:
	var spout := MeshInstance3D.new()
	spout.name = "Spout"
	spout.mesh = Models.piece("miner_spout")
	spout.position = LaterModels.SPOUT
	body.add_child(spout)
	for i in LUMPS.size():
		var lump := MeshInstance3D.new()
		lump.name = "Lump%d" % i
		lump.position = LUMPS[i]
		lump.visible = false
		spout.add_child(lump)
	var dust := SiteFx.dust(Vector3(0, -0.42, 0))
	dust.name = "Dust"
	dust.emitting = false
	body.add_child(dust)


static func step(body: Node3D, world: World, id: int, delta: float) -> void:
	var spout: Node3D = body.get_node("Spout")
	var to: int = world.part(id).to
	if to != 0 and not world.part(to).is_empty():
		var way := body.global_basis.inverse() * (world.pose(to).origin - world.pose(id).origin)
		if Vector2(way.x, way.z).length() > 0.05:
			spout.rotation.y = lerp_angle(spout.rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-6.0 * delta))
	# What a belt takes lies on the belt.
	var waiting := 0 if to != 0 else int(world.state(id).get("out", 0))
	var cargo := world.out_cargo(id)
	for i in LUMPS.size():
		var lump: MeshInstance3D = spout.get_node("Lump%d" % i)
		lump.visible = i < waiting
		if lump.visible and lump.get_meta("cargo", -1) != cargo:
			lump.set_meta("cargo", cargo)
			lump.mesh = Models.cargo(Cargo.model(cargo))
			lump.basis = Basis(Vector3.UP, i * 1.9).scaled(Vector3.ONE * LUMP / lump.mesh.get_aabb().get_longest_axis_size())
	var dust: CPUParticles3D = body.get_node("Dust")
	var digs: bool = world.state(id).status == "mining"
	if dust.emitting != digs:
		dust.emitting = digs
