extends Node
## Co-op: the host owns the world. Guests send commands and receive compact deltas back.
##
## Three kinds of news go to the guests:
## - _delta, reliable: what was built, taken down or paid for.
## - _motion, unreliable: what moves by itself, 20 times a second. Some of these never arrive.
## - _rest, reliable: the last value of whatever stopped changing, so that a lost _motion never matters for long.
## All three carry a serial number, so that a late _motion can't undo newer news.

signal refused(reason: String)
signal peer_moved(id: int, at: Vector3, yaw: float, stance: int)
signal peer_left(id: int)
signal peer_dressed(id: int, look: Dictionary)
signal pinged(at: Vector3, label_text: String)
signal peer_working(id: int, way: String)
signal welcome_completed(host_meta: Dictionary)
signal resynced  # A guest has the host's world back after losing track of it.
signal join_failed(reason: String)

const Geo := preload("res://geo.gd")
const PORT := 24567
const LOCK_SECONDS := 3.0
const GUEST_REACH := 14.0
const REST := 15  # Ticks without a change before a value is sent for certain.
const STATION_REACH := 8.0  # A little more than the guest's own check, because positions arrive late.
const HOST_ONLY := ["save", "load", "reset_test", "unlock_all_kits", "start_campaign", "skip_tutorial", "example", "chop"]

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
var new_world := false  # The host started or loaded another world, so every guest needs all of it.
var _lost_track := false  # A guest that is waiting for the host's world again.
var _resync_wait := 0.0
var _resync_gap := 1.0
var _meta: Variant = null  # The host's campaign notes, until the world they go with is complete.
var _serial := 0  # Of the last news sent, or on a guest, heard.
var _sent_rev := -1
var _sent_stock_hash := 0
var _sent_packs: Dictionary = {}  # Guest's peer id -> the ore they carry
var _sent_parts: Dictionary = {}  # id (int) -> part dict snapshot
var _sent_states: Dictionary = {}  # id (int) -> state dict snapshot
var _sent_crew: Dictionary = {}  # worker id -> dict snapshot
var _unsure: Dictionary = {}  # machine id -> {key: tick}, sent only by _motion since it last changed
var _unsure_crew: Dictionary = {}
var _sent_extras_hash := 0
var _peer_pos: Dictionary = {}  # peer_id -> Vector3
var _assembly_locks: Dictionary = {}  # part_id -> {"peer": int, "until": float}


func host(port := PORT) -> Error:
	if connected() and not is_guest:
		return ERR_ALREADY_IN_USE
	leave()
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
	new_world = false
	_sent_rev = -1
	_epoch = main.world.land_epoch
	_listen({"peer_connected": [_send_look, _welcome], "peer_disconnected": [_on_peer_disconnected]})
	return OK


func join(address: String, port := PORT) -> Error:
	leave()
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
	_serial = 0
	_listen({"peer_connected": [_send_look, _on_host_found], "peer_disconnected": [_on_peer_disconnected], "connection_failed": [_on_join_failed], "server_disconnected": [_on_host_lost]})
	return OK


## Connects these and nothing else, however often somebody hosts, joins and leaves.
func _listen(wanted: Dictionary) -> void:
	for event: String in ["peer_connected", "peer_disconnected", "connection_failed", "server_disconnected"]:
		for call: Callable in [_send_look, _welcome, _on_host_found, _on_peer_disconnected, _on_join_failed, _on_host_lost]:
			if multiplayer.is_connected(event, call):
				multiplayer.disconnect(event, call)
		for call: Callable in wanted.get(event, []):
			multiplayer.connect(event, call)


func _on_host_found(id: int) -> void:
	if id == 1:
		_be_patient(id)


func _on_join_failed() -> void:
	join_failed.emit("Could not connect to host.")
	refused.emit("Could not connect to host.")


func _on_host_lost() -> void:
	synced = false
	refused.emit("Lost the host.")


