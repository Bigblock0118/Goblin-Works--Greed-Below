extends Node
## Co-op: the host owns the world. Guests send commands and receive compact deltas back.

signal refused(reason: String)
signal peer_moved(id: int, at: Vector3, yaw: float, stance: int)
signal peer_left(id: int)
signal peer_dressed(id: int, look: Dictionary)
signal pinged(at: Vector3, label_text: String)
signal welcome_completed(host_meta: Dictionary)
signal join_failed(reason: String)

const Geo := preload("res://geo.gd")
const PORT := 24567
const LOCK_SECONDS := 3.0
const GUEST_REACH := 14.0
const SURE_EVERY := 30  # Ticks. A multiple of 3, as motion is sent every third one.
const HOST_ONLY := ["save", "load", "reset_test", "unlock_all_kits", "start_campaign", "example", "chop"]

var main: Node  # Provides `world` and run(command, actor).
var is_guest := false
var online := false
var synced := true
var look := {}  # This player's goblin, sent to everyone who connects.
var _ticks := 0
var _sent := 0  # Kept for legacy test compatibility.
var _epoch := 0
var _land_ok := true
var _state_ok := true
var _resync_wait := 0.0
var _sent_rev := -1
var _sent_stock_hash := 0
var _sent_parts: Dictionary = {}  # id (int) -> part dict snapshot
var _sent_states: Dictionary = {}  # id (int) -> state dict snapshot
var _sent_extras_hash := 0
var _unsure: Dictionary = {}  # Machines whose state has changed since _sure was last sent.
var _peer_pos: Dictionary = {}  # peer_id -> Vector3
var _assembly_locks: Dictionary = {}  # part_id -> {"peer": int, "until": float}


func host(port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, 4)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	online = true
	is_guest = false
	synced = true
	_land_ok = true
	_state_ok = true
	_sent_rev = -1
	_sent_stock_hash = 0
	_sent_parts.clear()
	_sent_states.clear()
	_unsure.clear()
	_sent_extras_hash = 0
	multiplayer.peer_connected.connect(_send_look)
	_epoch = main.world.land_epoch
	multiplayer.peer_connected.connect(_welcome)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	return OK


