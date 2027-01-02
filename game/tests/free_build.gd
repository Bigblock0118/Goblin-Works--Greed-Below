## Free-Build charges nothing for building, and says what a campaign would.
extends RefCounted

const Guide := preload("res://guide.gd")
const World := preload("res://world.gd")


## The crafting menu said "Free" beside every machine, because it asked for a price without a place.
static func campaign_menu(suite: SceneTree) -> void:
	var w: World = suite.new_world()
	w.execute({"c": "start_campaign"})
	var craft: CanvasLayer = preload("res://menus/workbench_menu.gd").new()
	craft.world = w
	suite.root.add_child(craft)
	if not craft.is_node_ready():
		await craft.ready
	craft.refresh()
	var stations: Array = craft._entries.keys().filter(func(key: String) -> bool: return not craft._entries[key].has("rec") and not craft._entries[key].has("kit"))
	var free: Array = stations.filter(func(key: String) -> bool: return not craft._state(craft._entries[key], w.stock()).cost.has("timber") or craft._is_free(craft._entries[key], w.stock()))
	suite.check(stations.size() > 3 and free.is_empty(), "the crafting menu prices every machine in a campaign %s" % [free])
	craft.queue_free()
	var unpriced: Array = World.KINDS.keys().filter(func(kind: String) -> bool: return Guide.cost_text(GoblinFactory.part_cost_of({"k": kind}, true), {}) == "")
	suite.check(unpriced.is_empty(), "and so does anything else that asks for a price %s" % [unpriced])


## Belts were free at any length.
static func belts(suite: SceneTree) -> void:
	var w: World = suite.new_world()
	w.execute({"c": "place", "k": "crusher", "p": Vector3(0, 0.6, -3)})
	var crusher := w.last_id
	w.execute({"c": "place", "k": "smelter", "p": Vector3(0, 0.6, 7)})
	var smelter := w.last_id
	w.execute({"c": "unlink", "id": crusher})
	var apart := w.bill_near(Vector3.ZERO, Bill.NEAR)
	var cost := w.link_cost(crusher, smelter)
	suite.check(cost.timber == 5 and cost.fittings == 1, "a 10 m conveyor has a price (%s)" % cost)
	w.execute({"c": "link", "from": crusher, "to": smelter})
	var joined := w.bill_near(Vector3.ZERO, Bill.NEAR)
	suite.check(joined.timber == apart.timber + 5 and joined.fittings == apart.fittings + 1, "which is on the cost sheet")
	w.execute({"c": "blueprint", "name": "line", "ids": [crusher, smelter]})
	suite.check(GoblinFactory.bill_of(w.data.blueprints.line) == joined, "and in a copy's price")
	var old := w.data.duplicate(true)
	old.gated = true
	old.erase("belts_paid")
	old.wood = 5
	old.flint = 10
	old.rope = 1
	suite.check(w.restore(old) and w.timber_left() == 0 and w.components_left().fittings == 0, "a campaign saved before that owes nothing for its belts (%s)" % w.components_left())


static func run(suite: SceneTree) -> void:
	belts(suite)
	await campaign_menu(suite)
	print("-- Free-Build costs")
	var w: World = suite.new_world()
	w.execute({"c": "place", "k": "crusher", "p": Vector3(0, 0.6, -3)})
	w.execute({"c": "place", "k": "wheel", "p": Vector3(0, 1.5, -12)})
	w.execute({"c": "place", "k": "deck", "p": Vector3(60, 0.075, -3)})
	suite.check(w.ids().size() == 3 and w.timber_left() == World.TIMBER, "building uses nothing up in Free-Build")
	var bill := w.bill_near(Vector3.ZERO, Bill.NEAR)
	suite.check(bill.parts == 2 and bill.timber == 7 and bill.flint == 4 and bill.rope == 1 and bill.fittings == 2 and bill.kits == [1], "the sheet adds up what stands nearby (%s)" % bill)
	suite.check(GoblinFactory.bill_of([w.part(w.ids()[0]), w.part(w.ids()[1])]) == bill, "and a copy of it costs the same")
	var recipes: Array = GoblinFactory.catalog().craft_recipes
	suite.check(Bill.raw(bill, recipes) == {"timber": 7, "flint": 4, "fiber": 2, "iron": 1}, "down to what must be gathered (%s)" % Bill.raw(bill, recipes))
	suite.check(Bill.text(bill, recipes).contains("Water & Wind Power (6 timber, 1 iron ingots)"), "with the kit it needs")
	suite.check(Bill.text(w.bill_near(Vector3(0, 0, 500), Bill.NEAR), recipes) == "", "and no sheet where nothing stands")
	var cost := GoblinFactory.part_cost_of({"k": "deck", "p": Vector3.ZERO}, true)
	suite.check(Guide.price(cost, {}, false).ends_with(" in a campaign") and Guide.price(cost, {"timber": 5}, true).contains("have 5"), "a price says whether it is charged")