func _on_peer_disconnected(id: int) -> void:
	_peer_pos.erase(id)
	if not is_guest:
		main.world.drop_pack(id)
	for pid: Variant in _assembly_locks.keys():
		var info: Dictionary = _assembly_locks[pid]
		if int(info.get("peer", 0)) == id:
			_assembly_locks.erase(pid)
	peer_left.emit(id)


func connected() -> bool:
	return online and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## A guest keeps looking at the host's world, but can't change it, until they join again or start their own.
func leave() -> void:
	if online:
		var others := multiplayer.get_peers()
		_listen({})
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		online = false
		for id in others:
			_on_peer_disconnected(id)
	_lost_track = false
	_resync_wait = 0.0
	_resync_gap = 1.0
	_meta = null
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


## How the crew are feeling. Small, and seldom.
func send_crew(feelings: Dictionary) -> void:
	if not is_guest and connected():
		_crew.rpc(feelings)


func send_ping(at: Vector3, label_text: String) -> void:
	if connected():
		_ping.rpc(at, label_text)
	else:
		pinged.emit(at, label_text)


## This player is at a bench, making something. It is only shown, so a lost one does no harm.
func send_work(way: String) -> void:
	if connected():
		_work.rpc(way)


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
	if cmd_name in ["save", "load", "power", "reset_test", "morning", "undo", "redo", "unlock", "unlock_kit", "unlock_all_kits", "start_campaign", "skip_tutorial", "gather", "craft", "use_torch", "ring_bell", "rescue_worker", "assign_worker", "deliver_motherlode"]:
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
	_sent_packs = main.world.packs()
	_sent_parts.clear()
	_sent_states.clear()
	_sent_crew.clear()
	_unsure.clear()
	_unsure_crew.clear()
	var parts_map: Dictionary = full.get("parts", {})
	for k: Variant in parts_map:
		_sent_parts[int(k)] = (parts_map[k] as Dictionary).duplicate(true)
	var st_map: Dictionary = full.get("state", {})
	for k: Variant in st_map:
		_sent_states[int(k)] = (st_map[k] as Dictionary).duplicate(true)
	for worker: Dictionary in full.get("workers", []):
		_sent_crew[int(worker.id)] = worker.duplicate(true)
	_sent_extras_hash = _extras_of(full).hash()


