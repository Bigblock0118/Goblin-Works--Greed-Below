extends Node3D
## GW-003: dig a smooth quarry by hand, or run the test with "-- --gw003-test".

const Ground := preload("res://ground.gd")
const Player := preload("res://player.gd")
const Frame := preload("res://frame.gd")
const REACH := 6.0
const TOOLS := ["Dig", "Fill", "Flatten a pad", "Grade a ramp (click the start, then the end)"]

var ground := Ground.new()
var player := Player.new()
var frame := Frame.new()
var tool := 0
var size := 1.0
var _start := Vector3.INF
var _wait := 0.0
var _took := 0.0
var _hint := Label.new()


func _ready() -> void:
	ground.land = TrialLand.quarry()
	ground.look = rock()
	add_child(ground)
	light(self)
	ground.build(Vector3i(-4, -2, -4), Vector3i(4, 2, 4))
	for argument in OS.get_cmdline_user_args():
		if argument == "--gw003-test":
			set_physics_process(false)
			add_child(load("res://gw003_test.gd").new())
			return
	frame.land = ground.land
	add_child(frame)
	frame.place(Vector3(8, 1.2, 2))
	_draw_frame()
	player.position = Vector3(0, 1, 14)
	add_child(player)
	var layer := CanvasLayer.new()
	_hint.position = Vector2(20, 20)
	layer.add_child(_hint)
	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	layer.add_child(cross)
	add_child(layer)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


static func light(to: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	to.add_child(sun)
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_SKY
	air.sky = sky
	air.ssao_enabled = true
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = air
	to.add_child(world)


## The game's own rock, if the trial runs inside the repository.
static func rock() -> Material:
	var out := StandardMaterial3D.new()
	out.albedo_color = Color(0.75, 0.68, 0.6)
	out.uv1_triplanar = true
	out.uv1_world_triplanar = true
	out.uv1_scale = Vector3.ONE * 0.35
	var folder := ProjectSettings.globalize_path("res://").path_join("../../game/art/textures/quarry_rock_")
	if FileAccess.file_exists(folder + "albedo.jpg"):
		for map: Array in [["albedo", "albedo_texture"], ["normal", "normal_texture"]]:
			var image := Image.load_from_file(folder + map[0] + ".jpg")
			image.generate_mipmaps()
			out.set(map[1], ImageTexture.create_from_image(image))
		out.normal_enabled = true
	return out


func _draw_frame() -> void:
	for i in Frame.LEGS.size():
		var leg := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.2, maxf(frame.feet[i], 0.0) + Frame.SINK, 0.2)
		leg.mesh = box
		leg.position = Frame.LEGS[i] + Vector3.DOWN * box.size.y / 2.0
		frame.add_child(leg)
	var deck := MeshInstance3D.new()
	deck.mesh = BoxMesh.new()
	deck.mesh.size = Vector3(3.2, 0.15, 3.2)
	frame.add_child(deck)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed():
		match event.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4:
				tool = event.physical_keycode - KEY_1
				_start = Vector3.INF
			KEY_Q: size = maxf(size - 0.25, 0.5)
			KEY_E: size = minf(size + 0.25, 4.0)
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if tool > 1:
			_use()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if tool < 2 and _wait <= 0.0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_use()
		_wait = 0.25
	frame.check()
	_hint.text = "1-4 tool: %s   Q/E size: %.2f m\nRock dug: %.1f m3   Last dig before its chunks are remade: %.1f ms   Lift frame: %s" % [TOOLS[tool], size, ground.spoil / 1000.0, _took, frame.state]


func _use() -> void:
	var from := player.camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - player.camera.global_basis.z * REACH, 1, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var at: Vector3 = hit.position
	var bytes: PackedByteArray
	match tool:
		0: bytes = TrialLand.carve(at, size)
		1: bytes = TrialLand.fill(at, size)
		2: bytes = TrialLand.flatten(at, size * 2.0)
		3:
			if _start == Vector3.INF:
				_start = at
				return
			bytes = TrialLand.grade(_start, at, size * 2.0)
			_start = Vector3.INF
	var began := Time.get_ticks_usec()
	ground.apply(bytes, true)
	_took = (Time.get_ticks_usec() - began) / 1000.0
