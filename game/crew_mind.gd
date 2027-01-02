extends RefCounted
## What the crew make of what goes on around them. They notice a machine that has stuck, walk over,
## say what is wrong with it in their own words, and cheer when it runs again. When something wakes in
## the deep, the first to hear it shouts, and the others pass it on.
##
## They never mend anything: that is the player's job. Nothing here changes the world, so each player's
## own game can run it. npc.gd does the walking, and this only says where to and what for.

const World := preload("res://world.gd")
const Npc := preload("res://npc.gd")
const Feelings := preload("res://crew_feelings.gd")

const SETTLE := 2.5  # Seconds a machine must be in trouble before anyone stirs. Much of it clears by itself.
const SLOW_SETTLE := 20.0  # The same for one that is only full or out of fuel, which is often no trouble at all.
const HEARS := 32.0  # Metres from which a goblin notices.
const SEEN_AGAIN := 150.0  # Seconds before the same machine is worth another walk.
const STAYS := 16.0  # Seconds it stands over a machine before it gives up.
const SECOND_AFTER := 5.0  # Seconds before another wanders over to give an opinion.
const SECOND_NEAR := 16.0
const REST := 12.0  # Seconds on its rounds between one errand and the next.
const TELLS := 15.0  # Metres at which the player gets a caption.
const SHOUTS := 60.0  # The same for a warning.
const QUIET := 4.5  # Seconds between two captions.
const WAITS := 3.5  # How long a caption waits for its turn before it is stale.
const DEEP_HEARS := 75.0  # Metres from which they feel something wake.
const PASS_ON := 1.1  # Seconds for a warning to get from one goblin to the next.
const SCARED := 45.0  # Seconds after which even a goblin gets used to it.

## How far each thinks a job is, in metres added. Clank can't leave a machine alone, and Grizzle can.
const RELUCTANT := {"clank": 0.0, "splinter": 6.0, "grizzle": 16.0}
const PACE := {"clank": 2.0, "splinter": 2.6, "grizzle": 1.5}
## What each does when it gets there, from GoblinJobs.
const TRIES := {"clank": "hammer", "splinter": "ponder", "grizzle": "boss"}

## What is wrong, as each of them puts it. Whoever reads it should know what to look at. %s is what is in the way.
const SAYS := {
	"jam": {
		"clank": "The %s is in the way. Shift it and she'll turn.",
		"splinter": "It's stuck on the %s! Somebody shove something!",
		"grizzle": "It's the %s. Right in the way, like everything else here.",
	},
	"creature": {
		"clank": "Bite marks. Something's wedged it. Give it a good whack.",
		"splinter": "Something CHEWED this! Hit it till it lets go!",
		"grizzle": "Teeth in my machine. Whack it loose, and watch your back.",
	},
	"gears": {
		"clank": "Two gears, one shaft, opposite ways. One of them has to go.",
		"splinter": "The gears are having a fight!",
		"grizzle": "Your gears are pulling against each other. Pick a side.",
	},
	"weak": {
		"clank": "Too much work, not enough push. Add power, or give it less to do.",
		"splinter": "It's puffed out! It needs a stronger wheel!",
		"grizzle": "You've hung more on it than it can turn.",
	},
	"fast": {
		"clank": "Too fast! Bigger gear on it, before it throws a tooth at me.",
		"splinter": "It's going too fast to work! I know how it feels.",
		"grizzle": "Slow it down. Things that spin like that come off.",
	},
	"route": {
		"clank": "That belt won't run. Look where it goes, and what's in front of it.",
		"splinter": "The belt doesn't get there! I checked. I walked it.",
		"grizzle": "That belt goes nowhere. So does my patience.",
	},
	"full": {
		"clank": "It's full. It has nowhere to put the next one.",
		"splinter": "It's stuffed! Like me after soup!",
		"grizzle": "Full up, and nobody's carting it off.",
	},
	"fuel": {
		"clank": "Fire's out. It wants feeding.",
		"splinter": "It's gone cold! Who's on charcoal?",
		"grizzle": "No fuel, no iron. No iron, no supper.",
	},
}
## The second to turn up has nothing useful to add.
const OPINION := {
	"clank": ["I'd have built it the other way up.", "Mine never did that. Well. Twice."],
	"splinter": ["Have you tried kicking it?", "I didn't touch it! I wasn't even here!"],
	"grizzle": ["In my day we turned it by hand.", "Standing about won't fix it. I've tried."],
}
const MENDED := {
	"clank": ["There she goes! I loosened it for you.", "Ha! Listen to that. Lovely."],
	"splinter": ["It's going! It's GOING!", "One more level!"],
	"grizzle": ["About time.", "Good. Now don't stand there admiring it."],
}
const GIVES_UP := {
	"clank": "I'll think about it. I think better over there.",
	"splinter": "I'm no good at this one. Shout if it explodes!",
	"grizzle": "Your machine, your mess. I've rounds to do.",
}
const NO_WAY := {
	"clank": "I can hear it sulking from here. Can't get to it, though.",
	"splinter": "Something's stuck over there! I can't get to it!",
	"grizzle": "Oi! Your machine's stopped over there!",
}
const WARNS := {
	"clank": "The ground's humming. Ground shouldn't hum!",
	"splinter": "Something's awake down there! Get up here!",
	"grizzle": "Quiet! Hear that? It's awake. Nobody digs.",
}
const PASSES := {
	"clank": "Awake? How awake?!",
	"splinter": "It's awake! Pass it on!",
	"grizzle": "I heard. Stay close, and hats on.",
}
const CALM := {
	"clank": "It's stopped. I'm coming out. Slowly.",
	"splinter": "Gone back to bed! Good idea, that.",
	"grizzle": "It's gone. Back to work.",
}

