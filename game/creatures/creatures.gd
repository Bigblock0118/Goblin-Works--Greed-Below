extends Node3D
## Connects what lives in the deep to the game: the host runs den.gd, everyone sees and hears it.
## Its node needs the same name in every player's game, because it has its own messages.

const Geo := preload("res://geo.gd")
const Den := preload("res://creatures/den.gd")
const Depths := preload("res://creatures/depths.gd")
const GrubView := preload("res://creatures/grub_view.gd")
const DangerHud := preload("res://creatures/danger_hud.gd")

const SEND_EVERY := 6  # Physics ticks.
const PRACTICE_SAVE := "user://goblinworks_creatures.json"
## The test burrow, from the middle of the grove: a ramp down, a passage, a room and a far tunnel.
const PRACTICE_START := Vector3(11.5, 0.2, 18.0)
const PRACTICE_ROOM := Vector3(-6.0, -9.0, 1.0)
const GATE := 6.1  # How far along the passage its gate hangs.
const PRACTICE_SPACE := AABB(Vector3(-13.0, -13.0, -10.0), Vector3(24.0, 7.5, 25.0))

var game: Node  # main.gd
var den := Den.new()
var seen: Dictionary = {}  # The last picture from den.gd, here or on the host.

var _ticks := 0
var _view := GrubView.new()
var _hud := DangerHud.new()
var _shake := 0.0


func _ready() -> void:
	den.world = game.world
	seen = den.picture()
	_view.world = game.world
	add_child(_view)
	add_child(_hud)
	game.builder.strike = strike
	game.builder.interact = interact


func bind(world: RefCounted) -> void:
	den.world = world
	den.reset()
	_view.world = world
	seen = den.picture()


func me() -> int:
	return multiplayer.get_unique_id() if game.net.online else 1


# ---------------------------------------------------------------- Commands

## Answers the players' commands that are about creatures. Null if it is about something else.
func handle(command: Dictionary, actor: int) -> Variant:
	match str(command.get("c", "")):
		"swing":
			if command.get("p") is Vector3 and command.get("d") is Vector3:
				return den.swing(actor, command.p, command.d)
			return "Unknown command."
		"revive":
			return den.revive(actor, int(command.who)) if command.get("who") is int else "Unknown command."
		"free_jam":
			return den.free_machine(actor, int(command.id)) if command.get("id") is int else "Unknown command."
	return null


## Called with each command that worked. Digging is heard.
func heard(command: Dictionary) -> void:
	var at: Variant = command.get("to") if command.get("c") == "grade" else command.get("p")
	if command.get("c") in ["dig", "level", "grade", "mine_vein"] and at is Vector3:
		den.hear(at, Den.DIG_LOUD)


## The player's tool comes down. True if it was aimed at a creature, or can't be used at all.
func strike() -> bool:
	if _hearts(me())[1] >= 0.0:
		game.builder.message = "You're down! Wait for a friend, or wake up at camp."
		return true
	var grub: Dictionary = seen.grub
	if grub.is_empty() or grub.mood in ["beaten", "leave"]:
		return false
	var camera: Camera3D = game.player.camera
	var eye := camera.global_position
	var way := -camera.global_basis.z
	if not Den.lands(eye, way, _view.grub_at(), Den.SWING_REACH):
		return false
	# Show it at once, so that a guest's hit doesn't wait for the host.
	_view.flinch()
	_sound("digging")
	game.player.add_kick(-2.0, 0.02)
	_tell(game.send({"c": "swing", "p": eye, "d": way}))
	return true


## E: help a friend up, or free the machine in view. True if there was one.
func interact() -> bool:
	for who: int in seen.hearts:
		if who == me() or seen.hearts[who][1] < 0.0 or not game._avatars.has(who):
			continue
		if game._avatars[who].position.distance_to(game.player.position) <= 2.8:
			_tell(game.send({"c": "revive", "who": who}))
			return true
	var id: int = game.builder.aimed_id
	if id != 0 and game.world.is_jammed(id):
		_tell(game.send({"c": "free_jam", "id": id}))
		return true
	return false


func _tell(problem: String) -> void:
	if problem != "":
		game.builder.message = problem


# ---------------------------------------------------------------- Every tick

