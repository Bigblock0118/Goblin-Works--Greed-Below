extends CanvasLayer
## 3-Tab Crafting, Station & Workshop Menu:
## Tab 1: Pocket & Forged Tools   |   Tab 2: Components & Stations   |   Tab 3: Machine Kits & Sketchbook

signal closed

const Guide := preload("res://guide.gd")

const TEXT := UiKit.TEXT
const SOFT := UiKit.SOFT
const GOLD := UiKit.GOLD
const GOOD := UiKit.GOOD
const BAD := UiKit.BAD

## Stock id, name for more than one, and the picture the HUD has of it.
const GOODS := [["sticks", "sticks", "sticks"], ["flint", "flint", "flint"], ["fiber", "reeds", "fiber"], ["pitch", "pitch", "pitch"], ["timber", "timber", "timber"],
	["rope", "rope", "rope"], ["iron", "ingots", "iron"], ["fittings", "fittings", "fittings"], ["mechanisms", "mechanisms", "mechanisms"], ["frames", "frames", "frames"], ["torches", "torches", "torches"]]

const KITS := [
	{"id": 1, "title": "Water & Wind Power Kit", "parts": "Waterwheel, Windmill, Pulley, Clutch, Slat Belt, Sawmill", "timber": 6, "iron": 1},
	{"id": 2, "title": "Winch, Lift & Steam Kit", "parts": "Winch, Sheave, Ram, Tipper, Rail, Mine Cart, Docking Clamp, Hauler, Pump, Water Pipe, Steam Boiler", "timber": 8, "iron": 2},
	{"id": 3, "title": "Gears & Heavy Forge Kit", "parts": "Gear, Bevel, Shaft, Joint, Trip-Hammer, Joining Bench, Cam Hammer, Rollers, Bellows, Blast Furnace", "timber": 8, "iron": 2},
	{"id": 4, "title": "Auto-Miner", "parts": "Automated Quarry Miner", "timber": 10, "iron": 3},
	{"id": 5, "title": "Mechanical Controls Kit", "parts": "Lever, Trip Plate, Governor, Linkage, Timer", "timber": 6, "iron": 2},
]

const STATIONS := [
	{"k": "workbench", "title": "Field Workbench", "desc": "Unlocks Rope Bundles & Iron Fittings"},
	{"k": "kiln", "title": "Charcoal Kiln", "desc": "Bakes 1 Timber -> 2 Charcoal (8 s)"},
	{"k": "crusher", "title": "Crusher", "desc": "Crushes Raw Ore (Hold T by hand or belt)"},
	{"k": "smelter", "title": "Smelter", "desc": "2 Crushed Ore + 1 Charcoal -> 1 Iron Ingot"},
	{"k": "anvil", "title": "Blacksmith Anvil", "desc": "Unlocks Iron Tools & Iron Mechanisms"},
	{"k": "sawmill", "title": "Water Sawmill", "desc": "1 Timber -> 2 Timber (water-powered)"},
	{"k": "trip_hammer", "title": "Trip-Hammer Forge", "desc": "1 Ingot -> 3 Fittings or 1 Mechanism"},
	{"k": "joining_bench", "title": "Joining Bench", "desc": "2 Planks + 2 Fittings -> 1 Braced Frame"},
]

const SKETCHBOOK := [
	"Charcoal Baking: Load Timber (E) into a Charcoal Kiln -> +2 Charcoal every 8 s.",
	"Gear Ratio: Big gear driving small = faster, weaker. Small driving big = slower, stronger.",
	"Build Mode Keys: 1-0 select part/blueprint presets. Hold and drag to build a row. Hold Q for Radial.",
	"Hand Tools Keys: 1-6 switch Pickaxe, Shovel, Axe, Rake, Grader, Scouting Torch. G tosses a Torch.",
]

var world
var builder
var on_unlock: Callable
var on_craft: Callable
var on_pick_station: Callable

