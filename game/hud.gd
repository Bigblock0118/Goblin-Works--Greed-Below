extends CanvasLayer
## Everything drawn on the screen: stock, hotbar, prompts, and the inventory with the
## list of controls. It shows what the builder tells it and never changes the world.

signal part_picked(kind: String)
signal copy_picked(title: String)

const World := preload("res://world.gd")
const Guide := preload("res://guide.gd")
const Handbook := preload("res://handbook.gd")
const Cargo := preload("res://cargo.gd")
const Arms := preload("res://creatures/arms.gd")
const ArmsModels := preload("res://creatures/arms_models.gd")

## Name and one-line description of each part.
const PARTS := {
	"beam": ["Beam", "Posts, frames and arms. V stands it up, [ and ] change its length."],
	"deck": ["Deck", "Floors, bridges and lift platforms. V stands it up as a wall or door."],
	"hinge": ["Hinge", "Put it at an edge, then a part against it. Locked until you press E. Then it swings freely. V stands it up like a door."],
	"ram": ["Ram", "Pushes the part you place against its end, or swings a hinge within 4 m. Needs a belt."],
	"winch": ["Winch", "Lifts what hangs below it or below a rope pulley, or pulls a hinge open. Crank it by holding T, or give it a belt. Slower lifts more."],
	"rail": ["Rail", "Lay these up to 10 m apart. Each joins the last, and the track bends and climbs between them."],
	"dock": ["Docking clamp", "Goes on a rail partway along a track. It holds the cart there while a bin fills or tips, then sends it on."],
	"hauler": ["Hauler", "A wagon that goes anywhere with a gentle enough slope. Build bins on its bed, then press E to drive it."],
	"cart": ["Mine cart", "Goes on the first or last rail of a track. Build a bin or deck on it, then hold T to push it, or put a winch near one end."],
	"wheel": ["Waterwheel", "Turns at %d rpm and gives %d power, through belts of up to 15 m. Put wheels side by side, or join them with F, to add up their power." % [World.WHEEL_RPM, World.WHEEL_POWER]],
	"pulley": ["Pulley", "Takes a belt further, or around a corner. Each belt reaches 15 m."],
	"clutch": ["Clutch", "Goes between two belts. Press T to stop or start everything after it."],
	"sheave": ["Rope pulley", "Hang it above what you want to lift, and lead a winch's rope over it."],
	"gear": ["Gear", "Point at another gear's rim to mesh with it. A bigger gear turns slower and stronger. Each one turns the other way from the last."],
	"bevel": ["Bevel gear", "Point at the rim of another bevel gear to turn a corner."],
	"shaft": ["Driveshaft", "Carries turning in a straight line. Put gears on it, or run its end into a machine, waterwheel or clutch."],
	"joint": ["Universal joint", "Goes on the end of a driveshaft. Press F on two of them to run a driveshaft at an angle between them."],
	"lever": ["Lever", "Press F on it and a clutch, winch, ram, hinge or linkage to join them with a rod. T pulls it."],
	"trip": ["Trip plate", "Pulls its rods while something that moves touches it. Good for stopping or reversing a lift, and for traps: creatures set it off, goblins don't."],
	"governor": ["Governor", "Goes on a driveshaft. Pulls its rods while the shaft turns fast enough."],
	"linkage": ["Linkage", "Pulls its rods when any, all or none of the rods into it are pulled, or the other way each time."],
	"timer": ["Timer", "Passes a pull on after a few seconds."],
	"miner": ["Miner", "Digs the ore it stands on. A belt from a waterwheel turns it, and the ore leaves by its spout."],
	"crusher": ["Crusher", "Crushes ore and passes it to a smelter. Needs a belt."],
	"smelter": ["Smelter", "Turns crushed iron ore, or copper or silver ore as it is, into ingots with charcoal and passes them to a chest. Burns charcoal or coal that a belt brings, then your stock."],
	"chest": ["Chest", "Holds finished ingots. E collects them."],
	"bin": ["Bin", "Carries raw ore, crushed ore or ingots (one kind at a time). Lifts when full and returns empty."],
	"hopper": ["Hopper", "Buffers raw ore, crushed ore or ingots and feeds the next chute, belt or machine."],
	"chute": ["Gravity chute", "Slides cargo downhill with no power needed. [ and ] change its length."],
	"slat_belt": ["Powered slat belt", "Carries any mixture of cargo across or uphill up to 45°. Needs a belt or driveshaft."],
	"flap_gate": ["Flap gate", "Passes things on to two places within 3 m. Shares evenly, or press T to sort out what just went through. [ and ] change what it does, and a rod can work it."],
	"tipper": ["Tipper coupler", "Catches a lifted bin at the top of a shaft and tips its cargo into a hopper, chute or machine."],
	"torch": ["Wall Torch", "Warm flickering torch for tunnels, walls and posts. Costs 1 timber."],
	"post_lantern": ["Post Lantern", "Sturdy timber lantern post to light walkways and camp roads. Costs 1 timber."],
	"work_lamp": ["Work-Lamp", "Bright copper-hooded hanging lamp for deep quarry pits, cranes and lifts. Costs 1 timber."],
	"workbench": ["Field Workbench", "Unlocks Stage 2 crafting: Rope Bundles and Forged Iron Fittings."],
	"kiln": ["Charcoal Kiln", "Bakes 1 Timber into 2 Charcoal in 8 s (E to load). Press F to send it to a smelter by belt."],
	"anvil": ["Blacksmith Anvil", "Unlocks Stage 3 forging: Iron Tools and Precision Iron Mechanisms."],
	"sawmill": ["Water Sawmill", "Water-powered saw that turns 1 Timber into 2 planks (E to load). Can feed a kiln or a chest."],
	"trip_hammer": ["Trip-Hammer Forge", "Water-powered forge that stamps Iron Ingots into Fittings (x3) or Mechanisms (T toggles mode). Can fill a chest."],
	"ladder": ["Wooden Ladder", "Climbable vertical ladder. Snaps to cliffs, walls & deck edges; [ and ] adjust height."],
	"stairs": ["Catwalk Stairs", "Walkable 45-degree timber stair flight with 6 stepped treads."],
	"guardrail": ["Wooden Guardrail", "Timber safety rail for walkways, roofs and quarry rims. Hold and drag to build a row."],
	"slime_pad": ["Slime Bounce Pad", "Cushions big falls and bounces goblins right back up with zero knockdown."],
	"camp_bell": ["Foreman's Camp Bell", "Press E to wake napping workers and summon new recruits as your charter rank rises."],
	"soup_cauldron": ["Camp Soup Cauldron", "Press E to add rations (fiber/timber) for a 125% goblin worker hustle buff."],
	"windmill": ["Canvas Windmill", "60-130 power outdoors (scales with height). Gives 0 power underground."],
	"pump": ["Water Pump", "Needs a flowing stream (Campaign) and power. Pushes 100 PSI into water pipes."],
	"water_pipe": ["Copper Water Pipe", "Carries pressurized water to boilers. Leaky until caulked with Marsh Slime (E) or upgraded."],
	"steam_engine": ["Copper Steam Boiler", "300 power @ 30 rpm anywhere when fed charcoal/coal and >= 20 PSI piped water."],
	"cam_hammer": ["Cam-Driven Drop Hammer", "Low-RPM (5-25 rpm) 2-ore burst crusher. Heavy tremor noise; doubles as a trap."],
	"crushing_rollers": ["Twin Crushing Rollers", "Fast (20-60 rpm) smooth, quiet continuous ore crusher for deep shafts."],
	"bellows": ["Mechanical Bellows", "Connect (F) to a furnace for 2x iron smelt speed and Act 3 Steel smelting."],
	"blast_furnace": ["Blast Furnace", "2x faster iron with Bellows. Press T when empty to toggle Act 3 Steel mode."],
	"runic_relay": ["Runic Relay", "Wireless Act 5 rod transmitter/receiver on channel 1-8 ([ and ] to set channel)."],
}
const SMALLEST := 0.7
const LARGEST := 1.25
const SLOT_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
const CATEGORIES := [
	["Structure & Light", ["beam", "deck", "ladder", "stairs", "guardrail", "slime_pad", "chest", "bin", "torch", "post_lantern", "work_lamp"]],
	["Camp & Workshop", ["workbench", "kiln", "anvil", "sawmill", "trip_hammer", "camp_bell", "soup_cauldron"]],
	["Motion & Lifting", ["hinge", "ram", "winch", "sheave", "tipper", "rail", "cart", "dock", "hauler"]],
	["Power & Gears", ["wheel", "windmill", "pump", "water_pipe", "steam_engine", "pulley", "clutch", "gear", "bevel", "shaft", "joint"]],
	["Mechanical Logic", ["lever", "trip", "governor", "linkage", "timer", "runic_relay"]],
	["Quarry & Logistics", ["miner", "crusher", "cam_hammer", "crushing_rollers", "smelter", "bellows", "blast_furnace", "hopper", "chute", "slat_belt", "flap_gate"]],
]
## Stock id, name, and where it comes from or what it is for.
const CARRIED := [
	["timber", "Timber", "Builds beams and decks. You get it back when you remove them."],
	["stone", "Stone", "Break rock with X. C moves and places it."],
	["raw_ore", "Carried ore", "Mine the quarry floor with the Pickaxe, then press E on a Bin or Crusher. Each goblin carries their own, 8 at most in a campaign."],
	["silk", "Silk", "Gather it from webs in the grove with E."],
	["iron", "Iron ingots", "Collect them from a chest with E."],
]
## Campaign materials that the stock bar shows once there are some.
const GATHERED := [["sticks", "Sticks", ""], ["flint", "Flint", ""], ["fiber", "Reeds", ""], ["rope", "Rope", ""], ["fittings", "Fittings", ""]]
const CONTROLS := [
	["Build mode (B)", [["B", "Switch between Hand Tools and Build Mode"], ["1 to 0", "Choose build preset (parts or saved blueprints)"],
		["Left click", "Place. Hold and drag: up to 8 in a row"], ["Right click", "Hold to take away. Cancels a row or link"], ["Middle click", "Hold another like it"], ["Wheel, R", "Turn a little (Shift for 5°), or a quarter"],
		["Hold Q", "Builder's radial wheel"],
		["V", "Stand up or lay flat"], ["Alt+Wheel", "Longer or shorter. Alt+Shift+Wheel: wider"], ["[  ]", "Size or setting (Shift for fine, Ctrl for a built one)"],
		[";  '", "Deck width"], ["G", "Snapping on or off (Shift for fine grid)"], ["Ctrl+Z, Ctrl+Y", "Undo, redo"]]],
	["Connect and move", [["F", "Connect: press on one part, then click the other. Or hold F and let go there"], ["X", "Take a belt or rod off"],
		["T", "Move it, send it back, toggle mode, or pull a lever. Hold to push or crank"],
		["E", "Lock or unlock a hinge, load stations"], ["P", "All waterwheels on or off"], ["I", "Fit a silk cable"]]],
	["Copy", [["L", "Select"], ["N, U", "Group, ungroup"], ["Ctrl+C, K", "Copy, for every game you play"], ["Ctrl+K", "Save the copy as a file to send. Drop a friend's file on the game window to get theirs"], ["Ctrl+V, J", "Take the copy in hand, then put it down. Connect it with F"], ["V", "Mirror it"], ["Shift+H", "Next copy"], ["H", "Lock ghost hologram"]]],
	["Hand tools (B)", [["1 to 6", "Select tool: Pickaxe, Shovel, Axe, Rake, Grader, Torch"], ["7 to 0", "Select weapon: Skillet, Boot, Kettle, Jar or Keg"], ["Left click", "Use active hand tool (hold to keep digging)"],
		["Wheel", "Switch tool"], ["C", "Pocket Crafting menu"], ["G", "Toss scouting torch"], [",  .", "Tool size"]]],
	["World", [["WASD, Space", "Walk, jump"], ["Ctrl (hold)", "Crouch, and fit under low things"], ["E", "Collect, use, unlock"], ["Backspace", "Safe reset jammed machine"],
		["F1, F2, F3", "Travel to yard, quarry, grove (free-build)"], ["F4", "Restart the quarry test (free-build)"],
		["F5, F9", "Save, load"], ["F6", "Build a finished example here. Again: a gearbox in the yard, a mine railway in the quarry"], ["F7", "Change your goblin"], ["F10", "Show or hide what a build would cost in a campaign (free-build)"], ["Esc", "Pause menu and settings"]]],
]

