class_name Tutorial
extends RefCounted
## The opening of a campaign: one tool, one job, then the next. Every step asks for one thing, and is
## done when the world shows that it is done, so a friend's work counts and an old save finds its place.
## Until the camp, tools only work on the job in hand, so nobody can dig, climb or build past it.

const World := preload("res://world.gd")
const Geo := preload("res://geo.gd")

const CHAPTERS := ["", "The collapsed chamber", "The fallen oak", "The washed-out ditch", "The broken walkway", "First iron", "A machine of your own", "The quarry"]
const CAMP := 5  # The chapter that starts in the camp, where the limits end.

## id, chapter, what to do, and where the needle on the sheet points (from the yard's middle).
## "want" is what the crafting menu opens on. "line" is what a goblin says as the step starts.
const STEPS := [
	{"id": "gather", "ch": 1, "name": "Find sticks, flint and reeds", "do": "Look for dead roots on the wall, flint in the rock and reeds by the pool. Press E to take them.", "line": ["grizzle", "tut_wake"]},
	{"id": "pick", "ch": 1, "name": "Craft a pickaxe", "do": "Press C and craft the Crude Stone Pick.", "want": "crude_pick"},
	{"id": "breakout", "ch": 1, "name": "Break out", "do": "Break through the rockfall. Look at it and hold the left mouse button.", "at": Vector3(21.8, 1.2, 19.4), "line": ["grizzle", "tut_grizzle_dig"]},
	{"id": "hatchet", "ch": 2, "name": "Craft a hatchet", "do": "A fallen oak blocks the way. Press C and craft the Crude Stone Hatchet.", "want": "crude_axe", "line": ["grizzle", "tut_oak"]},
	{"id": "oak", "ch": 2, "name": "Clear the oak", "do": "Chop the trunk apart. Look at a log and hold the left mouse button.", "at": Vector3(18.0, 0.6, 6.8)},
	{"id": "gather2", "ch": 3, "name": "Find sticks, flint and reeds", "do": "Take the dead bush, the flint in the rock and the reeds near Splinter.", "line": ["splinter", "tut_ditch"]},
	{"id": "spade", "ch": 3, "name": "Craft a spade", "do": "Press C and craft the Wooden Spade.", "want": "wooden_spade"},
	{"id": "ditch", "ch": 3, "name": "Fill the ditch", "do": "Fill a way across the ditch. Left click digs earth from the mound, right click drops it in the ditch.", "at": Vector3(18.5, -1.0, 2.1)},
	{"id": "over", "ch": 3, "name": "Walk across", "do": "The gate is open. Walk across to Clank.", "at": Vector3(18.5, 0.5, -1.2)},
	{"id": "rope", "ch": 4, "name": "Twist some rope", "do": "Press C and twist some Hemp Rope from reeds.", "want": "hemp_rope", "line": ["splinter", "tut_cross"]},
	{"id": "mallet", "ch": 4, "name": "Craft a mallet", "do": "Press C and craft the Wooden Mallet. It lets you build.", "want": "wooden_mallet"},
	{"id": "bridge", "ch": 4, "name": "Bridge the gap", "do": "Bridge the gap. Press B, look at the stone edge, and left click to lay a deck.", "at": Vector3(18.5, 0.0, -4.0), "line": ["clank", "tut_bridge"]},
	{"id": "cross", "ch": 4, "name": "Walk into the camp", "do": "The gate is open. Walk over your bridge into the camp.", "at": Vector3(18.0, 0.5, -8.0)},
	{"id": "stores", "ch": 5, "name": "Find flint and reeds", "do": "Pry the flint out of the north cliff and cut the reeds by the pool under the flume.", "line": ["clank", "tut_iron"]},
	{"id": "ore", "ch": 5, "name": "Mine ore", "do": "Mine two lumps of ore from the iron vein. Press B to put the mallet away first.", "at": Vector3(19.6, 0.7, -9.5)},
	{"id": "kiln", "ch": 5, "name": "Build a kiln", "do": "Press C and build a Charcoal Kiln. Left click sets it down.", "want": "kiln"},
	{"id": "charcoal", "ch": 5, "name": "Burn charcoal", "do": "Press E on the kiln to load a timber, then wait for the charcoal.", "part": "kiln"},
	{"id": "rope2", "ch": 5, "name": "Twist some rope", "do": "A crusher needs rope. Press C and twist some more.", "want": "hemp_rope"},
	{"id": "crusher", "ch": 5, "name": "Build a crusher", "do": "Press C and build a Crusher.", "want": "crusher"},
	{"id": "smelter", "ch": 5, "name": "Build a smelter", "do": "Press C and build a Smelter right beside the crusher.", "want": "smelter"},
	{"id": "feed", "ch": 5, "name": "Join crusher and smelter", "do": "Press F on the crusher and a belt hangs from it. Aim at the smelter and left click to fix it there.", "part": "crusher"},
	{"id": "crank", "ch": 5, "name": "Crush the ore by hand", "do": "Press E on the crusher to load both lumps of ore, then hold T to crank it.", "part": "crusher"},
	{"id": "ingot", "ch": 5, "name": "Collect the ingot", "do": "The smelter needs a moment. Press E on it when the ingot is ready.", "part": "smelter"},
	{"id": "tree", "ch": 6, "name": "Fell a tree", "do": "You need more timber. Fell a tree west of the camp and chop up its logs."},
	{"id": "kit", "ch": 6, "name": "Unlock water power", "do": "Press E at the Camp Workbench and unlock the Water & Wind Power Kit.", "want": "kit:1", "at": Vector3(19.6, 0.6, -12.8), "line": ["clank", "tut_machine"]},
	{"id": "again", "ch": 6, "name": "Make another ingot", "do": "Make one more ingot by hand. Two lumps of ore, one crusher, one sore arm.", "at": Vector3(19.6, 0.7, -9.5)},
	{"id": "fittings", "ch": 6, "name": "Forge iron fittings", "do": "Press E at the Camp Workbench and forge the ingot into Iron Fittings.", "want": "iron_fittings", "at": Vector3(19.6, 0.6, -12.8)},
	{"id": "wheel", "ch": 6, "name": "Set a waterwheel", "do": "Press B, then 6 for the waterwheel. Set it under the water that falls from the flume.", "at": Vector3(20.4, 1.0, -16.0)},
	{"id": "belt", "ch": 6, "name": "Join wheel and crusher", "do": "Press F on the crusher and a belt hangs from it. Aim at the waterwheel and left click to fix it there.", "part": "crusher"},
	{"id": "watch", "ch": 6, "name": "Watch it crush", "do": "Load ore into the crusher again. This time keep your hands in your pockets.", "part": "crusher"},
	{"id": "road", "ch": 7, "name": "Walk to the quarry", "do": "Leave by the camp's east gate and follow the road to the quarry.", "at": Vector3(26.0, 1.0, -7.0)},
]
const TIMBER := {"kiln": 2, "crusher": 3, "smelter": 2, "wheel": 4}  # What each costs.
const PILES := {"gather": [[0, 1, 2, 3], [4, 5, 6, 7, 8], [9, 10, 11]], "gather2": [[12, 13, 14, 15], [16, 17, 18, 19, 20], [21, 22, 23, 24, 25]],
	"stores": [[33, 34, 35, 36, 37, 38, 200, 201, 202, 203], [39, 40, 41, 42, 43]]}
