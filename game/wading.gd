class_name Wading
extends Node3D
## What water does to those who walk in it, and what they do to the water: drag and current for the
## player, and rings, splashes and sounds for everybody in sight.

const STRIDE := 0.62  # Metres between two splashing steps.
const RING_LIFE := 2.6
const RINGS := 10  # As many as water.gdshader takes.
const SEEN := 45.0
const HEARD := 24.0
const ARMS := 1.3  # How far a swimmer's hands and tool reach from the eye.

var player: CharacterBody3D
var world: RefCounted
var sounds: Node
var others: Dictionary = {}  # id -> the goblin of another player. Shared with main.gd.

var _rings: Array[Vector4] = []
var _told := 0
var _was: Dictionary = {}  # body -> {"at", "wet", "since", "drop"}
var _drops: Array[CPUParticles3D] = []
var _next := 0
var _voice := AudioStreamPlayer3D.new()
var _listen := 0.0
var _nearest: Dictionary = {}


func _ready() -> void:
	for i in 5:
		var spray := drops()
		_drops.append(spray)
		add_child(spray)
	_voice.name = "Stream"
	_voice.unit_size = 5.0
	_voice.max_distance = HEARD * 1.5
	add_child(_voice)


## Drops thrown up by a foot. One burst each time it is restarted.
static func drops() -> CPUParticles3D:
	var out := CPUParticles3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(0.014, 0.024)
	out.mesh = card
	out.material_override = _drop_look()
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.one_shot = true
	out.emitting = false
	out.explosiveness = 0.92
	out.amount = 44
	out.lifetime = 0.75
	out.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	out.emission_ring_axis = Vector3.UP
	out.emission_ring_radius = 0.24
	out.emission_ring_inner_radius = 0.08
	out.emission_ring_height = 0.03
	out.direction = Vector3.UP
	out.spread = 38.0
	out.gravity = Vector3(0, -9.8, 0)
	out.initial_velocity_min = 0.7
	out.initial_velocity_max = 2.1
	out.scale_amount_min = 0.4
	out.scale_amount_max = 1.3
	return out


static var _look: StandardMaterial3D


static func _drop_look() -> StandardMaterial3D:
	if _look == null:
		_look = StandardMaterial3D.new()
		_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_look.billboard_keep_scale = true
		_look.albedo_color = Color(0.50, 0.54, 0.54, 0.6)
		_look.roughness = 0.15
		# None in the eye.
		_look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		_look.distance_fade_min_distance = 0.35
		_look.distance_fade_max_distance = 0.9
		var round_one := GradientTexture2D.new()
		round_one.width = 32
		round_one.height = 32
		round_one.fill = GradientTexture2D.FILL_RADIAL
		round_one.fill_from = Vector2(0.5, 0.5)
		round_one.fill_to = Vector2(0.5, 0.0)
		round_one.gradient = Gradient.new()
		round_one.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		round_one.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		_look.albedo_texture = round_one
	return _look


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var here := _water(player.position)
	var deep: float = clampf(here.top - player.position.y, 0.0, 3.0) if not here.is_empty() else 0.0
	player.water_deep = deep
	player.current = here.flow if deep > 0.0 else Vector3.ZERO
	if not player.riding and not player.on_zipline:
		_follow(player, player.position, here, delta, true)
	for body: Node3D in others.values():
		if is_instance_valid(body) and body.position.distance_to(player.position) < SEEN:
			_follow(body, body.position, _water(body.position), delta, false)
	for body: Variant in _was.keys():
		if not is_instance_valid(body):
			_was.erase(body)
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i].z += delta
		if _rings[i].z > RING_LIFE:
			_rings.remove_at(i)
	var swims: bool = deep > 0.75 and not player.crouched
	if not _rings.is_empty() or swims or _told > 0:
		_told = _rings.size() + int(swims)
		Water.show_rings(_rings, ARMS if swims else 0.0)
	_hear(delta)


