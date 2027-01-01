extends Node3D
## Grey-box test yard: ground, a 12 m freight elevator, loose crates and a player.

const Player := preload("res://player.gd")
const Elevator := preload("res://elevator.gd")
const LiftTest := preload("res://lift_test.gd")

var player: Player
var elevator: Elevator
var crates: Array[RigidBody3D] = []


func _ready() -> void:
	_add_light()
	_add_static(Vector3(40, 1, 40), Vector3(0, -0.5, 10), Color(0.35, 0.3, 0.25))
	# Upper ledge, level with the top of the elevator (front edge meets the deck).
	_add_static(Vector3(6, 0.5, 4), Vector3(0, 11.95, -4.05), Color(0.45, 0.4, 0.35))

	elevator = Elevator.new()
	add_child(elevator)

	for x: float in [-1.2, 0.0, 1.2]:
		crates.append(_add_crate(Vector3(x, 0.55, -1.0)))

	player = Player.new()
	player.position = Vector3(0, 0.25, 0.8)
	add_child(player)

	var help := Label.new()
	help.text = "WASD move  |  Space jump  |  E send elevator  |  R reset  |  Esc free mouse"
	help.position = Vector2(12, 12)
	add_child(help)

	if "--lift-test" in OS.get_cmdline_user_args():
		var test := LiftTest.new()
		test.yard = self
		add_child(test)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_E:
		elevator.toggle()
	elif key.physical_keycode == KEY_R:
		get_tree().reload_current_scene()


func _add_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.65, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	add_child(env)


func _add_static(size: Vector3, at: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = at
	Elevator.add_box(body, size, Vector3.ZERO, color)
	add_child(body)


func _add_crate(at: Vector3) -> RigidBody3D:
	var crate := RigidBody3D.new()
	crate.mass = 10.0
	crate.position = at
	Elevator.add_box(crate, Vector3.ONE * 0.6, Vector3.ZERO, Color(0.6, 0.4, 0.15))
	add_child(crate)
	return crate
