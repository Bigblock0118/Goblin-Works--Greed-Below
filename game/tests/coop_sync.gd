extends RefCounted
## Do a host and a guest stay in step when packets are lost or late, when the land goes wrong, and when
## somebody starts another world?

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Examples := preload("res://examples.gd")
const GoblinSaves := preload("res://goblin_saves.gd")
const LossyLink := preload("res://tests/lossy_link.gd")
const SAVE := "user://test_coop_sync.json"
const LOOK := "user://test_coop_sync_goblin.json"
const HOST_PORT := 24621
const LINK_PORT := 24622

static var _link: LossyLink


static func run_all(suite: SceneTree) -> void:
	print("-- Co-op on a bad connection")
	await _a_stop_is_never_missed(suite)
	await _crew_keeps_up(suite)
	await _land_recovery_brings_everything(suite)
	await _stations_are_checked_by_the_host(suite)
	await _everyone_carries_their_own(suite)
	await _changing_worlds(suite)
	await _bad_connection(suite)
	for path: String in [SAVE, SAVE + ".bak", LOOK, LOOK.get_basename() + "_coop.json", LOOK.get_basename() + "_before_saves.json"]:
		DirAccess.remove_absolute(path)


## A drawbridge arrives while nothing gets through. Nobody touches anything afterwards.
static func _a_stop_is_never_missed(suite: SceneTree) -> void:
	var pair := await _start(suite, true)
	var host: Node3D = pair[0]
	var guest: Node3D = pair[1]
	var bridge := Examples.drawbridge(host.world)
	await _until(suite, func() -> bool: return guest.world.ids().size() == host.world.ids().size())
	var gap := func() -> float: return absf(_progress(host.world, bridge.hinge) - _progress(guest.world, bridge.hinge))
	var began := _progress(host.world, bridge.hinge)
	host.send({"c": "toggle", "id": bridge.hinge})
	await _until(suite, func() -> bool: return absf(_progress(host.world, bridge.hinge) - began) > 0.5)
	_link.lost = 1.0
	await _until(suite, func() -> bool: return absf(_progress(host.world, bridge.hinge) - began) >= 1.0)
	await suite.frames(6)
	var behind: float = gap.call()
	_link.lost = 0.0
	await _until(suite, func() -> bool: return gap.call() == 0.0)
	suite.check(behind > 0.01 and gap.call() == 0.0, "a guest who missed a bridge stopping still sees it where it stopped (was %.3f behind, now %.3f)" % [behind, gap.call()])
	suite.check(host.world.pose(bridge.deck).origin.distance_to(guest.world.pose(bridge.deck).origin) < 0.001, "and its deck is where the host's is")
	suite.check(_states(host.world) == _states(guest.world) and suite.snapshot(host.world) == suite.snapshot(guest.world), "and both call every machine the same: idle, powered, stalled or blocked %s %s" % [_states(host.world), _states(guest.world)])
	# A beam in the way jams it, which only shows in its state.
	host.run({"c": "toggle", "id": bridge.hinge})
	await _until(suite, func() -> bool: return _progress(host.world, bridge.hinge) == began)
	host.run({"c": "place", "k": "beam", "p": Vector3(-1.5, 4.5, -8), "yaw": 90})
	host.run({"c": "toggle", "id": bridge.hinge})
	await _until(suite, func() -> bool: return host.world.machine_state(bridge.hinge) == "Blocked")
	await _until(suite, func() -> bool: return guest.world.machine_state(bridge.hinge) == "Blocked", 2.0)
	suite.check(host.world.machine_state(bridge.hinge) == "Blocked" and guest.world.machine_state(bridge.hinge) == "Blocked", "a guest is told that a machine is blocked (host %s, guest %s)" % [host.world.machine_state(bridge.hinge), guest.world.machine_state(bridge.hinge)])
	_end(suite, pair)


