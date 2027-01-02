extends CharacterBody3D
## First-person controller. The node origin is at the goblin's feet.

const SPEED := 4.0
const SPRINT_SPEED := 6.4
const CROUCH_SPEED := 2.2
const STAND_EYE := 1.15
const CROUCH_EYE := 0.72
const JUMP_SPEED := 4.5
const MOUSE_SENSITIVITY := 0.0025
const GROUND_ACCEL := 18.0
const GROUND_DECEL := 22.0
const AIR_ACCEL := 5.5

var camera: Camera3D
var frozen := false  # Ignores the keyboard, for example while a screen is open.
var sensitivity_scale := 1.0
var lift_comfort := true
var sprint_blocked := false
var encumbered := false
var look_delta := Vector2.ZERO
var land_dip := 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _walk_bob := 0.0
var _was_on_floor := true
var _last_vy := 0.0
var _kick_pitch := 0.0
var _kick_shake := 0.0
var _base_pitch := 0.0


func _ready() -> void:
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(55.0)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.3
	shape.shape = capsule
	shape.position.y = 0.65
	add_child(shape)
	camera = Camera3D.new()
	camera.position.y = 1.15
	add_child(camera)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func add_kick(pitch_deg: float, shake := 0.0) -> void:
	_kick_pitch += deg_to_rad(pitch_deg)
	_kick_shake = maxf(_kick_shake, shake)


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_delta = (look_delta + motion.relative).limit_length(80.0)
		rotate_y(-motion.relative.x * MOUSE_SENSITIVITY * sensitivity_scale)
		if absf(camera.rotation.x - (_base_pitch + _kick_pitch)) > 0.01:
			_base_pitch = camera.rotation.x - _kick_pitch
		_base_pitch = clampf(_base_pitch - motion.relative.y * MOUSE_SENSITIVITY * sensitivity_scale, -1.5, 1.5)
		camera.rotation.x = clampf(_base_pitch + _kick_pitch, -1.5, 1.5)
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	).limit_length() if not frozen else Vector2.ZERO
	var direction := basis * Vector3(input.x, 0, input.y)
	var crouching := not frozen and Input.is_physical_key_pressed(KEY_CTRL) and not Input.is_physical_key_pressed(KEY_Z) and not Input.is_physical_key_pressed(KEY_Y)
	var sprinting := not frozen and not crouching and not sprint_blocked and Input.is_physical_key_pressed(KEY_SHIFT) and input.y < -0.1
	var max_speed := CROUCH_SPEED if crouching else (SPRINT_SPEED if sprinting else SPEED)
	if encumbered:
		max_speed *= 0.88
	var accel := ((GROUND_ACCEL if direction.length_squared() > 0.01 else GROUND_DECEL) if is_on_floor() else AIR_ACCEL) * delta
	velocity.x = move_toward(velocity.x, direction.x * max_speed, accel)
	velocity.z = move_toward(velocity.z, direction.z * max_speed, accel)

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_physical_key_pressed(KEY_SPACE) and not frozen:
		velocity.y = JUMP_SPEED

	move_and_slide()
	var on_moving_lift: bool = lift_comfort and is_on_floor() and get_platform_velocity().length() > 0.05

	if is_on_floor() and not _was_on_floor and _last_vy < -2.0 and not on_moving_lift:
		land_dip = clampf(_last_vy * 0.025, -0.18, 0.0)
		add_kick(-1.5, 0.015)
	_was_on_floor = is_on_floor()
	_last_vy = velocity.y

	land_dip = lerpf(land_dip, 0.0, 1.0 - exp(-12.0 * delta))
	look_delta = look_delta.lerp(Vector2.ZERO, 1.0 - exp(-14.0 * delta))

	var flat_speed := Vector2(velocity.x, velocity.z).length()
	var bob_y := 0.0
	if is_on_floor() and flat_speed > 0.4 and not frozen and not on_moving_lift:
		var bob_mult := 1.25 if sprinting else (0.75 if crouching else 1.0)
		var bob_amp := 0.042 if sprinting else (0.02 if crouching else 0.032)
		_walk_bob += delta * (flat_speed * 2.4 * bob_mult)
		bob_y = sin(_walk_bob * 2.0) * bob_amp
		var waddle: float = 0.016 if encumbered else 0.0
		camera.rotation.z = lerpf(camera.rotation.z, cos(_walk_bob) * ((0.011 if sprinting else 0.008) + waddle), 1.0 - exp(-12.0 * delta))
	else:
		camera.rotation.z = lerpf(camera.rotation.z, 0.0, 1.0 - exp(-10.0 * delta))

	var eye_base := CROUCH_EYE if crouching else STAND_EYE
	var target_y := eye_base + bob_y + (0.0 if on_moving_lift else land_dip)
	var eye_rate := 32.0 if on_moving_lift else 16.0
	camera.position.y = lerpf(camera.position.y, target_y, 1.0 - exp(-eye_rate * delta))
	if _kick_shake > 0.0:
		camera.position.x = randf_range(-_kick_shake, _kick_shake)
		_kick_shake = maxf(0.0, _kick_shake - delta * 0.12)
	else:
		camera.position.x = lerpf(camera.position.x, 0.0, 1.0 - exp(-20.0 * delta))

	if absf(_kick_pitch) > 0.0001:
		if absf(camera.rotation.x - (_base_pitch + _kick_pitch)) > 0.01:
			_base_pitch = camera.rotation.x - _kick_pitch
		_kick_pitch = lerpf(_kick_pitch, 0.0, 1.0 - exp(-16.0 * delta))
		camera.rotation.x = clampf(_base_pitch + _kick_pitch, -1.5, 1.5)
	else:
		_kick_pitch = 0.0