const TEXT := UiKit.TEXT
const SOFT := UiKit.SOFT
const GOLD := UiKit.GOLD
const BAD := UiKit.BAD

## One part in the inventory, and how many stand side by side.
const TILE := Vector2(84, 76)
const TILES_ACROSS := 8

## The part on each of SLOT_KEYS. The others are only in the inventory.
var slots: Array = ["beam", "deck", "hinge", "ram", "winch", "wheel", "pulley", "clutch", "sheave", "miner"]
var pointed := ""  # The part under the mouse in the inventory.
var is_unlocked: Callable
var cost_of_part: Callable  # Kind -> what it would use up, with what you have of each.

var _chosen := ""
var _pictures: Dictionary = {}
var _amounts: Dictionary = {}  # Stock id -> every label that shows it.
var _power := Label.new()
var _play := Control.new()  # All that shows while playing, drawn at the size chosen in the settings.
var size_factor := 1.0
var _stock_bar := HFlowContainer.new()
var _empty: Array = []  # Boxes with nothing to show.
var _stock_boxes: Dictionary = {}  # Material -> its box in the bar.
var _quarry_box: PanelContainer
var _quarry_title := _label("", 19, GOLD)  # The heading typeface has no clear zero.
var _quarry_stats := _label("", 14, TEXT)
var _quarry_only: Array[Control] = []  # Stock that the order sheet shows too.
var _centre := Control.new()
var _dial := Dial.new()
var _aim_title := UiKit.heading("", 21)
var _aim_rest := _label("", 17)
var _hint := _label("", 17)
var _message := _label("", 18)
var _about_title := UiKit.heading("", 20)
var _about := _label("", 15)
var _about_box := VBoxContainer.new()
var _slot_boxes: Array[PanelContainer] = []
var _slot_pictures: Array[TextureRect] = []
var _slot_names: Array[Label] = []
var _tool_bar := HBoxContainer.new()
var _part_bar := HBoxContainer.new()
var _tool_boxes: Dictionary = {}
var _tool_names: Dictionary = {}
var _radial_box: PanelContainer
var _radial_labels: Array[Label] = []
var _tutorial := _label("", 17, TEXT)
var _sheet_box: PanelContainer
var _sheet_title := UiKit.heading("", 20, GOLD)
var _sheet_chapter := _label("", 14, SOFT)
var _sheet_count := _label("", 15, SOFT)
var _sheet_needle := Needle.new()
var _sheet_far := _label("", 13, SOFT)
var _sheet_jobs := VBoxContainer.new()  # The job just done, the one in hand and the one after it.
var _dialogue_box: PanelContainer
var _bill_box: PanelContainer
var _bill_title := UiKit.heading("", 17, GOLD)
var _bill_text := _label("", 14, TEXT)
var _pin_box: PanelContainer
var _pin_title := UiKit.heading("", 17, GOLD)
var _pin_text := _label("", 14, TEXT)
var _dialogue_speaker := UiKit.heading("", 20, GOLD)
var _dialogue_text := _label("", 17, TEXT)
var _dialogue_hint := _label("Press E to continue", 14, SOFT)
var _inventory := Control.new()
var _pages: Array[Control] = []
var _page_buttons: Array[Button] = []
var _part_title := UiKit.heading("", 28)
var _part_picture := TextureRect.new()
var _part_text := _label("", 16)
var _part_facts := _label("", 16, SOFT)
var _copies := HFlowContainer.new()


