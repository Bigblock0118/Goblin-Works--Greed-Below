class_name MinerView
extends RefCounted
## Dust that rises round a miner's drill while it digs. Its chute is in outlet_view.gd.

const World := preload("res://world.gd")


static func add(body: Node3D) -> void:
	var dust := SiteFx.dust(Vector3(0, -0.42, 0))
	dust.name = "Dust"
	dust.emitting = false
	body.add_child(dust)


static func step(body: Node3D, world: World, id: int) -> void:
	var dust: CPUParticles3D = body.get_node("Dust")
	var digs: bool = world.state(id).status == "mining"
	if dust.emitting != digs:
		dust.emitting = digs