var wanted := ""  # What the tutorial asks for: a recipe, a station or "kit:1". It is shown first.
var _mode := "pocket"
var _has_bench := false
var _has_anvil := false
var _tab := 0
var _panel := Control.new()
var _title_lbl := Label.new()
var _stock_row := HBoxContainer.new()
var _quota_lbl := Label.new()
var _logs_lbl := Label.new()
var _msg_lbl := Label.new()
var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _kit_rows: Array[Dictionary] = []
var _craft_rows: Array[Dictionary] = []
var _station_rows: Array[Dictionary] = []
var _search := LineEdit.new()
var pinned := ""  # The recipe whose needs stay on screen while you gather them.
var _pin_wait := 0.0


func _ready() -> void:
	layer = 9
	_build_ui()
	_panel.hide()


func is_open() -> bool:
	return _panel.visible


func open() -> void:
	open_mode("workbench", true, false, 2)


func open_mode(mode: String, has_bench: bool, has_anvil: bool, initial_tab := -1) -> void:
	_mode = mode
	_has_bench = has_bench or has_anvil
	_has_anvil = has_anvil
	if initial_tab >= 0:
		_tab = clampi(initial_tab, 0, 2)
	else:
		_tab = 0 if mode == "pocket" else (1 if mode == "workbench" else 0)
	_msg_lbl.text = ""
	_bring_up_wanted()
	_select_tab(_tab)
	refresh()
	_panel.show()


## Opens on the row the tutorial asks for, moved to the top of its page and framed in brass.
func _bring_up_wanted() -> void:
	for entry: Dictionary in _craft_rows + _station_rows + _kit_rows:
		var key := str(entry.rec.id) if entry.has("rec") else str(entry.k) if entry.has("k") else "kit:%d" % int(entry.kit.id)
		var row: Control = entry.btn.get_parent().get_parent()
		var page: Control = row.get_parent()
		var chosen := key == wanted
		row.add_theme_stylebox_override("panel", UiKit.box("tag_brass" if chosen else "row"))
		if chosen:
			page.move_child(row, 0)
			(page.get_parent() as ScrollContainer).scroll_vertical = 0
			_tab = _pages.find(page.get_parent())


func close() -> void:
	_panel.hide()
	closed.emit()


func _select_tab(idx: int) -> void:
	_tab = idx
	for i in _pages.size():
		_pages[i].visible = i == idx
		_tab_buttons[i].add_theme_color_override("font_color", GOLD if i == idx else SOFT)
		_tab_buttons[i].add_theme_stylebox_override("normal", UiKit.box("button_on" if i == idx else "button"))