const IDEA_EVERY := 6.0  # Seconds between two thoughts of doing something other than their rounds.
const IDEA_REST := 100.0  # Seconds on its rounds after one of those.
const NAP := 25.0
const VISIT := 14.0
const PINE := 14.0
const ROW := 9.0
const NEAR_FOE := 7.0
const VISIT_FROM := 35.0
const WISHES := {
	"clank": "I could eat the cauldron. I made the cauldron.",
	"splinter": "Is it supper? Is it nearly supper?",
	"grizzle": "A foreman can't shout on an empty belly.",
}
const GREETS := {
	"clank": "Thought I'd see what you've broken.",
	"splinter": "Brought you a rock! It's a good one.",
	"grizzle": "Still in one piece, then. Good.",
}
## What each has against the others, in turns.
const ROWS := {
	"clank|grizzle": [["clank", "You sat on my blueprints!"], ["grizzle", "Best use they've had!"], ["clank", "Fine! FINE! Draw your own!"]],
	"clank|splinter": [["clank", "Who had my good hammer?"], ["splinter", "It was like that when I found it!"], ["clank", "It was in two bits!"]],
	"grizzle|splinter": [["grizzle", "You ate the last dumpling."], ["splinter", "You weren't looking at it!"], ["grizzle", "I was SAVING it!"]],
}

var feelings := Feelings.new()
var pot := Vector3.INF  # The soup cauldron, if the site has one.
var voices: Node  # For captions. Null says nothing out loud.

var _troubles: Dictionary = {}  # Part id -> {at, why, size, age, seen, done (who has been)}
var _busy: Dictionary = {}  # Npc id -> what it is up to: {kind, id, stage, t}
var _rested: Dictionary = {}  # Npc id -> seconds until it will run another errand.
var _visited: Dictionary = {}  # Part id -> seconds until it is worth another look.
var _said_at := -10.0
var _next: Dictionary = {}  # The caption that waits its turn: {npc, line, from, until, urgent}.
var _now := 0.0
var _count := 0
var _alarm := false
var _alarm_for := 0.0
var _idea_in := IDEA_EVERY
var _bored: Dictionary = {}  # Npc id -> seconds until it will leave its rounds again for its own reasons.
var _heard: Dictionary = {}  # Npc id -> when the warning gets to it. Negative once it has.


## The site on show has changed, and the goblins with it.
func clear() -> void:
	_troubles.clear()
	_busy.clear()
	_rested.clear()
	_visited.clear()
	_heard.clear()
	_bored.clear()
	_next = {}
	_alarm = false


