extends RefCounted
## What lives in the deep, and how goblins fare against it. Only the host runs this.
## It has no scene nodes. creatures.gd tells it where players are and passes on what happens.
##
## Digging and loud machines in deep ground build up pressure. At the top there is a warning,
## and then a creature comes out of the rock. It wedges machines and hurts goblins.
## What only one kind does is in habits.gd, and in thief.gd for the one that steals.

const Depths := preload("res://creatures/depths.gd")
const World := preload("res://world.gd")
const Arms := preload("res://creatures/arms.gd")
const Habits := preload("res://creatures/habits.gd")
const Thief := preload("res://creatures/thief.gd")

## How each kind of creature fights. Times are in seconds, lengths in metres.
const KINDS := {
	"grub": {"title": "Rock-Borer Grub", "short": "grub", "hp": 6, "speed": 2.7, "windup": 0.8, "bite_from": 1.6, "reach": 2.0, "rest": 1.1, "heavy": 1.0},
	"stalker": {"title": "Cave Silk-Stalker", "short": "stalker", "hp": 5, "speed": 3.3, "windup": 0.7, "bite_from": 1.5, "reach": 1.9, "rest": 1.7, "heavy": 0.8},
	"delver": {"title": "Ironback Delver", "short": "delver", "hp": 12, "speed": 2.1, "windup": 0.9, "bite_from": 1.8, "reach": 2.3, "rest": 1.6, "heavy": 2.5},
	"swagback": {"title": "Swagback", "short": "swagback", "hp": 3, "speed": 3.4, "windup": 1.0, "bite_from": 0.0, "reach": 0.0, "rest": 1.0, "heavy": 0.6},  # It never bites.
}
## Who comes, by turns, in each zone. The deeper, the worse.
const TURNS := [["grub"], ["grub"], ["stalker", "grub", "swagback"], ["delver", "stalker", "swagback", "grub"]]
const PRACTICE_TURNS := ["grub", "stalker", "delver", "swagback"]

const HEARTS := 3
const GRUB_HEALTH: int = KINDS.grub.hp
const WAKE_AT := 100.0
const TELLS_AT := 50.0  # Dust and creaks start here.
const WARNING := 12.0  # Seconds from the warning to the grub.
const CALM := 45.0  # The longest quiet after a fight, and the shortest.
const CALM_LEAST := 30.0
const NEXT_ONE := 7.0  # Seconds between those that come together.
const MOST_AT_ONCE := 3
const MANNERS := ["attack", "defend", "peaceful"]
const PRACTICE_CALM := 25.0
const DIG_LOUD := 3.0
const MACHINE_LOUD := 0.25  # Each second, times what machine_noise() says.
const SETTLE := 0.8  # Pressure lost each second. Quiet rollers never beat this.
const GAIN := [0.0, 0.25, 1.0, 1.6]  # How much noise counts in each zone.
const SMELLS := 7.0  # A goblin this near matters more than a machine.
const FAR := 40.0
const GNAW := 2.5
const STUN := 0.5
const STUN_AGAIN := 1.8  # It can't be held still by hitting it quickly.
const SWING_EVERY := 0.35
const SWING_REACH := 3.0
const LAG := 1.0  # Extra reach for guests, who see it a moment late.
const DOWN := 15.0  # Seconds a friend has to help.
const DOWN_ALONE := 3.0
const HEAL_AFTER := 8.0
const PATIENCE := 20.0
const CRUSH_FROM := 2.0  # A part must move this fast to hurt, in metres a second. Lifts are slower.
const CRUSH_HARD := 4.5
const CRUSH_HOLD := 2.0  # Seconds it lies flat.
const CRUSH_AGAIN := 1.0
const POUND_REACH := 1.3  # It is under the hammer from as far off as it gnaws.
const POUND := 3

