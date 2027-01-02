extends CanvasLayer
## The Craft page of the bag (satchel.gd): tools, gear, materials, stations to set down, machine kits and
## the crew's notes. Point at something to read about it, click to choose it, and the button on the right
## makes it. The other pages belong to the inventory (pack_menu.gd).

signal closed
signal turned_away(page: String)  # Another page of the bag was asked for.

const Guide := preload("res://guide.gd")
const World := preload("res://world.gd")

const GROUPS := ["Tools & Light", "Weapons & Gear", "Materials", "Stations", "Machine Kits", "Notes"]
const NOTES := 5
## Recipe -> the HUD's picture of what it makes.
const PICTURES := {
	"crude_pick": "tool_dig_crude", "crude_axe": "tool_axe_crude", "wooden_spade": "tool_fill_crude", "wooden_mallet": "tool_mallet",
	"scouting_torch": "tool_torch", "pitch_torch": "tool_torch", "iron_pick": "tool_dig", "iron_axe": "tool_axe", "iron_shovel": "tool_fill",
	"iron_wrench": "tool_build", "steel_pick": "tool_dig", "steel_axe": "tool_axe", "steel_shovel": "tool_fill", "steel_wrench": "tool_build",
	"candle_cap": "gear_miner_cap", "tinker_goggles": "gear_goggles", "pot_helmet": "gear_pot", "rag_chute": "canvas",
	"skillet": "tool_skillet", "spring_boot": "tool_boot", "steam_kettle": "tool_kettle", "slime_jar": "tool_jar", "blasting_keg": "tool_keg",
	"hemp_rope": "rope", "rope_bundle": "rope", "iron_fittings": "fittings", "iron_mechanism": "mechanisms", "woven_canvas": "canvas",
	"cut_stone": "cut_stone", "furnace_brick": "brick", "smelt_copper": "copper_ingot", "alloy_brass": "brass", "braided_cable": "cable",
	"cut_runic_crystal": "crystal", "smelt_silver": "silver_ingot",
}
## What a tool or a piece of gear is good for. Materials say so themselves, in guide.gd.
const GOOD_FOR := {
	"crude_pick": "Breaks rock, and digs ore out of the quarry floor.", "crude_axe": "Chops trees and fallen logs for timber.",
	"wooden_spade": "Moves earth. Right click puts it down again.", "wooden_mallet": "Lets you build. Press B to start.",
	"scouting_torch": "Light to carry. G throws one ahead of you.", "pitch_torch": "Light to carry. G throws one ahead of you.",
	"iron_pick": "Digs faster than stone.", "iron_axe": "Chops faster than stone.", "iron_shovel": "A better shovel, with a rake to level the ground and a grader to shape ramps.",
	"iron_wrench": "A sturdier tool to build with.", "steel_pick": "The best pick there is.", "steel_axe": "The best axe there is.",
	"steel_shovel": "The best shovel, rake and grader there are.", "steel_wrench": "The best tool there is to build with.",
	"candle_cap": "Lights whatever you look at, and leaves your hands free.", "tinker_goggles": "Shows how fast things turn.",
	"pot_helmet": "Something between your head and the roof.", "rag_chute": "Hold Space while falling to float down.",
	"skillet": "Hits what is near you. Hold right click to block with the lid.", "spring_boot": "Kicks what is in front of it a long way off, and you a little way back.",
	"steam_kettle": "Hold left click to scald what is in front of you.", "slime_jar": "Throw it, and whatever walks through the slime is stuck.",
	"blasting_keg": "Light it, throw it, then run.",
}
const TOOL_KEYS := ["pick", "axe", "shovel", "mallet", "wrench", ""]
const STATION_NAMES := {"pocket": "by hand", "workbench": "at a Field Workbench", "anvil": "at a Blacksmith Anvil"}

const STATIONS := ["workbench", "kiln", "crusher", "smelter", "anvil", "sawmill", "trip_hammer"]