## Once true, these stay true, so they carry a player past everything before them.
const LANDMARKS := ["oak", "cross", "kit", "watch", "road"]
## Where the quarry road leads, for the needle.
const ROAD: Array[Vector3] = [Vector3(35, 1, -7), Vector3(50, 1, -7), Vector3(70, 1, 45), Vector3(205, 1, 50), Vector3(205, 1, 33)]
## Where the ditch has to be filled, and how high, for a goblin to walk over it.
const DITCH := [1.1, 2.1, 3.1]
const DITCH_LEVEL := -0.6

## Where each tool may work before the camp.
const ROCKFALL := AABB(Vector3(19.6, 0.1, 16.8), Vector3(4.4, 2.9, 5.4))
const MOUND := AABB(Vector3(17.0, -0.8, 3.9), Vector3(3.5, 2.6, 3.0))  # Deep enough never to run out.
const DITCH_BOX := AABB(Vector3(13.4, -3.3, 0.2), Vector3(10.6, 3.25, 3.9))
const GAP := AABB(Vector3(13.4, -1.0, -6.7), Vector3(11.0, 1.4, 3.6))

var builder: Node3D
var at := -1  # Place in STEPS, or -1 when there is no tutorial.
var _was := -1
var _spoke := {}
var _drove := false  # The wheel has crushed ore with nobody cranking.