var world: World
## What creatures do about goblins: "attack" them, "defend" themselves only, or "peaceful": never come. Saved with the game.
var manner := "attack"
var practice := AABB()
var pressure := 0.0
var focus := Vector3.ZERO  # Where the last noise was.
var warning := -1.0  # Seconds left, or -1.
var calm := 0.0
## Each has kind, hp, at, face, mood, t (seconds in this mood), prey (player), part (machine),
## bored, stun, hold, slow (how much slime holds it), and its own way and trap timers.
var beasts: Array[Dictionary] = []
## The first of them, or {}.
var grub: Dictionary:
	get:
		return beasts[0] if not beasts.is_empty() else {}
	set(value):
		beasts.clear()
		if not value.is_empty():
			beasts.append(value)
var arms := Arms.new()
var habits := Habits.new()
var thief := Thief.new()
var woken := 0  # How many have come so far.
var goblins: Dictionary = {}  # Player -> {hp, quiet (seconds since a bite), down (seconds left, or -1), swung, still}
var events: Array[Dictionary] = []  # What just happened, until creatures.gd takes it.

var _next_id := 1
var _players: Dictionary = {}  # Player -> where their feet are
var _listen := 0.0
var _tell := 0.0
var _more := 0  # How many are still to come in this fight.
var _more_in := 0.0


func _init() -> void:
	arms.den = self
	habits.den = self
	thief.den = self


func reset() -> void:
	practice = AABB()
	manner = "attack"
	_more = 0
	pressure = 0.0
	warning = -1.0
	calm = 0.0
	beasts.clear()
	goblins.clear()
	events.clear()
	arms.reset()
	habits.reset()
	thief.reset()
	woken = 0
	if world != null:
		world.set_creatures(PackedVector3Array())


func zone(at: Vector3) -> int:
	return Depths.zone_at(at, world, practice)


## Changes what creatures do about goblins. Any that are about go when they are told to be peaceful.
func set_manner(now: String) -> void:
	if not now in MANNERS:
		return
	manner = now
	if manner == "peaceful":
		pressure = 0.0
		warning = -1.0
		_more = 0
		for beast: Dictionary in beasts:
			if fights(beast):
				_mood(beast, "leave")
				_say("leave", beast.at, 0, {"kind": beast.kind})


func hear(at: Vector3, loud: float) -> void:
	if manner == "peaceful":
		return
	var counts: float = loud * GAIN[zone(at)]
	if counts <= 0.0:
		return
	focus = at
	if beasts.is_empty() and calm <= 0.0 and warning < 0.0:
		pressure = minf(pressure + counts, WAKE_AT)


func step(delta: float, players: Dictionary) -> void:
	var were := _players
	_players = players
	for who: int in goblins.keys():
		if not players.has(who):
			goblins.erase(who)
	for who: int in players:
		if not goblins.has(who):
			goblins[who] = {"hp": HEARTS, "quiet": 0.0, "down": -1.0, "swung": 0.0, "still": 0.0, "heads": Vector3.ZERO}
		var moved: float = players[who].distance_to(were.get(who, players[who]))
		var way := Vector3(players[who].x - were.get(who, players[who]).x, 0.0, players[who].z - were.get(who, players[who]).z)
		if way.length() > 0.2 * delta:
			goblins[who].heads = way.normalized()
		goblins[who].still = 0.0 if moved > 0.4 * delta else goblins[who].still + delta
		_mend_goblin(who, delta)
	calm = maxf(0.0, calm - delta)
	_listen -= delta
	if _listen <= 0.0:
		_listen = 1.0
		for id: int in world.ids():
			var noise: float = world.machine_noise(id)
			if noise > 0.0:
				hear(world.pose(id).origin, noise * MACHINE_LOUD)
	arms.step(delta)
	habits.step()
	thief.step()
	if _more > 0:
		_more_in -= delta
		if _more_in <= 0.0:
			_more -= 1
			_more_in = NEXT_ONE
			_emerge()
	if not beasts.is_empty():
		var treads := PackedVector3Array()
		for beast: Dictionary in beasts.duplicate():
			_live(beast, delta)
			_traps(beast, delta)
			if beast.mood not in ["emerge", "beaten", "leave", "gone"]:
				treads.append(beast.at)
		beasts.assign(beasts.filter(func(beast: Dictionary) -> bool: return beast.mood != "gone"))
		if beasts.is_empty() and _more <= 0:
			_quiet()
		world.set_creatures(treads)
	elif warning >= 0.0:
		warning -= delta
		if warning < 0.0:
			_more = crowd() - 1
			_more_in = NEXT_ONE
			_emerge()
	else:
		if pressure >= WAKE_AT:
			warning = WARNING
			_say("warn", focus)
		pressure = maxf(0.0, pressure - SETTLE * delta)
	_tell -= delta
	if _tell <= 0.0 and (warning >= 0.0 or pressure >= TELLS_AT):
		_tell = 1.6 if warning >= 0.0 else 5.0
		_say("dust", focus)