## Fills round the crosshair while right click is held.
class Dial extends Control:
	var full := 0.0

	func _draw() -> void:
		draw_arc(size / 2.0, 15.0, 0.0, TAU, 40, Color(UiKit.FAINT, 0.5), 2.0, true)
		draw_arc(size / 2.0, 15.0, -PI / 2.0, -PI / 2.0 + TAU * full, 40, UiKit.BAD, 3.5, true)


## A brass needle that points the way to the next job.
class Needle extends Control:
	var turn := 0.0

	func _draw() -> void:
		var mid := size / 2.0
		draw_arc(mid, 18.0, 0.0, TAU, 32, UiKit.FAINT, 1.5, true)
		draw_set_transform(mid, turn)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -16), Vector2(6, 9), Vector2(0, 5), Vector2(-6, 9)]), UiKit.GOLD)


func _ready() -> void:
	for kind: String in PARTS:
		var size: Vector3 = World.KINDS[kind].size
		if kind in ["beam", "hinge"]:  # Too thin to make out at full length.
			size = Vector3(minf(size.x, 1.1), size.y, minf(size.z, 0.7))
		_pictures[kind] = _picture(Models.part(kind, size), 3.5 if kind == "hinge" else 1.0)  # Dark iron needs more light.
	_pictures.timber = _pictures.beam
	# Goods are pictured from the very models that lie on the ground and ride the belts.
	for item: String in Items.ALL:
		_pictures[item] = _picture(Items.mesh(item), _light_for(item), 0.0)
	_pictures.iron = _pictures.iron_ingot
	_pictures.raw_ore = _pictures.ore
	for t: String in ["dig", "fill", "axe", "level", "ramp"]:
		_pictures["tool_" + t] = _picture(Models.tool(t), 2.0, 0.7)
	for weapon: String in Arms.ALL:
		_pictures["tool_" + weapon] = _picture(ArmsModels.mesh(weapon), 2.0, 0.5 if weapon in ["skillet", "kettle"] else 0.0)
	_pictures["tool_torch"] = _picture(Models.tool("torch_item"), 2.0, 0.6)
	_pictures.torches = _pictures["tool_torch"]
	_make_inventory()
	_play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_play)
	get_viewport().size_changed.connect(_fit)
	_make_stock_bar()
	_make_centre()
	_make_hotbar()
	_make_radial()
	_fit()
	refresh_slots()


## The HUD's size, 1 being as drawn. Menus keep their own size.
func set_size_factor(factor: float) -> void:
	size_factor = clampf(factor, SMALLEST, LARGEST)
	_fit()


## Lays the HUD out on a screen made smaller by the size it is drawn at.
func _fit() -> void:
	if not is_inside_tree():
		return
	_play.scale = Vector2.ONE * size_factor
	_play.size = get_viewport().get_visible_rect().size / size_factor
	# The stock wraps onto another line before it runs under the quarry order.
	var room := _play.size.x - 16.0
	if _quarry_box != null and _quarry_box.visible:
		room -= _quarry_box.get_combined_minimum_size().x + 8.0
	_stock_bar.size = Vector2(room, 0.0)


## Where things under the stock bar start.
func _under_stock() -> float:
	return maxf(62.0, _stock_bar.position.y + _stock_bar.size.y + 8.0)


## Dark goods need more light to be made out on the dark tray.
static func _light_for(item: String) -> float:
	if item == "silk":
		return 1.0
	return 3.0 if item in ["charcoal", "coal", "flint", "iron_ingot", "steel_ingot", "fittings", "cable", "silver_ore", "slag"] else 1.5


static func _key_name(key: Key) -> String:
	return {KEY_MINUS: "-", KEY_EQUAL: "=", KEY_BACKSLASH: "\\"}.get(key, OS.get_keycode_string(key))