## The short name for what ails a machine, or "" if it is nothing to them.
static func cause(status: String) -> String:
	if status.begins_with("jammed by a creature"):
		return "creature"
	if status.begins_with("jammed by "):
		return "jam"
	if status.begins_with("stuck"):
		return "gears"
	if status.begins_with("too fast"):
		return "fast"
	if status.begins_with("belt ") or status.ends_with("leads nowhere") or status == "out of reach":
		return "route"
	if status in ["full", "output full"] or status.begins_with("full "):
		return "full"
	if status.begins_with("out of c"):
		return "fuel"
	if status.begins_with("no ") or status.begins_with("seam") or status.begins_with("ground") or status.begins_with("dry") or status.begins_with("low ") or status.begins_with("needs "):
		return ""
	return "weak"


## Call each frame for every machine that is blocked or stalled.
func stuck(id: int, at: Vector3, status: String, size: float) -> void:
	if not _troubles.has(id):
		_troubles[id] = {"at": at, "why": status, "size": size, "age": 0.0, "seen": _now, "done": []}
	_troubles[id].why = status
	_troubles[id].seen = _now


## Call each frame, after every `stuck`. `deep` is where something stirs below, or INF.
func think(delta: float, npcs: Array, world: World, player: Vector3, deep: Vector3) -> void:
	_now += delta
	for timers: Dictionary in [_rested, _visited, _bored]:
		for key: Variant in timers.keys():
			timers[key] -= delta
			if timers[key] <= 0.0:
				timers.erase(key)
	_listen(delta, npcs, deep)
	for id: int in _troubles.keys():
		var trouble: Dictionary = _troubles[id]
		trouble.age += delta
		# It is running again, or gone. Whoever stands over it sees that for itself.
		if _now - trouble.seen > 0.3:
			_troubles.erase(id)
	for npc: Npc in npcs:
		if _busy.has(npc.npc_id):
			_carry_on(delta, npc, world)
	if not _alarm or _alarm_for > SCARED:
		_send(npcs, world)
		_have_ideas(delta, npcs, world)
	for npc: Npc in npcs:
		npc.mood = feelings.words(npc.npc_id)
	_speak_up(player)


func is_busy(who: String) -> bool:
	return _busy.has(who)


# ---------------------------------------------------------------- Trouble with machines

## Sends whoever is free and near to the oldest trouble that nobody has seen to.
func _send(npcs: Array, world: World) -> void:
	for id: int in _troubles:
		var trouble: Dictionary = _troubles[id]
		var why := cause(trouble.why)
		if why == "" or trouble.age < (SLOW_SETTLE if why in ["full", "fuel"] else SETTLE):
			continue
		var first: bool = trouble.done.is_empty()
		if first and _visited.has(id):
			continue
		# A second one comes only for a proper jam, and only while the first is still there.
		if not first and (trouble.done.size() > 1 or why in ["full", "fuel"] or not _attended(id)):
			continue
		var best: Npc = null
		var least := HEARS if first else SECOND_NEAR
		for npc: Npc in npcs:
			if npc.npc_id in trouble.done or not _free(npc):
				continue
			var far: float = npc.feet().distance_to(trouble.at)
			if far > (HEARS if first else SECOND_NEAR):
				continue
			if first:
				far += RELUCTANT.get(npc.npc_id, 0.0) + (10.0 if feelings.is_tired(npc.npc_id) else 0.0)
			elif feelings.bond(npc.npc_id, trouble.done[0]) <= Feelings.FOES:
				continue  # Let them sort it out by themselves.
			if best == null or far < least:
				best = npc
				least = far
		if best == null:
			continue
		trouble.done.append(best.npc_id)
		_visited[id] = SEEN_AGAIN
		_busy[best.npc_id] = {"kind": "trouble", "id": id, "stage": "go", "t": 0.0, "first": first, "why": trouble.why, "at": trouble.at, "tries": 0}
		_walk_to(best, trouble, world)
		return  # One a frame is plenty.


func _attended(id: int) -> bool:
	for who: String in _busy:
		var task: Dictionary = _busy[who]
		if task.kind == "trouble" and task.id == id and task.stage == "stand" and task.t > SECOND_AFTER:
			return true
	return false