func _say(what: String, at: Vector3, who := 0, more := {}) -> void:
	var event := {"e": what, "at": at, "who": who}
	event.merge(more)
	events.append(event)


# ---------------------------------------------------------------- Goblins

func _mend_goblin(who: int, delta: float) -> void:
	var goblin: Dictionary = goblins[who]
	goblin.swung = maxf(0.0, goblin.swung - delta)
	if goblin.down >= 0.0:
		if not _friend_standing(who):
			goblin.down = minf(goblin.down, DOWN_ALONE)
		goblin.down -= delta
		if goblin.down < 0.0:
			goblin.down = -1.0
			goblin.hp = HEARTS
			_say("camp", _players[who], who)
		return
	goblin.quiet += delta
	if goblin.hp < HEARTS and goblin.quiet >= HEAL_AFTER:
		goblin.quiet = 0.0
		goblin.hp += 1


func _friend_standing(who: int) -> bool:
	for other: int in goblins:
		if other != who and goblins[other].down < 0.0:
			return true
	return false


func is_down(who: int) -> bool:
	return goblins.has(who) and goblins[who].down >= 0.0


func bite(who: int, from: Vector3) -> void:
	var goblin: Dictionary = goblins[who]
	if goblin.down >= 0.0:
		return
	goblin.hp -= 1
	goblin.quiet = 0.0
	_say("bite", from, who)
	if goblin.hp <= 0:
		goblin.hp = 0
		goblin.down = DOWN
		_say("down", _players[who], who)


## A friend helps a beaten goblin up. Returns why not, or "".
func revive(by: int, who: int) -> String:
	if by == who or not is_down(who) or not _players.has(by):
		return "Nobody there needs help."
	if is_down(by):
		return "You can't help from down there."
	if _players[by].distance_to(_players[who]) > 3.0:
		return "Move closer first."
	goblins[who].down = -1.0
	goblins[who].hp = HEARTS - 1
	goblins[who].quiet = 0.0
	_say("revived", _players[who], who)
	return ""


## Frees a wedged machine. Returns why not, or "".
func free_machine(by: int, id: int) -> String:
	if not world.is_jammed(id):
		return "Nothing is wedged in that."
	if not _players.has(by) or is_down(by):
		return "You can't do that from down there."
	var at: Vector3 = world.pose(id).origin
	if _players[by].distance_to(at) > 10.5:  # As far as tools reach.
		return "Move closer first."
	world.free_jam(id)
	_say("freed", at, by)
	return ""


## Whether a swing from `eye` along `way` lands. Guests ask the same about the grub they see.
static func lands(eye: Vector3, way: Vector3, at: Vector3, reach: float) -> bool:
	var to := at - eye
	var far := to.length()
	return far <= reach and (far < 0.9 or to.dot(way) / far > 0.72)


func swing(by: int, eye: Vector3, way: Vector3) -> String:
	if not goblins.has(by) or is_down(by) or not eye.is_finite() or not way.is_finite():
		return "You can't swing from down there."
	var goblin: Dictionary = goblins[by]
	# The swing starts where the host knows the goblin to be, whatever the guest says.
	if goblin.swung > 0.0 or eye.distance_to(_players[by]) > 3.0:
		return ""
	var beast := in_front(eye, way.normalized(), SWING_REACH + lag(by))
	if beast.is_empty():
		return ""
	goblin.swung = SWING_EVERY
	if habits.plated(beast, eye):
		beast.bored = 0.0
		_say("tink", beast.at, by)
		return ""
	_say("hit", beast.at, by)
	hurt(beast, 1, STUN if beast.stun <= 0.0 else 0.0, by)
	return ""


