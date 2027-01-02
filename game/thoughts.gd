extends Node
## What the goblin makes of what he could build next, and of what he has just worked out. Captions,
## one at a time, each said once in a saved game. The same lines are what is written beside his
## sketches in the handbook. What opens when is in factory/rules/src/unlocks.rs: this only watches.
## To change a joke, change LINES. Nothing else knows them.

const Unlocks := preload("res://unlocks.gd")

## By kit: what he says when he notices the need, when he has earned it, and when it is his, and what
## Grizzle grumbles while the crew goes without.
const LINES := {
	1: {"learned": "A wheel in the water does the pushing. Water works for free. I like water."},
	2: {"near": "Carrying this by hand is for idiots. There has to be a rope that does it. A very cross rope.",
		"ready": "Got it. Wheel on top, rope round the wheel, goblin nowhere near the rope.",
		"learned": "A winch! I pull a little, it lifts a lot. I have cheated the ground.",
		"grumble": "Me back's gone. Somebody invent a lift, before I invent a younger crew."},
	3: {"near": "That crusher is doing it with nobody touching it. I could get used to nobody.",
		"ready": "If a wheel turns, a wheel with teeth could turn another wheel. Two wheels for the price of one.",
		"learned": "Little toothy wheel, big toothy wheel. The big one goes slow and strong. Like Grizzle.",
		"grumble": "One wheel, one job? Wasteful. Get that crusher minding itself and we'll talk teeth."},
	4: {"near": "Ingots are going up the rim. Somebody up there is counting them. Out loud, I bet. Idiots.",
		"ready": "Why am I hitting the rock? Something else could hit the rock. All day. For nothing.",
		"learned": "It digs. I watch. I have finally become management.",
		"grumble": "Nobody lends a drill to a crew that sends nothing up. Ten ingots on the rim. Shift."},
	5: {"near": "Letters on the board. Somebody wants to pay us. Suspicious. Go on.",
		"ready": "Paid. Actual paid. A paid goblin deserves a stick that does things over there.",
		"learned": "Pull here, something happens over there. I never need to be where the danger is.",
		"grumble": "Fill one of them orders. A crew that's been paid can afford to stand further back."},
	6: {"near": "The kettle screams with nothing but water in it. Imagine it screaming with a purpose.",
		"ready": "Copper, brass, water, fire. Hold the lid down hard enough and something has to move.",
		"learned": "Steam! A waterwheel you can take anywhere, and it wants to hurt you.",
		"grumble": "No river down the deep, is there? Boil something. The marsh has the copper."},
	7: {"near": "Marta wants it steady. Not a heap. A line. Like ants, only ants don't moan.",
		"ready": "Two metal sticks and a box with feet. Round feet. Wheels. I meant wheels.",
		"learned": "The cart goes where the rail goes. It can't get lost. I have beaten getting lost.",
		"grumble": "That bridge woman wants iron that never stops. Do her load and we'll lay track."},
	8: {"near": "This clay goes hard in a fire. Hard enough to hold a much angrier fire.",
		"ready": "Brick round the outside, angry in the middle, white rock for flavour.",
		"learned": "Now THAT is a fire. Eyebrows: gone. Steel: probably.",
		"grumble": "Good steel wants a meaner oven. Clay from the marsh, white rock off the mountain."},
	9: {"near": "Dwarf stones hum near shiny things. I hum near soup. Same thing, probably.",
		"ready": "Silver in, crystal on top, poke it. The dwarves carved a warning. Lovely pattern.",
		"learned": "That stone does what this stone says. Dwarf business. Don't tell anyone I don't know how."},
}
## Grizzle only speaks of what the way to the end needs, in this order. Runestones are not.
const GRUMBLES: Array[int] = [2, 3, 4, 5, 6, 7, 8]
const APART := 45.0  # Seconds between one notion and the next. Working something out doesn't wait.
const LOOK := 0.5