## What a machine needs to run, such as "Runs at 10 to 40 rpm, for 10 to 40 power.". Empty for other parts.
static func needs(kind: String) -> String:
	if not World.NEEDS.has(kind):
		return ""
	var need: Array = World.NEEDS[kind]
	return "Runs at %d to %d rpm, for %s to %s power." % [need[0], need[1], number(need[0] * need[2]), number(need[1] * need[2])]


## What a miner finds in the ground at one spot, from World.seam_at.
static func seam_line(seam: Dictionary) -> String:
	if seam.is_empty():
		return "No ore here."
	var left := "never runs out" if seam.endless else "%d ore left" % seam.left
	return "%s: %s, %s %s a minute" % [seam.name, left, number(float(seam.pace) * 12.0), Cargo.NAMES[seam.cargo] if seam.cargo != 0 else "ore"]


## With one decimal if it needs one.
static func number(value: float) -> String:
	return str(snappedf(absf(value), 0.1)).trim_suffix(".0")


static func title(kind: String) -> String:
	return PARTS[kind][0].to_lower() if PARTS.has(kind) else kind


## The pictures of parts, tools and goods, by name, for other screens.
func pictures() -> Dictionary:
	return _pictures


func is_open() -> bool:
	return _inventory.visible


func open(copies: Dictionary) -> void:
	for child in _copies.get_children():
		child.queue_free()
	for copy: String in copies:
		var button := _button("%s (%d parts)" % [copy.capitalize(), copies[copy].size()])
		button.mouse_entered.connect(func() -> void: pointed = "bp:" + copy)
		button.mouse_exited.connect(func() -> void:
			if pointed == "bp:" + copy:
				pointed = "")
		button.pressed.connect(func() -> void: copy_picked.emit(copy))
		_copies.add_child(button)
	if copies.is_empty():
		_copies.add_child(_label("None yet. Aim at something you built and press Ctrl+C.", 15, SOFT))
	_point("")
	_turn_to(0)
	_inventory.show()
	_centre.hide()
	_stock_bar.hide()
	_about_box.hide()
	_dialogue_box.hide()


func close() -> void:
	_inventory.hide()
	_centre.show()
	_stock_bar.show()
	_about_box.show()


## Puts a part on a slot. The part that was there takes its old slot.
func assign(kind: String, slot: int) -> void:
	if kind in slots:
		slots[slots.find(kind)] = slots[slot]
	slots[slot] = kind
	refresh_slots()


func refresh_slots() -> void:
	for i in slots.size():
		var slot_val: String = str(slots[i])
		if slot_val.begins_with("bp:"):
			var bp_name: String = slot_val.trim_prefix("bp:")
			_slot_pictures[i].texture = _pictures.get("workbench", _pictures.beam)
			_slot_names[i].text = bp_name.capitalize()
			var chosen_bp: bool = slot_val == _chosen
			_slot_names[i].add_theme_color_override("font_color", GOLD if chosen_bp else TEXT)
			_slot_boxes[i].add_theme_stylebox_override("panel", UiKit.box("slot_on" if chosen_bp else "slot"))
		else:
			_slot_pictures[i].texture = _pictures[slot_val]
			_slot_names[i].text = PARTS[slot_val][0]
			var chosen: bool = slot_val == _chosen
			_slot_names[i].add_theme_color_override("font_color", GOLD if chosen else TEXT)
			_slot_boxes[i].add_theme_stylebox_override("panel", UiKit.box("slot_on" if chosen else "slot"))
	if is_open():
		var target: String = pointed if pointed != "" else _chosen
		if target != "" and not target.begins_with("bp:"):
			_describe(target)


## `copy` is the name of the copy in hand, when it isn't a single part.
func show_part(kind: String, shape: String, copy := "") -> void:
	_tool_bar.hide()
	_part_bar.visible = not is_open()
	if _chosen != kind:
		_chosen = kind
		refresh_slots()
	if copy != "":
		_about_title.text = "Build mode: " + copy.capitalize()
		_about.text = "Click to build it   •   M to mirror   •   Wheel or R to turn\nPick a part to put it away   •   B for Hand Tools"
		return
	_about_title.text = "Build mode: " + PARTS[kind][0]
	_about.text = "\n".join([PARTS[kind][1], needs(kind), shape].filter(func(line: String) -> bool: return line != ""))


func show_tool(active_tool: String, unlocked: Array[String], title_text: String, hint_text_line: String, stock: Dictionary = {}) -> void:
	_part_bar.hide()
	if _chosen != "":
		_chosen = ""
		refresh_slots()
	_tool_bar.visible = not is_open()
	var is_gated: bool = bool(stock.get("gated", false))
	var torch_n: int = int(stock.get("torches", 0))
	var base_names := {"dig": "Pickaxe", "fill": "Shovel", "axe": "Axe", "level": "Rake", "ramp": "Grader", "torch": "Torch", "skillet": "Skillet", "boot": "Boot", "kettle": "Kettle"}
	for t: String in _tool_boxes:
		var available: bool = (t in unlocked) or (t == "torch" and (not is_gated or torch_n > 0))
		_tool_boxes[t].visible = true
		if t in Arms.ALL:
			# Weapons show once there is one, and jars and kegs share a key.
			var have := Arms.count(stock, t)
			_tool_boxes[t].visible = have != 0 and (t != "keg" or active_tool == "keg" or Arms.count(stock, "jar") == 0) and (t != "jar" or active_tool != "keg")
			available = have != 0
		_tool_boxes[t].modulate = Color(1, 1, 1, 1.0 if available else 0.42)
		var label_text: String = str(base_names.get(t, t))
		if t == "dig" and is_gated and int(stock.get("pick_tier", 0)) == 1:
			label_text = "Stone Pick"
		elif t == "fill" and is_gated and int(stock.get("shovel_tier", 0)) == 1:
			label_text = "Spade"
		elif t == "axe" and is_gated and int(stock.get("axe_tier", 0)) == 1:
			label_text = "Hatchet"
		elif t == "torch":
			label_text = "Torch (%d)" % torch_n if is_gated else "Torch"
		elif t in ["jar", "keg"]:
			label_text = ("Jar" if t == "jar" else "Keg") + (" (%d)" % Arms.count(stock, t) if is_gated else "")
		_tool_names[t].text = label_text
		var chosen := t == active_tool and available
		_tool_names[t].add_theme_color_override("font_color", GOLD if chosen else TEXT)
		_tool_boxes[t].add_theme_stylebox_override("panel", UiKit.box("slot_on" if chosen else "slot"))
	_about_title.text = title_text
	_about.text = hint_text_line