## Guests see creatures a moment late, so their hits reach further.
static func lag(by: int) -> float:
	return LAG if by != 1 else 0.0


func fights(beast: Dictionary) -> bool:
	return beast.mood not in ["beaten", "leave", "gone"]


## The nearest creature that a swing would land on, or {}.
func in_front(eye: Vector3, way: Vector3, reach: float) -> Dictionary:
	var best := {}
	for beast: Dictionary in beasts:
		if fights(beast) and lands(eye, way, beast.at, reach):
			if best.is_empty() or eye.distance_to(beast.at) < eye.distance_to(best.at):
				best = beast
	return best


## Takes strength off a creature, and holds it still for some seconds.
func hurt(beast: Dictionary, much: int, hold: float, by := 0) -> void:
	beast.hp = maxi(0, beast.hp - much)
	if much > 0:
		thief.hurt(beast, by)
	beast.bored = 0.0
	if by != 0:
		beast.angry = Habits.GRUDGE
	if beast.hp <= 0:
		_mood(beast, "beaten")
		_say("won", beast.at, by, {"kind": beast.kind})
	elif hold > 0.0:
		beast.stun = STUN_AGAIN
		beast.hold = hold
		_mood(beast, "stunned")


## Knocks a creature along the floor, as far as there is room.
func shove(beast: Dictionary, way: Vector3, far: float, through_parts := false) -> void:
	way.y = 0.0
	if way.length() < 0.001:
		return
	for i in roundi(far / KINDS[beast.kind].heavy / 0.5):
		var to: Vector3 = beast.at + way.normalized() * 0.5
		if world.land_distance(to) < 0.3 or zone(to) == Depths.Zone.SAFE:
			break
		if not through_parts and not world.parts_around(to, 0.24).is_empty():
			break
		beast.at = to
	beast.way.clear()


# ---------------------------------------------------------------- Traps

## Whatever players built from the normal parts: a creature is hurt by anything that falls or
## swings into it, and by a drop hammer coming down. step() tells trip plates where they all are.
func _traps(beast: Dictionary, delta: float) -> void:
	if beast.mood == "emerge" or not fights(beast):
		beast.poses = {}
		beast.beat = {}
		return
	beast.safe = maxf(0.0, beast.safe - delta)
	var was: Dictionary = beast.poses
	var now := {}
	for id: int in world.parts_around(beast.at, 2.5):
		now[id] = world.pose(id)
	beast.poses = now
	for id: int in world.parts_around(beast.at, 0.45):
		if beast.safe > 0.0 or not was.has(id) or was[id] == now[id]:
			continue
		# How fast the part is moving where it touches.
		var here: Vector3 = now[id].affine_inverse() * beast.at
		var moved: Vector3 = beast.at - was[id] * here
		var fast := moved.length() / maxf(delta, 0.001)
		if fast >= CRUSH_FROM:
			beast.safe = CRUSH_AGAIN
			# So that a gate that fell on it ends up between it and the goblins.
			shove(beast, moved, 1.5, true)
			_say("crushed", beast.at)
			hurt(beast, 3 if fast >= CRUSH_HARD else 2, CRUSH_HOLD)
			return
	var over := {}
	for id: int in world.parts_around(beast.at, POUND_REACH):
		var beats: float = world.beats(id)
		if beats <= 0.0:
			continue
		over[id] = float(beast.beat.get(id, 0.5)) + beats * delta
		if over[id] >= 1.0:
			over[id] -= 1.0
			_say("pounded", beast.at)
			hurt(beast, POUND, CRUSH_HOLD)
			if beast.hp <= 0:
				break
	beast.beat = over


# ---------------------------------------------------------------- Creatures

## How many come at once. More goblins draw more, and so does the very bottom.
func crowd() -> int:
	var down := 0
	for who: int in _players:
		if zone(_players[who]) != Depths.Zone.SAFE:
			down += 1
	return clampi(zone(focus) - 2 + maxi(down, 1), 1, MOST_AT_ONCE)