func _init(for_builder: Node3D) -> void:
	builder = for_builder


func start() -> void:
	at = 0
	_was = -1
	_spoke.clear()
	_drove = false


func stop() -> void:
	at = -1
	_was = -1


func active() -> bool:
	return at >= 0


func step_id() -> String:
	return STEPS[at].id if active() else ""


func chapter() -> int:
	return STEPS[at].ch if active() else -1


func go_to_chapter(wanted: int) -> void:
	at = -1
	for i in STEPS.size():
		if STEPS[i].ch == wanted:
			at = i
			break
	_was = at  # Whoever loads a save has heard it before.


## Finds its place again in a save. Older ones counted five steps: the last was the workbench.
func restore(meta: Dictionary) -> void:
	if meta.has("tutorial"):
		at = STEPS.find_custom(func(step: Dictionary) -> bool: return step.id == str(meta.tutorial))
		_was = at
	elif meta.has("tutorial_step"):
		var old := int(meta.tutorial_step)
		go_to_chapter(6 if old == 5 else maxi(old, 1) if old >= 0 else -1)


func _has(kind: String) -> int:
	var w: World = builder.world
	for id: int in w.ids():
		if w.part(id).k == kind and Geo.site_at(w.pose(id).origin) == "yard":
			return id
	return 0


func _taken(piles: Array) -> int:
	return piles.filter(func(pile: Array) -> bool: return pile.all(func(sid: int) -> bool: return builder.world.scrap_gathered(sid))).size()


## How many of the three places along the best filled lane across the ditch will carry a goblin.
func ditch_filled() -> int:
	var best := 0
	for lane in range(18, 23):
		best = maxi(best, DITCH.filter(func(z: float) -> bool: return builder.world.land_distance(Vector3(lane + 0.3, DITCH_LEVEL, z)) < 0.0).size())
	return best


## Loose earth runs to the lowest place. Without this it heaps up in front of whoever pours it.
func settle(command: Dictionary) -> void:
	if not active() or STEPS[at].ch >= CAMP or str(command.get("c", "")) != "fill" or not DITCH_BOX.grow(0.9).has_point(command.p):
		return
	var lane := clampf(command.p.x, 18.0, 22.3)
	var low := Vector3(lane, INF, 0)
	for i in 7:
		var z := 0.9 + i * 0.4
		var top := 0.2  # Not land_top(), which only knows the land before anyone dug.
		while top > -3.0 and builder.world.land_distance(Vector3(lane, top, z)) > 0.0:
			top -= 0.1
		if top < low.y:
			low = Vector3(lane, top, z)
	command.p = low


func _bridged() -> bool:
	var w: World = builder.world
	for id: int in w.ids():
		if w.part(id).k == "deck" and GAP.has_point(w.pose(id).origin):
			return true
	return false


