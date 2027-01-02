extends Node3D
## Shows weapons at work: what is thrown, slime, steam, the boot and blasts. arms.gd decides.

const World := preload("res://world.gd")
const ArmsModels := preload("res://creatures/arms_models.gd")

var world: World
var _thrown: Dictionary = {}  # Id -> the node that shows it
var _slimes: Array[MeshInstance3D] = []


func show_things(seen: Dictionary, delta: float) -> void:
	var here := {}
	for thing: Array in seen.get("thrown", []):
		here[thing[0]] = true
		var body: MeshInstance3D = _thrown.get(thing[0])
		if body == null:
			body = MeshInstance3D.new()
			body.mesh = ArmsModels.mesh(thing[1])
			body.position = thing[2]
			body.set_meta("was", thing[2])
			add_child(body)
			_thrown[thing[0]] = body
			if thing[1] == "keg":
				body.add_child(_sparks())
		var moved: float = body.position.distance_to(thing[2])
		body.position = body.position.lerp(thing[2], 1.0 - exp(-18.0 * delta))
		body.rotation.x += minf(moved * 6.0, 9.0 * delta)
		if thing[1] == "keg":  # It swells as the fuse runs out.
			body.scale = Vector3.ONE * (1.0 + 0.10 * absf(sin(thing[3] * 14.0)) * clampf(1.5 - thing[3], 0.0, 1.0))
	for id: int in _thrown.keys():
		if not here.has(id):
			_thrown[id].queue_free()
			_thrown.erase(id)
	var slimes: Array = seen.get("slimes", [])
	while _slimes.size() < slimes.size():
		var pool := MeshInstance3D.new()
		pool.mesh = ArmsModels.mesh("slime")
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pool)
		_slimes.append(pool)
	for i in _slimes.size():
		_slimes[i].visible = i < slimes.size()
		if i < slimes.size():
			_slimes[i].position = slimes[i][0] + Vector3.UP * 0.02
			_slimes[i].rotation.y = float(i) * 2.1
			_slimes[i].scale = Vector3.ONE * clampf(slimes[i][1] * 0.5, 0.05, 1.0)


func _sparks() -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	sparks.mesh = SphereMesh.new()
	(sparks.mesh as SphereMesh).radius = 0.012
	(sparks.mesh as SphereMesh).height = 0.024
	sparks.material_override = Art.material("embers")
	sparks.amount = 18
	sparks.lifetime = 0.35
	sparks.position = Vector3(0.06, 0.41, 0)
	sparks.direction = Vector3.UP
	sparks.spread = 70.0
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 2.0
	return sparks


func _puff(at: Vector3, way: Vector3, count: int, speed: float, spread: float, size: float, lasts: float, look: Material) -> void:
	var puff := CPUParticles3D.new()
	puff.mesh = Models.smoke_puff()
	puff.material_override = look
	puff.one_shot = true
	puff.explosiveness = 0.75
	puff.amount = count
	puff.lifetime = lasts
	puff.position = at
	puff.direction = way
	puff.spread = spread
	puff.gravity = Vector3(0, 0.7, 0)
	puff.initial_velocity_min = speed * 0.5
	puff.initial_velocity_max = speed
	puff.damping_min = speed * 0.5
	puff.damping_max = speed * 0.8
	puff.angular_velocity_min = -90.0
	puff.angular_velocity_max = 90.0
	puff.scale_amount_min = size * 0.5
	puff.scale_amount_max = size
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(0.4, 1.0))
	grow.add_point(Vector2(1, 0.0))
	puff.scale_amount_curve = grow
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	puff.emitting = true
	puff.finished.connect(puff.queue_free)


static var _fog: StandardMaterial3D


static func fog() -> StandardMaterial3D:
	if _fog == null:
		_fog = StandardMaterial3D.new()
		_fog.albedo_color = Color(0.92, 0.92, 0.9, 0.34)
		_fog.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fog.roughness = 1.0
	return _fog


func steam(at: Vector3, way: Vector3) -> void:
	_puff(at + way * 0.7 + Vector3.DOWN * 0.18, way, 16, 7.0, 12.0, 0.9, 0.8, fog())


func grit(at: Vector3) -> void:
	_puff(at + Vector3.DOWN * 0.25, Vector3.UP, 14, 2.4, 80.0, 0.5, 0.7, Art.material("gravel"))


func splat(at: Vector3) -> void:
	_puff(at, Vector3.UP, 10, 2.6, 70.0, 0.35, 0.5, Art.material("marsh_slime"))


func blast(at: Vector3) -> void:
	_puff(at, Vector3.UP, 26, 6.0, 180.0, 1.8, 1.5, Art.material("charcoal"))
	_puff(at, Vector3.UP, 14, 5.0, 180.0, 1.1, 0.35, Art.material("embers"))
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.62, 0.25)
	flash.light_energy = 9.0
	flash.omni_range = 14.0
	flash.position = at
	add_child(flash)
	var fade := flash.create_tween()
	fade.tween_property(flash, "light_energy", 0.0, 0.45)
	fade.tween_callback(flash.queue_free)


## The boot flies out on its rope and is pulled back.
func boot(from: Vector3, way: Vector3, far: float) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = from + way * 0.6 + Vector3.DOWN * 0.22
	holder.basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	var flies := MeshInstance3D.new()
	flies.mesh = ArmsModels.mesh("worn_boot")
	holder.add_child(flies)
	var rope := MeshInstance3D.new()
	var line := CylinderMesh.new()
	line.top_radius = 0.012
	line.bottom_radius = 0.012
	line.height = 1.0
	rope.mesh = line
	rope.material_override = Art.material("rope")
	rope.rotation.x = PI / 2.0
	holder.add_child(rope)
	var move := func(out: float) -> void:
		flies.position.z = -out
		rope.position.z = -out / 2.0
		rope.scale.y = maxf(out, 0.01)
	var tween := holder.create_tween()
	tween.tween_method(move, 0.0, maxf(far - 0.7, 0.6), 0.16)
	tween.tween_method(move, maxf(far - 0.7, 0.6), 0.0, 0.45).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(holder.queue_free)


## Dust and grit from the roof over a place.
func dust(over: Vector3) -> void:
	var roof := over + Vector3.UP * 1.0
	while roof.y < over.y + 6.0 and world.land_distance(roof) > 0.15:
		roof.y += 0.25
	var puff := CPUParticles3D.new()
	puff.mesh = Models.smoke_puff()
	puff.one_shot = true
	puff.material_override = Art.material("gravel")
	puff.amount = 40
	puff.lifetime = 1.6
	puff.explosiveness = 0.35
	puff.position = roof
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puff.emission_box_extents = Vector3(1.6, 0.1, 1.6)
	puff.direction = Vector3.DOWN
	puff.spread = 15.0
	puff.gravity = Vector3(0, -5.0, 0)
	puff.scale_amount_min = 0.03
	puff.scale_amount_max = 0.13
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	puff.emitting = true
	puff.finished.connect(puff.queue_free)
