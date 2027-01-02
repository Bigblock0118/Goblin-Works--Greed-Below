extends Node3D
## Draws a Rock-Borer Grub, and the dust that warns of it. A stand-in until it has its own model.

const World := preload("res://world.gd")
const Shapes := preload("res://art/shapes.gd")

const SEGMENTS := 7
const GAP := 0.24  # Metres between segments.
const CATCH_UP := 12.0

var world: World

var _parts: Array[MeshInstance3D] = []
var _trail: Array[Vector3] = []
var _at := Vector3.INF
var _face := Vector3.FORWARD
var _up := Vector3.UP
var _flinch := 0.0
var _time := 0.0


func _ready() -> void:
	for i in SEGMENTS:
		var part := MeshInstance3D.new()
		part.mesh = _head() if i == 0 else _ring(i)
		part.visible = false
		add_child(part)
		_parts.append(part)


static func _ring(i: int) -> Mesh:
	var kit := Shapes.new(40 + i)
	var thick := lerpf(0.27, 0.13, float(i) / SEGMENTS)
	kit.stone(Vector3.ZERO, Vector3(thick, thick * 0.9, 0.19), "limestone", 0.0, 0.05)
	# Plates of the rock it lives in, down its back.
	kit.stone(Vector3(0, thick * 0.62, 0), Vector3(thick * 0.72, thick * 0.4, 0.15), "quarry_rock", 0.1, 0.12)
	return kit.build()


static func _head() -> Mesh:
	var kit := Shapes.new(39)
	kit.stone(Vector3.ZERO, Vector3(0.29, 0.26, 0.26), "limestone", 0.0, 0.05)
	kit.stone(Vector3(0, 0.15, 0.04), Vector3(0.27, 0.15, 0.22), "quarry_rock", 0.1, 0.12)
	for side: float in [-1.0, 1.0]:
		for tooth in 3:
			var from := Vector3(side * (0.2 - tooth * 0.05), -0.08 + tooth * 0.02, -0.16)
			kit.bar(from, from + Vector3(-side * 0.09, -0.03, -0.24 + tooth * 0.05), 0.05, 0.05, Vector3.UP, "iron_bar")
	return kit.build()


func grub_at() -> Vector3:
	return _at


func flinch() -> void:
	_flinch = 1.0


func show_grub(grub: Dictionary, delta: float) -> void:
	_time += delta
	_flinch = move_toward(_flinch, 0.0, delta * 4.0)
	for part in _parts:
		part.visible = not grub.is_empty()
	if grub.is_empty():
		_at = Vector3.INF
		_trail.clear()
		return
	var goal: Vector3 = grub.at
	if _at == Vector3.INF or _at.distance_to(goal) > 5.0:
		_at = goal
		_trail.clear()
	_at = _at.lerp(goal, 1.0 - exp(-CATCH_UP * delta))
	_face = _face.lerp(grub.face, 1.0 - exp(-8.0 * delta))
	_up = _up.lerp(_away_from_rock(_at), 1.0 - exp(-6.0 * delta)).normalized()
	if _trail.is_empty():
		for i in SEGMENTS * 4:
			_trail.append(_at - _face * i * GAP * 0.25)
	if _trail[0].distance_to(_at) >= GAP * 0.25:
		_trail.push_front(_at)
		_trail.resize(SEGMENTS * 4)
	# What it is about to do shows in its body: it rears up before a bite.
	var rear := 0.0
	var size := 1.0
	match grub.mood:
		"windup": rear = 0.45
		"gnaw": rear = absf(sin(_time * 14.0)) * 0.12
		"recover": rear = -0.1
		"emerge": size = 0.6
		"beaten", "leave": size = 0.35
	for i in SEGMENTS:
		var part := _parts[i]
		var at: Vector3 = _trail[mini(i * 4, _trail.size() - 1)] if i > 0 else _at
		var ahead: Vector3 = _face if i == 0 else (_parts[i - 1].position - at)
		var lift := rear * maxf(0.0, 1.0 - i / 3.0)
		var wave := sin(_time * 9.0 - i * 1.1) * 0.03
		at += _up * (lift + wave)
		if ahead.length() < 0.02 or absf(ahead.normalized().dot(_up)) > 0.98:
			ahead = _up.cross(Vector3.RIGHT if absf(_up.x) < 0.9 else Vector3.FORWARD)
		var wide := size * (1.0 + _flinch * 0.25)
		var wanted := Basis.looking_at(ahead, _up).scaled_local(Vector3(wide, size * (1.0 - _flinch * 0.3), size))
		part.transform = Transform3D(wanted, at)


## The way out of the rock that it holds on to.
func _away_from_rock(at: Vector3) -> Vector3:
	var out := Vector3.ZERO
	for axis in 3:
		var step := Vector3.ZERO
		step[axis] = 0.25
		out[axis] = world.land_distance(at + step) - world.land_distance(at - step)
	return out.normalized() if out.length() > 0.02 else Vector3.UP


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
