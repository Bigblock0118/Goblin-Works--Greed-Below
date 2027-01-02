extends RefCounted
## The goblins' own weapons. Only the host runs this, as part of den.gd.
## Anything thrown, and any slime on the floor, is a plain dictionary here and drawn by arms_view.gd.

const ALL := ["skillet", "boot", "kettle", "jar", "keg"]
const TITLES := {
	"skillet": "Cast-Iron Skillet & Pot-Lid", "boot": "Spring-Boot Launcher", "kettle": "Screaming Kettle",
	"jar": "Marsh-Slime Jar", "keg": "Blasting Keg",
}
const HINTS := {
	"skillet": "Left click: clang  •  Hold right click: block with the lid",
	"boot": "Left click: fire the boot. It kicks back!",
	"kettle": "Hold left click: steam. Let go to boil up again",
	"jar": "Left click: throw. Slime holds what walks in it  •  0: keg",
	"keg": "Left click: light and throw, then RUN  •  0: jar",
}
const EVERY := {"skillet": 0.6, "boot": 2.2, "kettle": 0.4, "jar": 1.0, "keg": 1.5}  # Seconds.

const SKILLET_REACH := 2.9
const SKILLET_HOLD := 1.1
const GONG_HOLD := 1.6  # A bite on the lid leaves the biter reeling.
const BOOT_REACH := 9.0
const BOOT_WIDE := 0.8
const BOOT_SHOVE := 3.0
const STEAM_REACH := 5.0
const STEAM_MOST := 8  # Puffs in a full kettle.
const STEAM_BACK := 1.1  # Seconds to boil up one more, once it is let go.
const SLIME_WIDE := 1.7
const SLIME_LASTS := 20.0
const SLIME_HOLDS := 0.85  # How much of its speed a creature loses.
const FUSE := 2.6
const BLAST := 3.5
const BLAST_HURT := 4
const BLAST_DIG := 1.25
const BLAST_LOUD := 30.0
const MOST_THROWN := 8

var den: RefCounted  # den.gd
var thrown: Array[Dictionary] = []  # k, id, at, vel, left, by
var slimes: Array[Dictionary] = []  # at, left

var _next_id := 1
var _busy: Dictionary = {}  # Player -> seconds until the next use
var _steam: Dictionary = {}  # Player -> puffs left
var _boil: Dictionary = {}  # Player -> seconds until the next puff is ready
var _guard: Dictionary = {}  # Player -> [which way the lid faces, seconds left]


func reset() -> void:
	thrown.clear()
	slimes.clear()
	_busy.clear()
	_steam.clear()
	_boil.clear()
	_guard.clear()


## How many a player has: -1 is as many as they like.
static func count(stock: Dictionary, weapon: String) -> int:
	if not bool(stock.get("gated", false)):
		return -1
	return int(stock.get({"skillet": "skillet_tier", "boot": "boot_tier", "kettle": "kettle_tier", "jar": "slime_jars", "keg": "kegs"}[weapon], 0))


func steam_of(who: int) -> int:
	return int(_steam.get(who, STEAM_MOST))


## Returns why it did nothing, or "".
func use(by: int, weapon: String, eye: Vector3, way: Vector3) -> String:
	if not weapon in ALL or not den.goblins.has(by) or not eye.is_finite() or not way.is_finite() or way.length() < 0.5:
		return "Unknown command."
	if den.is_down(by):
		return "You can't do that from down there."
	if float(_busy.get(by, 0.0)) > 0.0 or eye.distance_to(den._players[by]) > 3.0:
		return ""
	if weapon in ["jar", "keg"] and thrown.size() >= MOST_THROWN:
		return "Wait for the last ones to land."
	if weapon == "kettle" and steam_of(by) <= 0:
		return ""
	var refused: String = den.world.execute({"c": "use_weapon", "k": weapon}, by)
	if refused != "":
		return refused
	way = way.normalized()
	# A little short, so that a guest who is late is not refused every other time.
	_busy[by] = EVERY[weapon] * (0.8 if by != 1 else 1.0)
	match weapon:
		"skillet": _clang(by, eye, way)
		"boot": _kick(by, eye, way)
		"kettle": _puff(by, eye, way)
		"jar": _throw("jar", by, eye, way * 9.0 + Vector3.UP * 2.5)
		"keg": _throw("keg", by, eye, way * 6.5 + Vector3.UP * 2.5)
	return ""


func guard(by: int, up: bool, way: Vector3) -> void:
	if not up or not way.is_finite() or den.is_down(by):
		_guard.erase(by)
	elif den.world.execute({"c": "use_weapon", "k": "skillet"}, by) == "":
		_guard[by] = [way, 0.6]  # The player keeps saying so for as long as it is up.


## Whether a player's lid is between them and something at `from`.
func blocks(who: int, from: Vector3) -> bool:
	if not _guard.has(who):
		return false
	var to: Vector3 = from - den._players[who]
	var way: Vector3 = _guard[who][0]
	to.y = 0.0
	way.y = 0.0
	return to.length() < 0.2 or way.normalized().dot(to.normalized()) > 0.35


func _clang(by: int, eye: Vector3, way: Vector3) -> void:
	var beast: Dictionary = den.in_front(eye, way, SKILLET_REACH + den.lag(by))
	den._say("clang", eye, by, {"hit": not beast.is_empty()})
	if not beast.is_empty():
		den.hurt(beast, 0 if den.habits.plated(beast, eye) else 1, SKILLET_HOLD if beast.stun <= 0.0 else 0.0, by)