func done(id: String) -> bool:
	var w: World = builder.world
	var st: Dictionary = w.stock()
	var here: Vector3 = builder.player.position
	var in_yard := Geo.site_at(here) == "yard"
	match id:
		"gather", "gather2", "stores": return _taken(PILES[id]) == PILES[id].size()
		"pick": return int(st.pick_tier) >= 1
		"breakout": return here.z < 17.6 or not in_yard or w.tree_chopped(8)
		"hatchet": return int(st.axe_tier) >= 1
		"oak": return w.tree_chopped(8)
		"spade": return int(st.shovel_tier) >= 1
		"ditch": return ditch_filled() == DITCH.size() and w.tree_chopped(8)
		"over": return here.z < -0.2 or not in_yard
		"rope": return w.components_left().rope >= 1
		"rope2": return w.components_left().rope >= 1 or _has("crusher") != 0
		"mallet": return int(st.mallet_tier) >= 1 or int(st.wrench_tier) >= 2
		"bridge": return _bridged()
		"cross": return w.tree_chopped(8) and (not in_yard or here.z < -6.6 or here.x < 11.0)
		"ore": return int(st.raw_ore) >= 2
		"kiln", "crusher": return _has(id) != 0
		"charcoal": return int(st.charcoal) >= 1
		"smelter": return _has("smelter") != 0
		"feed": return _joined()
		"crank":
			var oven := _has("smelter")
			return oven != 0 and (int(w.state(oven)["in"]) >= 2 or int(w.state(oven).out) > 0 or str(w.state(oven).status).contains("smelting")) or int(st.iron) >= 1
		"ingot", "again": return int(st.iron) >= 1
		"tree": return w.timber_left() >= 10
		"kit": return w.kit_unlocked(1)
		"fittings": return w.components_left().fittings >= 2
		"wheel": return _has("wheel") != 0
		"belt": return _driven()
		"watch": return _drove
		"road": return here.distance_to(Geo.origin("quarry")) < 45.0  # The site itself reaches halfway up the road.
	return false


func _joined() -> bool:
	var w: World = builder.world
	var mill := _has("crusher")
	return mill != 0 and w.part(int(w.part(mill).to)).get("k", "") == "smelter"


func _driven() -> bool:
	var mill := _has("crusher")
	return mill != 0 and _has("wheel") != 0 and builder.world.turning(mill)


## Moves on as far as the world allows. Call it every tick.
func update(_delta: float) -> void:
	if not active():
		return
	if not bool(builder.world.stock().get("gated", false)):
		stop()
		return
	if STEPS[at].ch == 6 and not _drove and _driven():
		var mill := _has("crusher")
		_drove = float(builder.world.state(mill).t) > 2.5 and builder._pushing != mill
	for i in range(STEPS.size() - 1, at, -1):
		if STEPS[i].id in LANDMARKS and done(STEPS[i].id):
			at = i
			break
	while active() and (done(STEPS[at].id) or _skips(STEPS[at].id)):
		at += 1
		if at >= STEPS.size():
			_finish()
			return
	if at != _was:
		_was = at
		_begin(STEPS[at])


## What later work makes pointless, such as rope once the mallet is made.
func _skips(id: String) -> bool:
	match id:
		"gather": return done("pick")
		"gather2": return done("spade")
		"rope": return done("mallet")
		"bridge": return done("cross") and builder.player.position.y > -1.0 and _bridged()
		"stores": return _has("smelter") != 0
		"kiln", "charcoal", "ore", "rope2", "smelter", "feed", "crank", "crusher", "ingot": return done("kit") or int(builder.world.stock().iron) >= 1
		"tree": return done("kit") and (_has("wheel") != 0 or builder.world.timber_left() >= 4)
		"again", "fittings": return _has("wheel") != 0 or done("fittings")
	return false


