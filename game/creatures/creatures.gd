extends Node3D
## Connects what lives in the deep to the game: the host runs den.gd, everyone sees and hears it.
## Its node needs the same name in every player's game, because it has its own messages.

const Geo := preload("res://geo.gd")
const Den := preload("res://creatures/den.gd")
const Depths := preload("res://creatures/depths.gd")
const GrubView := preload("res://creatures/grub_view.gd")
const LegsView := preload("res://creatures/legs_view.gd")
const MarksView := preload("res://creatures/marks_view.gd")
const Arms := preload("res://creatures/arms.gd")
const ArmsModels := preload("res://creatures/arms_models.gd")
const ArmsView := preload("res://creatures/arms_view.gd")
const DangerHud := preload("res://creatures/danger_hud.gd")

const SEND_EVERY := 6  # Physics ticks.
const PRACTICE_SAVE := "user://goblinworks_creatures.json"
## The test burrow, from the middle of the grove: a ramp down, a passage, a room and a far tunnel.
const PRACTICE_START := Vector3(11.5, 0.2, 18.0)
const PRACTICE_ROOM := Vector3(-6.0, -9.0, 1.0)
const GATE := 6.1  # How far along the passage its gate hangs.
const PRACTICE_SPACE := AABB(Vector3(-13.0, -13.0, -10.0), Vector3(24.0, 7.5, 25.0))

## What each kind sounds like: before it strikes, at a machine, and hurt.
const CRIES := {
	"grub": ["grub_chitter", "grub_gnaw", "grub_squeal"],
	"stalker": ["stalker_hiss", "stalker_silk", "stalker_shriek"],
	"delver": ["delver_snort", "grub_gnaw", "delver_grunt"],
	"swagback": ["delver_grunt", "grub_gnaw", "grub_squeal"],
}
## Small ones sound higher.
const VOICE := {"swagback": 1.45}
const WARNINGS := {
	"stalker": "A Silk-Stalker! It's blind, and follows you by ear: stand still and it loses you. It hates steam and work-lamps.",
	"delver": "An Ironback Delver! Step aside when it charges, so that it hits the wall. Plain oak won't stop it, iron straps (I) will.",
	"swagback": "A Swagback! It doesn't bite, it steals. Stand by your goods, or chase it down and hit it.",
}

var game: Node  # main.gd
var den := Den.new()
var seen: Dictionary = {}  # The last picture from den.gd, here or on the host.

var _ticks := 0
var _views: Dictionary = {}  # Creature id -> what draws it
var _effects := ArmsView.new()
var _marks := MarksView.new()
var _wait := 0.0  # Seconds until this player's weapon is ready again.
var _lid: MeshInstance3D  # On the left arm, with the skillet.
var _lid_up := false
var _lid_told := 0.0
var _hud := DangerHud.new()
var _shake := 0.0
var _creak_at := 0  # When the stalker may next be heard following, in milliseconds.


func _ready() -> void:
	den.world = game.world
	seen = den.picture()
	_effects.world = game.world
	add_child(_effects)
	add_child(_marks)
	add_child(_hud)
	game.builder.strike = strike
	game.builder.interact = interact
	game.builder.fire = fire


## The den, its arms and its habits hold each other, so they would never be freed.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		den.arms.den = null
		den.habits.den = null
		den.thief.den = null


func bind(world: RefCounted) -> void:
	den.world = world
	den.reset()
	_effects.world = world
	for view: Node3D in _views.values():
		view.world = world
	seen = den.picture()


## Where something is awake in the deep, or about to be. INF if all is quiet.
func stirring() -> Vector3:
	for beast: Dictionary in seen.beasts:
		if beast.mood not in ["beaten", "leave"]:
			return beast.at
	return seen.focus if seen.warning >= 0.0 else Vector3.INF


const MANNER_WORDS := {
	"attack": ["Attack", "They go for goblins and machines."],
	"defend": ["Only Hit Back", "They still chew on machines, but leave goblins alone until somebody hits them."],
	"peaceful": ["Peaceful", "Nothing wakes, however deep you dig."],
}


func manner_words() -> Array:
	return MANNER_WORDS[seen.get("manner", "attack")]


func may_change_manner() -> bool:
	return not game.net.is_guest


