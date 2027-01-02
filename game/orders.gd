class_name Orders
extends RefCounted
## Who sends each order, and in what words. What it asks and pays is in factory/rules/src/orders.rs.
## To change a name or a letter, change it here. Nothing else knows them.

const LETTERS := {
	1: {"from": "Marta Spann", "trade": "Bridge builder", "title": "A steady load",
		"says": "I set rivets all day, and I can't stand waiting for iron. Don't send me a heap. Send a steady line, with nobody running after it.",
		"how": "Get 8 ingots into a chest on the rim within one minute. Feed or crank anything by hand and the minute starts again. One smelter is too slow."},
	2: {"from": "The Baron of Nether Wick", "trade": "Gates and bars, in a hurry", "title": "Oak and iron",
		"says": "A gate. A large one. Planks AND iron, soon, and kindly don't ask what is on the other side of it.",
		"how": "Bring planks and ingots to chests on the rim. A chest holds one kind of thing, so the two need a line each. Press E on the chest to hand them over."},
	3: {"from": "Dorrin Deepwright", "trade": "Dwarf, maker of odd machines", "title": "Small exact parts",
		"says": "Fittings and mechanisms, if you would be so kind. Forged, not filed. And tell me, how deep have you got?",
		"how": "Send ingots on to a trip-hammer forge, and what it forges to a chest on the rim. Press E on the chest to hand it over."},
}
## Who buys what nobody ordered, by the numbers in factory/rules/src/market.rs.
const BUYERS := {
	1: {"name": "Marta Spann", "wants": "Bridge builder. Pays best for ingots and steel."},
	2: {"name": "The Baron of Nether Wick", "wants": "Gates and bars. Takes planks, braced frames and brick, and is stingy with iron."},
	3: {"name": "Dorrin Deepwright", "wants": "Dwarf. Small exact parts, and metals that aren't iron."},
}
const GOODS := {2: "ingots", 12: "fittings", 13: "mechanisms", 14: "planks", 15: "braced frames"}
const STEADY := 1


static func letter(id: int) -> Dictionary:
	return LETTERS.get(id, {"from": "Somebody", "trade": "", "title": "Order %d" % id, "says": "", "how": ""})


## "7 / 12 planks", one for each thing it wants.
static func counts(order: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for want: Array in order.wants:
		out.append("%d / %d %s%s" % [int(want[1]) if order.done else int(want[2]), int(want[1]), GOODS.get(int(want[0]), "goods"), " in the last minute" if int(order.id) == STEADY else ""])
	return out


static func pay(order: Dictionary) -> String:
	var out := PackedStringArray()
	if int(order.crew) > 0:
		out.append("room for %d more goblins at the camp bell" % int(order.crew))
	if int(order.cables) > 0:
		out.append("%d braided cables, for stronger winches and faster belts" % int(order.cables))
	if int(order.steel) > 0:
		out.append("%d steel, for tools and long spans" % int(order.steel))
	return ", ".join(out).capitalize() if out.is_empty() else out[0].left(1).to_upper() + ", ".join(out).substr(1)


## What the quarry's box on the HUD says once the first 20 ingots are up: {title, text}.
static func sheet(orders: Array[Dictionary]) -> Dictionary:
	for order: Dictionary in orders:
		if order.active:
			return {"title": letter(order.id).title, "text": "For %s\n%s" % [letter(order.id).from, "\n".join(counts(order))]}
	if orders.any(func(order: Dictionary) -> bool: return not order.done):
		return {"title": "New orders", "text": "Pick one at the order board, on the rim or in camp"}
	return {"title": "Every order filled", "text": "No letters on the board for now"}