func _physics_process(delta: float) -> void:
	_ticks += 1
	if not game.net.is_guest:
		var players := {1: game.player.position}
		if game.net.online:
			players.merge(game.net._peer_pos)
		if not game._menu_active:
			den.step(delta, players)
		seen = den.picture()
		var news := den.events.duplicate()
		den.events.clear()
		var friends: bool = game.net.connected() and not multiplayer.get_peers().is_empty()
		for event: Dictionary in news:
			_show(event)
		if friends and not news.is_empty():
			_news.rpc(news)
		if friends and _ticks % SEND_EVERY == 0:
			_picture.rpc(seen)
	_view.show_grub(seen.grub, delta)
	var hearts := _hearts(me())
	if hearts[1] >= 0.0:
		game.player.knockdown_timer = maxf(game.player.knockdown_timer, 0.2)  # On its knees, it can only crawl.
	var friend_down := false
	for who: int in seen.hearts:
		if who != me() and seen.hearts[who][1] >= 0.0:
			friend_down = true
	var deep: bool = den.zone(game.player.position) != Depths.Zone.SAFE
	_hud.visible = game.builder.hud.visible and not game.builder.hud.is_open()
	_hud.show_danger(hearts, Den.HEARTS, seen, deep, friend_down)
	_shake = maxf(0.0, _shake - delta)
	_rattle_lamps()


func _hearts(who: int) -> Array:
	return seen.hearts.get(who, [Den.HEARTS, -1.0])


@rpc("authority", "call_remote", "unreliable_ordered")
func _picture(picture: Dictionary) -> void:
	if game.net.is_guest:
		seen = picture


@rpc("authority", "call_remote", "reliable")
func _news(news: Array) -> void:
	if game.net.is_guest:
		for event: Dictionary in news:
			_show(event)


func _show(event: Dictionary) -> void:
	var mine: bool = event.who == me()
	var player: CharacterBody3D = game.player
	var near: bool = player.position.distance_to(event.at) < 30.0
	match event.e:
		"dust":
			if near:
				_shake = 1.2
				_view.dust(player.position)
				_sound("wood_creaking", player.position + Vector3.UP * 2.0)
				player.add_kick(0.0, 0.012)
		"warn":
			if near:
				game.builder.message = "Something in the rock heard that. Get ready!"
		"emerge":
			_view.dust(event.at)
			_sound("blocked_machine", event.at)
		"windup":
			_sound("goblin_grunts", event.at)
		"gnaw":
			_sound("crusher", event.at)
		"jam":
			_sound("blocked_machine", event.at)
			if near:
				game.builder.message = "The grub wedged a machine. Its cargo is safe. Press E on it to free it."
		"freed":
			_sound("placing_part", event.at)
			if mine:
				game.builder.message = "Freed! It carries on with the cargo it had."
		"hit":
			if not mine:
				_view.flinch()
				_sound("digging", event.at)
		"crushed", "pounded":
			_view.flinch()
			_view.dust(event.at)
			_sound("crusher" if event.e == "pounded" else "placing_part", event.at)
			if near:
				game.builder.message = "The hammer came down on it!" if event.e == "pounded" else "Flattened! Your trap caught it."
		"won":
			if near:
				game.builder.message = "The grub curls up and burrows off. The deep is quiet for now."
		"leave":
			if near:
				game.builder.message = "The grub gives up and burrows away."
		"bite":
			if mine:
				var away: Vector3 = player.position - event.at
				away.y = 0.0
				player.velocity += away.normalized() * 5.0 + Vector3.UP * 2.0
				player.add_kick(-5.0, 0.05)
				player.knockdown_timer = maxf(player.knockdown_timer, 0.35)
				_sound("goblin_grunts")
		"down":
			if mine:
				game.builder.hud.show_subtitle("You", "Ow ow OW. Just resting my knees!")
		"revived":
			if mine:
				player.knockdown_timer = 0.0
				game.builder.message = "Back on your feet!"
		"camp":
			if mine:
				player.position = _camp()
				player.velocity = Vector3.ZERO
				player.knockdown_timer = 0.0
				game.builder.message = "You wake at camp covered in soot. You still have everything you carried."


## The nearest place on the surface to wake up at.
func _camp() -> Vector3:
	if den.practice.has_volume():
		return Geo.origin("grove") + PRACTICE_START
	var best: Vector3 = Geo.SPAWNS[1]
	for spawn: Vector3 in Geo.SPAWNS:
		if den.zone(spawn) == Depths.Zone.SAFE and spawn.distance_to(game.player.position) < best.distance_to(game.player.position):
			best = spawn
	return best


func _sound(sound: String, at := Vector3.INF) -> void:
	if at == Vector3.INF:
		game.sounds.play_named(sound)
	else:
		game.sounds._play_at(sound, at)