func refresh() -> void:
	if world == null:
		return
	var st: Dictionary = world.stock()
	var comp: Dictionary = world.components_left()
	var timber: int = int(comp.get("timber", 0))
	var flint: int = int(comp.get("flint", 0))
	var rope: int = int(comp.get("rope", 0))
	var fittings: int = int(comp.get("fittings", 0))
	var mechs: int = int(comp.get("mechanisms", 0))
	var frames: int = int(comp.get("frames", 0))
	var iron: int = int(st.get("iron", 0))
	var chest_iron: int = 0
	if builder != null and builder.player != null and world.has_method("nearby_chest_iron"):
		chest_iron = int(world.nearby_chest_iron(builder.player.global_position))
	var avail_iron: int = iron + chest_iron
	var sticks: int = int(st.get("sticks", 0))
	var fiber: int = int(st.get("fiber", 0))
	var pitch: int = int(st.get("pitch", 0))
	var torches: int = int(st.get("torches", 0))
	var iron_str: String = "%d (+%d chests)" % [iron, chest_iron] if chest_iron > 0 else "%d" % iron
	_title_lbl.text = "Blacksmith Anvil" if _mode == "anvil" else ("Field Workbench" if _mode == "workbench" else "Pocket Crafting")
	_show_stock({"sticks": str(sticks), "flint": str(flint), "fiber": str(fiber), "pitch": str(pitch), "timber": str(timber), "rope": str(rope),
			"iron": iron_str, "fittings": str(fittings), "mechanisms": str(mechs), "frames": str(frames), "torches": str(torches)})

	for r: Dictionary in _craft_rows:
		var rec: Dictionary = r.rec
		var btn: Button = r.btn
		var status_lbl: Label = r.status
		var station: String = str(rec.get("station", "pocket"))
		var station_ok: bool = (station == "pocket") or (station == "workbench" and _has_bench) or (station == "anvil" and _has_anvil)
		var tool_key: String = str(rec.get("tool_key", ""))
		var target_tier: int = int(rec.get("tool_tier", 0))
		var already: bool = tool_key != "" and int(st.get(tool_key + "_tier", 0)) >= target_tier
		var where: Label = r.where
		where.hide()
		if already:
			status_lbl.text = "You have it"
			status_lbl.add_theme_color_override("font_color", GOOD)
			btn.disabled = true
			btn.text = "Crafted"
			continue
		var cost: Dictionary = _recipe_cost(rec)
		var have := _have()
		var short: Array[String] = Guide.shortfalls(cost, have, cost.keys())
		var can_afford: bool = short.is_empty()
		where.text = "\n".join(short)
		where.visible = not short.is_empty()
		var cost_text: String = _recipe_cost_text(rec)
		if not station_ok:
			status_lbl.text = "Needs %s" % station.capitalize()
			status_lbl.add_theme_color_override("font_color", SOFT)
			btn.disabled = true
			btn.text = "No station"
		else:
			status_lbl.text = cost_text if can_afford else "Needs " + cost_text  # In words too, not only in red.
			status_lbl.add_theme_color_override("font_color", GOLD if can_afford else BAD)
			btn.disabled = not can_afford
			btn.text = "Craft"

	var is_gated: bool = bool(st.get("gated", false))
	for sr: Dictionary in _station_rows:
		var sk: String = str(sr.k)
		var slbl: Label = sr.status
		var sbtn: Button = sr.btn
		var scost: Dictionary = GoblinFactory.part_cost_of({"k": sk}, is_gated)
		var ok_st: bool = bool(world.kind_unlocked(sk))
		var afford_st: bool = (
			timber >= int(scost.get("timber", 0))
			and flint >= int(scost.get("flint", 0))
			and rope >= int(scost.get("rope", 0))
			and fittings >= int(scost.get("fittings", 0))
			and mechs >= int(scost.get("mechanisms", 0))
			and frames >= int(scost.get("frames", 0))
		)
		var parts_s: Array[String] = []
		for pair: Array in [["timber", "timber"], ["flint", "flint"], ["rope", "rope"], ["fittings", "fittings"], ["mechanisms", "mechanisms"], ["frames", "braced frame"]]:
			var amt: int = int(scost.get(pair[0], 0))
			if amt > 0:
				parts_s.append("%d %s" % [amt, pair[1]])
		var swhere: Label = sr.where
		swhere.text = "\n".join(Guide.shortfalls(scost, comp)) if ok_st else ""
		swhere.visible = swhere.text != ""
		slbl.text = "Free" if parts_s.is_empty() else ", ".join(parts_s)
		slbl.add_theme_color_override("font_color", GOOD if (ok_st and afford_st) else (SOFT if not ok_st else BAD))
		sbtn.disabled = not ok_st
		sbtn.text = "Build" if ok_st else "Locked"

	for r: Dictionary in _kit_rows:
		var kit: Dictionary = r.kit
		var kid: int = int(kit.id)
		var btn: Button = r.btn
		var status_lbl: Label = r.status
		if world.kit_unlocked(kid):
			status_lbl.text = "Unlocked"
			status_lbl.add_theme_color_override("font_color", GOOD)
			btn.disabled = true
			btn.text = "Ready"
		else:
			var can_afford: bool = timber >= int(kit.timber) and iron >= int(kit.iron)
			status_lbl.text = "%d Timber + %d Ingot%s" % [int(kit.timber), int(kit.iron), "" if int(kit.iron) == 1 else "s"]
			status_lbl.add_theme_color_override("font_color", GOLD if can_afford else BAD)
			btn.disabled = not can_afford
			btn.text = "Unlock"
	var q_deliv: int = int(world.quarry_report().get("delivered", 0))
	var rank: int = 1 if q_deliv >= 20 else 0
	_quota_lbl.text = "First order: %d / 20 ingots at the quarry rim   •   Charter Rank %d (%s)" % [q_deliv, rank, "QUARRY MASTER — Act 2 Marsh Charter Ready!" if rank >= 1 else "In Progress"]
	_quota_lbl.add_theme_color_override("font_color", GOOD if rank >= 1 else GOLD)
	if builder != null and "found_logs" in builder and not (builder.found_logs as Array).is_empty():
		var log_lines: Array[String] = []
		for idx_v: Variant in builder.found_logs:
			var li: int = clampi(int(idx_v), 0, builder.MISHAP_LOGS.size() - 1)
			log_lines.append("• " + str(builder.MISHAP_LOGS[li]))
		_logs_lbl.text = "\n".join(log_lines)
	else:
		_logs_lbl.text = "• None recovered yet — search the Collapsed Shaft and Quarry Rim for Crew #3 clipboards!"


