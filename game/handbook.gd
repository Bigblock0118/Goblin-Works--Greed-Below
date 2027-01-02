extends RefCounted
## The engineering handbook, the third page of the inventory. What can be read from the game's own
## numbers is, so that it can't fall out of date.

const World := preload("res://world.gd")
const Cargo := preload("res://cargo.gd")
const Guide := preload("res://guide.gd")

const POWER_NOTE := "A waterwheel turns at %d rpm and gives %d power. Put wheels side by side, or join them with L, to add them up. A belt reaches 15 m: a pulley takes it further or round a corner, and a clutch stops everything after it (T). Ask a line for more power than it has and it slows.\n\nPress P to start or stop every waterwheel."
const CONNECTING := "Press L on one part, then on the other, to join them with a belt or a rod. O disconnects, and gives back what the belt took. A belt that carries goods takes 1 timber for every 2 m, and an iron fitting for every 6 m. Machines within 3 m of each other drop things across and need none. A belt that turns a machine takes 1 iron fitting, or 2 if it is longer than 13 m. A machine's signal arm shows how it is: hanging is idle, raised is working, level and trembling is stalled, swinging is blocked. Aim at it to read why.\n\nBackspace safely resets a jammed machine."
const BUILDING := "B switches between your tools and building. Left click places a part. Hold it down and drag to build up to 8 in a row. Hold right click to take a part away and get its materials back. A part faces you, or squares up with what you put it on. The wheel turns it a little and R a quarter turn, V stands it up, [ and ] change its size. Middle click takes another of whatever you point at. Ctrl+Z undoes and Ctrl+Y redoes.\n\nPoint near the end of a beam, deck, belt or pipe and the next one carries on from it. Stand on a deck and look out past its edge to build on over a drop.\n\nOver a gorge, bare oak reaches 6 m from solid rock, iron-strapped oak 14 m and steel 30 m."
const GEARS := "Aim at a gear's rim to mesh another with it. A big gear driving a small one turns faster and weaker. A small one driving a big one turns slower and stronger. Each gear turns the other way from the last. Bevel gears turn a corner, and driveshafts carry turning in a straight line."
const TRADE := """Machines come in groups. The Craft page shows what each group wants. Some want materials from farther out, some want you to do something first, and some want both.

Three orders go up on the order board once the quarry has sent 20 ingots to the rim. From then on you can also sell. Press E on the board and turn to Sell.

Sell from the camp's stores by hand, or switch a rim cart on. It empties the chests on the quarry rim of that one good by itself, unless an order wants it. Each sale lowers that price a little, and ten a minute is as much as it can bear.

Coin buys supplies and room for more goblins. It never buys a machine."""
const LOGIC := "A lever, trip plate, governor, linkage or timer pulls rods. Press L on it and on a clutch, winch, ram or hinge to join them. T pulls a lever by hand. A governor pulls while its driveshaft turns fast enough, and a timer passes a pull on after a few seconds."

const CARTS := "A mine cart goes on the first rail of a track. Hold T beside it to push it, lead a winch's rope to it, or press E to ride it: up to four goblins fit, and one to a barrel.\n\nW pumps it along the way you look, S drags a foot, A and D lean, Space jumps off. Pumping together gets a cart up slopes that one goblin can't manage, and more feet stop it sooner. Lean into fast corners, and slow down before the end of the track, or you come off. Your pockets and the cart's load are safe either way."
const TOGETHER := "Everything can be done alone. Some of it goes better with a friend.\n\nHold T together: two goblins crank a winch, turn a crusher or push a cart nearly twice as fast as one, and a winch lifts twice as much.\n\nOld dwarf gearwheels lie about the valley, too heavy for a pocket. E takes hold and E lets go. Two carry one at a walk and can lift it onto a cart, deck or hauler. Alone you drag it, slowly, and need a ramp to get it up on anything. Put it down on the scales by the order board on the quarry rim, and the buyer pays coin. A find stays where you leave it."


## The pages, each {title, text}.
static func pages() -> Array[Dictionary]:
	var catalog: Dictionary = GoblinFactory.catalog()
	var materials: Array[String] = []
	for id: String in Guide.SOURCES:
		materials.append(Guide.about(id, catalog.craft_recipes))
	return [
		{"title": "Building", "text": BUILDING},
		{"title": "Power", "text": POWER_NOTE % [World.WHEEL_RPM, World.WHEEL_POWER]},
		{"title": "Connecting and faults", "text": CONNECTING},
		{"title": "What machines make", "text": _machines(catalog.recipes)},
		{"title": "What machines need", "text": _needs()},
		{"title": "Mine carts", "text": CARTS},
		{"title": "Working together", "text": TOGETHER},
		{"title": "Gears", "text": GEARS},
		{"title": "Levers and logic", "text": LOGIC},
		{"title": "Unlocking and selling", "text": TRADE},
		{"title": "Materials", "text": "\n\n".join(materials)},
	]


static func _name(kind: String) -> String:
	return load("res://hud.gd").PARTS[kind][0]


static func _machines(recipes: Array) -> String:
	var out: Array[String] = []
	for recipe: Dictionary in recipes:
		var fuel := int(recipe.fuel_charcoal)
		out.append("%s: %d %s%s makes %d %s in %s s%s." % [_name(recipe.machine), recipe.input_count, Cargo.NAMES[int(recipe.input_cargo)],
				" and %d charcoal" % fuel if fuel > 0 else "", recipe.output_count, Cargo.NAMES[int(recipe.output_cargo)],
				str(snappedf(recipe.seconds, 0.1)).trim_suffix(".0"), ", faster when turned faster" if recipe.rpm_scaled else ""])
	var hud := load("res://hud.gd")
	for kind: String in ["kiln", "sawmill", "trip_hammer", "smelter", "miner"]:
		out.append("\n%s. %s" % [_name(kind), hud.PARTS[kind][1]])
	return "\n".join(out)


static func _needs() -> String:
	var hud := load("res://hud.gd")
	var out: Array[String] = []
	for kind: String in World.NEEDS:
		if hud.PARTS.has(kind):
			out.append("%s: %s" % [hud.PARTS[kind][0], hud.needs(kind)])
	return "\n".join(out)