const SKETCHBOOK := [
	"Charcoal: press E on a kiln to load timber. It gives 2 charcoal every 8 seconds.",
	"Gears: a big one driving a small one turns faster and weaker. A small one driving a big one turns slower and stronger.",
	"Building: 1 to 0 take a part from your hotbar. Hold and drag to build a row. Hold Q for the builder's wheel.",
	"Tools: 1 to 6 change what is in your hand, and G throws a torch.",
]

var world
var builder
var on_unlock: Callable
var on_craft: Callable
var on_pick_station: Callable

var wanted := ""  # What the tutorial asks for: a recipe, a station or "kit:1". It is shown first.
var chosen := ""
var pinned := ""  # The recipe whose needs stay on screen while you gather them.
var _mode := "pocket"
var _has_bench := false
var _has_anvil := false
var _group := 0
var _panel: Satchel
var _rail: VBoxContainer
var _search := Satchel.search("Search")
var _scroll := ScrollContainer.new()
var _nothing := UiKit.label("", 16, UiKit.SOFT)
var _sections: Array[Control] = []
var _entries: Dictionary = {}  # Recipe id, station or "kit:1" -> what it is: {key, group, title, says, pocket, and rec or kit}.
var _sheet := Satchel.Sheet.new(330.0)
var _go := UiKit.button("", 18, 46)
var _pin := UiKit.button("", 15, 36)
var _here := UiKit.label("", 15, UiKit.SOFT)
var _told := ""  # How the last thing went.
var _told_color := UiKit.GOOD
var _last_click := 0
var _charter := UiKit.label("", 16)
var _logs := UiKit.label("", 15, UiKit.SOFT)
var _look_again := 0.0
var _seen := 0
var _aside := false


func _ready() -> void:
	layer = 9
	_build_ui()
	_panel.hide()


func is_open() -> bool:
	return _panel.visible or _aside


## Folds the page away while the work is shown (craft_show.gd), and brings it back. It still counts as open.
func step_aside(aside: bool) -> void:
	if aside == _aside or aside and not _panel.visible:
		return
	_aside = aside
	_panel.visible = not aside
	if not aside:
		_panel.modulate.a = 0.0
		create_tween().tween_property(_panel, "modulate:a", 1.0, 0.12)


## Makes another of what is chosen. False if it can't be.
func make_again() -> bool:
	if _go.disabled or not _go.visible:
		return false
	_make()
	return _told_color == UiKit.GOOD


func open_mode(mode: String, has_bench: bool, has_anvil: bool) -> void:
	_mode = mode
	_has_bench = has_bench or has_anvil
	_has_anvil = has_anvil
	_told = ""
	_search.text = ""
	for key: String in _entries:
		_entries[key].pocket.picture.texture = _picture(_entries[key].image)
		_entries[key].pocket.count.text = "Next" if key == wanted else ""
	_panel.show()
	if _entries.has(wanted):
		_choose_group(_entries[wanted].group)
		choose(wanted)
	else:
		_choose_group(_group)
	refresh()


func close() -> void:
	_search.release_focus()
	_aside = false
	_panel.hide()
	closed.emit()


func _turn(page: String) -> void:
	if page != "craft":
		_search.release_focus()
		_panel.hide()
		turned_away.emit(page)


## Before the search box gets them, or Tab and Esc would be lost on it.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not _panel.visible or key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode in [KEY_ESCAPE, KEY_TAB] or key.physical_keycode == KEY_C and not _panel.typing():
		get_viewport().set_input_as_handled()
		close()
	elif _panel.flip(key.physical_keycode):
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------ Choosing

## Shows one group, or whatever matches the search in all of them.
func _choose_group(at: int) -> void:
	_group = at
	_filter(_search.text)
	if _search.text.strip_edges() != "" or at == NOTES:
		return
	if not _entries.has(chosen) or _entries[chosen].group != at:
		for key: String in _entries:
			if _entries[key].group == at:
				choose(key)
				return


