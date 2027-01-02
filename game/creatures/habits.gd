extends RefCounted
## What sets each kind of creature apart. Only the host runs this, as part of den.gd.
##
## The Rock-Borer Grub is after machines. It walks past a goblin to get at one that runs, until it is hit.
## The Silk-Stalker is blind. It hears goblins move, and picks on one who is alone. It follows along the
## ceiling behind them for a while, moving when they move, then creeps over their head and drops. It spins webs over machines. Steam and work-lamps send it running.
## The Ironback Delver keeps to the floor. It charges in a straight line and is dazed if it hits a wall.
## It batters its way through plain oak, its plates turn light hits from the front, and iron stops it.
## Once badly hurt, the first two run off to lick their wounds and come back stronger. A delver never runs.

const Depths := preload("res://creatures/depths.gd")

const HUSH := 1.5  # Seconds of standing still before the stalker loses a goblin.
const TOUCH := 1.6  # It feels anything this near.
const CEILING := 7.0
const OVER := 1.1  # How nearly above its prey it has to be.
const HANG := 1.0  # Seconds it hangs over its prey before it drops.
const AIM := 0.55  # For this much of that time it still follows the prey.
const LANDS_ON := 1.25
const LIGHT := 6.0
const PANIC := 3.0
const PANIC_FAST := 1.7
const SCRAPE := 1.0
const RUSH := 6.5
const RUSH_FROM := 3.0
const RUSH_MOST := 9.0
const SKID_MOST := 16.0
const DAZED := 2.5
const BATTER := 0.9  # Seconds between its blows on oak.
const BLOWS := 2
const GRUDGE := 7.0  # Seconds that a hit keeps its mind on goblins.
const WRECKER := 3.5  # A goblin this near matters more to a grub than a machine that runs.
const COMPANY := 5.0
const COMPANY_COSTS := 8.0  # A goblin with a friend beside them counts as this much further off.
const STALKS := 5.0  # Seconds the stalker follows somebody before it goes for them.
const BEHIND := 3.5
const RUNS_AT := 2  # Strength left when it runs.
const RUN_FAST := 1.6
const RUNS_FOR := 7.0
const HEAL_EVERY := 3.0
const HEALS := 2
const OAK := ["beam", "deck", "stairs", "guardrail", "ladder"]

var den: RefCounted  # den.gd
var webs: Dictionary = {}  # Machines that are wedged with silk


func reset() -> void:
	webs.clear()


func step() -> void:
	for id: int in webs.keys():
		if not den.world.is_jammed(id):
			webs.erase(id)


## Runs the moods that only some creatures have. False if den.gd should go on as usual.
func live(beast: Dictionary, delta: float) -> bool:
	if beast.kind == "stalker" and beast.mood in ["hunt", "gnaw", "windup", "pounce"]:
		beast.look -= delta
		if beast.look <= 0.0:
			beast.look = 0.3
			var lamp := lit(beast.at)
			if lamp != Vector3.INF:
				panic(beast, lamp)
	if beast.kind == "stalker" and beast.mood == "hunt" and beast.prey != 0:
		beast.stalk += delta
	match beast.mood:
		"flee":
			den.go(beast, den.KINDS[beast.kind].speed * RUN_FAST * (1.0 - beast.slow) * delta)
			if beast.next >= beast.way.size() or beast.t >= RUNS_FOR:
				den._mood(beast, "lick")
		"lick":
			# It can be found and finished here. Left alone, it gets its strength back.
			if beast.t >= HEAL_EVERY:
				beast.hp += 1
				beast.healed += 1
				den._mood(beast, "lick" if beast.healed < HEALS else "hunt")
				if beast.mood == "hunt":
					beast.angry = GRUDGE
					den._say("back", beast.at, 0, {"kind": beast.kind})
		"panic":
			den.go(beast, den.KINDS[beast.kind].speed * PANIC_FAST * delta)
			if beast.t >= PANIC:
				den._mood(beast, "hunt")
		"pounce": _pounce(beast)
		"scrape":
			if not den._prey_ok(beast.prey):
				den._mood(beast, "hunt")
			elif beast.t < SCRAPE * AIM:
				den._face(beast, den._chest(beast.prey))
			elif beast.t >= SCRAPE:
				beast.run = Vector3(beast.face.x, 0.0, beast.face.z).normalized()
				beast.ran = 0.0
				beast.skid = false
				den._mood(beast, "rush")
				den._say("rush", beast.at)
		"rush": _rush(beast, delta)
		"batter": _batter(beast)
		_: return false
	return true