func _emerge() -> void:
	warning = -1.0
	var best := Vector3.INF
	var best_far := -1.0
	for least: float in [6.0, 2.0]:
		for spot in world.crawl_spots(focus, least, 16.0):
			if zone(spot) == Depths.Zone.SAFE:
				continue
			var far := FAR
			for who: int in _players:
				far = minf(far, _players[who].distance_to(spot))
			if far > best_far:
				best_far = far
				best = spot
		if best_far >= 4.0:
			break
	if best_far < 1.5:
		pressure = TELLS_AT  # Nowhere to come out. It keeps scratching.
		return
	pressure = 0.0
	var turns: Array = PRACTICE_TURNS if practice.has_volume() else TURNS[zone(best)]
	var kind: String = turns[woken % turns.size()]
	if kind == Thief.KIND and not thief.tempted(best):
		kind = "grub"  # Nothing to steal.
	put_beast(kind, best)
	woken += 1


func put_grub(at: Vector3) -> void:
	beasts.clear()
	put_beast("grub", at)


func put_beast(kind: String, at: Vector3) -> Dictionary:
	var beast := {
		"id": _next_id, "kind": kind, "hp": KINDS[kind].hp, "at": at, "face": Vector3.FORWARD, "mood": "emerge", "t": 0.0,
		"prey": 0, "part": 0, "bored": 0.0, "stun": 0.0, "hold": STUN, "slow": 0.0, "scald": 0,
		"way": PackedVector3Array(), "next": 0, "think": 0.0, "poses": {}, "beat": {}, "safe": 0.0,
		"over": false, "mark": at, "look": 0.0, "run": Vector3.ZERO, "ran": 0.0, "skid": false, "blows": 0,
		"angry": 0.0, "fled": false, "stalk": 0.0, "creeps": false, "healed": 0,
	}
	_next_id += 1
	beasts.append(beast)
	_say("emerge", at, 0, {"kind": kind})
	return beast


func _mood(beast: Dictionary, mood: String) -> void:
	beast.mood = mood
	beast.t = 0.0


func _quiet() -> void:
	pressure = 0.0
	calm = PRACTICE_CALM if practice.has_volume() else randf_range(CALM_LEAST, CALM)


func _live(beast: Dictionary, delta: float) -> void:
	var kind: Dictionary = KINDS[beast.kind]
	beast.t += delta
	beast.stun = maxf(0.0, beast.stun - delta)
	beast.angry = maxf(0.0, beast.angry - delta)
	if thief.live(beast, delta) or habits.live(beast, delta):
		return
	match beast.mood:
		"emerge":
			if beast.t >= 1.2:
				_mood(beast, "hunt")
		"hunt":
			_hunt(beast, delta)
		"windup":
			if not _prey_ok(beast.prey):
				_mood(beast, "hunt")
			elif beast.t >= kind.windup:
				_mood(beast, "recover")
				if _chest(beast.prey).distance_to(beast.at) > kind.reach:
					_say("miss", beast.at, beast.prey)
				elif arms.blocks(beast.prey, beast.at):
					_say("gong", _chest(beast.prey), beast.prey)
					hurt(beast, 0, Arms.GONG_HOLD, beast.prey)
				else:
					bite(beast.prey, beast.at)
			else:
				_face(beast, _chest(beast.prey))
		"recover":
			if beast.t >= kind.rest:
				_mood(beast, "hunt")
		"stunned":
			if beast.t >= beast.hold:
				_mood(beast, "hunt")
		"gnaw":
			if world.part(beast.part).is_empty() or world.is_jammed(beast.part):
				beast.part = 0
				_mood(beast, "hunt")
			elif beast.t >= GNAW:
				if world.jam(beast.part):
					if beast.kind == "stalker":
						habits.webs[beast.part] = true
					_say("jam", world.pose(beast.part).origin, 0, {"kind": beast.kind})
				beast.part = 0
				_mood(beast, "recover")
		"beaten", "leave":
			if beast.t >= 1.6:
				beast.mood = "gone"


func _chest(who: int) -> Vector3:
	return _players[who] + Vector3.UP * 0.6


func _prey_ok(who: int) -> bool:
	return _players.has(who) and not is_down(who) and zone(_players[who]) != Depths.Zone.SAFE


func _face(beast: Dictionary, at: Vector3) -> void:
	var way: Vector3 = at - beast.at
	if way.length() > 0.05:
		beast.face = way.normalized()