## Shows only what mentions `words`: its name, what it is for, or what goes into it.
func _filter(words: String) -> void:
	_search.text = words
	var wanted_words := words.strip_edges().to_lower()
	Satchel.mark_rail(_rail, _group if wanted_words == "" else -1)
	var found: Array[bool] = []
	found.resize(GROUPS.size())
	for key: String in _entries:
		var entry: Dictionary = _entries[key]
		entry.pocket.visible = wanted_words == "" or (entry.says as String).contains(wanted_words)
		if entry.pocket.visible and (not found.has(true)) and wanted_words != "":
			choose(key)
		found[entry.group] = found[entry.group] or entry.pocket.visible
	for i in _sections.size():
		_sections[i].visible = i == _group if wanted_words == "" else found[i]
	_nothing.visible = wanted_words != "" and not found.has(true)
	_nothing.text = "Nothing matches \"%s\"." % words.strip_edges()
	_sheet.visible = wanted_words != "" or _group != NOTES
	_scroll.scroll_vertical = 0


## Shows what uses a material, by its name.
func show_uses(material: String) -> void:
	_filter(material)


func choose(key: String) -> void:
	if chosen != key:
		_told = ""
	chosen = key
	for other: String in _entries:
		_entries[other].pocket.choose(other == key)
	_tell(key)


func _clicked(key: String) -> void:
	var again := key == chosen and Time.get_ticks_msec() - _last_click < 400
	_last_click = Time.get_ticks_msec()
	choose(key)
	if again and not _go.disabled:
		_go.pressed.emit()


# ------------------------------------------------------------ What it says

## What you could spend, counting ingots in chests nearby.
func _have() -> Dictionary:
	if world == null:
		return {}
	var have: Dictionary = world.stock()
	have.merge(world.components_left(), true)
	if builder != null and builder.player != null:
		have.iron = int(have.get("iron", 0)) + int(world.nearby_chest_iron(builder.player.global_position))
	return have


## How things stand with one entry: {done, blocked (why not, or ""), cost}.
func _state(entry: Dictionary, have: Dictionary) -> Dictionary:
	var out := {"done": false, "blocked": "", "cost": {}}
	if entry.has("rec"):
		var rec: Dictionary = entry.rec
		out.cost = _recipe_cost(rec)
		out.done = rec.tool_key != "" and int(have.get(rec.tool_key + "_tier", 0)) >= int(rec.tool_tier)
		if rec.station == "workbench" and not _has_bench or rec.station == "anvil" and not _has_anvil:
			out.blocked = "Stand near a %s to make it" % ("Field Workbench" if rec.station == "workbench" else "Blacksmith Anvil")
	elif entry.has("kit"):
		var group := _asks(entry.kit)
		for good: Array in group.goods:
			out.cost[good[0]] = int(good[1])
		out.done = bool(group.open)
		if not Unlocks.earned(group):
			out.blocked = Unlocks.deed(group)
	else:
		out.cost = {}
		var size: Vector3 = World.KINDS[entry.key].size
		var cost := GoblinFactory.part_cost_of({"k": entry.key, "p": Vector3.ZERO, "len": size.x, "wid": size.z}, true)
		for id: String in Guide.COSTS:
			if int(cost.get(id, 0)) > 0:
				out.cost[id] = int(cost[id])
		if world != null and not bool(world.kind_unlocked(entry.key)):
			out.blocked = "Locked"
	return out


## What a group of machines asks for, and how far the crew is.
func _asks(kit: int) -> Dictionary:
	for group: Dictionary in world.unlocks() if world != null else []:
		if int(group.kit) == kit:
			return group
	return {"goods": [], "open": false, "deed": "", "done": 0, "needed": 0}


## Parts cost nothing in a free build. Recipes and kits are charged for everywhere.
func _is_free(entry: Dictionary, have: Dictionary) -> bool:
	return not entry.has("rec") and not entry.has("kit") and not bool(have.get("gated", false))