## Whether it knows that a goblin is there.
func notices(beast: Dictionary, who: int) -> bool:
	if beast.kind != "stalker":
		return true
	return den.goblins[who].still < HUSH or den._players[who].distance_to(beast.at) < TOUCH


## How near a goblin has to be to matter more to it than a machine.
func minds(beast: Dictionary) -> float:
	return WRECKER if beast.kind == "grub" and beast.angry <= 0.0 else den.SMELLS


## How much further off a goblin seems to it than they are.
func put_off(beast: Dictionary, who: int) -> float:
	if beast.kind != "stalker":
		return 0.0
	for other: int in den._players:
		if other != who and not den.is_down(other) and den._players[other].distance_to(den._players[who]) < COMPANY:
			return COMPANY_COSTS
	return 0.0


## Badly hurt, it runs for it, once. With nowhere to run it fights on. True if it ran.
func breaks(beast: Dictionary) -> bool:
	if beast.kind == "delver" or beast.fled or beast.hp > RUNS_AT:
		return false
	beast.fled = true
	var best := Vector3.INF
	var worth: float = _nearest(beast.at) + 3.0
	var spots: PackedVector3Array = den.world.crawl_spots(beast.at, 4.0, 16.0)
	for i in range(0, spots.size(), maxi(1, spots.size() / 60)):
		var far := _nearest(spots[i])
		if far > worth and den.zone(spots[i]) != Depths.Zone.SAFE and dares(beast, spots[i]):
			worth = far
			best = spots[i]
	if best == Vector3.INF:
		beast.angry = GRUDGE
		return false
	beast.way = den.world.crawl_path(beast.at, best)
	beast.next = 0
	beast.prey = 0
	beast.part = 0
	beast.healed = 0
	beast.stalk = 0.0
	den._mood(beast, "flee")
	den._say("flee", beast.at, 0, {"kind": beast.kind})
	return true


## How far the nearest goblin is from a place.
func _nearest(at: Vector3) -> float:
	var far := 40.0
	for who: int in den._players:
		far = minf(far, den._players[who].distance_to(at))
	return far


## Where the stalker hangs while it follows somebody: on the ceiling behind them.
## INF once it has followed for long enough, or if they walk right under it.
func _shadow(beast: Dictionary) -> Vector3:
	var feet: Vector3 = den._players[beast.prey]
	if beast.stalk >= STALKS or beast.angry > 0.0 or Vector2(feet.x - beast.at.x, feet.z - beast.at.z).length() < 0.8:
		return Vector3.INF
	if ceiling(feet) == Vector3.INF:
		return Vector3.INF
	for far: float in [BEHIND, BEHIND * 0.7]:
		var spot := ceiling(feet - den.goblins[beast.prey].heads * far)
		if spot != Vector3.INF:
			return spot
	return beast.at  # A wall behind them, so it waits where it is.


## Whether it dares to go to a place.
func dares(beast: Dictionary, at: Vector3) -> bool:
	return beast.kind != "stalker" or lit(at) == Vector3.INF


## The way to what it is after. The stalker goes to the ceiling over a goblin, if it can get there.
func way_to(beast: Dictionary, goal: Vector3) -> PackedVector3Array:
	beast.over = false
	beast.creeps = false
	if beast.kind == "delver":
		return den.world.walk_path(beast.at, goal)
	if beast.kind == "stalker" and beast.prey != 0:
		var shadow := _shadow(beast)
		if shadow != Vector3.INF:
			beast.creeps = true
			den._say("stalk", beast.at, beast.prey, {"kind": beast.kind})
			return den.world.crawl_path(beast.at, shadow)
		var above := ceiling(den._players[beast.prey])
		if above != Vector3.INF:
			var way: PackedVector3Array = den.world.crawl_path(beast.at, above)
			if not way.is_empty() and way[-1].distance_to(above) < 1.0:
				beast.over = true
				return way
	return den.world.crawl_path(beast.at, goal)


