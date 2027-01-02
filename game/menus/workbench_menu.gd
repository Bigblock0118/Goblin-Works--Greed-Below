extends CanvasLayer
## 3-Tab Crafting, Station & Workshop Menu:
## Tab 1: Pocket & Forged Tools   |   Tab 2: Components & Stations   |   Tab 3: Machine Kits & Sketchbook

signal closed

const TEXT := Color(0.95, 0.91, 0.82)
const SOFT := Color(0.76, 0.7, 0.6)
const GOLD := Color(1.0, 0.77, 0.32)
const GOOD := Color(0.45, 0.92, 0.52)
const BAD := Color(1.0, 0.52, 0.45)
const BACK := Color(0.08, 0.06, 0.045, 0.94)

const KITS := [
	{"id": 1, "title": "Water & Wind Power Kit", "parts": "Waterwheel, Windmill, Pulley, Clutch, Slat Belt, Sawmill", "timber": 6, "iron": 1},
	{"id": 2, "title": "Winch, Lift & Steam Kit", "parts": "Winch, Sheave, Ram, Tipper, Rail, Mine Cart, Docking Clamp, Hauler, Pump, Water Pipe, Steam Boiler", "timber": 8, "iron": 2},
	{"id": 3, "title": "Gears & Heavy Forge Kit", "parts": "Gear, Bevel, Shaft, Joint, Trip-Hammer, Cam Hammer, Rollers, Bellows, Blast Furnace", "timber": 8, "iron": 2},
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
]

const SKETCHBOOK := [
	"Charcoal Baking: Load Timber (E) into a Charcoal Kiln -> +2 Charcoal every 8 s.",
	"Gear Ratio: Big gear driving small = faster, weaker. Small driving big = slower, stronger.",
	"Build Mode Keys: 1-0 select part/blueprint presets. Z toggles Zoop (up to 8 segments). Hold Q for Radial.",
	"Hand Tools Keys: 1-6 switch Pickaxe, Shovel, Axe, Rake, Grader, Scouting Torch. G tosses a Torch.",
]

var world
var builder
var on_unlock: Callable
var on_craft: Callable
var on_pick_station: Callable

var _mode := "pocket"
var _has_bench := false
var _has_anvil := false
var _tab := 0
var _panel := Control.new()
var _title_lbl := Label.new()
var _stock_lbl := Label.new()
var _quota_lbl := Label.new()
var _logs_lbl := Label.new()
var _msg_lbl := Label.new()
var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _kit_rows: Array[Dictionary] = []
var _craft_rows: Array[Dictionary] = []
var _station_rows: Array[Dictionary] = []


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
	_select_tab(_tab)
	refresh()
	_panel.show()


func close() -> void:
	_panel.hide()
	closed.emit()