var main: Node  # res://main.gd, whose world, voices and builder these are.

var said: Dictionary = {}  # "3_near" -> true.
var _seeded := false
var _wait := 0.0
var _since := 0.0


func reset() -> void:
	said = {}
	_seeded = false
	_since = 0.0


func save() -> Array:
	return said.keys()


func restore(saved: Variant) -> void:
	reset()
	if saved is Array:
		for id: Variant in saved:
			said[str(id)] = true


func _process(delta: float) -> void:
	_since += delta
	_wait -= delta
	if _wait > 0.0 or main == null or not main.builder.hud.visible or main.player.frozen:
		return
	_wait = LOOK
	# A free build has everything, and the tutorial does its own talking.
	if not bool(main.world.stock().get("gated", false)) or main.builder.tutorial.active():
		return
	var next := look(main.world.unlocks(), not main.world.orders().is_empty())
	if next.is_empty() or main.voices.is_speaking() or not main.voices.has_gone_quiet():
		return
	if next.stage != "learned" and _since < APART:
		return
	main.voices.show_text(next.who, next.text)
	said[next.id] = true
	_since = 0.0


## The line that wants saying most, as {id, stage, who, text}, or nothing. `letters` is whether the
## order board has anything on it.
func look(groups: Array, letters: bool) -> Dictionary:
	var at: Dictionary = {}
	for group: Dictionary in groups:
		at[int(group.kit)] = group
	if not _seeded:  # What the crew already had when we joined them is no news.
		_seeded = true
		for kit: int in at:
			if at[kit].open:
				for stage: String in ["near", "ready", "learned"]:
					said["%d_%s" % [kit, stage]] = true
	for wanted: String in ["learned", "ready", "near"]:
		for kit: int in at:
			if stage_of(at[kit], letters) != wanted or said.has("%d_%s" % [kit, wanted]) or not LINES.get(kit, {}).has(wanted):
				continue
			if wanted == "ready":
				said["%d_near" % kit] = true
			return _line(kit, wanted, "You")
	for kit: int in GRUMBLES:
		if at.has(kit) and not at[kit].open:
			return {} if said.has("%d_grumble" % kit) else _line(kit, "grumble", "quartermaster")
	return {}


## How far the crew is with a group: "", "near", "ready" or "learned".
static func stage_of(group: Dictionary, letters: bool) -> String:
	if group.open:
		return "learned"
	var goods: Array = group.goods
	match str(group.deed):
		"":
			if goods.all(func(good: Array) -> bool: return int(good[2]) >= int(good[1])):
				return "ready"
			return "near" if goods.any(func(good: Array) -> bool: return int(good[2]) > 0) else ""
		var deed:
			if int(group.done) >= int(group.needed):
				return "ready"
			var enough := {"pick_up": 2, "crush_alone": 1, "deliver": 3}
			return "near" if (int(group.done) >= int(enough[deed]) if enough.has(deed) else letters) else ""


func _line(kit: int, stage: String, who: String) -> Dictionary:
	return {"id": "%d_%s" % [kit, stage], "stage": stage, "who": who, "text": LINES[kit][stage]}


## His sketches, for the handbook: {title, part, half, words, under}. Only what has crossed his mind.
func notions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if main == null:
		return out
	for group: Dictionary in main.world.unlocks():
		var kit := int(group.kit)
		var about: Dictionary = Unlocks.GROUPS[kit]
		var stage := "near"
		if group.open:
			stage = "learned"
		elif said.has("%d_ready" % kit) and Unlocks.earned(group):
			stage = "ready"
		elif not said.has("%d_near" % kit):
			continue
		var under: String = "You can build: %s." % about.parts
		if stage != "learned":
			under = Unlocks.deed(group)
			under = "Unlock it at the Camp Workbench." if under == "" or stage == "ready" else under + "."
		out.append({"title": about.title, "part": about.part, "half": stage != "learned",
				"words": LINES[kit][stage], "under": under})
	return out