func _extras_of(full: Dictionary) -> Dictionary:
	return {
		"loose": full.get("loose", []),
		"jammed": full.get("jammed", []),
		"webs": full.get("webs", {}),
		"scraps": full.get("scraps", {}),
		"rescued": full.get("rescued", {}),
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
	var packs: Dictionary = main.world.packs()
	if packs != _sent_packs:
		_sent_packs = packs
		patch["packs"] = packs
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
				_unsure.erase(id)
				changed_states[str(id)] = s_now.duplicate(true)
		var removed: Array[int] = []
		for old_id: Variant in _sent_parts.keys():
			var oid: int = int(old_id)
			if not id_set.has(oid):
				removed.append(oid)
				_sent_parts.erase(oid)
				_sent_states.erase(oid)
				_unsure.erase(oid)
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
	# Who is in the crew. What they do is in _motion.
	var crew: Array = main.world.workers_list()
	if crew.size() != _sent_crew.size() or not crew.all(func(worker: Dictionary) -> bool: return _sent_crew.has(int(worker.id))):
		_sent_crew.clear()
		_unsure_crew.clear()
		for worker: Dictionary in crew:
			_sent_crew[int(worker.id)] = worker.duplicate(true)
		patch["extras"] = patch.get("extras", {})
		patch.extras["workers"] = crew
	if not patch.is_empty():
		_delta.rpc(_next(), patch)


func _next() -> int:
	_serial += 1
	return _serial


func _physics_process(delta: float) -> void:
	_ticks += 1
	_resync_wait = maxf(0.0, _resync_wait - delta)
	if is_guest:
		if _lost_track and _resync_wait <= 0.0 and connected():
			_resync_wait = _resync_gap
			_resync_gap = minf(_resync_gap * 2.0, 8.0)
			_request_resync.rpc_id(1)
		return
	if new_world:
		new_world = false
		_send_new_world()
	_share_digs()
	if _ticks % 3 != 0 or not connected() or multiplayer.get_peers().is_empty():
		return
	_flush_reliable_deltas(false)
	var motion: Dictionary = {}
	for id: int in main.world.ids():
		_note_changes(id, main.world.state(id), _sent_states, _unsure, motion)
	var crew: Dictionary = {}
	if _ticks % 6 == 0:
		for worker: Dictionary in main.world.workers_list():
			_note_changes(int(worker.id), worker, _sent_crew, _unsure_crew, crew)
	if not motion.is_empty() or not crew.is_empty():
		_motion.rpc(_next(), motion, crew)
	var rested := _take_rested(_unsure, _sent_states)
	var rested_crew := _take_rested(_unsure_crew, _sent_crew)
	if not rested.is_empty() or not rested_crew.is_empty():
		_rest.rpc(_next(), rested, rested_crew)


## Puts what changed since it was last sent in `out`, and remembers that it may get lost.
func _note_changes(id: int, now: Dictionary, sent: Dictionary, unsure: Dictionary, out: Dictionary) -> void:
	var before: Dictionary = sent.get(id, {})
	var diff: Dictionary = {}
	for k: Variant in now:
		if not before.has(k) or before[k] != now[k]:
			diff[k] = now[k]
	if diff.is_empty():
		return
	sent[id] = now.duplicate(true)
	out[id] = diff
	var ticks: Dictionary = unsure.get_or_add(id, {})
	for k: Variant in diff:
		ticks[k] = _ticks


## Every value that changed a little while ago and not since.
func _take_rested(unsure: Dictionary, sent: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: int in unsure.keys():
		var ticks: Dictionary = unsure[id]
		var still: Dictionary = {}
		for k: Variant in ticks.keys():
			if _ticks - int(ticks[k]) >= REST:
				still[k] = sent[id][k]
				ticks.erase(k)
		if not still.is_empty():
			out[id] = still
		if ticks.is_empty():
			unsure.erase(id)
	return out


## Guests get the whole land and state once on join. Existing peers keep receiving deltas.
func _welcome(id: int) -> void:
	_be_patient(id)
	_share_digs(id)
	var full: Dictionary = main.world.data
	if _sent_rev < 0 or multiplayer.get_peers().size() <= 1:
		_record_full(full)
	_send_everything(id, full, _host_campaign_meta())
	if "time_of_day" in main:
		_time.rpc_id(id, float(main.time_of_day))


## ENet's own settings suit a good connection. By default it drops more and more unreliable packets, even
## good ones, whenever replies slow down, and it gives a player up after as little as 5 seconds.
func _be_patient(id: int) -> void:
	var line := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
	line.throttle_configure(5000, 32, 0)
	line.set_timeout(32, 15000, 30000)


func _send_everything(id: int, full: Dictionary, meta: Variant) -> void:
	_land.rpc_id(id, main.world.pack_land(), main.world.land_checksum())
	full = full.duplicate()  # The world keeps the one it was given.
	full.packs = main.world.packs()
	_everything.rpc_id(id, _next(), full, meta)


## The guests come along when the host starts or loads another world.
func _send_new_world() -> void:
	main.world.take_digs()
	_epoch = main.world.land_epoch
	if not connected() or multiplayer.get_peers().is_empty():
		return
	_assembly_locks.clear()
	var full: Dictionary = main.world.data
	_record_full(full)
	for id in multiplayer.get_peers():
		_send_everything(id, full, _host_campaign_meta())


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


func _finish_sync_if_ready() -> void:
	if not _land_ok or not _state_ok:
		return
	_lost_track = false
	_resync_wait = minf(_resync_wait, 0.5)
	var was := synced
	synced = true
	if _meta != null:
		var meta: Dictionary = _meta
		_meta = null
		welcome_completed.emit(meta)
	elif not was:
		_resync_gap = 1.0
		resynced.emit()


## Everything is asked for again, because news about the factory is skipped while the land is wrong.
func _handle_land_mismatch() -> void:
	synced = false
	_land_ok = false
	_state_ok = false
	if main != null and "player" in main and main.player != null:
		main.player.frozen = true
	if not _lost_track:
		refused.emit("Land out of sync — resyncing from host...")
	_lost_track = true  # _physics_process asks, and asks again if no good answer comes.


@rpc("authority", "call_remote", "reliable")
func _land(packed: PackedByteArray, checksum: String) -> void:
	if not is_guest:
		return
	if not main.world.unpack_land(packed) or main.world.land_checksum() != checksum:
		_handle_land_mismatch()
		return
	_land_ok = true


@rpc("any_peer", "call_remote", "reliable")
func _request_resync() -> void:
	if is_guest:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender > 0:
		_share_digs()  # So that the land doesn't hold digs that are still to be sent.
		_send_everything(sender, main.world.data, null)


@rpc("authority", "call_remote", "reliable")
func _digs(digs: Array[PackedByteArray], checksum: String) -> void:
	if not is_guest or not _land_ok:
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
		if cmd_name == "craft":
			_place_crafter(sender, command)
		if reason == "":
			reason = main.run(command, sender)
	if reason != "":
		_refuse.rpc_id(sender, reason)
		return
	_share_digs()  # First, so that state never speaks of digs the guest hasn't made.
	_flush_reliable_deltas(true)


## Where a guest crafts, and what stands there, is for the host to say.
func _place_crafter(sender: int, command: Dictionary) -> void:
	var near: Array[bool] = [false, false]
	command.erase("p")
	if _peer_pos.has(sender):
		command.p = _peer_pos[sender]
		near = main.stations_near(_peer_pos[sender], STATION_REACH)
	command.workbench = near[0]
	command.anvil = near[1]


## The whole state, always right after the land it goes with. `meta` is null if the guest only lost track.
@rpc("authority", "call_remote", "reliable")
func _everything(serial: int, data: Dictionary, meta: Variant) -> void:
	if not is_guest:
		return
	_serial = maxi(_serial, serial)
	if meta != null:
		_meta = meta
	main.world.data = data
	main.world.set_packs(data.get("packs", {}))
	main.world.revision += 1
	_state_ok = _land_ok
	_finish_sync_if_ready()


@rpc("authority", "call_remote", "reliable")
func _delta(serial: int, patch: Dictionary) -> void:
	if not is_guest or not _state_ok or not _land_ok:
		return
	_serial = maxi(_serial, serial)
	var packs: Dictionary = patch.get("packs", main.world.packs())
	main.world.apply_net_delta(patch)
	main.world.set_packs(packs)


@rpc("authority", "call_remote", "unreliable_ordered")
func _motion(serial: int, machines: Dictionary, crew: Dictionary) -> void:
	if not is_guest or not _state_ok or not _land_ok or serial <= _serial:
		return
	_serial = serial
	main.world.apply_net_motion(machines, crew)


@rpc("authority", "call_remote", "reliable")
func _rest(serial: int, machines: Dictionary, crew: Dictionary) -> void:
	if not is_guest or not _state_ok or not _land_ok:
		return
	_serial = maxi(_serial, serial)
	main.world.apply_net_motion(machines, crew)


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


@rpc("authority", "call_remote", "reliable")
func _crew(feelings: Dictionary) -> void:
	if is_guest and "view" in main:
		main.view.crew.feelings.restore(feelings)


@rpc("any_peer", "call_remote", "unreliable")
func _work(way: String) -> void:
	peer_working.emit(multiplayer.get_remote_sender_id(), way)


@rpc("any_peer", "call_local", "reliable")
func _ping(at: Vector3, label_text: String) -> void:
	pinged.emit(at, label_text)
