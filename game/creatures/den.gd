extends RefCounted
## What lives in the deep, and how goblins fare against it. Only the host runs this.
## It has no scene nodes. creatures.gd tells it where players are and passes on what happens.
##
## Digging and loud machines in deep ground build up pressure. At the top there is a warning,
## and then a Rock-Borer Grub comes out of the rock. It wedges machines and bites goblins.

const Depths := preload("res://creatures/depths.gd")
const World := preload("res://world.gd")

const HEARTS := 3
const GRUB_HEALTH := 6
const WAKE_AT := 100.0
const TELLS_AT := 50.0  # Dust and creaks start here.
const WARNING := 12.0  # Seconds from the warning to the grub.
const CALM := 90.0  # Quiet after a grub is beaten or gives up.
const PRACTICE_CALM := 25.0
const DIG_LOUD := 3.0
const MACHINE_LOUD := 0.25  # Each second, times what machine_noise() says.
const SETTLE := 0.8  # Pressure lost each second. Quiet rollers never beat this.
const GAIN := [0.0, 0.25, 1.0, 1.6]  # How much noise counts in each zone.
const SPEED := 2.7  # A goblin walks at 4.
const SMELLS := 7.0  # A goblin this near matters more than a machine.
const FAR := 40.0
const WIND_UP := 0.8
const BITE_FROM := 1.6
const BITE_REACH := 2.0  # Step back in time and it misses.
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
var practice := AABB()
var pressure := 0.0
var focus := Vector3.ZERO  # Where the last noise was.
var warning := -1.0  # Seconds left, or -1.
var calm := 0.0
## hp, at, face, mood, t (seconds in this mood), prey (player), part (machine), bored, stun, hold
var grub: Dictionary = {}
var goblins: Dictionary = {}  # Player -> {hp, quiet (seconds since a bite), down (seconds left, or -1), swung}
var events: Array[Dictionary] = []  # What just happened, until creatures.gd takes it.

var _players: Dictionary = {}  # Player -> where their feet are
var _poses: Dictionary = {}  # Parts near the grub -> where they were a moment ago.
var _beat: Dictionary = {}  # Hammers over the grub -> how far up they are, 1 being a blow.
var _safe := 0.0  # Seconds until a moving part can hurt it again.
var _way := PackedVector3Array()
var _next := 0
var _think := 0.0
var _listen := 0.0
var _tell := 0.0


func reset() -> void:
	practice = AABB()
	pressure = 0.0
	warning = -1.0
	calm = 0.0
	grub = {}
	goblins.clear()
	events.clear()
	_way.clear()
	_clear_traps()


func zone(at: Vector3) -> int:
	return Depths.zone_at(at, world, practice)


func hear(at: Vector3, loud: float) -> void:
	var counts: float = loud * GAIN[zone(at)]
	if counts <= 0.0:
		return
	focus = at
	if grub.is_empty() and calm <= 0.0 and warning < 0.0:
		pressure = minf(pressure + counts, WAKE_AT)


func step(delta: float, players: Dictionary) -> void:
	_players = players
	for who: int in goblins.keys():
		if not players.has(who):
			goblins.erase(who)
	for who: int in players:
		if not goblins.has(who):
			goblins[who] = {"hp": HEARTS, "quiet": 0.0, "down": -1.0, "swung": 0.0}
		_mend_goblin(who, delta)
	calm = maxf(0.0, calm - delta)
	_listen -= delta
	if _listen <= 0.0:
		_listen = 1.0
		for id: int in world.ids():
			var noise: float = world.machine_noise(id)
			if noise > 0.0:
				hear(world.pose(id).origin, noise * MACHINE_LOUD)
	if not grub.is_empty():
		_live(delta)
		_traps(delta)
	elif warning >= 0.0:
		warning -= delta
		if warning < 0.0:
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


func _say(what: String, at: Vector3, who := 0) -> void:
	events.append({"e": what, "at": at, "who": who})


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
	if goblin.swung > 0.0 or grub.is_empty() or grub.mood in ["beaten", "leave"]:
		return ""
	# The swing starts where the host knows the goblin to be, whatever the guest says.
	if eye.distance_to(_players[by]) > 3.0:
		return ""
	if not lands(eye, way.normalized(), grub.at, SWING_REACH + (LAG if by != 1 else 0.0)):
		return ""
	goblin.swung = SWING_EVERY
	_say("hit", grub.at, by)
	_hurt(1, STUN if grub.stun <= 0.0 else 0.0, by)
	return ""


## Takes strength off the grub, and holds it still for some seconds.
func _hurt(much: int, hold: float, by := 0) -> void:
	grub.hp = maxi(0, grub.hp - much)
	grub.bored = 0.0
	if grub.hp <= 0:
		_mood("beaten")
		_say("won", grub.at, by)
	elif hold > 0.0:
		grub.stun = STUN_AGAIN
		grub.hold = hold
		_mood("stunned")


# ---------------------------------------------------------------- Traps

func _clear_traps() -> void:
	_poses.clear()
	_beat.clear()
	_safe = 0.0
	if world != null:
		world.set_creatures(PackedVector3Array())