func _select_tab(idx: int) -> void:
	_tab = idx
	for i in _pages.size():
		_pages[i].visible = i == idx
		_tab_buttons[i].add_theme_color_override("font_color", GOLD if i == idx else SOFT)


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
	_title_lbl.text = "BLACKSMITH ANVIL" if _mode == "anvil" else ("FIELD WORKBENCH" if _mode == "workbench" else "POCKET CRAFTING & WORKSHOP")
	_stock_lbl.text = "Sticks:%d  Flint:%d  Fiber:%d  Pitch:%d  |  Timber:%d  Rope:%d  Iron:%s  Fit:%d  Mech:%d  Torches:%d" % [sticks, flint, fiber, pitch, timber, rope, iron_str, fittings, mechs, torches]

	for r: Dictionary in _craft_rows:
		var rec: Dictionary = r.rec
		var btn: Button = r.btn
		var status_lbl: Label = r.status
		var station: String = str(rec.get("station", "pocket"))
		var station_ok: bool = (station == "pocket") or (station == "workbench" and _has_bench) or (station == "anvil" and _has_anvil)
		var tool_key: String = str(rec.get("tool_key", ""))
		var target_tier: int = int(rec.get("tool_tier", 0))
		var already: bool = tool_key != "" and int(st.get(tool_key + "_tier", 0)) >= target_tier
		if already:
			status_lbl.text = "OWNED"
			status_lbl.add_theme_color_override("font_color", GOOD)
			btn.disabled = true
			btn.text = "Crafted"
			continue
		var can_afford: bool = (
			sticks >= int(rec.get("sticks", 0))
			and flint >= int(rec.get("flint", 0))
			and fiber >= int(rec.get("fiber", 0))
			and pitch >= int(rec.get("pitch", 0))
			and timber >= int(rec.get("timber", 0))
			and rope >= int(rec.get("rope", 0))
			and avail_iron >= int(rec.get("iron", 0))
		)
		if can_afford and rec.has("extra_in") and rec["extra_in"] is Dictionary:
			var ex_in: Dictionary = rec["extra_in"]
			for ek: Variant in ex_in:
				if int(st.get(str(ek), 0)) < int(ex_in[ek]):
					can_afford = false
					break
		var cost_text: String = _recipe_cost_text(rec)
		if not station_ok:
			status_lbl.text = "Needs %s" % station.capitalize()
			status_lbl.add_theme_color_override("font_color", SOFT)
			btn.disabled = true
			btn.text = "Need Station"
		else:
			status_lbl.text = cost_text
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
		)
		var parts_s: Array[String] = []
		for pair: Array in [["timber", "Tmb"], ["flint", "Flt"], ["rope", "Rop"], ["fittings", "Fit"], ["mechanisms", "Mch"]]:
			var amt: int = int(scost.get(pair[0], 0))
			if amt > 0:
				parts_s.append("%d%s" % [amt, pair[1]])
		slbl.text = "Free" if parts_s.is_empty() else " ".join(parts_s)
		slbl.add_theme_color_override("font_color", GOOD if (ok_st and afford_st) else (SOFT if not ok_st else BAD))
		sbtn.disabled = not ok_st
		sbtn.text = "Build" if ok_st else "Locked"

	for r: Dictionary in _kit_rows:
		var kit: Dictionary = r.kit
		var kid: int = int(kit.id)
		var btn: Button = r.btn
		var status_lbl: Label = r.status
		if world.kit_unlocked(kid):
			status_lbl.text = "UNLOCKED"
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
	_quota_lbl.text = "Foreman's Quota Ledger: %d / 20 Quarry Rim Ingots   •   Charter Rank %d (%s)" % [q_deliv, rank, "QUARRY MASTER — Act 2 Marsh Charter Ready!" if rank >= 1 else "In Progress"]
	_quota_lbl.add_theme_color_override("font_color", GOOD if rank >= 1 else GOLD)
	if builder != null and "found_logs" in builder and not (builder.found_logs as Array).is_empty():
		var log_lines: Array[String] = []
		for idx_v: Variant in builder.found_logs:
			var li: int = clampi(int(idx_v), 0, builder.MISHAP_LOGS.size() - 1)
			log_lines.append("• " + str(builder.MISHAP_LOGS[li]))
		_logs_lbl.text = "\n".join(log_lines)
	else:
		_logs_lbl.text = "• None recovered yet — search the Collapsed Shaft and Quarry Rim for Crew #3 clipboards!"


func _recipe_cost_text(rec: Dictionary) -> String:
	var out: Array[String] = []
	for pair: Array in [["sticks", "Stck"], ["flint", "Flt"], ["fiber", "Fib"], ["pitch", "Ptch"], ["timber", "Tmb"], ["rope", "Rop"], ["iron", "Ingot"]]:
		var n: int = int(rec.get(pair[0], 0))
		if n > 0:
			out.append("%d %s" % [n, pair[1]])
	if rec.has("extra_in") and rec["extra_in"] is Dictionary:
		var ex_in: Dictionary = rec["extra_in"]
		for ek: Variant in ex_in:
			var en: int = int(ex_in[ek])
			if en > 0:
				out.append("%d %s" % [en, str(ek).replace("_", " ").capitalize()])
	return ", ".join(out)


func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_ESCAPE, KEY_TAB, KEY_C]:
		get_viewport().set_input_as_handled()
		close()