## A worker walks to its post. No commands are sent, so nothing else carries the news.
static func _crew_keeps_up(suite: SceneTree) -> void:
	var pair := await _start(suite, false)
	var host: Node3D = pair[0]
	var guest: Node3D = pair[1]
	var o := Geo.origin("yard")
	host.run({"c": "place", "k": "crusher", "p": o + Vector3(5, 0.5, 4)})
	var crusher: int = host.world.last_id
	host.run({"c": "rescue_worker", "id": 0, "p": o + Vector3(-4, 0, 4)})
	var worker: int = host.world.workers_list()[0].id
	host.run({"c": "assign_worker", "worker": worker, "role": 1, "src": 0, "dst": crusher})
	await _until(suite, func() -> bool: return guest.world.workers_list().size() == 1)
	var from := _crew_at(host.world)
	var worst := 0.0
	for i in 60 * 12:
		await suite.frames(1)
		worst = maxf(worst, _crew_at(host.world).distance_to(_crew_at(guest.world)))
	suite.check(_crew_at(host.world).distance_to(from) > 3.0 and worst < 1.0, "a guest sees a worker walk to its post (never more than %.2f m behind)" % worst)
	await _until(suite, func() -> bool: return host.world.workers_list()[0].status == guest.world.workers_list()[0].status)
	suite.check(host.world.workers_list()[0].status == "cranking" and guest.world.workers_list()[0].status == "cranking", "and what it is doing there")
	suite.check(host.world.data.workers == host.world.workers_list(), "a save, or a guest who joins later, gets it where it is now")
	host.view.crew.feelings.warm("clank", "splinter", -0.9)
	await _until(suite, func() -> bool: return guest.view.crew.feelings.bond("clank", "splinter") < -0.5)
	suite.check(guest.view.crew.feelings.bond("clank", "splinter") < -0.5, "a guest is told who has fallen out")
	# A thief empties a chest, then drops it all.
	host.run({"c": "place", "k": "chest", "p": o + Vector3(8, 0.5, 4)})
	var chest: int = host.world.last_id
	var all: Dictionary = host.world.data
	all.state[str(chest)].merge({"in": 6, "cargo": 2}, true)
	all.drawn += 12
	host.world.data = all
	await _until(suite, func() -> bool: return guest.world.tempting(chest).y == 6)
	host.creatures.set_physics_process(false)  # With no thief about, it would bring them straight back.
	suite.check(host.world.swipe(chest, 4), "a creature takes from a chest")
	await _until(suite, func() -> bool: return guest.world.tempting(chest).y == 2 and guest.world.loot().y == 4)
	suite.check(guest.world.tempting(chest).y == 2 and guest.world.loot() == Vector2i(2, 4) and guest.world.iron_total() == host.world.iron_total(), "and a guest sees what is missing (%s left, %s gone, iron %d and %d)" % [guest.world.tempting(chest), guest.world.loot(), guest.world.iron_total(), host.world.iron_total()])
	host.world.return_loot(1)
	await _until(suite, func() -> bool: return guest.world.stock().iron == host.world.stock().iron and guest.world.loot().y == 0)
	suite.check(guest.world.stock().iron == host.world.stock().iron and guest.world.loot().y == 0, "and gets it back")
	_end(suite, pair)


static func _land_recovery_brings_everything(suite: SceneTree) -> void:
	var pair := await _start(suite, false)
	var host: Node3D = pair[0]
	var guest: Node3D = pair[1]
	var o := Geo.origin("quarry")
	var told: Array[String] = []
	guest.net.refused.connect(func(reason: String) -> void: told.append(reason))
	guest.builder.found_logs.assign([2])
	var tools: Array = guest.builder.unlocked_tools.duplicate()
	tools.pop_back()
	guest.builder.unlocked_tools.assign(tools)
	for round in 2:
		# Ground that only the guest has dug, so that the host's next dig doesn't fit.
		guest.world.execute({"c": "dig", "p": o + Vector3(-9, 1, -10.0 + round), "size": 1.25})
		host.run({"c": "dig", "p": o + Vector3(-12, 1, 2.3 + round), "size": 1.25})
		await _until(suite, func() -> bool: return not guest.net.synced, 3.0)
		# The factory changes while the guest is waiting for the land.
		host.run({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3 + 4 * round)})
		var ready := await _until(suite, func() -> bool: return guest.net.synced)
		suite.check(ready and told.size() > round, "the guest notices that its land is wrong and gets it again (%d)" % (round + 1))
	await suite.frames(30)
	suite.check(host.world.land_checksum() == guest.world.land_checksum(), "with the same land as the host")
	suite.check(suite.snapshot(host.world) == suite.snapshot(guest.world) and guest.world.ids().size() == 2, "and everything that was built meanwhile (%d parts, %d)" % [host.world.ids().size(), guest.world.ids().size()])
	suite.check(not guest.player.frozen and guest.builder.found_logs == [2] and guest.builder.unlocked_tools == tools, "and goes on with the tools and notes it had")
	_end(suite, pair)


