extends Node3D
## Draws a creature with legs: the Silk-Stalker, the Ironback Delver or the Swagback. Its feet stay where they are
## put, on whatever surface is there, and step after the body when it has moved on.
## art/creatures/make_beasts.py makes the models and says how their bones lie.

const World := preload("res://world.gd")
const MODELS := {"stalker": "res://art/models/stalker.glb", "delver": "res://art/models/delver.glb", "swagback": "res://art/models/delver.glb"}
## The Swagback is a small, sandy cousin of the delver, with what it stole in a basket on its back.
const SMALL := {"swagback": 0.5}
const HIDE := {"swagback": Color(0.86, 0.68, 0.46)}
const BACK := Vector3(0.0, 0.93, 0.34)
const Basket := preload("res://art/basket.gd")
const Cargo := preload("res://cargo.gd")
const CATCH_UP := 12.0

var world: World
var kind := "stalker"

var _model: Node3D
var _bones: Skeleton3D
var _legs: Array[Dictionary] = []  # hip, knee (-1 if none), foot, rest places, and where the foot is
var _rest: Array[Vector3] = []
var _at := Vector3.INF
var _face := Vector3.FORWARD
var _up := Vector3.UP
var _flinch := 0.0
var _time := 0.0
var _size := 0.6
var _bob := 0.0
var _pitch := 0.0
var _going := 0.0  # Metres a second
var _whole := 1.0  # How big it is next to its model.
var _load: MeshInstance3D


func _ready() -> void:
	_model = load(MODELS[kind]).instantiate()
	add_child(_model)
	_bones = _model.find_children("*", "Skeleton3D", true, false)[0]
	for i in _bones.get_bone_count():
		_rest.append(_bones.get_bone_global_rest(i).origin)
	for i in _bones.get_bone_count():
		var title := _bones.get_bone_name(i)
		if title.ends_with("_hip"):
			var base := title.trim_suffix("_hip")
			var foot := _bones.find_bone(base + "_foot")
			_legs.append({
				"hip": i, "knee": _bones.find_bone(base + "_knee"), "foot": foot,
				"at": Vector3.INF, "from": Vector3.ZERO, "step": 1.0,
				# Legs next to each other, and across from each other, take turns.
				"turn": (["feel", "fore", "mid", "hind"].find(base.get_slice("_", 0)) + int(base.ends_with("_r"))) % 2,
				"fore": base.begins_with("fore"),
				"front": base.begins_with("feel") or kind in ["delver", "swagback"] and base.begins_with("fore"),
			})
	_whole = SMALL.get(kind, 1.0)
	if HIDE.has(kind):
		for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			var hide: StandardMaterial3D = part.get_active_material(0).duplicate()
			hide.albedo_color = HIDE[kind]
			part.material_override = hide
		var back := BoneAttachment3D.new()
		back.bone_name = "body"
		_bones.add_child(back)
		_load = MeshInstance3D.new()
		_load.position = BACK - _rest[0]
		_load.rotation.x = 0.16
		_load.scale = Vector3.ONE * 1.55
		back.add_child(_load)
	visible = false


## What it has on its back: (kind of cargo, how much).
func carries(loot: Vector2i) -> void:
	_load.visible = loot.y > 0
	if loot.y > 0:
		_load.mesh = Basket.holding(Cargo.model(loot.x), loot.y)


func beast_at() -> Vector3:
	return _at


func flinch() -> void:
	_flinch = 1.0