func _build_ui() -> void:
	_panel.theme = Art.theme()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.58)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(shade)

	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = BACK
	style.border_color = GOLD * Color(1, 1, 1, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	box.add_theme_stylebox_override("panel", style)
	box.custom_minimum_size = Vector2(760, 500)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.add_child(box)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	box.add_child(col)

	_title_lbl = _label("CRAFTING & WORKSHOP", 22, GOLD)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title_lbl)

	_stock_lbl = _label("", 13, TEXT)
	_stock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_stock_lbl)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	col.add_child(tabs)
	for i in 3:
		var tb := Button.new()
		tb.text = ["Tools & Torches", "Components & Stations", "Machine Kits & Sketchbook"][i]
		tb.custom_minimum_size = Vector2(210, 32)
		var ti: int = i
		tb.pressed.connect(func() -> void: _select_tab(ti))
		tabs.add_child(tb)
		_tab_buttons.append(tb)

	var cat: Dictionary = GoblinFactory.catalog()
	var craft_list: Array = cat.get("craft_recipes", [])

	# Page 0: Tools & Torches
	var p0_scroll := ScrollContainer.new()
	p0_scroll.custom_minimum_size = Vector2(710, 320)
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
	p1_scroll.custom_minimum_size = Vector2(710, 320)
	var p1 := VBoxContainer.new()
	p1.add_theme_constant_override("separation", 6)
	p1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1_scroll.add_child(p1)
	p1.add_child(_label("Craftable Components", 15, GOLD))
	for item: Variant in craft_list:
		var rec: Dictionary = item
		if str(rec.get("category", "tools")) == "components":
			p1.add_child(_make_craft_row(rec))
	p1.add_child(_label("Placeable Stations (enters Build Mode)", 15, GOLD))
	for st_info: Dictionary in STATIONS:
		p1.add_child(_make_station_row(st_info))
	col.add_child(p1_scroll)
	_pages.append(p1_scroll)

	# Page 2: Machine Kits & Sketchbook
	var p2_scroll := ScrollContainer.new()
	p2_scroll.custom_minimum_size = Vector2(710, 320)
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
		info.add_child(_label(str(kit.title), 15, TEXT))
		info.add_child(_label(str(kit.parts), 12, SOFT))
		row.add_child(info)
		var status_lbl := _label("", 13, GOLD)
		status_lbl.custom_minimum_size.x = 150
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(status_lbl)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(120, 30)
		var kid: int = int(kit.id)
		btn.pressed.connect(func() -> void: _on_unlock_pressed(kid))
		row.add_child(btn)
		p2.add_child(row_box)
		_kit_rows.append({"kit": kit, "btn": btn, "status": status_lbl})
	p2.add_child(_label("Foreman's Quota & Charter", 15, GOLD))
	_quota_lbl = _label("", 13, GOLD)
	_quota_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p2.add_child(_quota_lbl)
	p2.add_child(_label("Tinker's Field Sketchbook", 15, GOLD))
	for note: String in SKETCHBOOK:
		p2.add_child(_label("• " + note, 13, SOFT))
	p2.add_child(_label("Crew #3 Mishap Logs", 15, GOLD))
	_logs_lbl = _label("", 12, SOFT)
	_logs_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p2.add_child(_logs_lbl)
	col.add_child(p2_scroll)
	_pages.append(p2_scroll)

	_msg_lbl = _label("", 14, GOLD)
	_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_msg_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close (C / Esc)"
	close_btn.custom_minimum_size.y = 34
	close_btn.pressed.connect(close)
	col.add_child(close_btn)


func _row_container() -> PanelContainer:
	var row_box := PanelContainer.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(0.14, 0.11, 0.08, 0.9)
	rs.border_color = Color(0.45, 0.35, 0.22, 0.65)
	rs.set_border_width_all(1)
	rs.set_corner_radius_all(6)
	rs.set_content_margin_all(8)
	row_box.add_theme_stylebox_override("panel", rs)
	return row_box


func _make_craft_row(rec: Dictionary) -> PanelContainer:
	var row_box := _row_container()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row_box.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_label(str(rec.title), 15, TEXT))
	info.add_child(_label("Station: %s" % str(rec.station).capitalize(), 12, SOFT))
	row.add_child(info)
	var status_lbl := _label("", 13, GOLD)
	status_lbl.custom_minimum_size.x = 185
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(status_lbl)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(115, 30)
	var rid: String = str(rec.id)
	btn.pressed.connect(func() -> void: _on_craft_pressed(rid))
	row.add_child(btn)
	_craft_rows.append({"rec": rec, "btn": btn, "status": status_lbl})
	return row_box


func _make_station_row(st_info: Dictionary) -> PanelContainer:
	var row_box := _row_container()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row_box.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_label(str(st_info.title), 15, TEXT))
	info.add_child(_label(str(st_info.desc), 12, SOFT))
	row.add_child(info)
	var status_lbl := _label("", 13, GOLD)
	status_lbl.custom_minimum_size.x = 185
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(status_lbl)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(115, 30)
	var sk: String = str(st_info.k)
	btn.pressed.connect(func() -> void:
		if on_pick_station.is_valid():
			on_pick_station.call(sk)
		close())
	row.add_child(btn)
	_station_rows.append({"k": sk, "btn": btn, "status": status_lbl})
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
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