func _rattle_lamps() -> void:
	for id: int in game.view.nodes:
		var body: Node3D = game.view.nodes[id]
		if body.get_meta("part_kind", "") in ["torch", "post_lantern", "work_lamp"]:
			for child in body.get_children():
				if child is MeshInstance3D:
					child.rotation.z = sin(Time.get_ticks_msec() * 0.04 + id) * 0.09 * minf(_shake, 1.0)


# ---------------------------------------------------------------- The test burrow

## Digs a small burrow under the grove that counts as deep, with a machine running in it, so that
## creatures can be tried without the real deep ground. The scored quarry stays free of them.
func build_practice() -> void:
	var o := Geo.origin("grove")
	var w: RefCounted = game.world
	for dig: Dictionary in [
		{"c": "grade", "from": o + Vector3(10, 0, 18), "to": o + Vector3(-7, -9, 18), "size": 1.6},
		{"c": "grade", "from": o + Vector3(-6, -9, 19), "to": o + Vector3(-6, -9, 4), "size": 1.5},
		{"c": "level", "p": o + PRACTICE_ROOM, "size": 4.5},
		{"c": "grade", "from": o + Vector3(-4, -9, 0), "to": o + Vector3(9, -9, -4), "size": 1.3},
	]:
		var problem: String = w.execute(dig)
		if problem != "":
			push_error("Could not dig the test burrow: " + problem)
	var room := o + PRACTICE_ROOM
	w.execute({"c": "place", "k": "wheel", "p": room + Vector3(-2.5, 0.75, -2.0)})
	var wheel: int = w.last_id
	w.execute({"c": "place", "k": "crusher", "p": room + Vector3(-0.5, 0.5, -2.0)})
	var crusher: int = w.last_id
	w.execute({"c": "link", "from": wheel, "to": crusher})
	_practice_traps(w, o)
	w.execute({"c": "place", "k": "post_lantern", "p": room + Vector3(2.6, 0.7, 2.0)})
	w.execute({"c": "place", "k": "post_lantern", "p": room + Vector3(-3.0, 0.7, 2.2)})
	# Ore to feed the crusher, out of the ground's own count so that the iron still adds up.
	var all: Dictionary = w.data
	all.ore -= 12
	all.raw_ore += 12
	w.data = all
	w.forget_history()
	den.reset()
	den.practice = AABB(o + PRACTICE_SPACE.position, PRACTICE_SPACE.size)
	den.pressure = Den.TELLS_AT
	den.focus = room


## Two traps to copy, both from the normal parts. A gate over the way in drops when the grub treads
## on the plate before it. A drop hammer, started with a lever, calls the grub over and hits it.
func _practice_traps(w: RefCounted, o: Vector3) -> void:
	for side: float in [-0.85, 0.85]:
		w.execute({"c": "dig", "p": o + Vector3(-6.0 + side, -6.4, GATE), "size": 0.4})
	var hinge := _put(w, "hinge", o + Vector3(-6, -6.4, GATE), {"yaw": 90})
	var gate := _put(w, "deck", o + Vector3(-6, -6.4, GATE + 1.23), {"yaw": 90, "on": hinge, "len": 2.3, "wid": 1.2})
	_put(w, "beam", o + Vector3(-6, -6.95, GATE - 0.18), {"len": 1.2})  # Stops it upright.
	var plate := _put(w, "trip", o + Vector3(-6.4, -8.9, GATE - 1.0))  # To one side, to walk past.
	_join(w, hinge, gate)
	_join(w, plate, hinge)
	var room := o + PRACTICE_ROOM
	var lever := _put(w, "lever", room + Vector3(1.0, 0.35, -0.4))
	var hammer := _put(w, "cam_hammer", room + Vector3(2.9, 0.75, 0.2))
	var wheel := _put(w, "wheel", room + Vector3(1.8, 0.75, -2.9))
	var clutch := _put(w, "clutch", room + Vector3(2.9, 0.3, -1.6))
	_join(w, wheel, clutch)
	_join(w, clutch, hammer)
	_join(w, lever, clutch)
	w.execute({"c": "toggle", "id": lever})  # Lets the clutch out, so it starts still.


func _put(w: RefCounted, kind: String, at: Vector3, more := {}) -> int:
	var command := {"c": "place", "k": kind, "p": at}
	command.merge(more)
	var problem: String = w.execute(command)
	if problem != "":
		push_error("Could not place a %s in the test burrow: %s" % [kind, problem])
		return 0
	return w.last_id


func _join(w: RefCounted, from: int, to: int) -> void:
	var problem: String = w.execute({"c": "link", "from": from, "to": to})
	if problem != "":
		push_error("Could not join parts in the test burrow: " + problem)