static func _stations_are_checked_by_the_host(suite: SceneTree) -> void:
	var pair := await _start(suite, false)
	var host: Node3D = pair[0]
	var guest: Node3D = pair[1]
	var o := Geo.origin("yard")
	host.world.execute({"c": "start_campaign"})
	var stock: Dictionary = host.world.data
	for key: String in ["sticks", "flint", "fiber", "rope", "pitch", "canvas", "iron"]:
		stock[key] = 20
	host.world.stock()
	for actor: Node3D in [host, guest]:
		actor.player.set_physics_process(false)
	guest.player.position = o + Vector3(-5.0, 0.1, 6.0)
	await suite.frames(30)
	var craft := {"c": "craft", "recipe": "candle_cap", "workbench": true, "anvil": true, "p": o + Vector3(19.6, 0.5, -12.8)}
	guest.send(craft)
	await suite.frames(30)
	suite.check(int(host.world.stock().candle_cap_tier) == 0, "the host refuses a guest who only claims to be at a workbench")
	guest.player.position = o + Vector3(17.5, 0.1, -12.8)
	await suite.frames(30)
	craft.erase("workbench")
	craft.erase("anvil")
	guest.send(craft)
	await suite.frames(30)
	suite.check(int(host.world.stock().candle_cap_tier) == 1, "and lets one who is there make it")
	_end(suite, pair)


## Two goblins mine by the same vein in a campaign, and then one of them goes home.
static func _everyone_carries_their_own(suite: SceneTree) -> void:
	var pair := await _start(suite, false)
	var host: Node3D = pair[0]
	var guest: Node3D = pair[1]
	var vein := Geo.origin("yard") + Vector3(19.6, 0.5, -9.5)
	host.world.execute({"c": "start_campaign"})
	guest.player.position = vein + Vector3(0, 0, 2)
	await suite.frames(30)
	var told: Array[String] = []
	guest.net.refused.connect(func(reason: String) -> void: told.append(reason))
	host.send({"c": "mine_vein", "p": vein})
	for i in World.ARMFUL + 1:
		guest.send({"c": "mine_vein", "p": vein})
	await _until(suite, func() -> bool: return guest.world.my_ore() == World.ARMFUL and not told.is_empty())
	await suite.frames(5)
	suite.check(guest.world.my_ore() == World.ARMFUL and told.size() == 1 and told[0].contains("arms are full"), "a guest carries %d ore and is told why no more fits (%d, %s)" % [World.ARMFUL, guest.world.my_ore(), told])
	suite.check(host.world.my_ore() == 1 and not host.player.encumbered and not guest.player.encumbered, "the host's arms are their own, and nobody is slowed by what a friend carries (%d)" % host.world.my_ore())
	# Any other news from the host must not mix them up.
	host.run({"c": "dig", "p": Geo.origin("quarry") + Vector3(-12, 1, 2.3), "size": 1.25})
	guest.send({"c": "undo"})
	await _until(suite, func() -> bool: return guest.world.my_ore() == World.ARMFUL - 1)
	suite.check(guest.world.my_ore() == World.ARMFUL - 1 and host.world.my_ore() == 1, "and a guest's undo puts back only their own (%d, %d)" % [guest.world.my_ore(), host.world.my_ore()])
	guest.net.leave()
	await _until(suite, func() -> bool: return host.world.my_ore() == World.ARMFUL)
	suite.check(host.world.my_ore() == World.ARMFUL and host.world.iron_total() == World.ORE, "a guest who leaves hands theirs to the host (%d)" % host.world.my_ore())
	_end(suite, pair)