## Knocks it along the floor, so that a gate that fell on it ends up between it and the goblins.
func _shove(way: Vector3) -> void:
	way.y = 0.0
	if way.length() < 0.001:
		return
	for i in 3:
		var to: Vector3 = grub.at + way.normalized() * 0.5
		if world.land_distance(to) < 0.3 or zone(to) == Depths.Zone.SAFE:
			break
		grub.at = to
	_way.clear()


## Whatever players built from the normal parts: a creature presses trip plates, and is hurt by
## anything that falls or swings into it and by a drop hammer coming down.
func _traps(delta: float) -> void:
	if grub.is_empty() or grub.mood in ["emerge", "beaten", "leave"]:
		_clear_traps()
		return
	world.set_creatures(PackedVector3Array([grub.at]))
	_safe = maxf(0.0, _safe - delta)
	var was := _poses
	_poses = {}
	for id: int in world.parts_around(grub.at, 2.5):
		_poses[id] = world.pose(id)
	for id: int in world.parts_around(grub.at, 0.45):
		if _safe > 0.0 or not was.has(id) or was[id] == _poses[id]:
			continue
		# How fast the part is moving where it touches.
		var here: Vector3 = _poses[id].affine_inverse() * grub.at
		var moved: Vector3 = grub.at - was[id] * here
		var fast := moved.length() / maxf(delta, 0.001)
		if fast >= CRUSH_FROM:
			_safe = CRUSH_AGAIN
			_shove(moved)
			_say("crushed", grub.at)
			_hurt(3 if fast >= CRUSH_HARD else 2, CRUSH_HOLD)
			return
	var over := {}
	for id: int in world.parts_around(grub.at, POUND_REACH):
		var beats: float = world.beats(id)
		if beats <= 0.0:
			continue
		over[id] = float(_beat.get(id, 0.5)) + beats * delta
		if over[id] >= 1.0:
			over[id] -= 1.0
			_say("pounded", grub.at)
			_hurt(POUND, CRUSH_HOLD)
			if grub.hp <= 0:
				break
	_beat = over


# ---------------------------------------------------------------- The grub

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
	put_grub(best)


func put_grub(at: Vector3) -> void:
	grub = {"hp": GRUB_HEALTH, "at": at, "face": Vector3.FORWARD, "mood": "emerge", "t": 0.0, "prey": 0, "part": 0, "bored": 0.0, "stun": 0.0, "hold": STUN}
	_way.clear()
	_think = 0.0
	_say("emerge", at)


func _mood(mood: String) -> void:
	grub.mood = mood
	grub.t = 0.0


func _gone() -> void:
	grub = {}
	_way.clear()
	_clear_traps()
	pressure = 0.0
	calm = PRACTICE_CALM if practice.has_volume() else CALM


func _live(delta: float) -> void:
	grub.t += delta
	grub.stun = maxf(0.0, grub.stun - delta)
	match grub.mood:
		"emerge":
			if grub.t >= 1.2:
				_mood("hunt")
		"hunt":
			_hunt(delta)
		"windup":
			if not _prey_ok(grub.prey):
				_mood("hunt")
			elif grub.t >= WIND_UP:
				if _chest(grub.prey).distance_to(grub.at) <= BITE_REACH:
					bite(grub.prey, grub.at)
				else:
					_say("miss", grub.at, grub.prey)
				_mood("recover")
			else:
				_face(_chest(grub.prey))
		"recover":
			if grub.t >= 1.1:
				_mood("hunt")
		"stunned":
			if grub.t >= grub.hold:
				_mood("hunt")
		"gnaw":
			if world.part(grub.part).is_empty() or world.is_jammed(grub.part):
				grub.part = 0
				_mood("hunt")
			elif grub.t >= GNAW:
				if world.jam(grub.part):
					_say("jam", world.pose(grub.part).origin)
				grub.part = 0
				_mood("recover")
		"beaten", "leave":
			if grub.t >= 1.6:
				_gone()


func _chest(who: int) -> Vector3:
	return _players[who] + Vector3.UP * 0.6


func _prey_ok(who: int) -> bool:
	return _players.has(who) and not is_down(who) and zone(_players[who]) != Depths.Zone.SAFE


func _face(at: Vector3) -> void:
	var way: Vector3 = at - grub.at
	if way.length() > 0.05:
		grub.face = way.normalized()


## Picks what to go for: a goblin close by, then a machine (the loudest first), then any goblin.
func _choose() -> Vector3:
	grub.prey = 0
	grub.part = 0
	var near := 0
	var near_far := FAR
	for who: int in _players:
		var far: float = _players[who].distance_to(grub.at)
		if far < near_far and _prey_ok(who):
			near = who
			near_far = far
	if near == 0 or near_far > SMELLS:
		var best := -INF
		for id: int in world.ids():
			if not world.can_wedge(id) or world.is_jammed(id):
				continue
			# A gate or lift that hangs still gives nothing away.
			if world.part(id).k in ["hinge", "winch", "ram"] and world.machine_noise(id) <= 0.0:
				continue
			var at: Vector3 = world.pose(id).origin
			var far: float = at.distance_to(grub.at)
			if far > FAR or zone(at) == Depths.Zone.SAFE:
				continue
			var worth: float = world.machine_noise(id) * 4.0 - far
			if worth > best:
				best = worth
				grub.part = id
		if grub.part != 0:
			return world.pose(grub.part).origin
	grub.prey = near
	return _chest(near) if near != 0 else Vector3.INF