## What you have to work with: a picture, the amount and the name of each.
func _show_stock(amounts: Dictionary) -> void:
	for child in _stock_row.get_children():
		_stock_row.remove_child(child)
		child.queue_free()
	var pictures: Dictionary = builder.hud.pictures() if builder != null and "hud" in builder else {}
	for item: Array in GOODS:
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 3)
		if pictures.has(item[2]):
			one.add_child(UiKit.image(pictures[item[2]], Vector2(26, 26)))
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", -8)
		words.add_child(_label(amounts[item[0]], 16, TEXT))
		words.add_child(_label(str(item[1]).capitalize(), 13, SOFT))
		one.add_child(words)
		one.tooltip_text = Guide.about(item[0], GoblinFactory.catalog().get("craft_recipes", []))
		one.mouse_filter = Control.MOUSE_FILTER_STOP
		_stock_row.add_child(one)


## What you could spend on a recipe, counting ingots in chests nearby.
func _have() -> Dictionary:
	var have: Dictionary = world.stock()
	have.merge(world.components_left(), true)
	if builder != null and builder.player != null:
		have.iron = int(have.get("iron", 0)) + int(world.nearby_chest_iron(builder.player.global_position))
	return have


## Shows only the rows that mention `words`, and turns to a tab that has one.
func _filter(words: String) -> void:
	var wanted := words.strip_edges().to_lower()
	var found: Array[bool] = [false, false, false]
	var rows: Array = []
	for r: Dictionary in _craft_rows:
		var ids := " ".join(_recipe_cost(r.rec).keys())
		rows.append([r.row, "%s %s" % [r.rec.title, ids], 0 if str(r.rec.get("category", "tools")) == "tools" else 1])
	for r: Dictionary in _station_rows:
		rows.append([r.row, r.text, 1])
	for r: Dictionary in _kit_rows:
		rows.append([r.row, "%s %s" % [r.kit.title, r.kit.parts], 2])
	for row: Array in rows:
		var shown: bool = wanted == "" or str(row[1]).to_lower().replace("_", " ").contains(wanted)
		(row[0] as Control).visible = shown
		found[row[2]] = found[row[2]] or shown
	if wanted == "":
		_msg_lbl.text = ""
	elif not found[_tab] and found.has(true):
		_select_tab(found.find(true))
	if wanted != "":
		_msg_lbl.text = "" if found.has(true) else "Nothing matches \"%s\"." % words.strip_edges()
		_msg_lbl.add_theme_color_override("font_color", SOFT)


## Pins a recipe, or takes the pin out if it is the one pinned.
func pin(recipe_id: String) -> void:
	pinned = "" if pinned == recipe_id else recipe_id
	for r: Dictionary in _craft_rows:
		(r.pin as Button).text = "Unpin" if str(r.rec.id) == pinned else "Pin"
	_show_pin()


func _process(delta: float) -> void:
	_pin_wait -= delta
	if _pin_wait <= 0.0:
		_pin_wait = 0.25
		_show_pin()


## The pinned recipe and how far you are with each of its materials, on the HUD.
func _show_pin() -> void:
	if world == null or builder == null or not "hud" in builder or builder.hud == null:
		return
	var title := ""
	var lines: Array[String] = []
	for r: Dictionary in _craft_rows:
		if str(r.rec.id) != pinned:
			continue
		var tool_key := str(r.rec.get("tool_key", ""))
		var have := _have()
		if tool_key != "" and int(have.get(tool_key + "_tier", 0)) >= int(r.rec.get("tool_tier", 0)):
			pin(pinned)  # Made, so the pin has done its job.
			return
		title = str(r.rec.title)
		var cost := _recipe_cost(r.rec)
		for id: String in cost:
			lines.append("%s %d / %d" % [Guide.SOURCES[id][0], int(have.get(id, 0)), cost[id]])
		var short := Guide.shortfalls(cost, have, cost.keys())
		var station := str(r.rec.get("station", "pocket"))
		if not short.is_empty():
			lines.append(short[0])
		else:
			lines.append("Ready: press C." if station == "pocket" else "Ready: use a %s." % ("Field Workbench" if station == "workbench" else "Blacksmith Anvil"))
	builder.hud.show_pin(title, "\n".join(lines))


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


