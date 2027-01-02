class_name Unlocks
extends RefCounted
## What each group of machines is called, and in what words it says what it wants. What it asks for
## is in factory/rules/src/unlocks.rs.

## `part` stands for the group in pictures.
const GROUPS := {
	1: {"title": "Water & Wind Power", "part": "wheel", "parts": "Waterwheel, Windmill, Pulley, Clutch, Slat Belt and Sawmill",
		"why": "The camp's first power."},
	2: {"title": "Winches & Lifts", "part": "winch", "parts": "Winch, Sheave, Ram, Tipper, Pump and Water Pipe",
		"why": "Nobody builds a lift until their arms hurt."},
	3: {"title": "Gears & Heavy Forge", "part": "gear", "parts": "Gear, Bevel, Shaft, Joint, Trip-Hammer, Cam Hammer, Rollers and Bellows",
		"why": "Show that a crusher can look after itself."},
	4: {"title": "Auto-Miner", "part": "miner", "parts": "the Miner",
		"why": "Nobody lends a drill to a crew that has sent nothing up."},
	5: {"title": "Levers & Timers", "part": "lever", "parts": "Lever, Trip Plate, Governor, Linkage and Timer",
		"why": "For a crew that somebody has paid at least once."},
	6: {"title": "Steam", "part": "steam_engine", "parts": "the Steam Boiler",
		"why": "Pipes want copper, and gauges want brass. The marsh has the copper."},
	7: {"title": "Rails & Haulers", "part": "cart", "parts": "Rail, Mine Cart, Docking Clamp and Hauler",
		"why": "Marta Spann wants a steady load, and rails are how you keep it steady."},
	8: {"title": "Blast Furnace", "part": "blast_furnace", "parts": "the Blast Furnace",
		"why": "It needs a lining that won't melt: brick from marsh clay, and limestone from the mountain."},
	9: {"title": "Runestones", "part": "runic_relay", "parts": "the Runic Relay",
		"why": "Dwarf work. The deep has the silver, and the old workshop has the crystal."},
	10: {"title": "Bins & Hoppers", "part": "hopper", "parts": "Bin and Hopper",
		"why": "For a crew with more than one basket to fill."},
}
## What Old Tolliver sells for buttons. Nobody needs any of it to get on.
const WARES := {
	21: {"title": "Stairs", "image": "stairs", "why": "Kinder on the knees than a ladder."},
	22: {"title": "Guardrails", "image": "guardrail", "why": "Fewer goblins over the edge."},
	23: {"title": "Posts & Work-Lamps", "image": "post_lantern", "why": "Lantern posts, and lamps to hang."},
	24: {"title": "Flap Gate", "image": "flap_gate", "why": "Sends a belt two ways in turn."},
	25: {"title": "Slime Pads", "image": "slime_pad", "why": "Bounce up, or land soft."},
	41: {"title": "Crew Cooking Pots", "image": "gear_pot", "why": "Your workers wear them. Mostly clean.", "hat": "pot"},
	42: {"title": "Crew Pointy Hats", "image": "gear_pointy", "why": "Your workers look wise from afar.", "hat": "pointy"},
	43: {"title": "Crew Top Hats", "image": "gear_top_hat", "why": "For workers who have arrived.", "hat": "top_hat"},
}
const DEEDS := {
	"pick_up": "Take %d ingots out by hand",
	"crush_alone": "Crush %d ore with nobody cranking",
	"deliver": "Collect %d ingots on the quarry rim",
	"orders": "Fill any order on the order board",
	"order": "Fill Marta Spann's steady load",
}


static func title(kit: int) -> String:
	return GROUPS.get(kit, WARES.get(kit, {"title": "Group %d" % kit})).title


## Why a part can't be built yet.
static func locked(kit: int) -> String:
	return ("Locked. Old Tolliver sells %s for buttons" if WARES.has(kit) else "Locked. Unlock the %s at the Camp Workbench") % title(kit)


## The hats that the crew has for its workers.
static func hats(groups: Array) -> Array[String]:
	var out: Array[String] = []
	for group: Dictionary in groups:
		if group.bought and WARES.get(int(group.kit), {}).has("hat"):
			out.append(WARES[int(group.kit)].hat)
	return out


## "Crush 12 ore with nobody cranking: 7 of 12", or "" for a group that only wants goods.
static func deed(group: Dictionary) -> String:
	if group.deed == "":
		return ""
	var line: String = DEEDS[group.deed]
	if line.contains("%d"):
		line = line % int(group.needed)
		return line + (": done" if earned(group) else ": %d of %d" % [group.done, group.needed])
	return line + (": done" if earned(group) else "")


static func earned(group: Dictionary) -> bool:
	return int(group.done) >= int(group.needed)
