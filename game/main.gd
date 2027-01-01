extends Node3D
## Connects the world state to the view, the player's tools and co-op.
## Start co-op with "-- --host" or "-- --join=<address>".

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Examples := preload("res://examples.gd")
const View := preload("res://view.gd")
const Builder := preload("res://builder.gd")
const Player := preload("res://player.gd")
const Net := preload("res://net.gd")

var world := World.new()
var player := Player.new()
var view := View.new()
var builder := Builder.new()
var net := Net.new()
var _avatars: Dictionary = {}


func _ready() -> void:
	_add_light()
	player.position = Geo.SPAWNS[0]
	add_child(player)
	view.world = world
	view.player = player
	add_child(view)
	builder.world = world
	builder.player = player
	builder.send = send
	add_child(builder)  # After the player, so it sees clicks before the mouse is recaptured.
	net.name = "Net"
	net.main = self
	net.refused.connect(func(reason: String) -> void: builder.message = reason)
	net.peer_moved.connect(_on_peer_moved)
	net.peer_left.connect(_on_peer_left)
	add_child(net)
	for arg in OS.get_cmdline_user_args():
		var error := OK
		if arg == "--host":
			error = net.host()
			builder.message = "Hosting on port %d." % Net.PORT
		elif arg.begins_with("--join="):
			error = net.join(arg.get_slice("=", 1))
			builder.message = "Joining..."
		if error != OK:
			builder.message = "Could not start co-op (error %d)." % error


## Used by the local player's tools.
func send(command: Dictionary) -> String:
	return net.request(command) if net.is_guest else run(command)


## Applies a command to the authoritative world.
func run(command: Dictionary) -> String:
	if command.get("c") != "example":
		return world.execute(command)
	var before: int = world.data.parts.size()
	var site: String = command.get("site", "")
	if site == "yard":
		Examples.drawbridge(world)
	elif site == "quarry":
		Examples.lift(world)
	else:
		return "No example for this site."
	return "" if world.data.parts.size() > before else "No room: clear the area first."


func _physics_process(delta: float) -> void:
	world.step(delta)  # Guests predict between updates; the host's state overrides.
	net.send_position(player.position, player.rotation.y)
	if player.position.y < -20.0:
		player.position = Geo.SPAWNS[Geo.SITES.find(Geo.site_at(player.position))]
		player.velocity = Vector3.ZERO


func _on_peer_moved(id: int, at: Vector3, yaw: float) -> void:
	if not _avatars.has(id):
		var avatar := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.3
		capsule.height = 1.3
		capsule.material = view.material(Color(0.25, 0.6, 0.2))
		avatar.mesh = capsule
		add_child(avatar)
		_avatars[id] = avatar
	_avatars[id].position = at + Vector3.UP * 0.65
	_avatars[id].rotation.y = yaw


func _on_peer_left(id: int) -> void:
	if _avatars.has(id):
		_avatars[id].queue_free()
		_avatars.erase(id)


func _add_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.5, 0.65, 0.8)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	add_child(sky)
