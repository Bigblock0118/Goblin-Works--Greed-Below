extends AnimatableBody3D
## Code-driven freight deck. Its top surface travels from BOTTOM to BOTTOM + RISE.

const BOTTOM := 0.2
const RISE := 12.0
const MAX_SPEED := 2.0
const ACCEL := 2.0

var height := BOTTOM
var target := BOTTOM
var speed := 0.0


func _ready() -> void:
	sync_to_physics = true
	position = Vector3(0, height - 0.1, 0)
	add_box(self, Vector3(4, 0.2, 4), Vector3.ZERO, Color(0.25, 0.35, 0.45))
	# Low lips on both sides; front and back stay open for boarding.
	for x: float in [-1.95, 1.95]:
		add_box(self, Vector3(0.1, 0.3, 4), Vector3(x, 0.25, 0), Color(0.15, 0.2, 0.25))


func toggle() -> void:
	target = BOTTOM + RISE if is_equal_approx(target, BOTTOM) else BOTTOM


func is_idle() -> bool:
	return height == target


func _physics_process(delta: float) -> void:
	if is_idle():
		return
	var distance := target - height
	# Slow down early enough to stop at the target without a jolt.
	var wanted := signf(distance) * minf(MAX_SPEED, sqrt(2.0 * ACCEL * absf(distance)))
	speed = move_toward(speed, wanted, ACCEL * delta)
	var step := speed * delta
	if absf(distance) <= maxf(absf(step), 0.002):
		height = target
		speed = 0.0
	else:
		height += step
	position.y = height - 0.1


static func add_box(body: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var visual := BoxMesh.new()
	visual.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	visual.material = material
	mesh.mesh = visual
	mesh.position = at
	body.add_child(mesh)