func next_manner() -> void:
	if may_change_manner():
		den.set_manner(Den.MANNERS[(Den.MANNERS.find(den.manner) + 1) % Den.MANNERS.size()])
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
		"weapon":
			if command.get("p") is Vector3 and command.get("d") is Vector3:
				return den.arms.use(actor, str(command.get("k", "")), command.p, command.d)
			return "Unknown command."
		"guard":
			if command.get("d") is Vector3:
				den.arms.guard(actor, bool(command.get("up", false)), command.d)
			return ""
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
	var camera: Camera3D = game.player.camera
	var eye := camera.global_position
	var way := -camera.global_basis.z
	var target := _in_front(eye, way, Den.SWING_REACH)
	if target == null:
		# A good whack also shakes a wedged machine loose.
		var id: int = game.builder.aimed_id
		if id == 0 or not game.world.is_jammed(id):
			return false
		game.player.add_kick(-2.0, 0.02)
		_tell(game.send({"c": "free_jam", "id": id}))
		return true
	# Show it at once, so that a guest's hit doesn't wait for the host.
	target.flinch()
	_sound("thwack", target.beast_at())
	game.player.add_kick(-2.0, 0.02)
	_tell(game.send({"c": "swing", "p": eye, "d": way}))
	return true


## What draws the nearest creature that a swing would land on, or null.
func _in_front(eye: Vector3, way: Vector3, reach: float) -> Node3D:
	var best: Node3D = null
	for beast: Dictionary in seen.beasts:
		var view: Node3D = _views.get(beast.id)
		if view == null or beast.mood in ["beaten", "leave"] or not Den.lands(eye, way, view.beast_at(), reach):
			continue
		if best == null or eye.distance_to(view.beast_at()) < eye.distance_to(best.beast_at()):
			best = view
	return best


## Uses the weapon in hand. Returns true if it did something, for the arms to swing.
func fire() -> bool:
	var weapon: String = game.builder.tool
	if _wait > 0.0 or not weapon in Arms.ALL:
		return false
	if _hearts(me())[1] >= 0.0:
		game.builder.message = "You're down! Wait for a friend, or wake up at camp."
		return false
	if Arms.count(game.world.stock(), weapon) == 0:
		game.builder.message = "You have no %s. Press C to make one." % Arms.TITLES[weapon]
		return false
	if weapon == "kettle" and int(seen.get("steam", {}).get(me(), Arms.STEAM_MOST)) <= 0:
		_wait = 0.5
		game.builder.message = "Out of steam! Let it boil up again."
		return false
	var camera: Camera3D = game.player.camera
	var way := -camera.global_basis.z
	_wait = Arms.EVERY[weapon]
	_tell(game.send({"c": "weapon", "k": weapon, "p": camera.global_position, "d": way}))
	if weapon == "boot":
		_kicked_back(way)
	return true


## The boot launcher sends its owner the other way, and further with slime underfoot.
func _kicked_back(way: Vector3) -> void:
	var player: CharacterBody3D = game.player
	var hard := 6.0
	for slime: Array in seen.get("slimes", []):
		if player.position.distance_to(slime[0]) < Arms.SLIME_WIDE:
			hard = 13.0
			game.builder.message = "Wheeeee!"
	player.velocity += Vector3(-way.x, 0.0, -way.z) * hard + Vector3.UP * (1.2 - way.y * 3.0)
	player.add_kick(6.0, 0.05)


## The pot lid goes up while the right button is held, and the host is told every little while.
func _hold_lid(delta: float) -> void:
	var builder: Node = game.builder
	var held: bool = builder.tool == "skillet" and not builder.build_mode
	if _lid == null and held and builder._fp_goblin != null:
		var arm := BoneAttachment3D.new()
		arm.bone_name = "left_hand"
		builder._fp_goblin.skeleton.add_child(arm)
		_lid = MeshInstance3D.new()
		_lid.mesh = ArmsModels.mesh("lid")
		_lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(_lid)
	if _lid != null:
		_lid.visible = held
	var up: bool = held and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	raise_lid(up, delta)


