extends Node3D
## Draws a Rock-Borer Grub, and the dust that warns of it. The model lies straight, and is bent
## along the way the grub came by bones that are added here.

const World := preload("res://world.gd")
const MODEL := "res://art/models/grub.glb"

const SEGMENTS := 7
const GAP := 0.24  # Metres between segments.
const MIDDLE := 0.25  # How high the middle of the model is over its belly.
const CATCH_UP := 12.0

static var _bent: ArrayMesh

var world: World

var _body := Skeleton3D.new()
var _trail: Array[Vector3] = []
var _at := Vector3.INF
var _face := Vector3.FORWARD
var _up := Vector3.UP
var _flinch := 0.0
var _time := 0.0


func _ready() -> void:
	add_child(_body)
	var skin := Skin.new()
	for i in SEGMENTS:
		_body.add_bone("ring_%d" % i)
		var rest := Transform3D(Basis.IDENTITY, Vector3(0, MIDDLE, i * GAP))
		_body.set_bone_rest(i, rest)
		skin.add_bind(i, rest.affine_inverse())
	var shown := MeshInstance3D.new()
	shown.mesh = _bendable()
	shown.skin = skin
	_body.add_child(shown)
	shown.skeleton = NodePath("..")
	_body.visible = false


## The model, with each point held by the two bones nearest to it along its length.
static func _bendable() -> ArrayMesh:
	if _bent != null:
		return _bent
	var scene: Node3D = load(MODEL).instantiate()
	var from: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var place := Transform3D.IDENTITY
	var node: Node = from
	while node is Node3D:
		place = node.transform * place
		node = node.get_parent()
	_bent = ArrayMesh.new()
	for surface in from.mesh.get_surface_count():
		var arrays: Array = from.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var normals: PackedVector3Array = Transform3D(place.basis.inverse().transposed(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for i in points.size():
			normals[i] = normals[i].normalized()
			var along := clampf(points[i].z / GAP, 0.0, SEGMENTS - 1.0)
			var first := mini(int(along), SEGMENTS - 2)
			bones.append_array([first, first + 1, 0, 0])
			weights.append_array([1.0 - (along - first), along - first, 0.0, 0.0])
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		_bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_bent.surface_set_material(surface, from.get_active_material(surface))
	scene.free()
	return _bent


func grub_at() -> Vector3:
	return _at


func flinch() -> void:
	_flinch = 1.0


func show_grub(grub: Dictionary, delta: float) -> void:
	_time += delta
	_flinch = move_toward(_flinch, 0.0, delta * 4.0)
	_body.visible = not grub.is_empty()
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
	var last := _at
	for i in SEGMENTS:
		var at: Vector3 = _trail[mini(i * 4, _trail.size() - 1)] if i > 0 else _at
		var ahead: Vector3 = _face if i == 0 else (last - at)
		var lift := rear * maxf(0.0, 1.0 - i / 3.0)
		var wave := sin(_time * 9.0 - i * 1.1) * 0.03
		at += _up * (lift + wave)
		if ahead.length() < 0.02 or absf(ahead.normalized().dot(_up)) > 0.98:
			ahead = _up.cross(Vector3.RIGHT if absf(_up.x) < 0.9 else Vector3.FORWARD)
		var wide := size * (1.0 + _flinch * 0.25)
		var wanted := Basis.looking_at(ahead, _up).scaled_local(Vector3(wide, size * (1.0 - _flinch * 0.3), size))
		_body.set_bone_global_pose(i, Transform3D(wanted, at))
		last = at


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
