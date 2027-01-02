extends RefCounted
## What the screen tells a player who is stuck. Called from run_tests.gd.

const Guide := preload("res://guide.gd")


static func run_all(suite: SceneTree) -> void:
	print("-- Guidance for a stuck player")
	var cost: Dictionary = GoblinFactory.part_cost_of({"k": "smelter", "p": Vector3.ZERO}, true)
	var have := {"timber": 5, "flint": 1}
	suite.check(Guide.cost_text(cost, have) == "2 timber (have 5), 6 flint (have 1)", "a part's cost is listed with what you have")
	var fix: String = Guide.fix("Need 5 flint/cobble.", "smelter", cost, have)
	suite.check(fix.begins_with("Flint 1 of 6: ") and not fix.contains("Timber"), "only what is short is named, with where to get it")
	suite.check(Guide.fix("Reverse-engineer that at the Camp Workbench first.", "gear", {}, {}).contains("Gears & Heavy Forge"), "a locked part names its kit")
	for reason: String in ["Not enough timber.", "Blocked by ground.", "Blocked by a beam.", "You are standing there.", "Place waterwheels and water pumps in a flowing stream or waterfall channel.", "Too far from solid rock. Oak reaches 6 m out."]:
		suite.check(Guide.fix(reason, "beam", {}, {}) != "", "says what to do about: " + reason)
	for kind: String in preload("res://hud.gd").PARTS:
		var kit := GoblinFactory.part_kit(kind)
		suite.check(kit == 0 or Unlocks.GROUPS.has(kit), "there is a name for the kit of the " + kind)
	for id: String in Guide.COSTS:
		suite.check(Guide.SOURCES.has(id), "there is somewhere to get " + id)
	for recipe: Dictionary in GoblinFactory.catalog().craft_recipes:
		var used: Array = (recipe.extra_in as Dictionary).keys()
		if int(recipe.canvas) > 0:
			used.append("canvas")
		for id: String in used:
			suite.check(Guide.SOURCES.has(id), "there is somewhere to get " + id)


## Search and pin in the crafting menu. `suite` has a screen to put them on.
static func menu(suite: SceneTree) -> void:
	var craft: CanvasLayer = preload("res://menus/workbench_menu.gd").new()
	suite.root.add_child(craft)
	craft._filter("flint")
	var book := {}
	for page: Dictionary in preload("res://handbook.gd").pages():
		book[page.title] = page.text
	suite.check(str(book["What machines make"]).contains("Smelter: 2 crushed ore and 1 charcoal makes 1 iron ingot in 10 s."), "the handbook reads the machines' recipes from the game")
	suite.check(str(book["What machines need"]).contains("Crusher: Runs at "), "and what each machine needs to run")
	var about: String = Guide.about("flint", GoblinFactory.catalog().craft_recipes)
	suite.check(about.begins_with("Flint\nUsed for: Crude Stone Pick") and about.contains("To get more: "), "a material's tooltip says what it is for and where to get it")
	var shown: Array = craft._entries.keys().filter(func(key: String) -> bool: return craft._entries[key].pocket.visible)
	suite.check("crude_pick" in shown and not "hemp_rope" in shown, "search finds recipes by what goes into them")
	craft._filter("waterwheel")
	suite.check(craft._sections[4].visible and not craft._sections[1].visible and craft._entries["kit:1"].pocket.visible and not craft._entries["kit:4"].pocket.visible, "search shows the groups that have a match")
	craft._filter("")
	suite.check(craft._entries.values().all(func(entry: Dictionary) -> bool: return entry.pocket.visible), "an empty search shows everything")
	suite.check(craft.STATIONS.all(func(kind: String) -> bool: return not craft._state(craft._entries[kind], {}).cost.is_empty()), "every station says what it costs in a campaign")
	_hurdles(suite, craft)
	_thoughts(suite)
	craft.pin("crude_pick")
	craft.pin("crude_axe")
	suite.check(craft.pinned == "crude_axe", "one recipe is pinned at a time")
	craft.pin("crude_axe")
	suite.check(craft.pinned == "", "pressing it again unpins it")
	craft.queue_free()


## The Craft page says what a group of machines wants, and how far along the crew is.
static func _hurdles(suite: SceneTree, craft: CanvasLayer) -> void:
	var world: RefCounted = preload("res://world.gd").new()
	world.execute({"c": "start_campaign"})
	suite.check(world.unlocks().size() == Unlocks.GROUPS.size() and world.unlocks().all(func(group: Dictionary) -> bool: return Unlocks.GROUPS.has(int(group.kit)) and (group.deed == "" or Unlocks.DEEDS.has(group.deed)) and group.goods.all(func(good: Array) -> bool: return Guide.SOURCES.has(good[0]))), "every group of machines has a name, words for its hurdle and somewhere to get its materials")
	var all: Dictionary = world.data
	all.crushed_alone = 7
	all.wood = 50
	all.iron = 20
	all.drawn = 40
	world.data = all
	craft.world = world
	craft.refresh()
	var gears: Dictionary = craft._state(craft._entries["kit:3"], craft._have())
	suite.check(gears.blocked == "Crush 12 ore with nobody cranking: 7 of 12" and craft._entries["kit:3"].pocket.lock.visible, "a locked group says what it wants done (%s)" % gears.blocked)
	suite.check(world.execute({"c": "unlock_kit", "kit": 3}) != "", "materials alone don't unlock it")
	all = world.data
	all.crushed_alone = 12
	world.data = all
	suite.check(craft._state(craft._entries["kit:3"], craft._have()).blocked == "" and world.execute({"c": "unlock_kit", "kit": 3}) == "", "and once it is done, it unlocks")
	craft.world = null


## The goblin says each notion once, as the crew gets near it, earns it and has it.
static func _thoughts(suite: SceneTree) -> void:
	var thoughts: Node = preload("res://thoughts.gd").new()
	var winch := {"kit": 2, "open": false, "goods": [["timber", 8, 0], ["iron", 2, 0]], "deed": "pick_up", "done": 0, "needed": 5}
	var forge := {"kit": 3, "open": true, "goods": [], "deed": "", "done": 0, "needed": 0}
	var first: Dictionary = thoughts.look([winch, forge], false)
	suite.check(first.get("id") == "2_grumble" and thoughts.said.has("3_learned"), "what the crew already had is no news, and Grizzle wants the first thing they lack (%s)" % first.get("id", ""))
	thoughts.said["2_grumble"] = true
	suite.check(thoughts.look([winch, forge], false).is_empty(), "each line is said once")
	winch.done = 2
	suite.check(thoughts.look([winch, forge], false).get("id") == "2_near", "a few loads by hand and he notices a need")
	winch.done = 5
	suite.check(thoughts.look([winch, forge], false).get("id") == "2_ready", "once earned, he has the idea")
	winch.open = true
	suite.check(thoughts.look([winch, forge], false).get("id") == "2_learned", "and once unlocked, he has worked it out")
	var kept: Array = thoughts.save()
	thoughts.restore(JSON.parse_string(JSON.stringify(kept)))
	suite.check(thoughts.said.size() == kept.size(), "what has been said is kept in the save")
	suite.check(thoughts.LINES.keys().all(func(kit: int) -> bool: return Unlocks.GROUPS.has(kit)) and Unlocks.GROUPS.keys().all(func(kit: int) -> bool: return thoughts.LINES.has(kit) and thoughts.LINES[kit].has("learned")), "every group of machines has its lines")
	thoughts.free()