static func _enough(cost: Dictionary, have: Dictionary) -> bool:
	return cost.keys().all(func(id: String) -> bool: return int(have.get(id, 0)) >= int(cost[id]))


func refresh() -> void:
	var have := _have()
	for key: String in _entries:
		var entry: Dictionary = _entries[key]
		var state := _state(entry, have)
		var pocket: Satchel.Pocket = entry.pocket
		var free := _is_free(entry, have)
		if state.done:
			pocket.say_instead("Have it" if entry.has("rec") else "Unlocked")
		elif entry.has("kit") and state.blocked != "":
			var group := _asks(entry.kit)
			pocket.say_instead("%d of %d" % [group.done, group.needed] if int(group.needed) > 1 else "Not yet", UiKit.SOFT)
		else:
			pocket.show_costs(state.cost.keys().map(func(id: String) -> Array:
				return [_picture(id), state.cost[id] if free else int(have.get(id, 0)), state.cost[id]]))
		pocket.lock.visible = state.blocked != "" and not state.done
		pocket.set_empty(not state.done and (state.blocked != "" or not free and not _enough(state.cost, have)))
	_here.text = {"workbench": "You are at a Field Workbench.", "anvil": "You are at a Blacksmith Anvil."}.get(_mode,
			"An anvil is in reach." if _has_anvil else "A workbench is in reach." if _has_bench else "Crafting by hand. Workbenches and anvils make more.")
	_tell(chosen)
	_tell_notes()


func _tell(key: String) -> void:
	if not _entries.has(key):
		return
	var entry: Dictionary = _entries[key]
	var have := _have()
	var state := _state(entry, have)
	var free := _is_free(entry, have)
	var under := ""
	if state.done:
		under = "You have it" if entry.has("rec") else "Unlocked"
	elif state.blocked != "":
		under = state.blocked
	elif entry.has("rec"):
		under = "Made " + STATION_NAMES[entry.rec.station]
	elif entry.has("kit"):
		under = "It still needs these" if not _enough(state.cost, have) else "Ready to unlock"
	else:
		under = "Free here. In a campaign it costs this" if free else "Set it down where you want it"
	if key == wanted:
		under = "Your next job. " + under
	var rows: Array = []
	if not state.done:
		for id: String in state.cost:
			rows.append(Satchel.need(_picture(id), Guide.SOURCES[id][0], int(have.get(id, 0)), state.cost[id], "To get more: %s." % Guide.SOURCES[id][1], free))
	_sheet.say(_picture(entry.image), entry.title, _told if _told != "" and key == chosen else under, entry.text, rows)
	_sheet.under.add_theme_color_override("font_color", _told_color if _told != "" and key == chosen else UiKit.SOFT)
	_go.text = "Take it in hand" if not entry.has("rec") and not entry.has("kit") else "Unlock" if entry.has("kit") else "Craft"
	_go.disabled = state.done or state.blocked != "" or not free and entry.has("rec") and not _enough(state.cost, have) or entry.has("kit") and not _enough(state.cost, have)
	_go.visible = not state.done
	_go.add_theme_stylebox_override("normal", UiKit.box("button_on"))
	_pin.visible = entry.has("rec") and not state.done
	_pin.text = "Stop showing it on screen" if pinned == key else "Keep it on screen while I gather"


func _tell_notes() -> void:
	if world == null:
		return
	var sent := int(world.quarry_report().get("delivered", 0))
	_charter.text = "Quarry master. Your marsh charter is ready." if sent >= 20 else "First order: %d of 20 ingots at the quarry rim." % sent
	var lines: Array[String] = []
	if builder != null and "found_logs" in builder:
		for idx: Variant in builder.found_logs:
			lines.append(str(builder.MISHAP_LOGS[clampi(int(idx), 0, builder.MISHAP_LOGS.size() - 1)]))
	_logs.text = "\n\n".join(lines) if not lines.is_empty() else "None found yet. Search the collapsed shaft and the quarry rim for Crew 3's clipboards."