func join(address: String, port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		join_failed.emit("Join failed (%d)" % error)
		return error
	multiplayer.multiplayer_peer = peer
	is_guest = true
	online = true
	synced = false
	_land_ok = false
	_state_ok = false
	multiplayer.peer_connected.connect(_send_look)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(func() -> void:
		join_failed.emit("Could not connect to host.")
		refused.emit("Could not connect to host."))
	multiplayer.server_disconnected.connect(func() -> void:
		synced = false
		refused.emit("Lost the host."))
	return OK


func _on_peer_disconnected(id: int) -> void:
	_peer_pos.erase(id)
	for pid: Variant in _assembly_locks.keys():
		var info: Dictionary = _assembly_locks[pid]
		if int(info.get("peer", 0)) == id:
			_assembly_locks.erase(pid)
	peer_left.emit(id)


func connected() -> bool:
	return online and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func leave() -> void:
	if online:
		multiplayer.multiplayer_peer.close()
		online = false
	_peer_pos.clear()
	_assembly_locks.clear()


func request(command: Dictionary) -> String:
	if not connected():
		return "Not connected to the host."
	if not synced:
		return "Syncing world with the host..."
	_command.rpc_id(1, command)
	return ""


func send_position(at: Vector3, yaw: float, stance := 0) -> void:
	if connected():
		_position.rpc(at, yaw, stance)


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


## Host-side per-assembly soft edit lock (3 s). Returns "" if allowed, else refusal reason.
func claim_edit_lock(actor: int, command: Dictionary) -> String:
	if is_guest or not online:
		return ""
	var cmd_name: String = str(command.get("c", ""))
	if cmd_name in ["save", "load", "power", "reset_test", "morning", "undo", "redo", "unlock", "unlock_kit", "unlock_all_kits", "start_campaign", "gather", "craft", "use_torch", "ring_bell", "rescue_worker", "assign_worker", "deliver_motherlode"]:
		return ""
	var targets: Array[int] = _command_part_ids(command)
	if targets.is_empty():
		return ""
	var now: float = Time.get_ticks_msec() * 0.001
	var members: Array[int] = []
	for pid: int in targets:
		var group_ids: Array = main.world.assembly(pid)
		if group_ids.is_empty():
			if not (pid in members):
				members.append(pid)
		else:
			for gid: Variant in group_ids:
				var gi: int = int(gid)
				if not (gi in members):
					members.append(gi)
	for mid: int in members:
		if _assembly_locks.has(mid):
			var lock: Dictionary = _assembly_locks[mid]
			if now < float(lock.get("until", 0.0)) and int(lock.get("peer", 0)) != actor:
				return "Another goblin is editing that assembly."
	var expiry: float = now + LOCK_SECONDS
	for mid: int in members:
		_assembly_locks[mid] = {"peer": actor, "until": expiry}
	if connected() and not is_guest:
		var broadcast: Dictionary = {}
		for lid: Variant in _assembly_locks:
			var linfo: Dictionary = _assembly_locks[lid]
			if now < float(linfo.get("until", 0.0)):
				broadcast[int(lid)] = int(linfo.get("peer", 0))
		_sync_locks.rpc(broadcast)
	return ""


## Returns the peer ID currently holding a soft edit lock on `part_id`, or 0.
func active_lock_peer(part_id: int) -> int:
	if not _assembly_locks.has(part_id):
		return 0
	var info: Dictionary = _assembly_locks[part_id]
	var now: float = Time.get_ticks_msec() * 0.001
	if now >= float(info.get("until", 0.0)):
		_assembly_locks.erase(part_id)
		return 0
	return int(info.get("peer", 0))


@rpc("authority", "call_remote", "reliable")
func _sync_locks(locks: Dictionary) -> void:
	if not is_guest:
		return
	var expiry: float = Time.get_ticks_msec() * 0.001 + LOCK_SECONDS
	_assembly_locks.clear()
	for lid: Variant in locks:
		_assembly_locks[int(lid)] = {"peer": int(locks[lid]), "until": expiry}


func _command_part_ids(command: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for key: String in ["id", "from", "to", "on"]:
		if command.has(key):
			var v: Variant = command[key]
			if v is int or v is float:
				var iv: int = int(v)
				if iv > 0 and not (iv in out):
					out.append(iv)
	if command.has("ids") and command["ids"] is Array:
		for item: Variant in command["ids"]:
			if item is int or item is float:
				var iv2: int = int(item)
				if iv2 > 0 and not (iv2 in out):
					out.append(iv2)
	return out


func _check_guest_reach(sender: int, command: Dictionary) -> String:
	var cmd_name: String = str(command.get("c", ""))
	if cmd_name in ["mine_vein", "strike_tree", "strike_log", "gather", "rescue_worker"]:
		var p_val: Variant = command.get("p")
		if not (p_val is Vector3):
			return "Missing target position."
		var pt: Vector3 = p_val
		if _peer_pos.has(sender) and (_peer_pos[sender] as Vector3).distance_to(pt) > GUEST_REACH:
			return "Move closer first."
	elif cmd_name in ["fell_tree", "chop_log"]:
		var tidx: int = int(command.get("tree", -1))
		if tidx < 0 or tidx >= 16:
			return "No tree there."
		if _peer_pos.has(sender):
			var gpos: Vector3 = _peer_pos[sender]
			var site_name: String = Geo.site_at(gpos)
			var is_yard_tree: bool = tidx < 4 or tidx == 8
			if is_yard_tree and site_name != "yard":
				return "Move closer to the tree."
			if tidx >= 4 and tidx < 8 and site_name != "quarry":
				return "Move closer to the tree."
	elif cmd_name == "harvest":
		var widx: int = int(command.get("web", -1))
		if widx < 0 or widx >= Geo.WEBS:
			return "No web there."
		if _peer_pos.has(sender):
			var web_pos: Vector3 = Geo.origin("grove") + Vector3(-11.0 + (widx % 6) * 4.4, 0.6, -6.0 - int(widx / 6) * 5.0)
			if (_peer_pos[sender] as Vector3).distance_to(web_pos) > GUEST_REACH:
				return "Move closer to the silk web."
	elif cmd_name == "steer":
		var hid: int = int(command.get("id", 0))
		if _peer_pos.has(sender) and not main.world.part(hid).is_empty() and (_peer_pos[sender] as Vector3).distance_to(main.world.pose(hid).origin) > 6.0:
			return "Get on it first."
	elif bool(main.world.stock().get("gated", false)) and _peer_pos.has(sender):
		var gpos2: Vector3 = _peer_pos[sender]
		if cmd_name in ["dig", "fill", "level", "place", "stamp"] and command.get("p") is Vector3:
			if gpos2.distance_to(command.p) > GUEST_REACH:
				return "Move closer first."
		elif cmd_name == "grade" and command.get("to") is Vector3:
			if gpos2.distance_to(command.to) > GUEST_REACH * 1.5:
				return "Move closer first."
		elif cmd_name == "zoop" and command.get("places") is Array:
			for item: Variant in command.places:
				if item is Dictionary and (item as Dictionary).get("p") is Vector3:
					if gpos2.distance_to((item as Dictionary).p) > GUEST_REACH * 1.5:
						return "Move closer first."
		elif cmd_name in ["collect", "feed"] and command.has("id"):
			var pid: int = int(command.id)
			if not main.world.part(pid).is_empty() and gpos2.distance_to(main.world.pose(pid).origin) > GUEST_REACH:
				return "Move closer first."
	return ""


func _host_campaign_meta() -> Dictionary:
	var meta: Dictionary = {}
	if main != null and "builder" in main and main.builder != null and main.builder.has_method("export_session"):
		meta = main.builder.export_session()
	if main != null and "game_id" in main:
		meta["game_id"] = main.game_id
	return meta


func _record_full(full: Dictionary) -> void:
	_sent_rev = main.world.revision
	_sent_stock_hash = main.world.stock().hash()
	_sent_parts.clear()
	_sent_states.clear()
	var parts_map: Dictionary = full.get("parts", {})
	for k: Variant in parts_map:
		_sent_parts[int(k)] = (parts_map[k] as Dictionary).duplicate(true)
	var st_map: Dictionary = full.get("state", {})
	for k: Variant in st_map:
		_sent_states[int(k)] = (st_map[k] as Dictionary).duplicate(true)
	_sent_extras_hash = _extras_of(full).hash()


func _extras_of(full: Dictionary) -> Dictionary:
	return {
		"loose": full.get("loose", []),
		"jammed": full.get("jammed", []),
		"webs": full.get("webs", {}),
		"scraps": full.get("scraps", {}),
		"rescued": full.get("rescued", {}),
		"workers": full.get("workers", []),
		"trees": full.get("trees", {}),
		"tree_logs": full.get("tree_logs", {}),
		"tree_hits": full.get("tree_hits", {}),
		"kits": full.get("kits", {}),
		"blueprints": full.get("blueprints", {}),
	}


func _flush_reliable_deltas(force_extras := false) -> void:
	if is_guest or not connected() or multiplayer.get_peers().is_empty():
		return
	var patch: Dictionary = {}
	var st_now: Dictionary = main.world.stock()
	var st_hash: int = st_now.hash()
	if st_hash != _sent_stock_hash:
		_sent_stock_hash = st_hash
		patch["stock"] = st_now
	var rev_changed: bool = main.world.revision != _sent_rev
	if rev_changed or force_extras:
		_sent_rev = main.world.revision
		var current_ids: Array = main.world.ids()
		var id_set: Dictionary = {}
		var changed_parts: Dictionary = {}
		var changed_states: Dictionary = {}
		for id_v: Variant in current_ids:
			var id: int = int(id_v)
			id_set[id] = true
			var part_now: Dictionary = main.world.part(id)
			if not _sent_parts.has(id) or _sent_parts[id] != part_now:
				_sent_parts[id] = part_now.duplicate(true)
				changed_parts[str(id)] = part_now.duplicate(true)
				var s_now: Dictionary = main.world.state(id)
				_sent_states[id] = s_now.duplicate(true)
				changed_states[str(id)] = s_now.duplicate(true)
		var removed: Array[int] = []
		for old_id: Variant in _sent_parts.keys():
			var oid: int = int(old_id)
			if not id_set.has(oid):
				removed.append(oid)
				_sent_parts.erase(oid)
				_sent_states.erase(oid)
		if not removed.is_empty():
			patch["removed"] = removed
		if not changed_parts.is_empty():
			patch["parts"] = changed_parts
		if not changed_states.is_empty():
			patch["states"] = changed_states
		var extras_now: Dictionary = _extras_of(main.world.data)
		var ex_hash: int = extras_now.hash()
		if ex_hash != _sent_extras_hash:
			_sent_extras_hash = ex_hash
			patch["extras"] = extras_now
	if not patch.is_empty():
		_delta.rpc(patch)


func _physics_process(delta: float) -> void:
	_ticks += 1
	if _resync_wait > 0.0:
		_resync_wait -= delta
	if not is_guest:
		_share_digs()
	if is_guest or _ticks % 3 != 0 or not connected() or multiplayer.get_peers().is_empty():
		return
	_flush_reliable_deltas(false)
	var motion: Dictionary = {}
	for id: int in main.world.ids():
		var st: Dictionary = main.world.state(id)
		var prev: Dictionary = _sent_states.get(id, {})
		var diff: Dictionary = {}
		for k: Variant in st:
			if not prev.has(k) or prev[k] != st[k]:
				diff[k] = st[k]
		if not diff.is_empty():
			_sent_states[id] = st.duplicate(true)
			motion[id] = diff
			_unsure[id] = true
	if not motion.is_empty():
		_motion.rpc(motion)
	# Motion can get lost on the way. Without this, a guest that misses the last of it would be wrong
	# about a machine for as long as that stands still.
	if _ticks % SURE_EVERY == 0 and not _unsure.is_empty():
		var whole: Dictionary = {}
		for id: int in _unsure:
			if not main.world.part(id).is_empty():
				whole[id] = main.world.state(id)
		_unsure.clear()
		_sure.rpc(whole)


## Guests get the whole land and state once on join. Existing peers keep receiving deltas.
func _welcome(id: int) -> void:
	_share_digs(id)
	_land.rpc_id(id, main.world.pack_land(), main.world.land_checksum())
	var full: Dictionary = main.world.data
	if _sent_rev < 0:
		_record_full(full)
	_welcome_state.rpc_id(id, full, _host_campaign_meta())
	if "time_of_day" in main:
		_time.rpc_id(id, float(main.time_of_day))


func _share_digs(exclude_peer := 0) -> void:
	var digs: Array[PackedByteArray] = main.world.take_digs()
	var peers: PackedInt32Array = multiplayer.get_peers()
	if not connected() or peers.is_empty():
		_epoch = main.world.land_epoch
		return
	var targets: Array[int] = []
	for pid: int in peers:
		if pid != exclude_peer:
			targets.append(pid)
	if _epoch != main.world.land_epoch:
		_epoch = main.world.land_epoch
		var packed: PackedByteArray = main.world.pack_land()
		var sum: String = main.world.land_checksum()
		for pid: int in targets:
			_land.rpc_id(pid, packed, sum)
	elif not digs.is_empty():
		var sum: String = main.world.land_checksum()
		for pid: int in targets:
			_digs.rpc_id(pid, digs, sum)


func _finish_sync_if_ready(host_meta: Dictionary = {}) -> void:
	if _land_ok and _state_ok and not synced:
		synced = true
		welcome_completed.emit(host_meta)


func _handle_land_mismatch() -> void:
	synced = false
	_land_ok = false
	if main != null and "player" in main and main.player != null:
		main.player.frozen = true
	refused.emit("Land out of sync — resyncing from host...")
	if connected() and _resync_wait <= 0.0:
		_resync_wait = 1.0
		_request_land_resync.rpc_id(1)


@rpc("authority", "call_remote", "reliable")
func _land(packed: PackedByteArray, checksum: String) -> void:
	if not main.world.unpack_land(packed) or main.world.land_checksum() != checksum:
		_handle_land_mismatch()
		return
	_land_ok = true
	_finish_sync_if_ready()


@rpc("any_peer", "call_remote", "reliable")
func _request_land_resync() -> void:
	if is_guest:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender > 0:
		_land.rpc_id(sender, main.world.pack_land(), main.world.land_checksum())


@rpc("authority", "call_remote", "reliable")
func _digs(digs: Array[PackedByteArray], checksum: String) -> void:
	if not is_guest:
		return
	for dig: PackedByteArray in digs:
		if not main.world.follow_dig(dig):
			_handle_land_mismatch()
			return
	if checksum != "" and main.world.land_checksum() != checksum:
		_handle_land_mismatch()


@rpc("any_peer", "call_remote", "reliable")
func _command(command: Dictionary) -> void:
	if is_guest:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender <= 0:
		return
	var cmd_v: Variant = command.get("c", "")
	if not (cmd_v is String):
		_refuse.rpc_id(sender, "Unknown command.")
		return
	var cmd_name: String = cmd_v
	var reason: String = ""
	if cmd_name == "load":
		reason = "Only the host can load."
	elif cmd_name in HOST_ONLY:
		reason = "Only the host can do that."
	else:
		reason = _check_guest_reach(sender, command)
		if reason == "":
			reason = main.run(command, sender)
	if reason != "":
		_refuse.rpc_id(sender, reason)
		return
	_share_digs()  # First, so that state never speaks of digs the guest hasn't made.
	_flush_reliable_deltas(true)


@rpc("authority", "call_remote", "reliable")
func _welcome_state(data: Dictionary, host_meta: Dictionary) -> void:
	main.world.data = data
	main.world.revision += 1
	_state_ok = true
	_finish_sync_if_ready(host_meta)


@rpc("authority", "call_remote", "reliable")
func _delta(patch: Dictionary) -> void:
	if not is_guest or not _state_ok or not _land_ok:
		return
	main.world.apply_net_delta(patch)


@rpc("authority", "call_remote", "unreliable_ordered")
func _motion(deltas: Dictionary) -> void:
	if not is_guest or not _state_ok or not _land_ok:
		return
	for id: Variant in deltas:
		var dst: Dictionary = main.world.state(int(id))
		if not dst.is_empty():
			var src: Dictionary = deltas[id]
			for k: Variant in src:
				dst[str(k)] = src[k]


## The same as _motion, sent so that it always arrives.
@rpc("authority", "call_remote", "reliable")
func _sure(states: Dictionary) -> void:
	_motion(states)


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	refused.emit(reason)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _position(at: Vector3, yaw: float, stance: int) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if sender <= 0 or not at.is_finite() or not is_finite(yaw):
		return
	_peer_pos[sender] = at
	peer_moved.emit(sender, at, yaw, stance)


@rpc("any_peer", "call_remote", "reliable")
func _look(worn: Dictionary) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if sender <= 0:
		return
	peer_dressed.emit(sender, GoblinLook.checked(worn))


@rpc("authority", "call_remote", "unreliable_ordered")
func _time(tod: float) -> void:
	if is_guest and "time_of_day" in main:
		main.time_of_day = tod


@rpc("any_peer", "call_local", "reliable")
func _ping(at: Vector3, label_text: String) -> void:
	pinged.emit(at, label_text)
