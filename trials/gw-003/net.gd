extends Node
## Co-op digging. Guests ask, and the host decides the order. Everyone applies the same digs.

signal dug(tool: PackedByteArray)
signal joined

var land: TrialLand
var is_host := false
var ready_to_dig := false
var sent := 0  # Bytes of digs sent to each guest.
var snapshot := 0  # Bytes in the last snapshot.


func host(port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, 3)
	if error == OK:
		multiplayer.multiplayer_peer = peer
		multiplayer.peer_connected.connect(_welcome)
		is_host = true
		ready_to_dig = true
	return error


func join(port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client("127.0.0.1", port)
	if error == OK:
		multiplayer.multiplayer_peer = peer
	return error


func _welcome(id: int) -> void:
	var save := land.save()
	var packed := save.compress(FileAccess.COMPRESSION_ZSTD)
	snapshot = packed.size()
	_land.rpc_id(id, packed, save.size())


func dig(tool: PackedByteArray) -> void:
	if is_host:
		_accept(tool)
	elif ready_to_dig:
		_ask.rpc_id(1, tool)


func _accept(tool: PackedByteArray) -> void:
	if land.apply(tool).is_empty():
		return
	sent += tool.size()
	_apply.rpc(tool)
	dug.emit(tool)


@rpc("any_peer", "call_remote", "reliable")
func _ask(tool: PackedByteArray) -> void:
	if is_host:
		_accept(tool)


@rpc("authority", "call_remote", "reliable")
func _apply(tool: PackedByteArray) -> void:
	if ready_to_dig:  # Earlier digs are already in the snapshot.
		land.apply(tool)
		dug.emit(tool)


@rpc("authority", "call_remote", "reliable")
func _land(packed: PackedByteArray, size: int) -> void:
	land.restore(packed.decompress(size, FileAccess.COMPRESSION_ZSTD) if size > 0 else PackedByteArray())
	ready_to_dig = true
	joined.emit()
