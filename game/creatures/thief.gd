extends RefCounted
## The Swagback: a small creature that never bites. It is after what machines and stores hold.
## Only the host runs this, as part of den.gd.
##
## It won't go near a store that a goblin stands by. With a load on its back it runs off and hides,
## and runs again the first times it is found. Any hit makes it drop everything.
## Left alone it grows tired of its loot, so the goods always come back (factory/rules/src/loot.rs).

const Depths := preload("res://creatures/depths.gd")
const World := preload("res://world.gd")

const KIND := "swagback"
const LOAD := 4
const GUARD := 3.0  # A goblin this near to a store keeps it away.
const RUMMAGE := 1.6  # Seconds at a store before it has its load.
const RUN := 1.5  # Times its usual speed. A goblin who sprints is faster.
const RUN_MOST := 9.0
const FOUND := 3.5
const BOLTS := 2  # How many more times it runs once it is found.
const MUNCH := 4.0  # It can be heard this often while it hides.
const TIRES := 90.0  # Seconds until it leaves its loot behind.
const WAITS := 25.0  # Seconds it looks for something to take.

var den: RefCounted  # den.gd
var _had := false  # Whether any was missing at the last look.


func reset() -> void:
	_had = false


## Whether there is anything in the deep to take, near enough to a place.
func tempted(from: Vector3) -> bool:
	return den.world.loot().y == 0 and _best(from, false) != 0


## Nothing stays lost: with no thief left to hold it, the loot comes back.
func step() -> void:
	if den.world.loot().y <= 0:
		return
	for beast: Dictionary in den.beasts:
		if beast.kind == KIND and den.fights(beast):
			return
	_give_back(0, den.focus, "left")


## Runs all of a thief's moods but those that every creature has. False if den.gd should go on as usual.
func live(beast: Dictionary, delta: float) -> bool:
	if beast.kind != KIND:
		return false
	match beast.mood:
		"hunt": _look_for_loot(beast, delta)
		"rummage": _rummage(beast)
		"scurry":
			den.go(beast, den.KINDS[KIND].speed * RUN * (1.0 - beast.slow) * delta)
			if beast.next >= beast.way.size() or beast.t >= RUN_MOST:
				den._mood(beast, "hoard")
		"hoard": _hide(beast, delta)
		_: return false
	return true


## Called when something hurts a creature.
func hurt(beast: Dictionary, by: int) -> void:
	if beast.kind == KIND and den.world.loot().y > 0:
		beast.fled = true  # It has had enough, and won't try again.
		_give_back(by, beast.at, "won_back")


func _give_back(by: int, at: Vector3, how: String) -> void:
	var loot: Vector2i = den.world.loot()
	if den.world.return_loot(by):
		den._say(how, at, by, {"kind": KIND, "cargo": loot.x, "count": loot.y})


func _look_for_loot(beast: Dictionary, delta: float) -> void:
	if den.world.loot().y > 0:  # From a save.
		den._mood(beast, "hoard")
		return
	beast.bored += delta
	if beast.fled or beast.bored >= WAITS:
		den._mood(beast, "leave")
		den._say("leave", beast.at, 0, {"kind": KIND})
		return
	beast.think -= delta
	if beast.think <= 0.0:
		beast.think = 1.0
		beast.part = _best(beast.at, true)
		beast.next = 0
		beast.way = den.world.crawl_path(beast.at, den.world.pose(beast.part).origin) if beast.part != 0 else PackedVector3Array()
	if beast.part == 0 or den.world.part(beast.part).is_empty():
		return
	if _reaches(beast):
		den._face(beast, den.world.pose(beast.part).origin)
		den._mood(beast, "rummage")
		den._say("gnaw", beast.at, 0, {"kind": KIND})
		return
	den.go(beast, den.KINDS[KIND].speed * (1.0 - beast.slow) * delta)


func _reaches(beast: Dictionary) -> bool:
	var reach: float = World.size_of(den.world.part(beast.part)).length() * 0.5 + 0.6
	return den.world.pose(beast.part).origin.distance_to(beast.at) <= reach


func _rummage(beast: Dictionary) -> void:
	if den.world.part(beast.part).is_empty() or den.world.tempting(beast.part).y == 0 or _guarded(beast.part):
		beast.think = 0.0
		den._mood(beast, "hunt")
	elif beast.t >= RUMMAGE and den.world.swipe(beast.part, LOAD):
		var loot: Vector2i = den.world.loot()
		den._say("swipe", beast.at, 0, {"kind": KIND, "cargo": loot.x, "count": loot.y})
		beast.part = 0
		beast.healed = 0
		beast.stalk = 0.0
		_run_off(beast)


func _hide(beast: Dictionary, delta: float) -> void:
	beast.stalk += delta  # How long it has had its loot hidden.
	if beast.stalk >= TIRES:
		_give_back(0, beast.at, "left")
		den._mood(beast, "leave")
		return
	beast.look -= delta
	if beast.look <= 0.0:
		beast.look = MUNCH
		den._say("munch", beast.at, 0, {"kind": KIND})
	if beast.healed < BOLTS and beast.t > 0.6:
		for who: int in den._players:
			if den._prey_ok(who) and den._players[who].distance_to(beast.at) < FOUND and den.arms.clear(beast.at, den._chest(who)):
				beast.healed += 1
				den._say("bolt", beast.at, who, {"kind": KIND})
				_run_off(beast)
				return


## Off to wherever goblins are furthest from, and can't see it if possible.
func _run_off(beast: Dictionary) -> void:
	var best := Vector3.INF
	var worth := -INF
	var spots: PackedVector3Array = den.world.crawl_spots(beast.at, 5.0, 18.0)
	for i in range(0, spots.size(), maxi(1, spots.size() / 30)):
		if den.zone(spots[i]) == Depths.Zone.SAFE:
			continue
		var far := 30.0
		for who: int in den._players:
			var gap: float = den._players[who].distance_to(spots[i])
			if gap < 25.0 and den.arms.clear(spots[i], den._chest(who)):
				gap -= 5.0
			far = minf(far, gap)
		if far > worth:
			worth = far
			best = spots[i]
	beast.next = 0
	beast.way = den.world.crawl_path(beast.at, best) if best != Vector3.INF else PackedVector3Array()
	den._mood(beast, "scurry")


func _guarded(id: int) -> bool:
	var at: Vector3 = den.world.pose(id).origin
	for who: int in den._players:
		if not den.is_down(who) and den._players[who].distance_to(at) < GUARD:
			return true
	return false


## The machine or store in the deep that is most worth the walk. 0 if there is none.
func _best(from: Vector3, minds_goblins: bool) -> int:
	var best := 0
	var worth := -INF
	for id: int in den.world.ids():
		var count: int = den.world.tempting(id).y
		if count == 0:
			continue
		var at: Vector3 = den.world.pose(id).origin
		var far := at.distance_to(from)
		if far > den.FAR or den.zone(at) == Depths.Zone.SAFE or minds_goblins and _guarded(id):
			continue
		if mini(count, LOAD) * 3.0 - far > worth:
			worth = mini(count, LOAD) * 3.0 - far
			best = id
	return best
