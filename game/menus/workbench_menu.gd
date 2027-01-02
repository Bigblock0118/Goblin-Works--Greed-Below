extends CanvasLayer
## Camp Workbench UI: reverse-engineer Act 1 machine kits using Timber + Iron Ingots.

signal closed

const TEXT := Color(0.95, 0.91, 0.82)
const SOFT := Color(0.76, 0.7, 0.6)
const GOLD := Color(1.0, 0.77, 0.32)
const GOOD := Color(0.45, 0.92, 0.52)
const BAD := Color(1.0, 0.52, 0.45)
const BACK := Color(0.08, 0.06, 0.045, 0.94)

const KITS := [
	{"id": 1, "title": "Water Power & Belt Kit", "parts": "Waterwheel, Pulley, Clutch, Powered Slat Belt", "timber": 6, "iron": 1},
	{"id": 2, "title": "Winch & Lift Kit", "parts": "Winch, Rope Pulley, Ram, Tipper Coupler", "timber": 8, "iron": 2},
	{"id": 3, "title": "Gears & Driveshafts Kit", "parts": "Gear, Bevel Gear, Driveshaft, Universal Joint", "timber": 8, "iron": 2},
	{"id": 4, "title": "Auto-Miner", "parts": "Automated Quarry Miner", "timber": 10, "iron": 3},
	{"id": 5, "title": "Mechanical Controls Kit", "parts": "Lever, Trip Plate, Governor, Linkage, Timer", "timber": 6, "iron": 2},
]

var world
var on_unlock: Callable

var _panel := Control.new()
var _stock_lbl := Label.new()
var _msg_lbl := Label.new()
var _rows: Array[Dictionary] = []


func _ready() -> void:
	layer = 9
	_build_ui()
	_panel.hide()


func is_open() -> bool:
	return _panel.visible


func open() -> void:
	_msg_lbl.text = ""
	refresh()
	_panel.show()


func close() -> void:
	_panel.hide()
	closed.emit()


func refresh() -> void:
	if world == null:
		return
	var timber: int = int(world.timber_left())
	var st: Dictionary = world.stock()
	var iron: int = int(st.get("iron", 0))
	_stock_lbl.text = "Available: %d Timber   •   %d Iron Ingots" % [timber, iron]
	for r: Dictionary in _rows:
		var kit: Dictionary = r.kit
		var kid: int = int(kit.id)
		var btn: Button = r.btn
		var status_lbl: Label = r.status
		if world.kit_unlocked(kid):
			status_lbl.text = "UNLOCKED"
			status_lbl.add_theme_color_override("font_color", GOOD)
			btn.disabled = true
			btn.text = "Built / Ready"
		else:
			var can_afford: bool = timber >= int(kit.timber) and iron >= int(kit.iron)
			status_lbl.text = "%d Timber + %d Ingot%s" % [int(kit.timber), int(kit.iron), "" if int(kit.iron) == 1 else "s"]
			status_lbl.add_theme_color_override("font_color", GOLD if can_afford else BAD)
			btn.disabled = not can_afford
			btn.text = "Reverse-Engineer"


func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_ESCAPE, KEY_TAB]:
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
	style.set_content_margin_all(22)
	box.add_theme_stylebox_override("panel", style)
	box.custom_minimum_size = Vector2(640, 0)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.add_child(box)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	box.add_child(col)

	var title := _label("CAMP WORKBENCH — ACT 1 BLUEPRINTS", 22, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	_stock_lbl = _label("", 15, TEXT)
	_stock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_stock_lbl)

	for kit: Dictionary in KITS:
		var row_box := PanelContainer.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0.14, 0.11, 0.08, 0.9)
		rs.border_color = Color(0.45, 0.35, 0.22, 0.65)
		rs.set_border_width_all(1)
		rs.set_corner_radius_all(6)
		rs.set_content_margin_all(10)
		row_box.add_theme_stylebox_override("panel", rs)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row_box.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(_label(str(kit.title), 16, TEXT))
		info.add_child(_label(str(kit.parts), 13, SOFT))
		row.add_child(info)

		var status_lbl := _label("", 14, GOLD)
		status_lbl.custom_minimum_size.x = 150
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(status_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(150, 34)
		var kid: int = int(kit.id)
		btn.pressed.connect(func() -> void: _on_unlock_pressed(kid))
		row.add_child(btn)

		col.add_child(row_box)
		_rows.append({"kit": kit, "btn": btn, "status": status_lbl})

	_msg_lbl = _label("", 14, GOLD)
	_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_msg_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close (Esc)"
	close_btn.custom_minimum_size.y = 36
	close_btn.pressed.connect(close)
	col.add_child(close_btn)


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