func show_radial(open_now: bool, active_idx: int) -> void:
	if _radial_box == null:
		return
	_radial_box.visible = open_now and not is_open()
	if not _radial_box.visible:
		return
	for i in _radial_labels.size():
		_radial_labels[i].add_theme_color_override("font_color", GOLD if i == active_idx else TEXT)
		(_radial_labels[i].get_parent() as PanelContainer).add_theme_stylebox_override("panel", UiKit.box("button_on" if i == active_idx else "button"))


## What to do next: {chapter, title, do, count, toward, steps}, or nothing. The needle turns as `player` does.
func show_tutorial(sheet: Dictionary, player: Node3D = null) -> void:
	_sheet_box.visible = not sheet.is_empty() and not is_open()
	_sheet_box.offset_top = _under_stock()
	if sheet.is_empty():
		return
	_sheet_title.text = sheet.title
	_sheet_chapter.text = sheet.chapter
	_tutorial.text = sheet.do
	_say(_sheet_count, sheet.count)
	_show_jobs(sheet.get("steps", []))
	var toward: Vector3 = sheet.toward
	_sheet_needle.visible = player != null and toward.is_finite()
	_sheet_far.visible = _sheet_needle.visible
	if _sheet_needle.visible:
		var way := player.to_local(toward)
		_sheet_needle.turn = atan2(way.x, -way.z)
		_sheet_needle.queue_redraw()
		_sheet_far.text = "%d m" % roundi(Vector2(way.x, way.z).length())


## The recipe pinned in the crafting menu, or nothing.
func show_pin(title_text: String, text: String) -> void:
	_pin_title.text = title_text
	_pin_text.text = text
	_pin_box.visible = title_text != "" and not is_open()
	_pin_box.position.y = _under_stock() + 4.0


## Free-Build's sheet of what a build would cost in a campaign, or nothing.
func show_bill(title_text: String, text: String) -> void:
	_bill_title.text = title_text
	_bill_text.text = text
	_bill_box.visible = text != "" and not is_open()
	if _bill_box.visible:
		_bill_box.reset_size()
		_bill_box.position.y = _pin_box.position.y + _pin_box.size.y + 6.0 if _pin_box.visible else _under_stock() + 4.0


## Where this job stands among the others of its part: {text, done, now} for each.
func _show_jobs(steps: Array) -> void:
	var at := 0
	while at < steps.size() - 1 and not steps[at].now:
		at += 1
	for i in _sheet_jobs.get_child_count():
		var line: Label = _sheet_jobs.get_child(i)
		var step := at - 1 + i
		line.visible = steps.size() > 1 and step >= 0 and step < steps.size()
		if line.visible:
			line.text = "%s: %s" % [["Done", "Now", "Next"][i], steps[step].text]
			if i == 1:
				line.text += "  (%d of %d)" % [at + 1, steps.size()]


func show_subtitle(speaker: String, text: String) -> void:
	if text == "" or is_open():
		_dialogue_box.hide()
		return
	var display_speaker := speaker
	match speaker.to_lower():
		"quartermaster": display_speaker = "Foreman Grizzle · Quartermaster"
		"scout": display_speaker = "Splinter · Scout"
		"tinker": display_speaker = "Clank · Tinker"
	_dialogue_speaker.text = display_speaker
	_dialogue_text.text = "\"%s\"" % text
	_dialogue_hint.visible = speaker.to_lower() != "you"
	_dialogue_box.show()


func show_quarry(visible_now: bool, delivered: int, ore_left: int, charcoal: int, elapsed: float, report: Dictionary = {}) -> void:
	_quarry_box.visible = visible_now and not is_open()
	_fit.call_deferred()
	for box in _quarry_only:
		box.visible = not _quarry_box.visible and not box in _empty
	if not _quarry_box.visible:
		return
	var goal := 20
	_quarry_title.text = "Quarry goal complete: %d / %d" % [delivered, goal] if delivered >= goal else "Quarry goal: %d / %d ingots" % [delivered, goal]
	var order: Dictionary = report.get("order", {})
	if not order.is_empty():
		_quarry_title.text = order.title
		var limiter := str(report.get("bottleneck", ""))
		_quarry_stats.text = order.text + ("\nLimiter: " + limiter if limiter != "" else "")
		return
	var mins := elapsed / 60.0
	var rate := delivered / mins if mins > 0.05 else 0.0
	var secs := int(elapsed)
	var crushed := int(report.get("crushed", 0))
	var in_flight := int(report.get("in_flight", 0))
	var bottleneck := str(report.get("bottleneck", ""))
	var next := str(report.get("next", ""))
	var extra := "\nCrushed: %d   •   In-flight iron: %d" % [crushed, in_flight]
	if bottleneck != "":
		extra += "\nLimiter: " + bottleneck
	_quarry_stats.text = ("Next: %s\n" % next if next != "" else "") + "Rate: %.1f / min   •   Time: %d:%02d\nOre in ground: %d   •   Charcoal: %d%s" % [rate, secs / 60, secs % 60, ore_left, charcoal, extra]


## `left` is what the parts that stand have not used up. A campaign only lists what the player has had.
func show_stock(stock: Dictionary, timber: int, left := {}) -> void:
	var gated := bool(stock.get("gated", false))
	_empty.clear()
	for id: String in _stock_boxes:
		var has: bool = (timber if id == "timber" else int(left.get(id, stock[id]))) > 0
		var shown := has or not gated
		if GATHERED.any(func(item: Array) -> bool: return item[0] == id):
			shown = has and gated
		elif id == "ore":  # The quarry's. Its order says how much is left.
			shown = not gated
		if not shown:
			_empty.append(_stock_boxes[id])
		if not _stock_boxes[id] in _quarry_only:
			_stock_boxes[id].visible = not _stock_boxes[id] in _empty
	for id: String in _amounts:
		for label: Label in _amounts[id]:
			match id:
				"timber": label.text = str(timber)
				"raw_ore": label.text = "%d/%d" % [int(left.get(id, stock[id])), World.ARMFUL] if gated else str(left.get(id, stock[id]))
				"stone": label.text = "%.1f m³" % (stock.stone / 1000.0)
				_: label.text = str(left.get(id, stock[id]))
	_power.get_parent().visible = not gated or not stock.power  # Early on, only news if they stand still.
	_power.text = "Wheels turning" if stock.power else "WHEELS STOPPED (P)"
	_power.add_theme_color_override("font_color", TEXT if stock.power else BAD)


## What is under the crosshair, what a click would do, and the result of the last action.
## How far something held down has got, from 0 to 1.
func show_hold(full: float) -> void:
	_dial.visible = full > 0.0
	if _dial.visible and _dial.full != full:
		_dial.full = full
		_dial.queue_redraw()