## A place to hang from, straight over someone's feet. INF if there is none, or it is too low to drop from.
func ceiling(feet: Vector3) -> Vector3:
	var up := 1.0
	while up < CEILING:
		if den.world.land_distance(feet + Vector3.UP * up) < 0.35:
			return feet + Vector3.UP * (up - 0.1) if up >= 2.1 else Vector3.INF
		up += 0.25
	return Vector3.INF


## Starts a creature's own kind of attack. False if it can't yet.
func attacks(beast: Dictionary) -> bool:
	if beast.prey == 0 or not den._prey_ok(beast.prey):
		return false
	var chest: Vector3 = den._chest(beast.prey)
	var to: Vector3 = chest - beast.at
	var flat := Vector2(to.x, to.z).length()
	if beast.kind == "stalker" and beast.over and flat <= OVER and to.y < -1.0 and den.arms.clear(beast.at, chest):
		beast.mark = den._players[beast.prey]
		beast.stalk = 0.0
		den._mood(beast, "pounce")
	elif beast.kind == "delver" and flat >= RUSH_FROM and flat <= RUSH_MOST - 1.0 and absf(to.y) < 1.0 and _open_floor(beast.at, chest):
		den._face(beast, chest)
		den._mood(beast, "scrape")
	else:
		return false
	beast.bored = 0.0
	den._say("windup", beast.at, beast.prey, {"kind": beast.kind})
	return true


func _pounce(beast: Dictionary) -> void:
	if beast.t < HANG * AIM and den._players.has(beast.prey):
		beast.mark = den._players[beast.prey]
	if beast.t < HANG:
		return
	# It drops on where the goblin was, so a quick step aside is enough.
	var down := foot(beast.mark + Vector3.UP * 0.8)
	beast.at = down if down != Vector3.INF else beast.mark + Vector3.UP * 0.4
	beast.way.clear()
	den._mood(beast, "recover")
	den._say("thud", beast.at)
	var who: int = beast.prey
	if not den._prey_ok(who) or den._chest(who).distance_to(beast.at) > LANDS_ON:
		den._say("miss", beast.at, who)
	elif den.arms.blocks(who, beast.at):
		den._say("gong", den._chest(who), who)
		den.hurt(beast, 0, den.arms.GONG_HOLD, who)
	else:
		den.bite(who, beast.at)


func panic(beast: Dictionary, from: Vector3) -> void:
	if not den.fights(beast) or beast.mood == "emerge":
		return
	var best := Vector3.INF
	var worth := -INF
	var spots: PackedVector3Array = den.world.crawl_spots(beast.at, 3.0, 9.0)
	for i in range(0, spots.size(), maxi(1, spots.size() / 40)):
		var far: float = spots[i].distance_to(from) - (6.0 if lit(spots[i]) != Vector3.INF else 0.0)
		if far > worth and den.zone(spots[i]) != Depths.Zone.SAFE:
			worth = far
			best = spots[i]
	beast.way = den.world.crawl_path(beast.at, best) if best != Vector3.INF else PackedVector3Array()
	beast.next = 0
	beast.prey = 0
	beast.part = 0
	den._mood(beast, "panic")
	den._say("panic", beast.at)


## Where the work-lamp is that shines on a place, or INF.
func lit(at: Vector3) -> Vector3:
	for id: int in den.world.ids():
		if den.world.part(id).k != "work_lamp":
			continue
		var lamp: Vector3 = den.world.pose(id).origin
		var far := lamp.distance_to(at)
		# The last stretch is the lamp itself.
		if far <= LIGHT and den.arms.clear(at, lamp.move_toward(at, minf(0.6, far))):
			return lamp
	return Vector3.INF


## Steam takes silk off at once. Returns whether there was any in the way of it.
func scour(eye: Vector3, way: Vector3, reach: float, by: int) -> bool:
	var any := false
	for id: int in webs.keys():
		var to: Vector3 = den.world.pose(id).origin - eye
		if to.length() <= reach + 0.5 and to.normalized().dot(way) > 0.75:
			webs.erase(id)
			den.world.free_jam(id)
			den._say("freed", den.world.pose(id).origin, by)
			any = true
	return any