func _recipe_cost_text(rec: Dictionary) -> String:
	var out: Array[String] = []
	var cost := _recipe_cost(rec)
	for id: String in cost:
		var called: String = "reeds" if id == "fiber" else id.replace("_", " ")
		out.append("%d %s" % [cost[id], "stick" if cost[id] == 1 and id == "sticks" else called])
	return ", ".join(out)


func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_ESCAPE, KEY_TAB, KEY_C]:
		get_viewport().set_input_as_handled()
		close()


func _build_ui() -> void:
	_panel.theme = UiKit.theme()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_panel.add_child(UiKit.shade(0.5))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	var box := UiKit.boxed(col, "board")
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.custom_minimum_size = Vector2(930, 0)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.add_child(box)

	_title_lbl = UiKit.heading("", 30)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title_lbl)

	_stock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stock_row.add_theme_constant_override("separation", 14)
	col.add_child(UiKit.boxed(_stock_row, "row"))

	_search.placeholder_text = "Search recipes, parts or materials"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.x = 420
	_search.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_search.text_changed.connect(_filter)
	col.add_child(_search)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	col.add_child(tabs)
	for i in 3:
		var tb := UiKit.button(["Tools & Torches", "Components & Stations", "Machine Kits & Sketchbook"][i], 16, 36)
		tb.custom_minimum_size.x = 264
		var ti: int = i
		tb.pressed.connect(func() -> void: _select_tab(ti))
		tabs.add_child(tb)
		_tab_buttons.append(tb)

	var cat: Dictionary = GoblinFactory.catalog()
	var craft_list: Array = cat.get("craft_recipes", [])

	# Page 0: Tools & Torches
	var p0_scroll := ScrollContainer.new()
	p0_scroll.custom_minimum_size = Vector2(850, 300)
	p0_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var p0 := VBoxContainer.new()
	p0.add_theme_constant_override("separation", 6)
	p0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p0_scroll.add_child(p0)
	for item: Variant in craft_list:
		var rec: Dictionary = item
		if str(rec.get("category", "tools")) == "tools":
			p0.add_child(_make_craft_row(rec))
	col.add_child(p0_scroll)
	_pages.append(p0_scroll)

	# Page 1: Components & Build Stations
	var p1_scroll := ScrollContainer.new()
	p1_scroll.custom_minimum_size = Vector2(850, 300)
	p1_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var p1 := VBoxContainer.new()
	p1.add_theme_constant_override("separation", 6)
	p1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1_scroll.add_child(p1)
	p1.add_child(UiKit.heading("Craftable Components", 20))
	for item: Variant in craft_list:
		var rec: Dictionary = item
		if str(rec.get("category", "tools")) == "components":
			p1.add_child(_make_craft_row(rec))
	p1.add_child(UiKit.heading("Placeable Stations (enters Build Mode)", 20))
	for st_info: Dictionary in STATIONS:
		p1.add_child(_make_station_row(st_info))
	col.add_child(p1_scroll)
	_pages.append(p1_scroll)

	# Page 2: Machine Kits & Sketchbook
	var p2_scroll := ScrollContainer.new()
	p2_scroll.custom_minimum_size = Vector2(850, 300)
	p2_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var p2 := VBoxContainer.new()
	p2.add_theme_constant_override("separation", 6)
	p2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p2_scroll.add_child(p2)
	for kit: Dictionary in KITS:
		var row_box := _row_container()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row_box.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", -4)
		info.add_child(_label(str(kit.title), 16, TEXT))
		info.add_child(_label(str(kit.parts), 13, SOFT))
		row.add_child(info)
		var status_lbl := _label("", 14, GOLD)
		status_lbl.custom_minimum_size.x = 160
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(status_lbl)
		var btn := UiKit.button("", 15, 32)
		btn.custom_minimum_size.x = 130
		var kid: int = int(kit.id)
		btn.pressed.connect(func() -> void: _on_unlock_pressed(kid))
		row.add_child(btn)
		p2.add_child(row_box)
		_kit_rows.append({"kit": kit, "btn": btn, "status": status_lbl, "row": row_box})
	p2.add_child(UiKit.heading("Orders and charter", 20))
	_quota_lbl = _label("", 14, GOLD)
	_quota_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p2.add_child(_quota_lbl)
	p2.add_child(UiKit.heading("Tinker's Field Sketchbook", 20))
	for note: String in SKETCHBOOK:
		var line := _label("• " + note, 14, SOFT)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p2.add_child(line)
	p2.add_child(UiKit.heading("Crew #3 Mishap Logs", 20))
	_logs_lbl = _label("", 13, SOFT)
	_logs_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p2.add_child(_logs_lbl)
	col.add_child(p2_scroll)
	_pages.append(p2_scroll)

	_msg_lbl = _label("", 14, GOLD)
	_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_msg_lbl)

	var close_btn := UiKit.button("Close (C / Esc)", 16, 38)
	close_btn.custom_minimum_size.x = 260
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(close)
	col.add_child(close_btn)