func show_prompts(aim: String, hint: String, message: String) -> void:
	var cut := aim.find("\n")
	_say(_aim_title, aim if cut < 0 else aim.left(cut))
	_say(_aim_rest, "" if cut < 0 else aim.substr(cut + 1))
	_aim_title.get_parent().get_parent().visible = aim != ""
	_say(_hint, hint)
	_hint.add_theme_color_override("font_color", BAD if hint.begins_with("Can't") else TEXT)
	_hint.get_parent().visible = hint != ""
	_about_box.visible = not is_open() and aim.count("\n") < 4 and not _dialogue_box.visible  # Those need its room.
	_say(_message, message)
	# Text that wraps asks for no width of its own, and was squeezed to one letter a line.
	var wide: float = _message.get_theme_font("font").get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, _message.get_theme_font_size("font_size")).x
	_message.custom_minimum_size.x = minf(ceilf(wide) + 2.0, 640.0)
	_message.get_parent().visible = message != ""


func _say(label: Label, text: String) -> void:
	label.text = text
	label.visible = text != ""


# ------------------------------------------------------------ Laying it out

func _make_stock_bar() -> void:
	_stock_bar.theme = UiKit.theme()
	_stock_bar.position = Vector2(8, 6)
	_stock_bar.add_theme_constant_override("h_separation", 2)
	_stock_bar.add_theme_constant_override("v_separation", 2)
	_play.add_child(_stock_bar)
	for item: Array in CARRIED.slice(0, 1) + GATHERED + CARRIED.slice(1) + [["ore", "Ore in ground", ""], ["charcoal", "Charcoal", ""]]:
		var row := HBoxContainer.new()
		row.add_child(_image(item[0], 30))
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", -7)
		words.add_child(_amount(item[0], 18))
		words.add_child(_label(item[1], 12, SOFT))
		row.add_child(words)
		var box := UiKit.boxed(row)
		_stock_bar.add_child(box)
		_stock_boxes[item[0]] = box
		if item[0] in ["ore", "charcoal"] or item in GATHERED:
			_quarry_only.append(box)
	_power.add_theme_font_size_override("font_size", 15)
	_stock_bar.add_child(UiKit.boxed(_power))
	var qcol := VBoxContainer.new()
	qcol.add_theme_constant_override("separation", 1)
	qcol.add_child(_quarry_title)
	qcol.add_child(_quarry_stats)
	_quarry_box = UiKit.boxed(qcol, "paper")
	_quarry_box.theme = UiKit.theme()
	_quarry_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_quarry_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_quarry_box.offset_right = -8
	_quarry_box.offset_top = 6
	_quarry_box.hide()
	_play.add_child(_quarry_box)


func _make_centre() -> void:
	_centre.theme = UiKit.theme()
	_centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play.add_child(_centre)
	_tutorial.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial.custom_minimum_size.x = 430
	var sheet_top := HBoxContainer.new()
	_sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_top.add_child(_sheet_title)
	sheet_top.add_child(_sheet_chapter)
	var sheet_text := VBoxContainer.new()
	sheet_text.add_theme_constant_override("separation", -2)
	_sheet_jobs.add_theme_constant_override("separation", -3)
	for color: Color in [UiKit.FAINT, TEXT, SOFT]:
		_sheet_jobs.add_child(_label("", 14, color))
	for line: Control in [sheet_top, _tutorial, _sheet_count, _sheet_jobs]:
		sheet_text.add_child(line)
	var dial := VBoxContainer.new()
	dial.alignment = BoxContainer.ALIGNMENT_CENTER
	dial.custom_minimum_size.x = 46
	dial.add_theme_constant_override("separation", 0)
	_sheet_needle.custom_minimum_size = Vector2(40, 40)
	_sheet_needle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sheet_far.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dial.add_child(_sheet_needle)
	dial.add_child(_sheet_far)
	var sheet_row := HBoxContainer.new()
	sheet_row.add_theme_constant_override("separation", 12)
	sheet_row.add_child(sheet_text)
	sheet_row.add_child(dial)
	_sheet_box = UiKit.boxed(sheet_row, "paper")
	_sheet_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_sheet_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sheet_box.offset_top = 62
	_sheet_box.visible = false
	_centre.add_child(_sheet_box)
	var pin_lines := VBoxContainer.new()
	pin_lines.add_theme_constant_override("separation", -3)
	_pin_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pin_text.custom_minimum_size.x = 250
	pin_lines.add_child(_pin_title)
	pin_lines.add_child(_pin_text)
	_pin_box = UiKit.boxed(pin_lines)
	_pin_box.position = Vector2(8, 66)
	_pin_box.hide()
	_centre.add_child(_pin_box)
	var bill_lines := VBoxContainer.new()
	bill_lines.add_theme_constant_override("separation", -3)
	_bill_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bill_text.custom_minimum_size.x = 250
	bill_lines.add_child(_bill_title)
	bill_lines.add_child(_bill_text)
	_bill_box = UiKit.boxed(bill_lines)
	_bill_box.position = Vector2(8, 66)
	_bill_box.hide()
	_centre.add_child(_bill_box)
	var dcol := VBoxContainer.new()
	dcol.add_theme_constant_override("separation", -1)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.custom_minimum_size.x = 520
	_dialogue_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.add_child(_dialogue_speaker)
	top.add_child(_dialogue_hint)
	dcol.add_child(top)
	dcol.add_child(_dialogue_text)
	_dialogue_box = UiKit.boxed(dcol, "paper")
	_dialogue_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dialogue_box.hide()
	for size: float in [8.0, 4.0]:  # A light dot with a dark rim shows on any ground.
		var dot := Panel.new()
		var look := StyleBoxFlat.new()
		look.bg_color = TEXT if size == 4.0 else Color(0, 0, 0, 0.7)
		look.set_corner_radius_all(4)
		dot.add_theme_stylebox_override("panel", look)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.set_anchors_preset(Control.PRESET_CENTER)
		dot.offset_left = -size / 2
		dot.offset_top = -size / 2
		dot.offset_right = size / 2
		dot.offset_bottom = size / 2
		_centre.add_child(dot)
	_dial.set_anchors_preset(Control.PRESET_CENTER)
	_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dial.hide()
	_centre.add_child(_dial)
	var stack := VBoxContainer.new()
	stack.set_anchors_preset(Control.PRESET_CENTER)
	stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
	stack.offset_top = 22
	stack.add_theme_constant_override("separation", 0)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centre.add_child(stack)
	var aim := VBoxContainer.new()
	aim.add_theme_constant_override("separation", -2)
	aim.add_child(_aim_title)
	aim.add_child(_aim_rest)
	for part: Control in [UiKit.boxed(aim), UiKit.boxed(_hint), UiKit.boxed(_message, "tag_brass")]:
		part.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stack.add_child(part)
	for label: Label in [_aim_title, _aim_rest, _hint, _message]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size.x = 0