## Everything a recipe uses up, by material.
func _recipe_cost(rec: Dictionary) -> Dictionary:
	var cost := {}
	for id: String in ["sticks", "flint", "fiber", "pitch", "timber", "rope", "iron", "canvas"]:
		if int(rec.get(id, 0)) > 0:
			cost[id] = int(rec[id])
	var extra: Dictionary = rec.get("extra_in", {})
	for id: String in extra:
		if int(extra[id]) > 0:
			cost[id] = int(extra[id])
	return cost


## The HUD's picture of something. Stock and goods do not always go by the same name.
func _picture(id: String) -> Texture2D:
	if builder == null or not "hud" in builder or builder.hud == null:
		return null
	id = {"copper": "copper_ingot", "silver": "silver_ingot", "steel": "steel_ingot", "braided_cable": "cable"}.get(id, id)
	return builder.hud.pictures().get(id)


# ------------------------------------------------------------ The pinned recipe

## Pins a recipe, or takes the pin out if it is the one pinned.
func pin(recipe_id: String) -> void:
	pinned = "" if pinned == recipe_id else recipe_id
	_tell(chosen)
	_show_pin()


func _process(delta: float) -> void:
	_look_again -= delta
	if _look_again > 0.0:
		return
	_look_again = 0.25
	_show_pin()
	if is_open() and _have().hash() != _seen:  # A machine or a friend may bring something meanwhile.
		_seen = _have().hash()
		refresh()


## The pinned recipe and how far you are with each of its materials, on the HUD.
func _show_pin() -> void:
	if world == null or builder == null or not "hud" in builder or builder.hud == null:
		return
	var title := ""
	var lines: Array[String] = []
	if _entries.has(pinned):
		var entry: Dictionary = _entries[pinned]
		var have := _have()
		var state := _state(entry, have)
		if state.done:
			pin(pinned)  # Made, so the pin has done its job.
			return
		title = entry.title
		for id: String in state.cost:
			lines.append("%s %d / %d" % [Guide.SOURCES[id][0], int(have.get(id, 0)), state.cost[id]])
		var short := Guide.shortfalls(state.cost, have, state.cost.keys())
		if not short.is_empty():
			lines.append(short[0])
		else:
			lines.append("Ready: press C." if entry.rec.station == "pocket" else "Ready: make it %s." % STATION_NAMES[entry.rec.station])
	builder.hud.show_pin(title, "\n".join(lines))


# ------------------------------------------------------------ Making

func _make() -> void:
	if not _entries.has(chosen):
		return
	var entry: Dictionary = _entries[chosen]
	if not entry.has("rec") and not entry.has("kit"):
		if on_pick_station.is_valid():
			on_pick_station.call(chosen)
		close()
		return
	var how := on_craft if entry.has("rec") else on_unlock
	if not how.is_valid():
		return
	var err := str(how.call(chosen, _has_bench, _has_anvil) if entry.has("rec") else how.call(int(entry.kit)))
	_told = err if err != "" else "Made it!" if entry.has("rec") else "Unlocked!"
	_told_color = UiKit.GOOD if err == "" else UiKit.BAD
	if err == "":
		_sheet.bounce()
	refresh()


# ------------------------------------------------------------ Laying it out