func raise_lid(up: bool, delta: float) -> void:
	_lid_told -= delta
	if up != _lid_up or up and _lid_told <= 0.0:
		_lid_up = up
		_lid_told = 0.2
		game.send({"c": "guard", "up": up, "d": -game.player.camera.global_basis.z})
	var raised: float = move_toward(game.builder.lid_up, 1.0 if up else 0.0, delta * 7.0)
	game.builder.lid_up = raised
	if _lid != null and _lid.visible:
		# Raised, it faces whatever the player faces.
		var eye: Camera3D = game.player.camera
		var hand: Node3D = _lid.get_parent()
		var low := Transform3D(eye.global_basis * Basis.from_euler(Vector3(-0.5, 0.5, 0.3)),
				hand.global_position + eye.global_basis * Vector3(-0.09, -0.09, -0.06))
		var high := Transform3D(eye.global_basis * Basis.from_euler(Vector3(0.12, -0.2, 0.0)), eye.global_transform * Vector3(-0.27, -0.17, -0.58))
		var at := low.orthonormalized().interpolate_with(high.orthonormalized(), raised)
		_lid.global_transform = at.scaled_local(Vector3.ONE * lerpf(0.6, 0.8, raised))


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
	_wait = maxf(0.0, _wait - delta)
	_hold_lid(delta)
	_show_beasts(delta)
	_effects.show_things(seen, delta)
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


func _show_beasts(delta: float) -> void:
	var here := {}
	for beast: Dictionary in seen.beasts:
		here[beast.id] = true
		if not _views.has(beast.id):
			var view: Node3D = GrubView.new() if beast.kind == "grub" else LegsView.new()
			if beast.kind != "grub":
				view.kind = beast.kind
			view.world = game.world
			add_child(view)
			_views[beast.id] = view
		if beast.kind == Den.Thief.KIND:
			_views[beast.id].carries(seen.get("loot", Vector2i.ZERO))
		_views[beast.id].show_beast(beast, delta)
	for id: int in _views.keys():
		if not here.has(id):
			_views[id].queue_free()
			_views.erase(id)
	_marks.show_marks(game.world, seen.get("webs", []), game.view.nodes)