func _hunt(delta: float) -> void:
	_think -= delta
	if _think <= 0.0:
		_think = 0.6
		var goal := _choose()
		_next = 0
		_way = world.crawl_path(grub.at, goal) if goal != Vector3.INF else PackedVector3Array()
		if not _way.is_empty() and _way[-1].distance_to(goal) > 1.6:
			_think = 1.5  # Something is in the way, and looking everywhere takes longest.
	grub.bored += delta
	# Only what it can crawl to is in danger, so a shut gate protects what is behind it.
	if not _way.is_empty():
		var end: Vector3 = _way[-1]
		var left := 0.0
		var from: Vector3 = grub.at
		for i in range(_next, _way.size()):
			left += from.distance_to(_way[i])
			from = _way[i]
		if grub.prey != 0 and _prey_ok(grub.prey):
			var chest := _chest(grub.prey)
			if chest.distance_to(grub.at) <= BITE_FROM and end.distance_to(chest) <= 1.2 and left <= 3.0:
				grub.bored = 0.0
				_mood("windup")
				_say("windup", grub.at, grub.prey)
				return
		elif grub.part != 0 and not world.part(grub.part).is_empty():
			var reach: float = World.size_of(world.part(grub.part)).length() * 0.5 + 0.7
			if world.pose(grub.part).origin.distance_to(grub.at) <= reach:
				grub.bored = 0.0
				_face(world.pose(grub.part).origin)
				_mood("gnaw")
				_say("gnaw", grub.at)
				return
	var go := SPEED * delta
	while go > 0.0 and _next < _way.size():
		var to: Vector3 = _way[_next]
		# It never comes up to where it is safe.
		if zone(to) == Depths.Zone.SAFE:
			break
		var far: float = to.distance_to(grub.at)
		if far > 0.05:
			_face(to)
		grub.at = grub.at.move_toward(to, go)
		go -= far
		if far <= go + 0.001 or grub.at.is_equal_approx(to):
			_next += 1
		grub.bored = maxf(0.0, grub.bored - delta * 0.5)
	if grub.bored >= PATIENCE:
		_mood("leave")
		_say("leave", grub.at)


# ---------------------------------------------------------------- Saves and guests

static func _list(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _vector(value: Variant) -> Vector3:
	if value is Array and value.size() == 3 and value.all(func(v: Variant) -> bool: return v is float or v is int):
		return Vector3(value[0], value[1], value[2])
	return Vector3.INF


func save() -> Dictionary:
	var out := {"pressure": pressure, "focus": _list(focus), "warning": warning, "calm": calm}
	if practice.has_volume():
		out.practice = [_list(practice.position), _list(practice.size)]
	if not grub.is_empty() and grub.mood not in ["beaten", "leave"]:
		out.grub = {"hp": grub.hp, "at": _list(grub.at)}
	if goblins.has(1):
		out.hearts = goblins[1].hp
	return out


## Anything missing or damaged is left out, so older saves load with a quiet deep.
func restore(saved: Variant) -> void:
	reset()
	if not saved is Dictionary:
		return
	pressure = clampf(float(saved.get("pressure", 0.0)), 0.0, WAKE_AT)
	warning = clampf(float(saved.get("warning", -1.0)), -1.0, WARNING)
	calm = clampf(float(saved.get("calm", 0.0)), 0.0, CALM)
	var heard := _vector(saved.get("focus"))
	focus = heard if heard != Vector3.INF else Vector3.ZERO
	var space: Variant = saved.get("practice")
	if space is Array and space.size() == 2 and _vector(space[0]) != Vector3.INF and _vector(space[1]) != Vector3.INF:
		practice = AABB(_vector(space[0]), _vector(space[1]))
	goblins[1] = {"hp": clampi(int(saved.get("hearts", HEARTS)), 1, HEARTS), "quiet": 0.0, "down": -1.0, "swung": 0.0}
	var kept: Variant = saved.get("grub")
	if kept is Dictionary and _vector(kept.get("at")) != Vector3.INF:
		put_grub(_vector(kept.at))
		grub.hp = clampi(int(kept.get("hp", GRUB_HEALTH)), 1, GRUB_HEALTH)
		_mood("hunt")
		events.clear()


## All that a screen needs, ten times a second.
func picture() -> Dictionary:
	var hearts := {}
	for who: int in goblins:
		hearts[who] = [goblins[who].hp, goblins[who].down]
	var out := {"warning": warning, "pressure": pressure, "hearts": hearts, "grub": {}}
	if not grub.is_empty():
		out.grub = {"at": grub.at, "face": grub.face, "mood": grub.mood, "hp": grub.hp}
	return out
