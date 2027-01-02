extends RefCounted
## What belts, bins and porters carry: names for the panel, and which model to draw.
## The numbers are the ones in factory/rules/src/goods.rs.

const MODELS := {0: "iron_ore", 1: "quarry_rock", 2: "iron_ingot", 3: "copper_ore", 4: "copper_ingot", 5: "steel_ingot", 6: "silver_ore", 7: "silver_ingot", 8: "charcoal", 9: "coal_seam", 10: "limestone",
	11: "timber", 12: "fittings", 13: "mechanisms", 14: "planks", 15: "frame"}
const NAMES := {0: "iron ore", 1: "crushed ore", 2: "iron ingot", 3: "copper ore", 4: "copper ingot", 5: "steel ingot", 6: "silver ore", 7: "silver ingot", 8: "charcoal", 9: "coal", 10: "limestone", 11: "timber", 12: "iron fittings", 13: "mechanism", 14: "planks", 15: "braced frame"}
## Where the shared stock keeps what a player can load by hand.
const STOCK := {0: "raw_ore", 2: "iron", 8: "charcoal", 9: "coal", 10: "limestone"}
## These fill the shared stock until a player gives them somewhere else to put things.
const MAKERS := {"kiln": "charcoal", "sawmill": "planks", "trip_hammer": "what it forges", "joining_bench": "what it joins"}


static func model(cargo: int) -> String:
	return MODELS.get(cargo, "iron_ore")


## The E line for a bin or hopper, or "" when there is nothing to load.
static func load_key(world: Object, id: int) -> String:
	var cargo: int = world.hand_cargo(id)
	var have := _have(world, cargo)
	var held := int(world.state(id).get("in", 0))
	var most := int(world.part(id).get("set", 0))
	if have <= 0 or not NAMES.has(cargo):
		return ""
	if held >= most:
		return "Input full (%d/%d)" % [held, most]
	return "E   load 1 %s (%d/%d, you have %d)" % [NAMES[cargo], held, most, have]


## The E line for a joining bench.
static func bench_key(world: Object, id: int) -> String:
	var bench: Dictionary = world.bench(id)
	if int(bench.wants) >= 0:
		return "E   put in 1 %s" % str(NAMES[bench.wants]).trim_suffix("s")
	if bench.trays.all(func(tray: Array) -> bool: return tray[1] >= tray[2]):
		return "Both trays are full"
	return ""


static func loaded(world: Object, id: int) -> String:
	return "Loaded 1 %s." % NAMES.get(world.hand_cargo(id), "item")


## What a furnace burns, and where a kiln, sawmill or forge puts what it makes.
static func lines(world: Object, id: int) -> Array[String]:
	var out: Array[String] = []
	var spec: Dictionary = world.part(id)
	if spec.k in ["smelter", "blast_furnace"]:
		var held := int(world.state(id).get("in", 0))
		var ore := int(world.state(id).get("cargo", 0))
		if held > 0:
			out.append("Holds %d %s. It smelts one kind at a time" % [held, NAMES.get(ore if ore in [2, 3, 6] else 1)])
		var hold: Array = world.state(id).get("hold", [0, 0, 0])
		var beside: Array[String] = []
		for i in 3:
			if int(hold[i]) > 0:
				beside.append("%d %s" % [int(hold[i]), ["charcoal", "coal", "limestone"][i]])
		if not beside.is_empty():
			out.append("Beside it: %s. It uses this before your stock" % ", ".join(beside))
	elif spec.k == "joining_bench":
		var bench: Dictionary = world.bench(id)
		var trays: Array[String] = []
		for tray: Array in bench.trays:
			trays.append("%s %d/%d" % [NAMES[tray[0]], tray[1], tray[2]])
		out.append("Joins %s into a %s. In the trays: %s" % [" and ".join(bench.trays.map(func(t: Array) -> String: return NAMES[t[0]])), NAMES[bench.makes], ", ".join(trays)])
	if MAKERS.has(spec.k) and spec.to == 0:
		out.append("Puts %s in your stock. Press L to send it somewhere by belt instead" % MAKERS[spec.k])
	return out


## What a flap gate does, and where its two outlets lead. `name_of` gives the name of a part.
static func gate_lines(world: Object, id: int, name_of: Callable) -> Array[String]:
	var spec: Dictionary = world.part(id)
	var out: Array[String] = []
	if spec.to == 0:
		out.append("Put a chest, belt or machine within 3 m, or press L to choose where things go.")
		return out
	var second := "Nothing yet. Press L to choose one" if spec.alt == 0 else str(name_of.call(spec.alt))
	out.append("First outlet: %s. Second: %s" % [name_of.call(spec.to), second])
	if spec.rods.is_empty():
		out.append("It %s" % world.flap_says(spec.set))
	else:
		out.append("A rod works it: everything goes to the second outlet while it is pulled")
	return out


static func _have(world: Object, cargo: int) -> int:
	if cargo == 0:
		return world.my_ore()
	return world.timber_left() if cargo == 11 else int(world.stock().get(STOCK.get(cargo, ""), 0))


## What a porter has in the basket, and what they were told to carry.
static func porter_lines(world: Object, worker: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if int(worker.get("role", 0)) != 2:
		return out
	var carried := int(worker.get("carried", 0))
	if carried > 0:
		out.append("In the basket: %d of %d, %s" % [carried, world.basket_size(), world.porter_says(int(worker.cargo))])
	if not world.porter_choices(int(worker.id)).is_empty():
		out.append("T   change what they carry (%s)" % world.porter_says(int(worker.get("want", -1))))
	return out