# ---------------------------------------------------------------- The delver

## Where its middle is when it stands on the floor near `at`, a step up or down. INF over an edge or in a wall.
func foot(at: Vector3) -> Vector3:
	for i in 18:
		var here := at + Vector3.UP * (0.4 - i * 0.1)
		if den.world.land_distance(here + Vector3.DOWN * 0.42) <= 0.0:
			return here if den.world.land_distance(here) > 0.12 else Vector3.INF
	return Vector3.INF


func _open_floor(from: Vector3, to: Vector3) -> bool:
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var far := way.length()
	var at := from
	for i in int(far / 0.5):
		at = foot(at + way / far * 0.5)
		if at == Vector3.INF:
			return false
		for id in _stops(at):
			if not is_oak(id):
				return false
	return absf(at.y - to.y) < 1.2


## What is in its way: everything but trip plates and oak that has been knocked loose.
func _stops(at: Vector3) -> Array:
	return Array(den.world.parts_around(at, 0.3)).filter(func(id: int) -> bool:
		return den.world.part(id).k != "trip" and not (den.world.is_jammed(id) and is_oak(id)))


func is_oak(id: int) -> bool:
	var part: Dictionary = den.world.part(id)
	return not part.is_empty() and part.k in OAK and int(part.get("tier", 0)) == 0


func _rush(beast: Dictionary, delta: float) -> void:
	if den.arms.in_slime(beast.at):
		beast.skid = true
	var left := RUSH * delta
	while left > 0.0:
		var pace := minf(left, 0.2)
		left -= pace
		beast.ran += pace
		var to := foot(beast.at + beast.run * pace)
		if to == Vector3.INF or den.zone(to) == Depths.Zone.SAFE:
			_crash(beast, "crash")
			return
		for id: int in _stops(to):
			if is_oak(id) and den.world.batter(id):
				den._say("loose", den.world.pose(id).origin)
				beast.ran += 3.0  # Going through it takes some of its speed.
			else:
				_crash(beast, "clank")
				return
		beast.at = to
		for who: int in den._players:
			if den.is_down(who) or den._chest(who).distance_to(beast.at) > 1.0 or den.zone(den._players[who]) == Depths.Zone.SAFE:
				continue
			if den.arms.blocks(who, beast.at):
				den._say("gong", den._chest(who), who)
				den.hurt(beast, 0, DAZED, who)
			else:
				den._mood(beast, "recover")
				den.bite(who, beast.at)
			return
		if beast.ran >= (SKID_MOST if beast.skid else RUSH_MOST):
			if beast.skid:
				_crash(beast, "crash")
			else:
				den._mood(beast, "recover")
			return


func _crash(beast: Dictionary, how: String) -> void:
	beast.way.clear()
	den._say(how, beast.at)
	den.hurt(beast, 0, DAZED)


## Oak in the way of its next step, for it to stop and batter. 0 if there is none.
func oak_ahead(beast: Dictionary, to: Vector3) -> int:
	if beast.kind == "delver":
		for id: int in _stops(to):
			if is_oak(id):
				return id
	return 0


func start_batter(beast: Dictionary, id: int) -> void:
	beast.part = id
	beast.blows = 0
	beast.bored = 0.0
	den._mood(beast, "batter")


func _batter(beast: Dictionary) -> void:
	if not is_oak(beast.part) or den.world.is_jammed(beast.part):
		den._mood(beast, "hunt")
	elif beast.t >= BATTER:
		beast.t = 0.0
		beast.blows += 1
		var at: Vector3 = den.world.pose(beast.part).origin
		if beast.blows < BLOWS:
			den._say("batter", at)
		else:
			den.world.batter(beast.part)
			den._say("loose", at)
			den._mood(beast, "hunt")


## Its plates turn a light hit from the front, unless it is dazed.
func plated(beast: Dictionary, from: Vector3) -> bool:
	if beast.kind != "delver" or beast.mood in ["stunned", "recover"]:
		return false
	var to: Vector3 = from - beast.at
	return Vector2(to.x, to.z).normalized().dot(Vector2(beast.face.x, beast.face.z).normalized()) > 0.2