## Picks what to go for: a goblin close by, then a machine (the loudest first), then any goblin.
func _choose(beast: Dictionary) -> Vector3:
	beast.prey = 0
	beast.part = 0
	var near := 0
	var near_far := FAR
	for who: int in _players:
		var far: float = _players[who].distance_to(beast.at) + habits.put_off(beast, who)
		if far < near_far and _prey_ok(who) and (manner == "attack" or beast.angry > 0.0) and habits.notices(beast, who) and habits.dares(beast, _players[who]):
			near = who
			near_far = far
	if near == 0 or near_far > habits.minds(beast):
		var best := -INF
		for id: int in world.ids():
			if not world.can_wedge(id) or world.is_jammed(id):
				continue
			# A gate or lift that hangs still gives nothing away.
			if world.part(id).k in ["hinge", "winch", "ram"] and world.machine_noise(id) <= 0.0:
				continue
			# Only a machine that runs is worth turning its back on a goblin for, and a falling gate is none.
			if near != 0 and near_far <= SMELLS and (world.machine_noise(id) <= 0.0 or world.part(id).k in ["hinge", "winch", "ram"]):
				continue
			var at: Vector3 = world.pose(id).origin
			var far: float = at.distance_to(beast.at)
			if far > FAR or zone(at) == Depths.Zone.SAFE:
				continue
			var worth: float = world.machine_noise(id) * 4.0 - far
			if worth > best and habits.dares(beast, at):
				best = worth
				beast.part = id
		if beast.part != 0:
			return world.pose(beast.part).origin
	beast.prey = near
	return _chest(near) if near != 0 else Vector3.INF


func _hunt(beast: Dictionary, delta: float) -> void:
	var kind: Dictionary = KINDS[beast.kind]
	beast.think -= delta
	if beast.think <= 0.0:
		beast.think = 0.6
		var goal := _choose(beast)
		beast.next = 0
		beast.way = habits.way_to(beast, goal) if goal != Vector3.INF else PackedVector3Array()
		if not beast.over and not beast.creeps and not beast.way.is_empty() and beast.way[-1].distance_to(goal) > 1.6:
			beast.think = 1.5  # Something is in the way, and looking everywhere takes longest.
	beast.bored += delta
	if habits.breaks(beast):
		return
	if habits.attacks(beast):
		return
	var way: PackedVector3Array = beast.way
	# Only what it can crawl to is in danger, so a shut gate protects what is behind it.
	if not way.is_empty():
		var end: Vector3 = way[-1]
		var left := 0.0
		var from: Vector3 = beast.at
		for i in range(beast.next, way.size()):
			left += from.distance_to(way[i])
			from = way[i]
		if beast.prey != 0 and _prey_ok(beast.prey):
			var chest := _chest(beast.prey)
			if chest.distance_to(beast.at) <= kind.bite_from and end.distance_to(chest) <= 1.2 and left <= 3.0:
				beast.bored = 0.0
				_mood(beast, "windup")
				_say("windup", beast.at, beast.prey)
				return
		elif beast.part != 0 and not world.part(beast.part).is_empty():
			var reach: float = World.size_of(world.part(beast.part)).length() * 0.5 + 0.7
			if world.pose(beast.part).origin.distance_to(beast.at) <= reach:
				beast.bored = 0.0
				_face(beast, world.pose(beast.part).origin)
				_mood(beast, "gnaw")
				_say("gnaw", beast.at)
				return
	var was: Vector3 = beast.at
	go(beast, kind.speed * (1.0 - beast.slow) * delta)
	if beast.at != was:
		beast.bored = maxf(0.0, beast.bored - delta * 0.5)
	if beast.bored >= PATIENCE:
		_mood(beast, "leave")
		_say("leave", beast.at, 0, {"kind": beast.kind})


