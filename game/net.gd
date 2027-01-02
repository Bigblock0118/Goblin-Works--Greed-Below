extends Node
## Co-op: the host owns the world. Guests send commands and receive the state back.

signal refused(reason: String)
signal peer_moved(id: int, at: Vector3, yaw: float)
signal peer_left(id: int)
signal peer_dressed(id: int, look: Dictionary)
signal pinged(at: Vector3, label_text: String)

const PORT := 24567

var main: Node  # Provides `world` and run(command).
var is_guest := false
var online := false
var look := {}  # This player's goblin, sent to everyone who connects.
var _ticks := 0
var _sent := 0
var _sent_rev := -1
var _sent_stock := 0
var _sent_states: Dictionary = {}
var _epoch := 0


func host(port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, 3)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	online = true
	multiplayer.peer_connected.connect(_send_look)
	_epoch = main.world.land_epoch
	multiplayer.peer_connected.connect(_welcome)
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


func send_time(tod: float) -> void:
	if not is_guest and connected():
		_time.rpc(tod)


func send_ping(at: Vector3, label_text: String) -> void:
	if connected():
		_ping.rpc(at, label_text)
	else:
		pinged.emit(at, label_text)


## Changes this player's goblin for everyone.
func wear(new_look: Dictionary) -> void:
	look = new_look
	if connected():
		_look.rpc(look)


func _send_look(id: int) -> void:
	_look.rpc_id(id, look)


func _record_full(full: Dictionary) -> void:
	_sent = full.hash()
	_sent_rev = main.world.revision
	_sent_stock = main.world.stock().hash()
	_sent_states.clear()
	var st_map: Dictionary = full.get("state", {})
	for k in st_map:
		var one: Dictionary = st_map[k]
		_sent_states[int(k)] = one.duplicate(true)


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if not is_guest:
		_share_digs()
	if is_guest or _ticks % 3 != 0 or not connected() or multiplayer.get_peers().is_empty():
		return
	var need_full: bool = _sent == 0 or main.world.revision != _sent_rev or main.world.stock().hash() != _sent_stock or _ticks % 60 == 0
	if need_full:
		var full: Dictionary = main.world.data
		var now: int = full.hash()
		if _sent == 0 or now != _sent:
			_record_full(full)
			_state.rpc(full)
		return
	var deltas: Dictionary = {}
	for id: int in main.world.ids():
		var st: Dictionary = main.world.state(id)
		var prev: Dictionary = _sent_states.get(id, {})
		var diff: Dictionary = {}
		for k in st:
			if not prev.has(k) or prev[k] != st[k]:
				diff[k] = st[k]
		if not diff.is_empty():
			_sent_states[id] = st.duplicate(true)
			deltas[id] = diff
	if not deltas.is_empty():
		_motion.rpc(deltas)


## Guests get the whole land once. After that, the same digs on both give the same land.
func _welcome(id: int) -> void:
	_share_digs()
	_land.rpc_id(id, main.world.pack_land(), main.world.land_checksum())
	var full: Dictionary = main.world.data
	_record_full(full)
	_state.rpc_id(id, full)
	if "time_of_day" in main:
		_time.rpc_id(id, float(main.time_of_day))


func _share_digs() -> void:
	var digs: Array[PackedByteArray] = main.world.take_digs()
	if not connected() or multiplayer.get_peers().is_empty():
		_epoch = main.world.land_epoch
		return
	if _epoch != main.world.land_epoch:
		_epoch = main.world.land_epoch
		_land.rpc(main.world.pack_land(), main.world.land_checksum())
	elif not digs.is_empty():
		_digs.rpc(digs)


@rpc("authority", "call_remote", "reliable")
func _land(packed: PackedByteArray, checksum: String) -> void:
	if not main.world.unpack_land(packed) or main.world.land_checksum() != checksum:
		refused.emit("Your land differs from the host's. Both games need the same version.")


@rpc("authority", "call_remote", "reliable")
func _digs(digs: Array[PackedByteArray]) -> void:
	for dig in digs:
		main.world.follow_dig(dig)


@rpc("any_peer", "call_remote", "reliable")
func _command(command: Dictionary) -> void:
	if is_guest:
		return
	var sender := multiplayer.get_remote_sender_id()
	# Loading would rewind the host's session, so only the host may do it.
	var reason: String = "Only the host can load." if command.get("c") == "load" else main.run(command)
	if reason != "":
		_refuse.rpc_id(sender, reason)
	_share_digs()  # First, so that the state never speaks of digs the guest hasn't made.
	var full: Dictionary = main.world.data
	_record_full(full)
	_state.rpc(full)


@rpc("authority", "call_remote", "reliable")
func _state(data: Dictionary) -> void:
	main.world.data = data
	main.world.revision += 1


@rpc("authority", "call_remote", "unreliable_ordered")
func _motion(deltas: Dictionary) -> void:
	if not is_guest:
		return
	for id in deltas:
		var dst: Dictionary = main.world.state(int(id))
		if not dst.is_empty():
			var src: Dictionary = deltas[id]
			for k in src:
				dst[str(k)] = src[k]


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	refused.emit(reason)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _position(at: Vector3, yaw: float) -> void:
	peer_moved.emit(multiplayer.get_remote_sender_id(), at, yaw)


@rpc("any_peer", "call_remote", "reliable")
func _look(worn: Dictionary) -> void:
	peer_dressed.emit(multiplayer.get_remote_sender_id(), worn)


@rpc("authority", "call_remote", "unreliable_ordered")
func _time(tod: float) -> void:
	if is_guest and "time_of_day" in main:
		main.time_of_day = tod


@rpc("any_peer", "call_local", "reliable")
func _ping(at: Vector3, label_text: String) -> void:
	pinged.emit(at, label_text)