func _row_container() -> PanelContainer:
	var row_box := PanelContainer.new()
	row_box.add_theme_stylebox_override("panel", UiKit.box("row"))
	return row_box


func _make_craft_row(rec: Dictionary) -> PanelContainer:
	var row_box := _row_container()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row_box.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", -4)
	info.add_child(_label(str(rec.title), 16, TEXT))
	info.add_child(_label("Station: %s" % str(rec.station).capitalize(), 13, SOFT))
	var where := _label("", 13, BAD)
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(where)
	row.add_child(info)
	var status_lbl := _label("", 14, GOLD)
	status_lbl.custom_minimum_size.x = 260
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(status_lbl)
	var rid: String = str(rec.id)
	var pin_btn := UiKit.button("Pin", 15, 32)
	pin_btn.custom_minimum_size.x = 80
	pin_btn.pressed.connect(func() -> void: pin(rid))
	row.add_child(pin_btn)
	var btn := UiKit.button("", 15, 32)
	btn.custom_minimum_size.x = 130
	btn.pressed.connect(func() -> void: _on_craft_pressed(rid))
	row.add_child(btn)
	_craft_rows.append({"rec": rec, "btn": btn, "status": status_lbl, "where": where, "pin": pin_btn, "row": row_box})
	return row_box


func _make_station_row(st_info: Dictionary) -> PanelContainer:
	var row_box := _row_container()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row_box.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", -4)
	info.add_child(_label(str(st_info.title), 16, TEXT))
	info.add_child(_label(str(st_info.desc), 13, SOFT))
	var where := _label("", 13, BAD)
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(where)
	row.add_child(info)
	var status_lbl := _label("", 14, GOLD)
	status_lbl.custom_minimum_size.x = 260
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(status_lbl)
	var btn := UiKit.button("", 15, 32)
	btn.custom_minimum_size.x = 130
	var sk: String = str(st_info.k)
	btn.pressed.connect(func() -> void:
		if on_pick_station.is_valid():
			on_pick_station.call(sk)
		close())
	row.add_child(btn)
	_station_rows.append({"k": sk, "btn": btn, "status": status_lbl, "where": where, "row": row_box, "text": "%s %s" % [st_info.title, st_info.desc]})
	return row_box


func _on_craft_pressed(recipe_id: String) -> void:
	if not on_craft.is_valid():
		return
	var err: String = str(on_craft.call(recipe_id, _has_bench, _has_anvil))
	_msg_lbl.text = "Crafted!" if err == "" else err
	_msg_lbl.add_theme_color_override("font_color", GOOD if err == "" else BAD)
	refresh()


func _on_unlock_pressed(kit_id: int) -> void:
	if not on_unlock.is_valid():
		return
	var err: String = str(on_unlock.call(kit_id))
	_msg_lbl.text = "Unlocked!" if err == "" else err
	_msg_lbl.add_theme_color_override("font_color", GOOD if err == "" else BAD)
	refresh()


func _label(text: String, size: int, color: Color) -> Label:
	return UiKit.label(text, size, color)
