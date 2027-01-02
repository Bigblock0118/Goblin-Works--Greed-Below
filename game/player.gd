extends CharacterBody3D
## First-person controller. The node origin is at the goblin's feet.

signal fall_knockdown(pot_helmet: bool)
signal zipline_spark(at: Vector3)

const SPEED := 4.0
const SPRINT_SPEED := 6.4
const CROUCH_SPEED := 2.2
const CLIMB_SPEED := 3.4
const STAND_EYE := 1.15
const CROUCH_EYE := 0.72
const SEAT_EYE := CROUCH_EYE + 0.2
const JUMP_SPEED := 4.5
const HEAVY_JUMP_SPEED := 3.6  # A hop: about 0.65 m instead of 1 m.
const STAND_HEIGHT := 1.3
const CROUCH_HEIGHT := 0.85
const MOUSE_SENSITIVITY := 0.0025
const GROUND_ACCEL := 18.0
const GROUND_DECEL := 22.0
const AIR_ACCEL := 5.5
const FLOAT_AT := 0.92  # Deeper than this, a goblin floats, with the eyes above the water.
const CURRENT := 0.55  # Metres a second that fast water carries whoever stands in it.
const STEP_UP := 0.25  # How high an edge the player walks onto without a jump.

var camera: Camera3D
var frozen := false  # Ignores the keyboard, for example while a screen is open.
var sensitivity_scale := 1.0
var lift_comfort := true
var sprint_blocked := false
var encumbered := false
var has_rag_chute := false
var has_pot_helmet := false
var on_zipline := false
var on_ladder := false
var crouched := false
var riding := false  # Driving.gd or riding.gd keeps the player in a seat.
var seat_eye := SEAT_EYE  # Above that seat.
var seat_tilt := 0.0  # Leaning over in it.
var seat_hint := ""  # Shown instead of what they aim at, to keep the view clear.
var load_pace := 0.0  # Set while something heavy is in the player's hands: how fast they can go with it.
var tether := Vector3.INF  # Where that is, if they can't get further from it than `tether_length`.
var tether_length := 1.3
var gliding := false
var knockdown_timer := 0.0
var water_deep := 0.0  # How far the feet are under water. Wading.gd says so.
var current := Vector3.ZERO  # Which way that water runs, at most 1 long.
var look_delta := Vector2.ZERO
var land_dip := 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _walk_bob := 0.0
var _was_on_floor := true
var _last_vy := 0.0
var _air_time := 0.0
var _kick_pitch := 0.0
var _kick_shake := 0.0
var _kick_shown := 0.0  # How much of the kick is in the camera now. The rest is where the player looks.
var _zip_from := Vector3.ZERO
var _zip_to := Vector3.ZERO
var _zip_len := 1.0
var _zip_t := 0.0
var _zip_speed := 0.0
var _zip_grace := 0.0
var _zip_spark_wait := 0.0
var _chute_mesh: MeshInstance3D = null
var _shape := CollisionShape3D.new()
var _capsule := CapsuleShape3D.new()


func start_zipline(high_pt: Vector3, low_pt: Vector3) -> void:
	_zip_from = high_pt
	_zip_to = low_pt
	_zip_len = maxf(high_pt.distance_to(low_pt), 0.5)
	_zip_t = 0.0
	_zip_speed = 3.5
	_zip_grace = 0.15
	_zip_spark_wait = 0.0
	on_zipline = true
	on_ladder = false
	gliding = false
	velocity = Vector3.ZERO
	_last_vy = 0.0


func _ready() -> void:
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(55.0)
	_capsule.radius = 0.3
	_capsule.height = STAND_HEIGHT
	_shape.shape = _capsule
	_shape.position.y = STAND_HEIGHT * 0.5
	add_child(_shape)
	camera = Camera3D.new()
	camera.position.y = 1.15
	add_child(camera)
	_chute_mesh = MeshInstance3D.new()
	_chute_mesh.mesh = Models.prop("rag_chute_canopy")
	_chute_mesh.position = Vector3(0.0, 0.88, 0.0)
	_chute_mesh.visible = false
	camera.add_child(_chute_mesh)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func add_kick(pitch_deg: float, shake := 0.0) -> void:
	_kick_pitch += deg_to_rad(pitch_deg)
	_kick_shake = maxf(_kick_shake, shake)