## The water that these feet stand in. A tunnel under a river is dry.
func _water(feet: Vector3) -> Dictionary:
	var out := WaterMap.at(feet)
	if out.is_empty() or out.top < feet.y or out.top - feet.y > 4.0:
		return {}
	var tall: float = out.top - feet.y
	if world != null and tall > 0.9:
		for i in 4:
			if world.land_distance(feet + Vector3.UP * (0.3 + (tall - 0.35) * i / 3.0)) < 0.0:
				return {}
	return out


func _follow(body: Node3D, at: Vector3, water: Dictionary, delta: float, mine: bool) -> void:
	var deep: float = water.top - at.y if not water.is_empty() else 0.0
	var wet := deep > 0.04
	var was: Dictionary = _was.get(body, {})
	if was.is_empty():
		_was[body] = {"at": at, "wet": wet, "since": 0.0}
		return
	var moved: Vector3 = at - was.at
	var pace := Vector2(moved.x, moved.z).length()
	was.at = at
	if pace > 2.0:
		was.wet = wet
		return  # Put somewhere else, not walked.
	if wet:
		var top := Vector3(at.x, water.top, at.z)
		if not was.wet:
			# In with a splash, and a big one after a fall.
			var hard := clampf(-moved.y / maxf(delta, 0.001) / 5.0, 0.0, 1.0)
			_splash(top, 0.6 + hard)
			_sound("splash" if hard > 0.35 or deep > 0.5 else "footsteps_water", top, mine)
			was.since = 0.0
		was.since += pace
		if was.since > STRIDE:
			was.since = 0.0
			was.foot = not was.get("foot", false)
			var way := Vector3(moved.x, 0, moved.z).normalized()
			var side := Vector3(-way.z, 0, way.x) * (0.13 if was.foot else -0.13)
			_splash(top + way * 0.18 + side, clampf(pace / maxf(delta, 0.001) / 6.0, 0.18, 0.7) * (1.0 if deep < 0.9 else 0.45))
			if not mine:
				_sound("footsteps_water", top, false)
	was.wet = wet


func _splash(at: Vector3, strong: float) -> void:
	if _rings.size() >= RINGS:
		_rings.pop_front()
	_rings.append(Vector4(at.x, at.z, 0.0, strong))
	var spray := _drops[_next]
	_next = (_next + 1) % _drops.size()
	spray.position = at
	spray.scale = Vector3.ONE
	spray.initial_velocity_max = 1.1 + strong * 2.2
	spray.initial_velocity_min = 0.3 + strong * 0.6
	spray.restart()


func _sound(named: String, at: Vector3, mine: bool) -> void:
	if sounds == null:
		return
	if mine:
		sounds.play_named(named)
	else:
		sounds.play_far(named, at)


## Running water is heard from where it runs, and white water from further off.
func _hear(delta: float) -> void:
	if sounds == null:
		return
	_listen -= delta
	if _listen <= 0.0:
		_listen = 0.25
		_nearest = WaterMap.near(player.position, WaterMap.CELL)
	var wanted := -60.0
	if not _nearest.is_empty():
		wanted = sounds.db("effects") - 15.0 + 9.0 * float(_nearest.white)
		_voice.position = _voice.position.lerp(_nearest.at, 1.0 - exp(-5.0 * delta)) if _voice.playing else _nearest.at
		if not _voice.playing:
			var stream := sounds.places.fetch("stream") as AudioStreamOggVorbis
			if stream != null:
				stream.loop = true
				_voice.stream = stream
				_voice.volume_db = -60.0
				_voice.play(randf() * stream.get_length() * 0.8)
	_voice.volume_db = move_toward(_voice.volume_db, wanted, delta * 30.0)
	_voice.pitch_scale = 1.0
	if _voice.playing and _voice.volume_db <= -59.0:
		_voice.stop()


func stop() -> void:
	_voice.stop()


func _exit_tree() -> void:
	_voice.stop()