func show_beast(beast: Dictionary, delta: float) -> void:
	_time += delta
	_flinch = move_toward(_flinch, 0.0, delta * 4.0)
	visible = true
	var goal: Vector3 = beast.at
	var fresh := _at == Vector3.INF or _at.distance_to(goal) > 9.0
	if fresh:
		_at = goal
		_face = beast.face
	var was := _at
	_at = _at.lerp(goal, 1.0 - exp(-CATCH_UP * delta))
	_going = lerpf(_going, was.distance_to(_at) / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	var out := _away_from_rock(_at)
	if fresh:
		_up = out
	elif _up.dot(out) < -0.95:  # From roof to floor, it turns over sideways.
		_up = (_up + _face.cross(_up).normalized() * 0.3).normalized()
	_up = _up.lerp(out, 1.0 - exp(-7.0 * delta)).normalized()
	var ahead: Vector3 = beast.face - _up * beast.face.dot(_up)
	if ahead.length() > 0.2:
		_face = _face.lerp(ahead.normalized(), 1.0 - exp(-8.0 * delta))
	ahead = _face - _up * _face.dot(_up)
	if ahead.length() < 0.05:
		ahead = _up.cross(Vector3.RIGHT if absf(_up.x) < 0.9 else Vector3.FORWARD)

	var mood := _mood_of(beast.mood)
	var soon := 1.0 - exp(-9.0 * delta)
	_size = lerpf(_size, mood.size, 1.0 - exp(-5.0 * delta))
	_bob = lerpf(_bob, mood.lift, soon)
	_pitch = lerpf(_pitch, mood.pitch, soon)
	# It stands on the surface, not where its middle is.
	var gap := world.land_distance(_at)
	var ground := _at - _up * clampf(gap, 0.0, 0.5)
	var squash := Vector3(1.0 + _flinch * 0.12, 1.0 - _flinch * 0.2, 1.0 + _flinch * 0.05)
	_model.global_transform = Transform3D(Basis.looking_at(ahead, _up).scaled_local(squash * _size * _whole), ground)
	_pose(beast.mood, fresh, delta)


## How each mood shows in the body, so that what it is about to do can be seen.
func _mood_of(mood: String) -> Dictionary:
	var out := {"size": 1.0, "lift": 0.0, "pitch": 0.0}
	match mood:
		"emerge": out.size = 0.7
		"beaten", "leave":
			out.size = 0.3
			out.lift = -0.15
		"windup", "pounce":
			out.pitch = 0.45 if kind == "stalker" else 0.3
			out.lift = 0.06
		"scrape":
			out.pitch = -0.22
			out.lift = -0.05
		"rush":
			out.pitch = -0.12 + sin(_time * 22.0) * 0.1
			out.lift = absf(sin(_time * 11.0)) * 0.1
		"gnaw", "batter", "rummage":
			out.pitch = sin(_time * (16.0 if kind == "stalker" else 9.0)) * 0.2
		"recover", "lick", "hoard": out.lift = -0.07
		"stunned":
			out.lift = -0.16
			out.pitch = -0.08
	return out


func _pose(mood: String, fresh: bool, delta: float) -> void:
	var breath := sin(_time * 3.0) * 0.012
	var shiver := sin(_time * 50.0) * 0.012 if mood in ["panic", "flee", "lick", "hoard"] else 0.0
	var body_at := _rest[0] + Vector3(shiver, _bob + breath, 0.0)
	var body := Transform3D(Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, sin(_time * 7.0) * 0.12 if mood == "stunned" else 0.0), body_at)
	_bones.set_bone_global_pose(0, body)
	var part := _bones.find_bone("belly" if kind == "stalker" else "head")
	var turn := Basis.IDENTITY
	if kind == "stalker":
		# The belly swings as it walks, and curls under to spin silk.
		turn = Basis(Vector3.RIGHT, 0.7 if mood == "gnaw" else sin(_time * 2.3) * 0.05) * Basis(Vector3.UP, sin(_time * 8.0) * 0.06 * minf(_going, 1.5))
	else:
		turn = Basis(Vector3.UP, sin(_time * (5.0 if mood == "stunned" else 2.0)) * (0.4 if mood == "stunned" else 0.12))
	_bones.set_bone_global_pose(part, body * Transform3D(turn, _rest[part] - _rest[0]))

	var space := _model.global_transform * _in_model()
	var busy := [false, false]
	for leg in _legs:
		if leg.step < 1.0:
			busy[leg.turn] = true
	for leg in _legs:
		var home: Vector3 = space * _rest[leg.foot]
		home += (_face.normalized() * _going * 0.12).limit_length(0.25 * _whole)
		home = _on_ground(home)
		if fresh or leg.at == Vector3.INF or leg.at.distance_to(home) > 1.2:
			leg.at = home
			leg.step = 1.0
		var stride := 0.2 if kind == "stalker" else 0.26 * _whole
		if leg.step >= 1.0 and leg.at.distance_to(home) > stride and not busy[1 - leg.turn]:
			leg.from = leg.at
			leg.step = 0.0
			busy[leg.turn] = true
		var foot: Vector3 = leg.at
		if leg.step < 1.0:
			leg.step = minf(1.0, leg.step + delta * (6.0 + _going * 2.5))
			leg.at = (leg.from as Vector3).lerp(home, leg.step)
			foot = leg.at + _up * sin(leg.step * PI) * 0.12 * _whole
		var wanted: Vector3 = space.affine_inverse() * foot
		if leg.front or leg.fore and mood in ["windup", "pounce"]:
			wanted = _gesture(mood, leg, wanted)
		if mood in ["beaten", "leave"] and kind == "stalker":
			wanted = wanted.lerp(Vector3(_rest[leg.hip].x * 0.8, 0.12, _rest[leg.hip].z), 0.7)
		_reach(leg, body, wanted)