## Takes it some metres along its way. It never comes up to where it is safe.
func go(beast: Dictionary, far: float) -> void:
	var way: PackedVector3Array = beast.way
	while far > 0.0 and beast.next < way.size():
		var to: Vector3 = way[beast.next]
		if zone(to) == Depths.Zone.SAFE:
			break
		var oak := habits.oak_ahead(beast, to)
		if oak != 0:
			_face(beast, to)
			habits.start_batter(beast, oak)
			return
		var gap: float = to.distance_to(beast.at)
		if gap > 0.05:
			_face(beast, to)
		beast.at = beast.at.move_toward(to, far)
		far -= gap
		if gap <= far + 0.001 or beast.at.is_equal_approx(to):
			beast.next += 1


# ---------------------------------------------------------------- Saves and guests

static func _list(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _vector(value: Variant) -> Vector3:
	if value is Array and value.size() == 3 and value.all(func(v: Variant) -> bool: return v is float or v is int):
		return Vector3(value[0], value[1], value[2])
	return Vector3.INF


func save() -> Dictionary:
	var out := {"manner": manner, "pressure": pressure, "focus": _list(focus), "warning": warning, "calm": calm, "woken": woken, "webs": habits.webs.keys()}
	if practice.has_volume():
		out.practice = [_list(practice.position), _list(practice.size)]
	out.beasts = beasts.filter(fights).map(func(beast: Dictionary) -> Dictionary:
		return {"kind": beast.kind, "hp": beast.hp, "at": _list(beast.at), "fled": beast.fled})
	if goblins.has(1):
		out.hearts = goblins[1].hp
	return out


## Anything missing or damaged is left out, so older saves load with a quiet deep.
func restore(saved: Variant) -> void:
	reset()
	if not saved is Dictionary:
		return
	manner = str(saved.get("manner", "attack")) if saved.get("manner") in MANNERS else "attack"
	pressure = clampf(float(saved.get("pressure", 0.0)), 0.0, WAKE_AT)
	warning = clampf(float(saved.get("warning", -1.0)), -1.0, WARNING)
	calm = clampf(float(saved.get("calm", 0.0)), 0.0, CALM)
	var heard := _vector(saved.get("focus"))
	focus = heard if heard != Vector3.INF else Vector3.ZERO
	var space: Variant = saved.get("practice")
	if space is Array and space.size() == 2 and _vector(space[0]) != Vector3.INF and _vector(space[1]) != Vector3.INF:
		practice = AABB(_vector(space[0]), _vector(space[1]))
	goblins[1] = {"hp": clampi(int(saved.get("hearts", HEARTS)), 1, HEARTS), "quiet": 0.0, "down": -1.0, "swung": 0.0, "still": 0.0, "heads": Vector3.ZERO}
	# A save from when there was only the grub has just that.
	var kept: Variant = saved.get("beasts", [saved.get("grub")])
	for one: Variant in kept if kept is Array else []:
		if one is Dictionary and _vector(one.get("at")) != Vector3.INF and beasts.size() < 8:
			var kind: String = str(one.get("kind", "grub"))
			if KINDS.has(kind):
				var beast := put_beast(kind, _vector(one.at))
				beast.hp = clampi(int(one.get("hp", KINDS[kind].hp)), 1, KINDS[kind].hp)
				beast.fled = bool(one.get("fled", false))
				_mood(beast, "hunt")
	var silk: Variant = saved.get("webs")
	for id: Variant in silk if silk is Array else []:
		if (id is int or id is float) and world.is_jammed(int(id)):
			habits.webs[int(id)] = true
	woken = maxi(0, int(saved.get("woken", 0)))
	events.clear()


## All that a screen needs, ten times a second.
func picture() -> Dictionary:
	var hearts := {}
	for who: int in goblins:
		hearts[who] = [goblins[who].hp, goblins[who].down]
	var out := {"manner": manner, "calm": calm, "warning": warning, "focus": focus, "pressure": pressure, "hearts": hearts, "grub": {}, "beasts": [], "webs": habits.webs.keys()}
	for beast: Dictionary in beasts:
		out.beasts.append({"id": beast.id, "kind": beast.kind, "at": beast.at, "face": beast.face, "mood": beast.mood, "hp": beast.hp})
	if not out.beasts.is_empty():
		out.grub = out.beasts[0]
	var loot: Vector2i = world.loot() if world != null else Vector2i.ZERO
	if loot.y > 0:
		out.loot = loot
	out.merge(arms.picture())
	return out