func _free(npc: Npc) -> bool:
	return not _busy.has(npc.npc_id) and not _rested.has(npc.npc_id) and npc.routine == "" and not npc.performing() and not npc.spoken_to()


## Picks somewhere to stand beside a machine, on the side it comes from if it can.
func _walk_to(npc: Npc, trouble: Dictionary, world: World) -> void:
	var task: Dictionary = _busy[npc.npc_id]
	var at: Vector3 = trouble.at
	var from := npc.feet() - at
	from.y = 0.0
	from = from.normalized() if from.length() > 0.1 else Vector3.BACK
	var out: float = trouble.size + 0.75
	var turns := [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]
	while task.tries < turns.size():
		var spot := at + from.rotated(Vector3.UP, turns[task.tries]) * out
		task.tries += 1
		spot.y = world.floor_under(spot + Vector3.UP * 0.4)
		# Not on a roof, nor down a hole, nor where another of them stands.
		if absf(spot.y - at.y) > trouble.size + 1.2 or _taken(npc.npc_id, spot):
			continue
		task.spot = spot
		npc.run_errand(spot, at, _pace(npc.npc_id))
		return
	_no_way(npc, task)


func _pace(who: String) -> float:
	return PACE.get(who, 2.0) * (0.7 if feelings.is_tired(who) else 1.0)


func _taken(who: String, spot: Vector3) -> bool:
	for other: String in _busy:
		if other != who and _busy[other].get("spot", Vector3.INF).distance_to(spot) < 1.0:
			return true
	return false


## It can't get there, so it calls over from where it is.
func _no_way(npc: Npc, task: Dictionary) -> void:
	npc.run_errand(npc.feet(), task.at, 0.0)
	task.stage = "call"
	task.t = 0.0


func _carry_on(delta: float, npc: Npc, world: World) -> void:
	var who := npc.npc_id
	var task: Dictionary = _busy[who]
	task.t += delta
	if task.kind == "danger":
		_cower(npc, task)
		return
	if task.kind != "trouble":
		_follow_idea(npc, task)
		return
	if npc.routine != "":  # Nothing keeps a goblin from supper.
		_done(npc)
		return
	if npc.spoken_to():
		return
	var mended: bool = not _troubles.has(task.id)
	if mended and world.part(task.id).is_empty():  # Taken down, which is nothing to cheer about.
		_done(npc)
		return
	match task.stage:
		"go":
			if mended:
				_done(npc)
			elif npc.errand_lost():
				_walk_to(npc, _troubles[task.id], world)
			elif npc.errand_there():
				task.stage = "stand"
				task.t = 0.0
				_say(npc, _verdict(who, task), TELLS)
				if not task.first:
					_give_opinion(who, task.id)
			elif task.t > 40.0:
				_done(npc)
		"stand", "call":
			npc.errand_job = "" if task.t < 2.5 else TRIES.get(who, "ponder") if task.stage == "stand" else "shrug"
			if task.stage == "call" and not task.has("called"):
				task.called = true
				_say(npc, NO_WAY.get(who, ""), SHOUTS * 0.5)
			if mended:
				task.stage = "pleased"
				task.t = 0.0
				npc.errand_job = ""
				if task.first:
					_say(npc, _turn(MENDED.get(who, [])), TELLS, true)
				else:
					for other: String in _busy:
						if other != who and _busy[other].get("id", 0) == task.id:
							feelings.warm(who, other, 0.15)  # They watched it start together.
			elif task.t > (STAYS * (0.5 if feelings.is_hungry(who) else 1.0) if task.stage == "stand" else 4.0):
				if task.stage == "stand" and task.first:
					_say(npc, GIVES_UP.get(who, ""), TELLS)
				_done(npc)
		"pleased":
			if task.t > 3.0:
				_done(npc)


func _verdict(who: String, task: Dictionary) -> String:
	if not task.first:
		return _turn(OPINION.get(who, []))
	var line: String = SAYS[cause(task.why)].get(who, "")
	return line % task.why.trim_prefix("jammed by ") if line.contains("%s") else line


## Advice is welcome from a friend with a full belly.
func _give_opinion(who: String, id: int) -> void:
	for other: String in _busy:
		if other != who and _busy[other].get("id", 0) == id:
			var sour: bool = feelings.is_cross(who) or feelings.is_cross(other) or feelings.bond(who, other) < 0.0
			feelings.warm(who, other, -0.2 if sour else 0.1)


