extends RefCounted
## What to tell a player who is stuck: what they are short of, where to get it, and how to get
## round whatever stops a part going where they aim.

## Material id, its name, and where it comes from.
const SOURCES := {
	"timber": ["Timber", "chop a tree or a fallen log with the axe"],
	"sticks": ["Sticks", "pick up stick piles with E"],
	"torches": ["Torches", "press C and make them from sticks and reeds or pitch"],
	"flint": ["Flint", "pick up flint piles with E, at camp or on the quarry floor"],
	"fiber": ["Reeds", "pick up reed tufts with E"],
	"pitch": ["Pitch", "pick up pitch with E, among the camp stores or in the grove"],
	"rope": ["Rope", "press C and twist it from 2 reeds"],
	"iron": ["Iron ingots", "smelt ore, then collect the ingots from a chest"],
	"fittings": ["Iron fittings", "forge 3 from 1 ingot at a Field Workbench"],
	"mechanisms": ["Iron mechanisms", "forge 1 from 1 ingot and 1 timber at a Blacksmith Anvil"],
	"canvas": ["Canvas", "craft it from reeds in the crafting menu"],
	"charcoal": ["Charcoal", "bake timber in a Charcoal Kiln"],
	"coal": ["Coal", "pick it up in the mountain"],
	"clay": ["Clay", "pick it up in the marsh, or from the crates by the old piers and kilns"],
	"slime": ["Marsh slime", "pick it up in the marsh"],
	"copper_ore": ["Copper ore", "dig it from the copper seam in the marsh"],
	"copper": ["Copper", "smelt 2 copper ore with 1 charcoal at a Field Workbench"],
	"brass": ["Brass", "make 2 from 1 copper and 1 ingot at a Field Workbench"],
	"silk": ["Silk", "gather it from webs in the grove with E"],
	"steel": ["Steel", "smelt it in a Blast Furnace with Bellows"],
	"buttons": ["Buttons", "tip made goods at Old Tolliver's cart, by the order board"],
	"raw_crystal": ["Raw crystal", "pick it up in the old workshop"],
	"crystal": ["Cut crystal", "cut it from raw crystal at a Blacksmith Anvil"],
	"brick": ["Brick", "bake 2 from 2 clay and 1 charcoal at a Field Workbench"],
	"limestone": ["Limestone", "dig it from the pale seam in the mountain"],
	"silver_ore": ["Silver ore", "dig it from the vein in the cavern, or pick it up in the old workshop"],
	"silver": ["Silver", "smelt 2 silver ore with 1 charcoal at a Blacksmith Anvil"],
}
## What a material goes into, for those that do not say so by their name.
const FOR := {
	"timber": "building, most recipes and charcoal",
	"fittings": "lamps, pulleys, wheels, gears and other machine parts",
	"mechanisms": "winches, rams, miners and the machines that think",
	"torches": "lighting dark tunnels: G throws one",
}
## What a part can cost, in the order it is listed.
const COSTS := ["timber", "flint", "rope", "fittings", "mechanisms"]


## A material's name, what it is used for and where it comes from, for a tooltip. `recipes` are the
## catalog's crafting recipes.
static func about(id: String, recipes: Array) -> String:
	var uses: Array[String] = []
	for recipe: Dictionary in recipes:
		if int(recipe.get(id, 0)) > 0 or (recipe.get("extra_in", {}) as Dictionary).has(id):
			uses.append(str(recipe.title))
	var used: String = FOR.get(id, "")
	if used == "" and not uses.is_empty():
		used = ", ".join(uses.slice(0, 4)) + (" and more" if uses.size() > 4 else "")
	var out: Array[String] = [SOURCES[id][0] if SOURCES.has(id) else id.capitalize()]
	if used != "":
		out.append("Used for: %s." % used)
	if SOURCES.has(id):
		out.append("To get more: %s." % SOURCES[id][1])
	return "\n".join(out)


## What a part costs, for the HUD. Free-Build charges nothing, so there it is only what a campaign would.
static func price(cost: Dictionary, have: Dictionary, charged: bool) -> String:
	if charged:
		return cost_text(cost, have)
	var text := amounts(cost)
	return "" if text == "" else text + " in a campaign"


## "3 timber (have 5), 4 flint (have 1)" for a part's cost. "" if it is free.
static func cost_text(cost: Dictionary, have: Dictionary) -> String:
	var out: Array[String] = []
	for id: String in COSTS:
		var need := int(cost.get(id, 0))
		if need > 0:
			out.append("%d %s (have %d)" % [need, str(SOURCES[id][0]).to_lower(), int(have.get(id, 0))])
	return ", ".join(out)


## "2 timber, 1 rope" for what a part is made of. "" for nothing.
static func amounts(of: Dictionary) -> String:
	var out: Array[String] = []
	for id: String in COSTS:
		if int(of.get(id, 0)) > 0:
			out.append("%d %s" % [of[id], str(SOURCES[id][0]).to_lower()])
	return ", ".join(out)


## One line for each material that is short, saying where to get it. A recipe passes its own `ids`.
static func shortfalls(cost: Dictionary, have: Dictionary, ids: Array = COSTS) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids:
		var need := int(cost.get(id, 0))
		if need > int(have.get(id, 0)):
			out.append("%s %d of %d: %s." % [SOURCES[id][0], maxi(0, int(have.get(id, 0))), need, SOURCES[id][1]])
	return out


## What to do about a reason from World.place_problem. "" if the reason already says.
static func fix(problem: String, kind: String, cost: Dictionary, have: Dictionary) -> String:
	if problem.begins_with("Need "):
		var short := shortfalls(cost, have)
		if not short.is_empty():
			return "\n".join(short.slice(0, 3))
		if problem.contains("steel"):
			return "Steel: smelt it in a Blast Furnace with Bellows."
		return "Iron fittings: %s." % SOURCES.fittings[1] if problem.contains("fitting") else ""
	if problem == "Not enough timber.":
		return "Hold right click on a part you don't need to get its timber back."
	if problem.begins_with("Reverse-engineer"):
		var kit := GoblinFactory.part_kit(kind)
		return "Press E on the Camp Workbench and unlock the %s." % Unlocks.title(kit) if kit > 0 else ""
	if problem.begins_with("Old Tolliver"):
		return "%s, for buttons. His cart stands by the order board, and made goods earn buttons." % Unlocks.title(GoblinFactory.part_kit(kind))
	if problem.begins_with("Place waterwheels"):
		return "Aim down into running water: the brook, the gorge river or a waterfall."
	if problem.begins_with("Blocked by ground"):
		return "Turn it with the wheel, aim somewhere clearer, or dig the ground away."
	if problem.begins_with("Blocked by "):
		return "Move it over, turn it with the wheel, or hold right click on what is in the way."
	if problem.begins_with("Too far from solid rock"):
		return "Build out from the edge, or strengthen the parts that hold it."
	if problem == "You are standing there.":
		return "Step back a little."
	return ""