func _make_hotbar() -> void:
	var bottom := VBoxContainer.new()
	bottom.theme = UiKit.theme()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -5
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play.add_child(bottom)
	bottom.add_child(_dialogue_box)
	_about_box.add_theme_constant_override("separation", -4)
	_about_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # Long ones ran off both sides of the screen.
	_about.custom_minimum_size.x = 860
	for label: Label in [_about_title, _about]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.025, 0.9))
		label.add_theme_constant_override("outline_size", 7)
		_about_box.add_child(label)
	bottom.add_child(_about_box)
	_tool_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_tool_bar.add_theme_constant_override("separation", 1)
	bottom.add_child(_tool_bar)
	for entry: Array in [["dig", "1", "Pickaxe"], ["fill", "2", "Shovel"], ["axe", "3", "Axe"], ["level", "4", "Rake"], ["ramp", "5", "Grader"], ["torch", "6", "Torch"],
			["skillet", "7", "Skillet"], ["boot", "8", "Boot"], ["kettle", "9", "Kettle"], ["jar", "0", "Jars"], ["keg", "0", "Kegs"]]:
		var lbl := _label(entry[2], 13)
		var box := _slot(entry[1], _image("tool_" + entry[0], 46), lbl)
		_tool_bar.add_child(box)
		_tool_boxes[entry[0]] = box
		_tool_names[entry[0]] = lbl
	_part_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_part_bar.add_theme_constant_override("separation", 1)
	bottom.add_child(_part_bar)
	for i in SLOT_KEYS.size():
		var image := _image("beam", 46)
		var text := _label("", 13)
		var box := _slot(_key_name(SLOT_KEYS[i]), image, text)
		_part_bar.add_child(box)
		_slot_boxes.append(box)
		_slot_pictures.append(image)
		_slot_names.append(text)
	var more := _label("Tab\nInventory\nand controls", 13)
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	more.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_part_bar.add_child(UiKit.boxed(more, "slot"))


## A tray with the key in its corner, the thing in the middle and its name below.
func _slot(key: String, image: TextureRect, text: Label) -> PanelContainer:
	var inside := Control.new()
	inside.custom_minimum_size = Vector2(66, 64)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	image.position.y = 0
	inside.add_child(image)
	var corner := _label(key, 14, SOFT)
	corner.position = Vector2(2, -4)
	inside.add_child(corner)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	text.grow_vertical = Control.GROW_DIRECTION_BEGIN
	text.offset_bottom = 3
	text.offset_left = -4
	text.offset_right = 4
	inside.add_child(text)
	for label: Label in [corner, text]:
		label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.025))
		label.add_theme_constant_override("outline_size", 5)
	return UiKit.boxed(inside, "slot")


func _make_radial() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	var items: Array[String] = ["Group (N)", "Ungroup (U)", "Copy Blueprint (K)", "Next Blueprint", "Lock Ghost (H)", "Safe Reset"]
	for txt: String in items:
		var lbl := _label(txt, 15, TEXT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.custom_minimum_size = Vector2(150, 30)
		grid.add_child(UiKit.boxed(lbl, "button"))
		_radial_labels.append(lbl)
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 6)
	var heading := UiKit.heading("Builder's wheel: let go of Q to choose", 20)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wrap.add_child(heading)
	wrap.add_child(grid)
	_radial_box = UiKit.boxed(wrap, "board")
	_radial_box.theme = UiKit.theme()
	_radial_box.set_anchors_preset(Control.PRESET_CENTER)
	_radial_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_radial_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_radial_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radial_box.hide()
	_play.add_child(_radial_box)


