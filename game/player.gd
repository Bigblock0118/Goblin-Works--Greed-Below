extends CharacterBody3D
## First-person controller. The node origin is at the goblin's feet.

const SPEED := 4.0
const JUMP_SPEED := 4.5
const MOUSE_SENSITIVITY := 0.0025

var camera: Camera3D
var frozen := false  # Ignores the keyboard, for example while a screen is open.
var sensitivity_scale := 1.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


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


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-motion.relative.x * MOUSE_SENSITIVITY * sensitivity_scale)
		camera.rotation.x = clampf(camera.rotation.x - motion.relative.y * MOUSE_SENSITIVITY * sensitivity_scale, -1.5, 1.5)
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
	var accel := (38.0 if direction.length_squared() > 0.01 else 30.0) * delta
	velocity.x = move_toward(velocity.x, direction.x * SPEED, accel)
	velocity.z = move_toward(velocity.z, direction.z * SPEED, accel)
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_physical_key_pressed(KEY_SPACE) and not frozen:
		velocity.y = JUMP_SPEED
	move_and_slide()