static func _changing_worlds(suite: SceneTree) -> void:
	var pair := await _start(suite, false)
	var host: Node3D = pair[0]
	var guest: Node3D = pair[1]
	host.run({"c": "dig", "p": Geo.origin("quarry") + Vector3(-12, 1, 2.3), "size": 1.25})
	host.run({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3)})
	await _until(suite, func() -> bool: return guest.world.ids().size() == 1)
	var listeners: int = guest.multiplayer.peer_connected.get_connections().size()
	# The host starts afresh, and the guest comes along.
	host.start_sandbox_game()
	host.world.save_path = SAVE
	await _until(suite, func() -> bool: return suite.snapshot(host.world) == suite.snapshot(guest.world) and host.world.land_checksum() == guest.world.land_checksum())
	suite.check(guest.net.connected() and suite.snapshot(host.world) == suite.snapshot(guest.world) and host.world.land_checksum() == guest.world.land_checksum(), "when the host starts another world, the guest is in it too")
	host.run({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3)})
	await suite.frames(30)
	suite.check(guest.world.ids().size() == 1, "and sees what is built there")
	# The guest starts its own, which means leaving.
	var guest_id: int = guest.multiplayer.get_unique_id()
	guest.start_sandbox_game()
	guest.world.save_path = SAVE
	host.run({"c": "place", "k": "deck", "p": Vector3(0, 0.075, 1)})
	await _until(suite, func() -> bool: return not (guest_id in host.multiplayer.get_peers()))
	suite.check(not guest.net.connected() and not (guest_id in host.multiplayer.get_peers()) and guest.world.ids().is_empty(), "a guest who starts their own world leaves the host's, and nothing from it follows")
	suite.check(guest.send({"c": "place", "k": "deck", "p": Vector3(0, 0.075, -3)}) == "" and guest.world.ids().size() == 1, "and can play on alone")
	guest.world.save_game()
	suite.check(host.world.ids().size() == 2, "without touching the host's")
	# And back again.
	suite.check(guest.net.join("127.0.0.1", HOST_PORT) == OK, "they can join again")
	await _until(suite, func() -> bool: return guest.net.synced and guest.world.ids().size() == 2)
	suite.check(guest.world.ids().size() == 2 and guest.multiplayer.peer_connected.get_connections().size() == listeners, "and are back in the host's world")
	guest._load_slot(SAVE)
	await suite.frames(30)
	suite.check(not guest.net.connected() and not guest.net.is_guest and guest.world.ids().size() == 1, "loading a save of their own leaves it as well")
	_end(suite, pair)


## A working factory and its crew, with a tenth of all packets lost and the rest late and out of order.
static func _bad_connection(suite: SceneTree) -> void:
	var pair := await _start(suite, true)
	var host: Node3D = pair[0]
	var guest: Node3D = pair[1]
	var lift := Examples.lift(host.world)
	host.run({"c": "rescue_worker", "id": 0, "p": Geo.origin("quarry") + Vector3(0, 0, 4)})
	var line: ENetPacketPeer = (host.multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(guest.multiplayer.get_unique_id())
	var throttle := INF
	_link.lost = 0.1
	_link.delay = 0.03
	_link.jitter = 0.06
	host.send({"c": "toggle", "id": lift.winch})
	for i in 12:
		host.run({"c": "place", "k": "deck", "p": Vector3(-6 + 3 * (i % 4), 0.075, -12 + 3 * (i / 4))})
		guest.send({"c": "dig", "p": Geo.origin("quarry") + Vector3(-12, 1, 2.3 + 0.5 * i), "size": 1.25})
		for frame in 60:
			await suite.frames(1)
			throttle = minf(throttle, line.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE))
	host.set_physics_process(false)
	var same := await _until(suite, func() -> bool: return guest.net.synced and suite.snapshot(host.world) == suite.snapshot(guest.world) and host.world.land_checksum() == guest.world.land_checksum(), 30.0)
	suite.check(guest.multiplayer.get_unique_id() in host.multiplayer.get_peers(), "a bad connection doesn't cut a guest off")
	suite.check(throttle == ENetPacketPeer.PACKET_THROTTLE_SCALE, "a slow connection doesn't make the host throw updates away (%d of %d kept)" % [throttle, ENetPacketPeer.PACKET_THROTTLE_SCALE])
	suite.check(same, "with 1 in 10 packets lost and the rest late, both still end up with the same land, machines and crew%s" % ("" if same else _differences(host, guest)))
	suite.check(host.world.iron_total() == World.ORE, "and no iron was lost")
	_end(suite, pair)