func _make_inventory() -> void:
	_inventory.theme = UiKit.theme()
	_inventory.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inventory.mouse_filter = Control.MOUSE_FILTER_STOP  # A click must not recapture the mouse.
	_inventory.hide()
	add_child(_inventory)
	var shade := UiKit.shade(0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inventory.add_child(shade)
	var page := VBoxContainer.new()
	page.custom_minimum_size = Vector2(1170, 620)
	page.add_theme_constant_override("separation", 10)
	var box := UiKit.boxed(page, "board")
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = 14
	_inventory.add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	page.add_child(top)
	for i in 3:
		var button := _button(["Inventory", "Controls", "Handbook"][i], 18, 38)
		button.custom_minimum_size.x = 150
		button.pressed.connect(_turn_to.bind(i))
		top.add_child(button)
		_page_buttons.append(button)
	var closing := _label("Tab or Esc closes this", 15, SOFT)
	closing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	closing.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(closing)

	for columns: HBoxContainer in [_make_items(), _make_controls(), _make_handbook()]:
		columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
		columns.add_theme_constant_override("separation", 22)
		page.add_child(columns)
		_pages.append(columns)


func _make_items() -> HBoxContainer:
	var columns := HBoxContainer.new()
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	var scroll := ScrollContainer.new()  # There are more parts than fit on a small screen.
	scroll.custom_minimum_size.x = TILE.x * TILES_ACROSS + 30
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var cats_box := VBoxContainer.new()
	cats_box.add_theme_constant_override("separation", 2)
	for cat: Array in CATEGORIES:
		cats_box.add_child(UiKit.heading(cat[0], 18))
		var row := GridContainer.new()
		row.columns = TILES_ACROSS
		row.add_theme_constant_override("h_separation", 0)
		row.add_theme_constant_override("v_separation", 0)
		for kind: String in cat[1]:
			var button := Button.new()
			button.focus_mode = Control.FOCUS_NONE
			for state: String in ["normal", "hover", "pressed"]:
				button.add_theme_stylebox_override(state, UiKit.box("slot" if state == "normal" else "slot_on"))
			button.custom_minimum_size = TILE
			button.mouse_entered.connect(_point.bind(kind))
			button.mouse_exited.connect(func() -> void:
				if pointed == kind:
					pointed = "")
			button.pressed.connect(func() -> void: part_picked.emit(kind))
			var stack := VBoxContainer.new()
			stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
			stack.add_theme_constant_override("separation", -2)
			stack.alignment = BoxContainer.ALIGNMENT_CENTER
			stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stack.add_child(_image(kind, 38))
			var text := _label(PARTS[kind][0], 12)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.add_theme_constant_override("line_spacing", -7)
			text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			stack.add_child(text)
			button.add_child(stack)
			row.add_child(button)
		cats_box.add_child(row)
	scroll.add_child(cats_box)
	left.add_child(_label("Click a part to hold it. To move it on the hotbar, point at it and press the slot's key.", 14, SOFT))

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	columns.add_child(right)
	var detail := HBoxContainer.new()
	detail.custom_minimum_size.y = 170
	detail.add_theme_constant_override("separation", 14)
	_part_picture.custom_minimum_size = Vector2(120, 120)
	_part_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_part_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail.add_child(_part_picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_part_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_part_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for label: Label in [_part_title, _part_text, _part_facts]:
		words.add_child(label)
	detail.add_child(words)
	right.add_child(detail)
	right.add_child(UiKit.heading("You have"))
	for item: Array in CARRIED:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(_image(item[0], 36))
		var amount := _amount(item[0], 22)
		amount.custom_minimum_size.x = 66
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(amount)
		var words_for := VBoxContainer.new()
		words_for.add_theme_constant_override("separation", -4)
		words_for.add_child(_label(item[1], 16))
		words_for.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var use := _label(item[2], 13, SOFT)
		use.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		use.add_theme_constant_override("line_spacing", -5)
		words_for.add_child(use)
		row.add_child(words_for)
		right.add_child(row)
	right.add_child(UiKit.heading("Your copies"))
	right.add_child(_copies)
	return columns


func _make_controls() -> HBoxContainer:
	var columns := HBoxContainer.new()
	for group: Array in [[0], [1, 2], [3, 4]]:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_stretch_ratio = 1.0
		column.add_theme_constant_override("separation", 1)
		columns.add_child(column)
		for i: int in group:
			column.add_child(UiKit.heading(CONTROLS[i][0]))
			for line: Array in CONTROLS[i][1]:
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 8)
				var cap := _label(line[0], 13)
				cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				var key := UiKit.boxed(cap, "key")
				key.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				var holder := HBoxContainer.new()
				holder.custom_minimum_size.x = 92
				holder.add_child(key)
				row.add_child(holder)
				var does := _label(line[1], 14, TEXT)
				does.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				does.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				does.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				does.add_theme_constant_override("line_spacing", -5)
				row.add_child(does)
				column.add_child(row)
	return columns


## Subjects on the left, what the book says about one on the right.
func _make_handbook() -> HBoxContainer:
	var columns := HBoxContainer.new()
	var subjects := VBoxContainer.new()
	subjects.custom_minimum_size.x = 250
	columns.add_child(subjects)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(scroll)
	var words := _label("", 17)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("line_spacing", -3)
	scroll.add_child(words)
	var buttons: Array[Button] = []
	for page: Dictionary in Handbook.pages():
		var button := _button(page.title, 16, 38)
		button.pressed.connect(func() -> void:
			words.text = page.text
			scroll.scroll_vertical = 0
			for other: Button in buttons:
				other.add_theme_stylebox_override("normal", UiKit.box("button_on" if other == button else "button")))
		subjects.add_child(button)
		buttons.append(button)
	buttons[0].pressed.emit()
	return columns


func _turn_to(page: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == page
		_page_buttons[i].add_theme_color_override("font_color", GOLD if i == page else SOFT)
		_page_buttons[i].add_theme_stylebox_override("normal", UiKit.box("button_on" if i == page else "button"))


func _point(kind: String) -> void:
	pointed = kind
	if kind != "" and not kind.begins_with("bp:"):
		_describe(kind)
	elif _chosen != "" and not _chosen.begins_with("bp:"):
		_describe(_chosen)


func _describe(kind: String) -> void:
	var size: Vector3 = World.KINDS[kind].size
	var cost := World.cost_of({"k": kind, "len": size.x, "wid": size.z})
	var key := _key_name(SLOT_KEYS[slots.find(kind)]) if kind in slots else "none yet"
	var locked_note := ""
	if is_unlocked.is_valid() and not bool(is_unlocked.call(kind)):
		var kit := GoblinFactory.part_kit(kind)
		locked_note = "\nLocked. Unlock the %s on the Camp Workbench." % Guide.KITS[kit]
	_part_title.text = PARTS[kind][0]
	_part_picture.texture = _pictures[kind]
	_part_text.text = PARTS[kind][1] + ("" if needs(kind) == "" else "\n" + needs(kind)) + locked_note
	var needed := "Free" if cost == 0 else "%d timber" % cost
	if cost_of_part.is_valid():
		var full: String = cost_of_part.call(kind)
		needed = "Free" if full == "" else "Needs " + full
	_part_facts.text = "%s   •   Hotbar key: %s" % [needed, key]


# ------------------------------------------------------------ Pieces

func _label(text: String, size: int, color := TEXT) -> Label:
	return UiKit.label(text, size, color)


func _amount(id: String, size: int) -> Label:
	var label := _label("0", size)
	_amounts.get_or_add(id, []).append(label)
	return label


func _image(id: String, size: int) -> TextureRect:
	return UiKit.image(_pictures[id], Vector2(size, size))


func _button(text: String, size := 15, tall := 32.0) -> Button:
	var button := UiKit.button(text, size, tall)
	button.focus_mode = Control.FOCUS_NONE  # Or Tab and Space would work the buttons.
	return button


## A picture of a model, taken once in its own small lit room.
## `lean` tips long things over, so they fill a square slot.
func _picture(mesh: Mesh, light := 1.0, lean := 0.0) -> Texture2D:
	var room := SubViewport.new()
	room.size = Vector2i(192, 192)
	room.own_world_3d = true
	room.transparent_bg = true
	room.msaa_3d = Viewport.MSAA_4X
	room.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(room)
	var model := MeshInstance3D.new()
	model.mesh = mesh
	room.add_child(model)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Art.SUN_ROTATION
	sun.light_color = Art.SUN_COLOR
	sun.light_energy = Art.SUN_ENERGY * light
	room.add_child(sun)
	var behind := DirectionalLight3D.new()  # A cool edge that lifts dark iron off the dark tray.
	behind.rotation_degrees = Vector3(-25, 165, 0)
	behind.light_color = Color(0.72, 0.84, 1.0)
	behind.light_energy = 1.1 * light
	room.add_child(behind)
	var camera := Camera3D.new()
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color(1.0, 0.95, 0.88)
	camera.environment.ambient_light_energy = 0.8 * light
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.basis = Basis.from_euler(Vector3(deg_to_rad(-28), deg_to_rad(32), 0)) * Basis(Vector3.BACK, lean)
	var bounds := mesh.get_aabb()
	var reach := 0.0
	for i in 8:
		var corner := camera.basis.inverse() * (bounds.get_endpoint(i) - bounds.get_center())
		reach = maxf(reach, maxf(absf(corner.x), absf(corner.y)))
	camera.size = reach * 2.1
	camera.position = bounds.get_center() + camera.basis.z * 10.0
	room.add_child(camera)
	return room.get_texture()