## The front feet say what comes next: a stalker raises its feelers, a delver scrapes the floor.
func _gesture(mood: String, leg: Dictionary, foot: Vector3) -> Vector3:
	var side: float = leg.turn * PI
	match mood:
		"windup", "pounce" when kind == "stalker":
			return foot + Vector3(0.0, 0.55 + sin(_time * 18.0 + side) * 0.06, -0.15)
		"hunt", "panic", "flee" when kind == "stalker":
			return foot + Vector3(0.0, maxf(0.0, sin(_time * 9.0 + side)) * 0.16, -0.05)
		"gnaw" when kind == "stalker":
			return foot + Vector3(0.0, 0.25 + sin(_time * 16.0 + side) * 0.12, -0.05)
		"scrape" when leg.turn == 0:
			return foot + Vector3(0.0, maxf(0.0, sin(_time * 14.0)) * 0.12, cos(_time * 14.0) * 0.18)
		"gnaw", "batter", "windup", "rummage":
			return foot + Vector3(0.0, 0.3 + sin(_time * 12.0 + side) * 0.16, -0.2)
	return foot


## From the bones' space to the model's.
func _in_model() -> Transform3D:
	var out := Transform3D.IDENTITY
	var node: Node = _bones
	while node != _model:
		out = (node as Node3D).transform * out
		node = node.get_parent()
	return out


## Turns a leg's bones so that its foot is at `foot`, with the knee out the way it was at rest.
func _reach(leg: Dictionary, body: Transform3D, foot: Vector3) -> void:
	var hip: Vector3 = body * (_rest[leg.hip] - _rest[0])
	var hip_was: Vector3 = _rest[leg.hip]
	var foot_was: Vector3 = _rest[leg.foot]
	if leg.knee < 0:
		var turn := _turn(foot_was - hip_was, foot - hip)
		_bones.set_bone_global_pose(leg.hip, Transform3D(turn, hip))
		_bones.set_bone_global_pose(leg.foot, Transform3D(turn, foot))
		return
	var knee_was: Vector3 = _rest[leg.knee]
	var upper := hip_was.distance_to(knee_was)
	var lower := knee_was.distance_to(foot_was)
	var to := foot - hip
	var far := clampf(to.length(), absf(upper - lower) + 0.02, upper + lower - 0.005)
	var way := to.normalized()
	var along := (upper * upper - lower * lower + far * far) / (2.0 * far)
	var out := knee_was - hip_was
	out = (out - way * out.dot(way)).normalized()
	var knee := hip + way * along + out * sqrt(maxf(0.0, upper * upper - along * along))
	_bones.set_bone_global_pose(leg.hip, Transform3D(_turn(knee_was - hip_was, knee - hip), hip))
	_bones.set_bone_global_pose(leg.knee, Transform3D(_turn(foot_was - knee_was, hip + way * far - knee), knee))
	_bones.set_bone_global_pose(leg.foot, Transform3D(Basis.IDENTITY, hip + way * far))


static func _turn(from: Vector3, to: Vector3) -> Basis:
	from = from.normalized()
	to = to.normalized()
	if from.dot(to) > 0.9999 or from.dot(to) < -0.9999:
		return Basis.IDENTITY
	return Basis(Quaternion(from, to))


## Moves a foot up or down to the surface there, if that is near.
func _on_ground(at: Vector3) -> Vector3:
	var out := at + _up * 0.15
	for i in 3:
		out -= _up * clampf(world.land_distance(out), -0.3, 0.3)
	return out if out.distance_to(at) < 0.45 else at


## The way out of the rock that it holds on to. The delver is too heavy to lean much.
func _away_from_rock(at: Vector3) -> Vector3:
	var out := Vector3.ZERO
	for axis in 3:
		var step := Vector3.ZERO
		step[axis] = 0.25
		out[axis] = world.land_distance(at + step) - world.land_distance(at - step)
	out = out.normalized() if out.length() > 0.02 else Vector3.UP
	if kind == "delver":
		out = (out + Vector3.UP * 2.0).normalized() if out.y > 0.0 else Vector3.UP
	return out