## Looks up or down to `pitch`, with the current kick on top.
func _look_pitch(pitch: float) -> void:
	var look := clampf(pitch, -1.5, 1.5)
	camera.rotation.x = clampf(look + _kick_pitch, -1.5, 1.5)
	_kick_shown = camera.rotation.x - look


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_delta = (look_delta + motion.relative).limit_length(80.0)
		rotate_y(-motion.relative.x * MOUSE_SENSITIVITY * sensitivity_scale)
		_look_pitch(camera.rotation.x - _kick_shown - motion.relative.y * MOUSE_SENSITIVITY * sensitivity_scale)
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Ducks or stands up, feet where they are. Under something low it stays ducked.
func _set_crouched(want: bool) -> void:
	if want == crouched:
		return
	# Sweeping the ducked body upwards covers all the room that standing takes.
	if not want and test_move(global_transform, Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT)):
		return
	crouched = want
	_capsule.height = CROUCH_HEIGHT if crouched else STAND_HEIGHT
	_shape.position.y = _capsule.height * 0.5


## What other players need to draw this one: 1 ducked, 2 off the ground.
func stance() -> int:
	var in_air := not riding and not on_zipline and not on_ladder and not is_on_floor()
	return (1 if crouched else 0) + (2 if in_air else 0)


## Lifts the player onto a low edge in the way, such as a deck that lies on the ground.
func _step_up(delta: float) -> void:
	var ahead := Vector3(velocity.x, 0, velocity.z)
	if not is_on_floor() or velocity.y > 0.0 or ahead.length() < 0.2:
		return
	var level := cos(floor_max_angle)
	var hit := move_and_collide(ahead * delta, true)
	if hit == null or hit.get_normal().y > level:
		return
	# Up, far enough over the edge to stand on it, and down again.
	var over := global_transform.translated(Vector3.UP * STEP_UP)
	var onto := ahead.normalized() * 0.35
	if test_move(global_transform, Vector3.UP * STEP_UP) or test_move(over, onto):
		return
	var landing := KinematicCollision3D.new()
	if test_move(over.translated(onto), Vector3.DOWN * STEP_UP, landing) and landing.get_normal().y > level:
		global_position.y += STEP_UP - landing.get_travel().length() + 0.01