func _done(npc: Npc) -> void:
	_busy.erase(npc.npc_id)
	_rested[npc.npc_id] = REST
	npc.end_errand()


func _turn(lines: Array) -> String:
	_count += 1
	return str(lines[_count % lines.size()]) if not lines.is_empty() else ""


# ---------------------------------------------------------------- Their own ideas

## Now and then one leaves its rounds for a reason of its own. What it needs most comes first.
func _have_ideas(delta: float, npcs: Array, world: World) -> void:
	_idea_in -= delta
	if _idea_in > 0.0:
		return
	_idea_in = IDEA_EVERY
	for npc: Npc in npcs:
		var who := npc.npc_id
		if not _free(npc) or _bored.has(who):
			continue
		if _start_row(npc, npcs):
			return
		if feelings.is_tired(who):
			_begin(npc, {"kind": "nap"})
			npc.run_errand(npc.feet(), npc.feet() - npc.goblin.global_basis.z, 0.0)
			return
		if feelings.is_hungry(who) and pot.is_finite() and npc.feet().distance_to(pot) < VISIT_FROM and _go_beside(npc, pot, 1.3, world, "pine"):
			return
		for other: Npc in npcs:
			if other != npc and feelings.bond(who, other.npc_id) >= Feelings.FRIENDS and not _busy.has(other.npc_id) and other.routine == "":
				if npc.feet().distance_to(other.feet()) < VISIT_FROM and _go_beside(npc, other.feet(), 1.4, world, "visit", other):
					return


func _begin(npc: Npc, task: Dictionary) -> void:
	task.merge({"stage": "go", "t": 0.0})
	_busy[npc.npc_id] = task
	_bored[npc.npc_id] = IDEA_REST


func _go_beside(npc: Npc, at: Vector3, out: float, world: World, kind: String, friend: Npc = null) -> bool:
	var from := npc.feet() - at
	from.y = 0.0
	var spot := at + (from.normalized() if from.length() > 0.1 else Vector3.BACK) * out
	spot.y = world.floor_under(spot + Vector3.UP * 0.4)
	if absf(spot.y - at.y) > 1.2:
		return false
	_begin(npc, {"kind": kind, "friend": friend, "spot": spot})
	npc.run_errand(spot, at, _pace(npc.npc_id))
	return true


## Two who have fallen out have it out when they meet, and it clears the air a little.
func _start_row(npc: Npc, npcs: Array) -> bool:
	for other: Npc in npcs:
		if other == npc or feelings.bond(npc.npc_id, other.npc_id) > Feelings.FOES or not _free(other) or _bored.has(other.npc_id):
			continue
		if npc.feet().distance_to(other.feet()) > NEAR_FOE:
			continue
		for one: Array in [[npc, other], [other, npc]]:
			_begin(one[0], {"kind": "row", "friend": one[1], "said": 0})
			one[0].run_errand(one[0].feet(), one[1].feet(), 0.0)
		return true
	return false


func _follow_idea(npc: Npc, task: Dictionary) -> void:
	var who := npc.npc_id
	if npc.routine != "" or npc.errand_lost() or task.stage == "go" and task.t > 40.0:
		_done(npc)
		return
	if npc.spoken_to() or not npc.errand_there():
		return
	var friend: Npc = task.get("friend")
	if task.stage == "go":
		task.stage = "stand"
		task.t = 0.0
		match task.kind:
			"pine": _say(npc, WISHES.get(who, ""), TELLS)
			"visit": _say(npc, GREETS.get(who, ""), TELLS)
	match task.kind:
		"nap":
			npc.errand_job = "doze"
			if task.t > NAP:
				feelings.rest(who, 0.25)
				_done(npc)
		"pine":
			npc.errand_job = "ponder"
			if task.t > PINE:
				_done(npc)
		"visit":
			# They take it in turns to talk. The friend stays at what it was doing.
			npc.errand_job = "chat" if fposmod(task.t, 5.0) < 2.5 else "listen"
			if task.t > VISIT or friend.feet().distance_to(npc.feet()) > 4.0:
				if task.t > 4.0:
					feelings.warm(who, friend.npc_id, 0.08)
				_done(npc)
		"row":
			var lines: Array = ROWS[Feelings.pair(who, friend.npc_id)]
			npc.errand_job = "boss" if who == "grizzle" else "shrug"
			if task.said < lines.size() and task.t >= task.said * 3.0:
				if lines[task.said][0] == who:
					_say(npc, lines[task.said][1], TELLS, true)
				task.said += 1
			if task.t > ROW:
				feelings.warm(who, friend.npc_id, 0.15)  # Once for each of them.
				_done(npc)


