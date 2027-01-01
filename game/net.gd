extends Node
## Co-op: the host owns the world. Guests send commands and receive the state back.

signal refused(reason: String)
signal peer_moved(id: int, at: Vector3, yaw: float)
signal peer_left(id: int)
signal peer_dressed(id: int, look: Dictionary)

const PORT := 24567

var main: Node  # Provides `world` and run(command).
var is_guest := false
var online := false
var look := {}  # This player's goblin, sent to everyone who connects.
var _ticks := 0
var _sent := 0


func host(port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, 3)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	online = true
	multiplayer.peer_connected.connect(func(id: int) -> void: _state.rpc_id(id, main.world.data))
	multiplayer.peer_connected.connect(_send_look)
	multiplayer.peer_disconnected.connect(func(id: int) -> void: peer_left.emit(id))
	return OK


func join(address: String, port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	is_guest = true
	online = true
	multiplayer.peer_connected.connect(_send_look)
	multiplayer.peer_disconnected.connect(func(id: int) -> void: peer_left.emit(id))
	multiplayer.server_disconnected.connect(func() -> void: refused.emit("Lost the host."))
	return OK


func connected() -> bool:
	return online and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func leave() -> void:
	if online:
		multiplayer.multiplayer_peer.close()
		online = false


func request(command: Dictionary) -> String:
	if not connected():
		return "Not connected to the host."
	_command.rpc_id(1, command)
	return ""


func send_position(at: Vector3, yaw: float) -> void:
	if connected():
		_position.rpc(at, yaw)


## Changes this player's goblin for everyone.
func wear(new_look: Dictionary) -> void:
	look = new_look
	if connected():
		_look.rpc(look)


func _send_look(id: int) -> void:
	_look.rpc_id(id, look)


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if is_guest or _ticks % 3 != 0 or not connected() or multiplayer.get_peers().is_empty():
		return
	var now: int = main.world.data.hash()
	if now != _sent:
		_sent = now
		_state.rpc(main.world.data)


@rpc("any_peer", "call_remote", "reliable")
func _command(command: Dictionary) -> void:
	if is_guest:
		return
	var sender := multiplayer.get_remote_sender_id()
	# Loading would rewind the host's session, so only the host may do it.
	var reason: String = "Only the host can load." if command.get("c") == "load" else main.run(command)
	if reason != "":
		_refuse.rpc_id(sender, reason)
	_state.rpc(main.world.data)


@rpc("authority", "call_remote", "reliable")
func _state(data: Dictionary) -> void:
	main.world.data = data
	main.world.revision += 1


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	refused.emit(reason)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _position(at: Vector3, yaw: float) -> void:
	peer_moved.emit(multiplayer.get_remote_sender_id(), at, yaw)


@rpc("any_peer", "call_remote", "reliable")
func _look(worn: Dictionary) -> void:
	peer_dressed.emit(multiplayer.get_remote_sender_id(), worn)