func _physics_process(delta: float) -> void:
	if knockdown_timer > 0.0:
		knockdown_timer = maxf(0.0, knockdown_timer - delta)
	if riding or on_zipline:
		# The seat or the cable holds them, whatever is overhead.
		crouched = false
		_capsule.height = STAND_HEIGHT
		_shape.position.y = STAND_HEIGHT * 0.5
	if riding:
		camera.position = camera.position.lerp(Vector3(-seat_tilt * 3.0, seat_eye, 0), 1.0 - exp(-16.0 * delta))
		camera.rotation.z = lerpf(camera.rotation.z, seat_tilt, 1.0 - exp(-10.0 * delta))
		look_delta = look_delta.lerp(Vector2.ZERO, 1.0 - exp(-14.0 * delta))
		_last_vy = 0.0
		_air_time = 0.0
		return
	if on_zipline:
		_zip_grace = maxf(0.0, _zip_grace - delta)
		_zip_speed = minf(10.5, _zip_speed + delta * 11.0)
		_zip_t += (_zip_speed * delta) / _zip_len
		var cable_pt: Vector3 = _zip_from.lerp(_zip_to, clampf(_zip_t, 0.0, 1.0))
		global_position = cable_pt + Vector3.DOWN * 1.32
		_zip_spark_wait -= delta
		if _zip_spark_wait <= 0.0:
			_zip_spark_wait = 0.08
			zipline_spark.emit(cable_pt)
		if _zip_t >= 1.0 or (_zip_grace <= 0.0 and Input.is_physical_key_pressed(KEY_SPACE)):
			on_zipline = false
			var dir_z: Vector3 = (_zip_to - _zip_from).normalized()
			velocity = dir_z * (_zip_speed * 0.55)
			_last_vy = 0.0
		if _chute_mesh != null:
			_chute_mesh.visible = false
		return

	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	).limit_length() if not frozen else Vector2.ZERO
	var direction := basis * Vector3(input.x, 0, input.y)
	# Ctrl+Z and Ctrl+Y are undo and redo, so they don't start a crouch. One already held stays.
	var undoing := Input.is_physical_key_pressed(KEY_Z) or Input.is_physical_key_pressed(KEY_Y)
	_set_crouched(not frozen and not on_ladder and Input.is_physical_key_pressed(KEY_CTRL) and (crouched or not undoing))
	var sprinting := not frozen and not crouched and not sprint_blocked and not encumbered and load_pace == 0.0 and knockdown_timer <= 0.0 and Input.is_physical_key_pressed(KEY_SHIFT) and input.y < -0.1
	var max_speed := CROUCH_SPEED if crouched else (SPRINT_SPEED if sprinting else SPEED)
	if encumbered:
		max_speed *= 0.85
	if load_pace > 0.0:
		max_speed = minf(max_speed, load_pace)
	if knockdown_timer > 0.0:
		max_speed *= 0.25
	# Water is heavy to walk in: knee deep a little, chest deep a lot.
	var wade := clampf(water_deep / FLOAT_AT, 0.0, 1.0)
	max_speed *= lerpf(1.0, 0.5, wade)
	var floating := water_deep > FLOAT_AT and velocity.y <= 0.5
	var accel := ((GROUND_ACCEL if direction.length_squared() > 0.01 else GROUND_DECEL) if is_on_floor() else AIR_ACCEL) * delta
	if floating:
		accel = GROUND_ACCEL * 0.35 * delta
	var drift := current * CURRENT * wade if not frozen and (floating or direction.length_squared() > 0.01) else Vector3.ZERO
	velocity.x = move_toward(velocity.x, direction.x * max_speed + drift.x, accel)
	velocity.z = move_toward(velocity.z, direction.z * max_speed + drift.z, accel)

	# Whoever shares a load can walk round it, and not away from it.
	var stretch := Vector3(global_position.x - tether.x, 0, global_position.z - tether.z) if tether.is_finite() else Vector3.ZERO
	if stretch.length() > tether_length:
		var out := stretch.normalized()
		var away := maxf(0.0, velocity.dot(out))
		velocity -= out * (away + minf(1.5, (stretch.length() - tether_length) * 6.0))

	# Check climbable ladders in scene.
	on_ladder = false
	var ladder_top_y: float = 0.0
	for lad: Node in get_tree().get_nodes_in_group("ladders"):
		if not (lad is Node3D) or load_pace > 0.0:
			continue
		var ln: Node3D = lad as Node3D
		var lpos: Vector3 = ln.global_position
		var lsz: Vector3 = ln.get_meta("part_size", Vector3(0.75, 2.5, 0.22))
		var horiz: float = Vector2(global_position.x - lpos.x, global_position.z - lpos.z).length()
		if horiz <= 0.62 and global_position.y >= lpos.y - lsz.y * 0.5 - 0.15 and global_position.y <= lpos.y + lsz.y * 0.5 + 0.35:
			on_ladder = true
			ladder_top_y = lpos.y + lsz.y * 0.5
			break

	gliding = false
	if on_ladder:
		_air_time = 0.0
		_last_vy = 0.0
		if not frozen and (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SPACE)):
			velocity.y = CLIMB_SPEED
			if global_position.y >= ladder_top_y - 0.15:
				velocity.y = 2.4
		elif not frozen and Input.is_physical_key_pressed(KEY_S):
			velocity.y = -CLIMB_SPEED
		else:
			velocity.y = 0.0
	elif floating:
		_air_time = 0.0
		velocity.y = lerpf(velocity.y, clampf((water_deep - FLOAT_AT) * 5.0, 0.0, 1.6), 1.0 - exp(-9.0 * delta))
	elif not is_on_floor():
		_air_time += delta
		if water_deep > 0.3 and velocity.y < -2.0:
			velocity.y = lerpf(velocity.y, -2.0, 1.0 - exp(-14.0 * delta))  # The water breaks the fall.
		velocity.y -= gravity * delta
		if has_rag_chute and _air_time > 0.22 and velocity.y < -2.8 and Input.is_physical_key_pressed(KEY_SPACE) and not frozen:
			gliding = true
			velocity.y = maxf(velocity.y, -3.1)
	elif Input.is_physical_key_pressed(KEY_SPACE) and not frozen and load_pace == 0.0 and knockdown_timer <= 0.0:
		velocity.y = (HEAVY_JUMP_SPEED if encumbered else JUMP_SPEED) * lerpf(1.0, 0.7, wade)
		_air_time = 0.0
	else:
		_air_time = 0.0

	if _chute_mesh != null:
		_chute_mesh.visible = gliding

	var pre_land_vy: float = _last_vy
	_step_up(delta)
	move_and_slide()
	var on_moving_lift: bool = lift_comfort and is_on_floor() and get_platform_velocity().length() > 0.05

	if is_on_floor() and not _was_on_floor and not on_ladder:
		var bounced: bool = false
		if pre_land_vy < -3.0:
			for pad: Node in get_tree().get_nodes_in_group("slime_pads"):
				if not (pad is Node3D):
					continue
				var pn: Node3D = pad as Node3D
				var pdx: float = Vector2(global_position.x - pn.global_position.x, global_position.z - pn.global_position.z).length()
				if pdx <= 1.05 and absf(global_position.y - pn.global_position.y) <= 0.55:
					velocity.y = clampf(-pre_land_vy * 0.82, 5.8, 13.5)
					add_kick(2.5, 0.015)
					bounced = true
					break
		if not bounced and pre_land_vy < -12.5 and not on_moving_lift:
			knockdown_timer = 0.55 if has_pot_helmet else 1.1
			add_kick(-6.0, 0.04)
			fall_knockdown.emit(has_pot_helmet)
		elif not bounced and pre_land_vy < -2.0 and not on_moving_lift:
			land_dip = clampf(pre_land_vy * 0.025, -0.18, 0.0)
			add_kick(-1.5, 0.015)
	_was_on_floor = is_on_floor()
	_last_vy = velocity.y

	land_dip = lerpf(land_dip, 0.0, 1.0 - exp(-12.0 * delta))
	look_delta = look_delta.lerp(Vector2.ZERO, 1.0 - exp(-14.0 * delta))

	var flat_speed := Vector2(velocity.x, velocity.z).length()
	var bob_y := 0.0
	if knockdown_timer > 0.0:
		camera.rotation.z = lerpf(camera.rotation.z, 0.22, 1.0 - exp(-12.0 * delta))
	elif is_on_floor() and flat_speed > 0.4 and not frozen and not on_moving_lift:
		# A footfall every PI of the bob: about 3 a second walking, 4 running, 1 sneaking.
		var bob_mult := 0.8 if sprinting else (0.75 if crouched else 1.0)
		var bob_amp := 0.042 if sprinting else (0.02 if crouched else 0.032)
		_walk_bob += delta * (flat_speed * 2.4 * bob_mult)
		# Lowest as a foot comes down, which is when the step is heard.
		bob_y = -cos(_walk_bob * 2.0) * bob_amp
		var waddle: float = 0.016 if encumbered else 0.0
		camera.rotation.z = lerpf(camera.rotation.z, cos(_walk_bob) * ((0.011 if sprinting else 0.008) + waddle), 1.0 - exp(-12.0 * delta))
	else:
		camera.rotation.z = lerpf(camera.rotation.z, 0.0, 1.0 - exp(-10.0 * delta))

	var eye_base := 0.40 if knockdown_timer > 0.0 else (CROUCH_EYE if crouched else STAND_EYE)
	var target_y := eye_base + bob_y + (0.0 if on_moving_lift else land_dip)
	var eye_rate := 32.0 if on_moving_lift else 16.0
	camera.position.y = lerpf(camera.position.y, target_y, 1.0 - exp(-eye_rate * delta))
	if _kick_shake > 0.0:
		camera.position.x = randf_range(-_kick_shake, _kick_shake)
		_kick_shake = maxf(0.0, _kick_shake - delta * 0.12)
	else:
		camera.position.x = lerpf(camera.position.x, 0.0, 1.0 - exp(-20.0 * delta))

	if _kick_pitch != 0.0 or _kick_shown != 0.0:
		var look := camera.rotation.x - _kick_shown
		_kick_pitch = lerpf(_kick_pitch, 0.0, 1.0 - exp(-16.0 * delta))
		if absf(_kick_pitch) <= 0.0001:
			_kick_pitch = 0.0
		_look_pitch(look)
