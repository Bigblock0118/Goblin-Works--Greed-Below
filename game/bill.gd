class_name Bill
## What a build would cost in a campaign, in words, from `GoblinFactory.bill_of` or `bill_near`.

const Guide := preload("res://guide.gd")

const NEAR := 40.0
## A made material, and how a crafting recipe names how many it gives.
const MADE := {"rope": "out_rope", "fittings": "out_fittings", "mechanisms": "out_mechanisms"}
const RAW := ["timber", "flint", "fiber", "iron"]


## "" if there are no parts.
static func text(bill: Dictionary, recipes: Array) -> String:
	if int(bill.get("parts", 0)) == 0:
		return ""
	var out: Array[String] = ["%d parts. In a campaign:" % bill.parts if bill.parts > 1 else "1 part. In a campaign:", _list(bill, Guide.COSTS)]
	if (MADE.keys() + ["frames"]).any(func(id: String) -> bool: return int(bill.get(id, 0)) > 0):
		out.append("From scratch: " + _list(raw(bill, recipes), RAW))
	if not bill.kits.is_empty():
		var names: Array = bill.kits.map(func(kit: int) -> String: return Guide.KITS[kit].trim_suffix(" Kit"))
		out.append("Kits to unlock once: %s (%s)" % [", ".join(names), _list({"timber": bill.kit_timber, "iron": bill.kit_iron}, RAW)])
	if int(bill.stronger) > 0:
		out.append("Strengthening and silk cable are not counted.")
	return "\n".join(out)


## The same cost with everything that is crafted turned into what it is made from.
static func raw(bill: Dictionary, recipes: Array) -> Dictionary:
	bill = bill.duplicate()
	# Braced frames are put together from made things, so they come apart first.
	for recipe: Dictionary in recipes:
		if (recipe.extra_out as Dictionary).has("frames"):
			bill.timber = int(bill.timber) + int(bill.get("frames", 0)) * int(recipe.timber)
			bill.fittings = int(bill.fittings) + int(bill.get("frames", 0)) * int(recipe.extra_in.fittings)
	var total := {}
	for id: String in RAW:
		total[id] = int(bill.get(id, 0))
	for id: String in MADE:
		for recipe: Dictionary in recipes:
			var gives := int(recipe.get(MADE[id], 0))
			if gives > 0:
				var times := ceili(float(bill.get(id, 0)) / gives)
				for from: String in RAW:
					total[from] += times * int(recipe[from])
				break
	return total


static func _list(amounts: Dictionary, ids: Array) -> String:
	var out: Array[String] = []
	for id: String in ids:
		if int(amounts.get(id, 0)) > 0:
			out.append("%d %s" % [amounts[id], str(Guide.SOURCES[id][0]).to_lower()])
	return ", ".join(out)
