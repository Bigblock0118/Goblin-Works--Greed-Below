extends CharacterBody3D
## First-person goblin. The node origin is at its feet. Tests steer it with `walk`.

const SPEED := 4.0
const JUMP_SPEED := 4.5
const MOUSE_SENSITIVITY := 0.0025

var camera := Camera3D.new()
var walk := Vector3.INF  # A direction, or INF to use the keyboard.


func _ready() -> void:
	floor_snap_length = 0.3
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.3
	shape.shape = capsule
	shape.position.y = 0.65
	add_child(shape)
	camera.position.y = 1.15
	add_child(camera)


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-motion.relative.x * MOUSE_SENSITIVITY)
		camera.rotation.x = clampf(camera.rotation.x - motion.relative.y * MOUSE_SENSITIVITY, -1.5, 1.5)


func _physics_process(delta: float) -> void:
	var direction := walk
	if walk == Vector3.INF:
		var input := Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		).limit_length()
		direction = basis * Vector3(input.x, 0, input.y)
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	elif walk == Vector3.INF and Input.is_physical_key_pressed(KEY_SPACE):
		velocity.y = JUMP_SPEED
	move_and_slide()
