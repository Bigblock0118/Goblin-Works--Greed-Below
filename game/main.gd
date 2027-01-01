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
	Art.light(self)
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
	# Ground that was filled in around the player lifts them out.
	if world.land_distance(player.position + Vector3.UP * 0.5) < 0.0:
		player.position.y += 0.15
		player.velocity.y = 0.0
	if player.position.y < -20.0:
		player.position = Geo.SPAWNS[Geo.SITES.find(Geo.site_at(player.position))]
		player.velocity = Vector3.ZERO


func _on_peer_moved(id: int, at: Vector3, yaw: float) -> void:
	if not _avatars.has(id):
		var avatar := MeshInstance3D.new()
		avatar.mesh = Models.goblin()
		add_child(avatar)
		_avatars[id] = avatar
	_avatars[id].position = at
	_avatars[id].rotation.y = yaw


func _on_peer_left(id: int) -> void:
	if _avatars.has(id):
		_avatars[id].queue_free()
		_avatars.erase(id)
