extends RefCounted
## How a part that was just put down comes to rest: it drops the last few centimetres, gives a
## little, and blows dust out from under it. For looks only. Its collision never moves.

const World := preload("res://world.gd")
const DROP := 0.07  # Metres.
const MOST := 40  # A world being loaded is no news, and nor is a whole factory at once.
const DUSTY := 8  # Parts of one copy that raise dust.

var _known: Dictionary = {}
var _epoch := -1


## The parts that are new since the last call, and not because another world was loaded.
func news(world: World) -> Dictionary:
	var now: Dictionary = {}
	var fresh: Dictionary = {}
	for id: int in world.ids():
		now[id] = true
		if not _known.has(id):
			fresh[id] = true
	var same := _epoch == int(world.land_epoch)
	_epoch = int(world.land_epoch)
	_known = now
	return fresh if same and fresh.size() <= MOST else {}


## Drops a part into place. `nth` is how many came down before it in the same moment.
static func land(body: Node3D, size: Vector3, nth: int) -> void:
	for child: Node in body.get_children():
		if child is MeshInstance3D and child.name != "Moving" and child.name != "Back":
			var rest: Vector3 = child.position
			var down := (body.transform.basis.inverse() * Vector3.UP).normalized()
			child.position = rest + down * DROP
			var fall: Tween = child.create_tween()
			fall.tween_property(child, "position", rest - down * 0.012, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			fall.tween_property(child, "position", rest, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if nth < DUSTY:
		_raise_dust(body, size)


static func _raise_dust(body: Node3D, size: Vector3) -> void:
	var turned := body.transform.basis
	var half := (turned.x.abs() * size.x + turned.y.abs() * size.y + turned.z.abs() * size.z) / 2.0
	var dust := SiteFx.dust(body.position + Vector3.DOWN * (half.y - 0.08))
	dust.amount = clampi(int(10.0 + 8.0 * half.x * half.z), 10, 24)
	dust.one_shot = true
	dust.explosiveness = 0.95
	dust.lifetime = 0.9
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(half.x, 0.03, half.z)
	dust.spread = 180.0
	dust.flatness = 0.8
	dust.initial_velocity_min = 0.7
	dust.initial_velocity_max = 1.7
	dust.damping_min = 1.5
	dust.damping_max = 2.5
	dust.scale_amount_min = 0.9
	dust.scale_amount_max = 1.6
	dust.finished.connect(dust.queue_free)
	body.get_parent().add_child(dust)
	dust.emitting = true