func _kick(by: int, eye: Vector3, way: Vector3) -> void:
	var best := {}
	var reach := BOOT_REACH
	for beast: Dictionary in den.beasts:
		var along: float = (beast.at - eye).dot(way)
		if den.fights(beast) and along > 0.0 and along < reach and (eye + way * along).distance_to(beast.at) <= BOOT_WIDE + den.lag(by) * 0.4:
			if clear(eye, beast.at):
				best = beast
				reach = along
	den._say("boot", eye, by, {"way": way, "far": reach})
	if not best.is_empty():
		den.shove(best, way, BOOT_SHOVE)
		den.hurt(best, 2, 1.0, by)


func _puff(by: int, eye: Vector3, way: Vector3) -> void:
	_steam[by] = steam_of(by) - 1
	_boil[by] = STEAM_BACK * 1.5
	den._say("steam", eye, by, {"way": way})
	den.habits.scour(eye, way, STEAM_REACH, by)
	for beast: Dictionary in den.beasts:
		var to: Vector3 = beast.at - eye
		if not den.fights(beast) or to.length() > STEAM_REACH or to.normalized().dot(way) < 0.8 or not clear(eye, beast.at):
			continue
		beast.scald += 1
		den.shove(beast, way, 0.5)
		den.hurt(beast, 1 if beast.scald % 3 == 0 else 0, 0.5, by)
		if beast.kind == "stalker":
			den.habits.panic(beast, eye)


func _throw(what: String, by: int, eye: Vector3, vel: Vector3) -> void:
	thrown.append({"k": what, "id": _next_id, "at": eye, "vel": vel, "left": FUSE if what == "keg" else 6.0, "by": by})
	_next_id += 1
	den._say("throw", eye, by)


## Whether nothing solid is between two points.
func clear(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to) / 0.3)
	for i in range(1, steps):
		var at := from.lerp(to, float(i) / steps)
		if den.world.land_distance(at) <= 0.0 or not den.world.parts_around(at, 0.03).is_empty():
			return false
	return true


func step(delta: float) -> void:
	for who: int in _busy:
		_busy[who] = maxf(0.0, _busy[who] - delta)
	for who: int in _boil.keys():
		_boil[who] -= delta
		if _boil[who] <= 0.0:
			_boil[who] = STEAM_BACK
			_steam[who] = steam_of(who) + 1
			if _steam[who] >= STEAM_MOST:
				_boil.erase(who)
	for who: int in _guard.keys():
		_guard[who][1] -= delta
		if _guard[who][1] <= 0.0:
			_guard.erase(who)
	for thing: Dictionary in thrown.duplicate():
		_fly(thing, delta)
	for slime: Dictionary in slimes:
		slime.left -= delta
	slimes.assign(slimes.filter(func(slime: Dictionary) -> bool: return slime.left > 0.0))
	for beast: Dictionary in den.beasts:
		beast.slow = SLIME_HOLDS if in_slime(beast.at) else 0.0


func in_slime(at: Vector3) -> bool:
	return slimes.any(func(slime: Dictionary) -> bool:
		return absf(at.y - slime.at.y) < 1.2 and Vector2(at.x - slime.at.x, at.z - slime.at.z).length() < SLIME_WIDE)


func _fly(thing: Dictionary, delta: float) -> void:
	thing.left -= delta
	thing.vel += Vector3.DOWN * 11.5 * delta
	var to: Vector3 = thing.at + thing.vel * delta
	var beast_hit: bool = den.beasts.any(func(beast: Dictionary) -> bool: return den.fights(beast) and beast.at.distance_to(to) < 0.6)
	var hit: bool = den.world.land_distance(to) < 0.12 or not den.world.parts_around(to, 0.1).is_empty()
	if thing.k == "jar":
		if hit or beast_hit or thing.left <= 0.0:
			thrown.erase(thing)
			_splat(thing.at)
		else:
			thing.at = to
		return
	if hit:
		# It thuds, rolls a little and stops. It falls on if the floor is gone.
		thing.vel = Vector3(thing.vel.x * 0.5, absf(thing.vel.y) * 0.25, thing.vel.z * 0.5)
		if thing.vel.length() < 0.6:
			thing.vel = Vector3.ZERO
	else:
		thing.at = to
	if thing.left <= 0.0:
		thrown.erase(thing)
		_blast(thing.at, thing.by)


func _splat(at: Vector3) -> void:
	var floor_at := at
	for i in 24:
		if den.world.land_distance(floor_at) < 0.08:
			break
		floor_at.y -= 0.15
	slimes.append({"at": floor_at, "left": SLIME_LASTS})
	if slimes.size() > 12:
		slimes.pop_front()
	den._say("splat", floor_at)


func _blast(at: Vector3, by: int) -> void:
	for beast: Dictionary in den.beasts:
		if den.fights(beast) and beast.at.distance_to(at) <= BLAST:
			den.shove(beast, beast.at - at, 2.5)
			den.hurt(beast, BLAST_HURT, 1.5, by)
	# Everyone near it is black with soot and thrown about, but it costs nobody a heart.
	for who: int in den._players:
		if den._players[who].distance_to(at) <= BLAST:
			den._say("soot", at, who)
	den.world.execute({"c": "dig", "p": at, "size": BLAST_DIG}, by)
	den.hear(at, BLAST_LOUD)
	den._say("blast", at, by)


func picture() -> Dictionary:
	var out := {"thrown": [], "slimes": [], "steam": {}, "lids": _guard.keys()}
	for thing: Dictionary in thrown:
		out.thrown.append([thing.id, thing.k, thing.at, thing.left])
	for slime: Dictionary in slimes:
		out.slimes.append([slime.at, slime.left])
	for who: int in _steam:
		out.steam[who] = _steam[who]
	return out