# ---------------------------------------------------------------- Something below

## The nearest feels it first, and the word goes round from there.
func _listen(delta: float, npcs: Array, deep: Vector3) -> void:
	var near: Npc = null
	if deep.is_finite():
		for npc: Npc in npcs:
			if npc.feet().distance_to(deep) < DEEP_HEARS and (near == null or npc.feet().distance_to(deep) < near.feet().distance_to(deep)):
				near = npc
	if deep.is_finite() and not _alarm and near != null:
		_alarm = true
		_alarm_for = 0.0
		_heard.clear()
		var order := npcs.duplicate()
		order.sort_custom(func(a: Npc, b: Npc) -> bool: return a.feet().distance_to(near.feet()) < b.feet().distance_to(near.feet()))
		for i in order.size():
			_heard[order[i].npc_id] = i * PASS_ON
	if not _alarm:
		return
	_alarm_for += delta
	for npc: Npc in npcs:
		if _heard.get(npc.npc_id, -1.0) < 0.0:
			continue
		_heard[npc.npc_id] -= delta
		if _heard[npc.npc_id] < 0.0 and not npc.spoken_to():
			var first: bool = not _busy.values().any(func(task: Dictionary) -> bool: return task.kind == "danger")
			_busy[npc.npc_id] = {"kind": "danger", "stage": "hide", "t": 0.0}
			npc.run_errand(npc.feet(), deep if deep.is_finite() else npc.feet() + Vector3.FORWARD, 0.0)
			npc.goblin.act("flinch")
			_say(npc, (WARNS if first else PASSES).get(npc.npc_id, ""), SHOUTS if first else TELLS, first)
	if not deep.is_finite():
		_alarm = false
		var spoke := false
		for npc: Npc in npcs:
			if _busy.has(npc.npc_id) and _busy[npc.npc_id].kind == "danger":
				if not spoke:
					_say(npc, CALM.get(npc.npc_id, ""), TELLS, true)
					spoke = true
				_done(npc)
		for two: String in feelings.bonds:  # Nothing brings them together like a fright.
			if npcs.size() > 1:
				feelings.warm(two.get_slice("|", 0), two.get_slice("|", 1), 0.1)


## Grizzle keeps watch. The other two are not proud.
func _cower(npc: Npc, task: Dictionary) -> void:
	npc.errand_job = "" if task.t < 1.0 else "watch" if npc.npc_id == "grizzle" else "cower"
	if task.t > SCARED:
		_done(npc)


# ---------------------------------------------------------------- Talking

## Says a line, which whoever looks at the goblin can read, and which gets a caption if the player is near.
## An `urgent` one doesn't wait its turn behind other captions.
func _say(npc: Npc, line: String, heard_from: float, urgent := false) -> void:
	if line == "":
		return
	npc.remark(line, 5.0)
	if urgent:
		_said_at = -QUIET
	_next = {"npc": npc, "line": line, "from": heard_from, "until": _now + WAITS, "urgent": urgent}


## Captions come one at a time, and never over somebody's recorded line.
func _speak_up(player: Vector3) -> void:
	if _next.is_empty() or voices == null:
		return
	if not is_instance_valid(_next.npc) or _now > _next.until:
		_next = {}
		return
	var npc: Npc = _next.npc
	if _now - _said_at < QUIET or voices.is_speaking() or not _next.urgent and not voices.has_gone_quiet() or npc.feet().distance_to(player) > _next.from:
		return
	_said_at = _now
	npc.goblin.say("", 2.0 + _next.line.length() * 0.03)
	voices.show_text(npc.voice_role, _next.line)
	_next = {}