func _begin(step: Dictionary) -> void:
	# What the camp needs goes on the build bar, in place of parts that come later.
	if step.id == "kiln":
		for station: Array in [["kiln", 6], ["crusher", 7], ["smelter", 8]]:
			if not station[0] in builder.hud.slots:
				builder.hud.assign(station[0], station[1])
	if step.id == "bridge":
		builder.kind = "deck"
		builder.length = 2.0
		builder.width = 2.0
	if step.has("line") and not _spoke.has(step.id):
		_spoke[step.id] = true
		_say(step.line[0], step.line[1])


func _say(who: String, line: String) -> void:
	if builder.view == null or builder.game_waits.is_valid() and builder.game_waits.call():
		return
	var npc: Node = builder.view._npcs.get(who)
	if npc != null and is_instance_valid(npc):
		npc.speak(line)


## What a goblin says when asked. Empty: whatever is on its mind.
func line_for(who: String) -> String:
	if active():
		for i in range(at, -1, -1):
			if STEPS[i].ch == STEPS[at].ch and STEPS[i].has("line") and STEPS[i].line[0] == who:
				return STEPS[i].line[1]
	return ""


## For whoever has done it before: the same piles, tools, oak and kit, all at once.
func skip() -> void:
	_hand_over(PILES.keys())
	builder.world.execute({"c": "skip_tutorial"})
	_finish()


## Moves a save from the old gorge on to the camp, with the tools it would have made by then.
## False if it was past that already.
func leave_gorge() -> bool:
	if not active() or STEPS[at].ch >= CAMP:
		return false
	_hand_over(["gather", "gather2"])
	go_to_chapter(CAMP)
	return true


func _hand_over(piles: Array) -> void:
	var w: World = builder.world
	for pile: String in piles:
		for i in PILES[pile].size():
			for sid: int in PILES[pile][i]:
				w.execute({"c": "gather", "scrap": sid, "kind": i if pile != "stores" else i + 1, "p": Vector3.ZERO})
	for seg in [1, 2, 3]:
		w.execute({"c": "chop_log", "tree": 8, "seg": seg})
	for recipe: String in ["crude_pick", "crude_axe", "wooden_spade", "hemp_rope", "wooden_mallet"]:
		w.execute({"c": "craft", "recipe": recipe})


func _finish() -> void:
	stop()
	if builder.voices != null:
		builder.voices.play_2d("qm_intro")
	builder.message = "Welcome to the quarry. Get 20 iron ingots up to the chest on the rim."


## What a command is refused with, or "". Only the local player's own commands come through here.
func refusal(command: Dictionary) -> String:
	if not active() or STEPS[at].ch >= CAMP:
		return ""
	var spot: Vector3 = command.get("p", Vector3.INF) if command.get("p") is Vector3 else Vector3.INF
	match str(command.get("c", "")):
		"dig":
			if ROCKFALL.has_point(spot) or done("oak") and (MOUND.has_point(spot) or DITCH_BOX.has_point(spot)):
				return ""
			return "That wall holds the roof up. Clear the rockfall instead." if STEPS[at].ch == 1 else "Leave that be. Crew #4 works on one job at a time."
		"fill":
			if done("oak") and DITCH_BOX.has_point(spot):
				return ""
			return "Save it for the ditch."
		"level", "grade", "stamp", "example", "zoop":
			return "Not here. Wait until you reach the camp."
		"place":
			if GAP.has_point(spot) and done("ditch"):
				return ""
			return "Build across the gap first."
		"undo", "redo":
			return "No going back. Onward, to the camp."
	return ""


## True once the way over the ditch, and over the gap, is fit to use.
func gate_open(which: String) -> bool:
	if not active() or STEPS[at].ch >= CAMP:
		return true
	var job := "ditch" if which == "ditch" else "bridge"
	return at > STEPS.find_custom(func(step: Dictionary) -> bool: return step.id == job)


## What the crafting menu should open on: a recipe, a station or "kit:1".
func wanted() -> String:
	return str(STEPS[at].get("want", "")) if active() else ""