# ---------------------------------------------------------------- Helpers

## A host and a guest. `bad` puts the link between them.
static func _start(suite: SceneTree, bad: bool) -> Array[Node3D]:
	var pair: Array[Node3D] = []
	for title: String in ["SyncHost", "SyncGuest"]:
		var holder := Node.new()
		holder.name = title
		suite.root.add_child(holder)
		suite.set_multiplayer(SceneMultiplayer.new(), holder.get_path())
		var game: Node3D = load("res://main.tscn").instantiate()
		game.world.save_path = SAVE
		game.look_path = LOOK
		holder.add_child(game)
		pair.append(game)
	_link = LossyLink.new()
	suite.root.add_child(_link)
	GoblinSaves.keep_coop_look(pair[0].game_id, GoblinLook.plain(), LOOK)  # So the guest is not asked to make one.
	var opened: Error = _link.open(LINK_PORT, HOST_PORT) if bad else OK
	var hosting: Error = pair[0].net.host(HOST_PORT)
	var joining: Error = pair[1].net.join("127.0.0.1", LINK_PORT if bad else HOST_PORT)
	var ready := await _until(suite, func() -> bool: return pair[1].net.connected() and pair[1].net.synced)
	suite.check(opened == OK and hosting == OK and joining == OK and ready, "a guest joins")
	return pair


static func _end(suite: SceneTree, pair: Array[Node3D]) -> void:
	pair[1].net.leave()
	pair[0].net.leave()
	for game in pair:
		var holder: Node = game.get_parent()
		suite.root.remove_child(holder)
		holder.free()
	_link.close()
	_link.queue_free()


## Waits for something by the clock on the wall, because the network runs on that and not on game time.
static func _until(suite: SceneTree, what: Callable, seconds := 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await suite.frames(1)
	return what.call()


static func _progress(w: World, id: int) -> float:
	return w.state(id).get("prog", 0.0)


static func _crew_at(w: World) -> Vector3:
	var at: Array = w.workers_list()[0].pos
	return Vector3(at[0], at[1], at[2])


## What to look at when two games should be the same and aren't.
static func _differences(host: Node3D, guest: Node3D) -> String:
	var out := " (connected %s, synced %s, land %s" % [guest.net.connected(), guest.net.synced, host.world.land_checksum() == guest.world.land_checksum()]
	var mine: Dictionary = host.world.data
	var theirs: Dictionary = guest.world.data
	for key: String in mine:
		if JSON.stringify(mine[key], "", true, true) == JSON.stringify(theirs.get(key), "", true, true):
			continue
		if not mine[key] is Dictionary or key not in ["parts", "state"]:
			out += ", %s %s not %s" % [key, theirs.get(key), mine[key]]
			continue
		for id: String in mine[key]:
			if JSON.stringify(mine[key][id], "", true, true) != JSON.stringify(theirs[key].get(id), "", true, true):
				out += ", %s %s %s not %s" % [key, id, theirs[key].get(id), mine[key][id]]
	return out + ")"


static func _states(w: World) -> Array:
	return w.ids().map(func(id: int) -> String: return w.machine_state(id))