func _flinch(at: Vector3) -> void:
	for view: Node3D in _views.values():
		if view.beast_at().distance_to(at) < 1.0:
			view.flinch()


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
	var kind: String = event.get("kind", _kind_at(event.at))
	var voice: float = VOICE.get(kind, 1.0)
	var who: String = Den.KINDS[kind].short
	match event.e:
		"dust":
			if near:
				_shake = 1.2
				_effects.dust(player.position)
				_sound("deep_rumble", player.position + Vector3.UP * 2.0)
				player.add_kick(0.0, 0.012)
		"warn":
			if near:
				game.builder.message = "Something in the rock heard that. Get ready!"
		"emerge":
			_effects.dust(event.at)
			_sound("rock_burst", event.at)
			if near and WARNINGS.has(event.get("kind", "")):
				game.builder.message = WARNINGS[event.kind]
		"windup":
			_sound(CRIES[kind][0], event.at, voice)
		"tink":
			_sound("plate_clank", event.at)
			if mine:
				game.builder.message = "Its plates turn that. Get behind it, or hit it while it's dazed."
		"panic":
			_sound("stalker_shriek", event.at)
		"stalk":
			# Legs on rock, somewhere behind. A few times a second would be a drum roll.
			if Time.get_ticks_msec() > _creak_at:
				_creak_at = Time.get_ticks_msec() + 1800
				_sound("stalker_silk", event.at, 0.8)
		"flee":
			_sound(CRIES[kind][2], event.at, 1.15)
			if near:
				game.builder.message = "The %s is hurt, and runs! Finish it, or it comes back stronger." % who
		"back":
			_sound(CRIES[kind][0], event.at, 0.85)
			if near:
				game.builder.message = "The %s has licked its wounds. Here it comes!" % who
		"swipe":
			_sound(CRIES[kind][0], event.at, voice)
			if near:
				game.builder.message = "The swagback is running off with %s! Hit it and it drops them." % _goods(event)
		"bolt":
			_sound(CRIES[kind][2], event.at, voice)
		"munch":
			_sound(CRIES[kind][1], event.at, voice)
		"won_back":
			_effects.grit(event.at)
			_sound("placing_part", event.at)
			if near:
				game.builder.message = "You won back %s. They are in your stock." % _goods(event)
		"left":
			game.builder.message = "The swagback grew tired of its loot. You have %s back in your stock." % _goods(event)
		"thud", "rush":
			_sound("slam" if event.e == "thud" else "delver_roar", event.at)
			_effects.grit(event.at)
		"batter":
			_sound("slam", event.at)
			_effects.grit(event.at)
			if near:
				_shake = 0.6
		"loose":
			_sound("oak_crack", event.at)
			_effects.grit(event.at)
			if near:
				_shake = 1.0
				game.builder.message = "It knocked the oak loose! E sets it straight, and I straps it with iron, which holds."
		"crash", "clank":
			_sound("plate_clank" if event.e == "clank" else "slam", event.at)
			_sound("delver_grunt", event.at)
			_effects.dust(event.at)
			if near:
				_shake = 1.0
				player.add_kick(0.0, 0.03)
				game.builder.message = "It's dazed! Hit it now."
		"gnaw":
			_sound(CRIES[kind][1], event.at, voice)
		"jam":
			_sound("blocked_machine", event.at)
			if near:
				game.builder.message = "The %s %s a machine. Its cargo is safe. Press E on it to free it." % [who, "webbed" if who == "stalker" else "wedged"]
		"freed":
			_sound("placing_part", event.at)
			if mine:
				game.builder.message = "Freed! It carries on with the cargo it had."
		"hit":
			if not mine:
				_flinch(event.at)
				_sound("thwack", event.at)
			_sound(CRIES[kind][2], event.at, voice)
		"clang":
			_sound("skillet_clang" if event.hit else "throw_whoosh", event.at)
			if mine:
				player.add_kick(-2.5, 0.03 if event.hit else 0.01)
		"gong":
			_sound("lid_gong", event.at)
			if mine:
				player.add_kick(3.0, 0.06)
				game.builder.message = "GONNNG! Hit it while it reels."
		"boot":
			_sound("boot_spring", event.at)
			_effects.boot(event.at, event.way, event.far)
		"steam":
			_sound("kettle_scream", event.at)
			_effects.steam(event.at, event.way)
		"throw", "miss":
			_sound("throw_whoosh", event.at)
		"splat":
			_sound("jar_splat", event.at)
			_effects.splat(event.at)
		"blast":
			_sound("keg_blast", event.at)
			_effects.blast(event.at)
			if near:
				player.add_kick(-4.0, 0.12)
				_shake = 1.2
		"soot":
			if mine:
				var out: Vector3 = player.position - event.at
				out.y = 0.0
				player.velocity += out.normalized() * 7.0 + Vector3.UP * 4.5
				player.knockdown_timer = maxf(player.knockdown_timer, 1.2)
				_hud.soot()
				game.builder.hud.show_subtitle("You", "*cough* ...It said indoors. *cough* I can't read.")
		"crushed", "pounded":
			_flinch(event.at)
			_effects.dust(event.at)
			_sound("slam", event.at)
			_sound(CRIES[kind][2], event.at, voice)
			if near:
				game.builder.message = "The hammer came down on it!" if event.e == "pounded" else "Flattened! Your trap caught it."
		"won":
			_sound(CRIES[kind][2], event.at, 0.72 * voice)
			if near:
				game.builder.message = "The %s has had enough and burrows off. The deep is quiet for now." % who
		"leave":
			_sound("deep_rumble", event.at)
			if near:
				game.builder.message = "The %s gives up and burrows away." % who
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


func _goods(event: Dictionary) -> String:
	return "%d %s" % [event.get("count", 0), game.world.porter_says(event.get("cargo", 0))]


## The nearest place on the surface to wake up at.
func _camp() -> Vector3:
	if den.practice.has_volume():
		return Geo.origin("grove") + PRACTICE_START
	var best: Vector3 = Geo.SPAWNS[1]
	for spawn: Vector3 in Geo.SPAWNS:
		if den.zone(spawn) == Depths.Zone.SAFE and spawn.distance_to(game.player.position) < best.distance_to(game.player.position):
			best = spawn
	return best


## The kind of the creature nearest to a place.
func _kind_at(at: Vector3) -> String:
	var best := "grub"
	var near := INF
	for beast: Dictionary in seen.beasts:
		if beast.at.distance_to(at) < near:
			near = beast.at.distance_to(at)
			best = beast.kind
	return best


## A little higher or lower each time, so that the same sound twice doesn't sound like a machine.
func _sound(sound: String, at := Vector3.INF, pitch := 1.0) -> void:
	if at == Vector3.INF:
		game.sounds.play_named(sound)
	else:
		game.sounds._play_at(sound, at, pitch * randf_range(0.93, 1.07))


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