## The sheet at the top of the screen: {chapter, title, do, count, toward, steps, recipe}, or nothing.
## "steps" are this part's jobs in order, each {text, done, now}.
func sheet() -> Dictionary:
	if not active():
		return {}
	var step: Dictionary = STEPS[at]
	var out := {"chapter": "%d of %d" % [step.ch, CHAPTERS.size() - 1], "title": CHAPTERS[step.ch], "do": step.do, "count": _count(step.id), "toward": _toward(step), "recipe": wanted(), "steps": []}
	for i in STEPS.size():
		if STEPS[i].ch == step.ch:
			out.steps.append({"text": STEPS[i].name, "done": i < at, "now": i == at})
	if builder.build_mode and step.ch < CAMP and step.id == "bridge":
		out.do = "Look at the stone edge across the gap. When the deck turns green, left click."
	elif step.id in ["ore", "tree", "again"] and not builder.build_mode:
		out.do = str(step.do).replace(" Press B to put the mallet away first.", "")
	elif step.id in TIMBER and _has(step.id) == 0 and builder.world.timber_left() < TIMBER[step.id]:
		out.do = "You are short of timber. Fell a tree west of the camp and chop up its logs."
		out.count = _count("tree").get_slice(" /", 0) + " / %d timber" % TIMBER[step.id]
		out.toward = _tree()
	elif step.id == "wheel" and builder.build_mode:
		out.do = str(step.do).replace("Press B, then 6", "Press 6")
	return out


func _count(id: String) -> String:
	var w: World = builder.world
	var st: Dictionary = w.stock()
	match id:
		"gather", "gather2", "stores": return "%d / %d found" % [_taken(PILES[id]), PILES[id].size()]
		"oak": return "%d / 3 logs" % [1, 2, 3].filter(func(seg: int) -> bool: return w.log_chopped(8, seg)).size()
		"ditch": return "%d / %d filled, %.1f m³ of earth and stone in hand" % [ditch_filled(), DITCH.size(), int(st.stone) / 1000.0]
		"ore": return "%d / 2 ore" % mini(2, int(st.raw_ore))
		"tree": return "%d / 10 timber" % mini(10, w.timber_left())
	return ""


## The nearest tree with timber left in it, or the nearest of its logs once it lies on the ground.
func _tree() -> Vector3:
	var w: World = builder.world
	var here: Vector3 = builder.player.position
	var best := Vector3.INF
	for child: Node in builder.view._scenery.get_children():
		var tag := str(child.get_meta("tag", ""))
		var tree := int(tag.get_slice(":", 1))
		if tag.begins_with("log:") and child.visible or tag.begins_with("tree:") and not w.tree_chopped(tree) and not [1, 2, 3].any(func(seg: int) -> bool: return w.log_chopped(tree, seg)):
			if child.global_position.distance_to(here) < best.distance_to(here):
				best = child.global_position
	return best


## Where the needle points, or Vector3.INF for nowhere.
func _toward(step: Dictionary) -> Vector3:
	var here: Vector3 = builder.player.position
	if PILES.has(step.id):
		var best := Vector3.INF
		for child: Node in builder.view._scenery.get_children():
			if child.has_meta("sids") and child.visible and PILES[step.id].any(func(pile: Array) -> bool: return pile[0] == child.get_meta("sids")[0]):
				if child.position.distance_to(here) < best.distance_to(here):
					best = child.position
		return best
	if step.id == "road" and (here.x > 25.0 or here.distance_to(step.at) < 3.0):
		for point in Wilds.bend(ROAD):  # As it winds, not straight across the country.
			if here.distance_to(Vector3(point.x, 1, point.z)) > 8.0 and point.x > here.x - 1.0:
				return Vector3(point.x, 1, point.z)
		return ROAD[-1]
	if step.id == "tree":
		return _tree()
	if step.has("part"):
		var id := _has(step.part)
		return builder.world.pose(id).origin if id != 0 else Vector3.INF
	return step.get("at", Vector3.INF)
