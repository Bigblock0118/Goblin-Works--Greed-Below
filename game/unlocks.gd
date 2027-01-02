class_name Unlocks
extends RefCounted
## What each group of machines is called, and in what words it says what it wants. What it asks for
## is in factory/rules/src/unlocks.rs.

## `part` stands for the group in pictures.
const GROUPS := {
	1: {"title": "Water & Wind Power", "part": "wheel", "parts": "Waterwheel, Windmill, Pulley, Clutch, Slat Belt, Sawmill and Lumberjack Camp",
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
}
const DEEDS := {
	"pick_up": "Take %d ingots out by hand",
	"crush_alone": "Crush %d ore with nobody cranking",
	"deliver": "Collect %d ingots on the quarry rim",
	"orders": "Fill any order on the order board",
	"order": "Fill Marta Spann's steady load",
}


static func title(kit: int) -> String:
	return GROUPS.get(kit, {"title": "Group %d" % kit}).title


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