func _build_ui() -> void:
	_panel = Satchel.new(builder.hud.pictures() if builder != null and "hud" in builder and builder.hud != null else {})
	add_child(_panel)
	_panel.open_at("craft")
	_panel.turned.connect(_turn)
	_panel.say_keys([["Click", "Choose"], ["Double click", "Make it"], ["C", "Back to work"]])
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	_panel.fill(columns)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	_search.text_changed.connect(func(words: String) -> void:
		_filter(words)
		_search.caret_column = words.length())
	left.add_child(_search)
	_rail = Satchel.rail(GROUPS, func(at: int) -> void:
		_search.text = ""
		_search.release_focus()
		_choose_group(at), 190)
	left.add_child(_rail)
	_here.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_here)

	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(_scroll)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 2)
	_scroll.add_child(middle)
	middle.add_child(_nothing)
	var grids: Array[GridContainer] = []
	for i in NOTES:
		var section := VBoxContainer.new()
		section.add_child(UiKit.heading(GROUPS[i], 20))
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 2)
		grid.add_theme_constant_override("v_separation", 2)
		section.add_child(grid)
		grids.append(grid)
		middle.add_child(section)
		_sections.append(section)
	_sections.append(_make_notes())
	middle.add_child(_sections[NOTES])

	var recipes: Array = GoblinFactory.catalog().craft_recipes
	for rec: Dictionary in recipes:
		var group := 2 if rec.category == "components" else 0 if rec.tool_key in TOOL_KEYS and rec.id in GOOD_FOR and not rec.id in ["slime_jar", "blasting_keg"] else 1
		var about: String = GOOD_FOR.get(rec.id, "")
		if about == "":
			var makes: String = {"hemp_rope": "rope", "rope_bundle": "rope", "iron_fittings": "fittings", "iron_mechanism": "mechanisms", "woven_canvas": "canvas", "alloy_brass": "brass", "smelt_copper": "copper"}.get(rec.id, "")
			if makes != "":
				about = "\n".join(Array(Guide.about(makes, recipes).split("\n")).slice(1, 2))
		var names := _recipe_cost(rec).keys().map(func(id: String) -> String: return Guide.SOURCES[id][0])
		_add(grids[group], {"key": rec.id, "group": group, "rec": rec, "title": str(rec.title).get_slice(" (hold", 0).get_slice(" (Hold", 0), "image": PICTURES.get(rec.id, ""), "text": about, "more": " ".join(names)})
	for kind: String in STATIONS:
		var part: Array = load("res://hud.gd").PARTS[kind]
		_add(grids[3], {"key": kind, "group": 3, "title": part[0], "image": kind, "text": part[1], "more": ""})
	for kit: int in Unlocks.GROUPS:
		var group: Dictionary = Unlocks.GROUPS[kit]
		_add(grids[4], {"key": "kit:%d" % kit, "group": 4, "kit": kit, "title": group.title, "image": group.part, "text": "%s

Lets you build: %s." % [group.why, group.parts],
			"more": "Timber Iron ingots Copper Brass Brick Limestone Silver Crystal"})

	_go.focus_mode = Control.FOCUS_NONE
	_go.pressed.connect(_make)
	_pin.focus_mode = Control.FOCUS_NONE
	_pin.pressed.connect(func() -> void: pin(chosen))
	_sheet.actions.add_child(_go)
	_sheet.actions.add_child(_pin)
	columns.add_child(_sheet)
	_choose_group(0)


func _add(grid: GridContainer, entry: Dictionary) -> void:
	var key: String = entry.key
	var pocket := Satchel.Pocket.new(_picture(entry.image), str(entry.title).get_slice(" (", 0).trim_prefix("Forged "), Vector2(112, 122), 52.0)
	entry.pocket = pocket
	entry.says = ("%s %s %s" % [entry.title, entry.text, entry.more]).to_lower()
	pocket.mouse_entered.connect(_tell.bind(key))
	pocket.mouse_exited.connect(func() -> void: _tell(chosen))
	pocket.pressed.connect(_clicked.bind(key))
	grid.add_child(pocket)
	_entries[key] = entry


func _make_notes() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.add_child(UiKit.heading("Orders and charter", 22))
	column.add_child(_charter)
	column.add_child(UiKit.heading("Tinker's field sketchbook", 22))
	for note: String in SKETCHBOOK:
		column.add_child(UiKit.label(note, 16))
	column.add_child(UiKit.heading("What became of Crew 3", 22))
	column.add_child(_logs)
	for node in column.find_children("*", "Label", true, false) + column.get_children():
		if node is Label:
			node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var made := UiKit.boxed(column, "sheet")
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made
