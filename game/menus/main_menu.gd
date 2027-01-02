extends CanvasLayer
## Weathered timber & brass Main Menu framed over the live Quarry valley camera.

signal continue_pressed
signal new_game_pressed
signal sandbox_pressed
signal creatures_pressed
signal load_slot_pressed(path: String)
signal save_slot_pressed(path: String)
signal host_pressed
signal join_pressed(address: String)

const SAVES_DIR := "user://saves"
const TEXT := Color(0.95, 0.91, 0.82)
const SOFT := Color(0.76, 0.7, 0.6)
const GOLD := Color(1.0, 0.77, 0.32)
const BACK := Color(0.08, 0.06, 0.045, 0.88)

var settings_manager: Node
var has_active_game := false

var _root := Control.new()
var _main_col := VBoxContainer.new()
var _saves_panel := VBoxContainer.new()
var _coop_panel := VBoxContainer.new()
var _options_panel := VBoxContainer.new()
var _continue_btn := Button.new()
var _slot_list := VBoxContainer.new()
var _join_edit := LineEdit.new()
var _coop_msg := Label.new()
var _vol_slider := HSlider.new()
var _vol_val := Label.new()
var _sens_slider := HSlider.new()
var _sens_val := Label.new()
var _fov_slider := HSlider.new()
var _fov_val := Label.new()
var _qual_btn := Button.new()


func _ready() -> void:
	layer = 12
	DirAccess.make_dir_recursive_absolute(SAVES_DIR)
	_build_ui()
	_root.hide()
	if settings_manager == null:
		settings_manager = get_tree().get_first_node_in_group("settings_manager")
	if settings_manager != null:
		_sync_settings()
		settings_manager.settings_changed.connect(_sync_settings)


func is_open() -> bool:
	return _root.visible


func open(active_game := false) -> void:
	has_active_game = active_game
	_continue_btn.visible = FileAccess.file_exists("user://goblinworks.json")
	_coop_msg.text = ""
	_show_panel(_main_col)
	_root.show()


func close() -> void:
	_root.hide()


func set_coop_status(text: String) -> void:
	_coop_msg.text = text


func _show_panel(target: Control) -> void:
	for p: Control in [_main_col, _saves_panel, _coop_panel, _options_panel]:
		p.visible = (p == target)
	if target == _saves_panel:
		_refresh_slots()
	elif target == _options_panel:
		_sync_settings()


func _build_ui() -> void:
	_root.theme = Art.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.025, 0.02, 0.36)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)

	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = BACK
	style.border_color = GOLD * Color(1, 1, 1, 0.65)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(28)
	card.add_theme_stylebox_override("panel", style)
	card.custom_minimum_size = Vector2(460, 0)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	card.add_child(outer)

	var title := _label("GOBLIN WORKS", 32, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)
	var sub := _label("GREED BELOW", 16, SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(sub)

	# Main buttons.
	_main_col.add_theme_constant_override("separation", 10)
	outer.add_child(_main_col)
	_continue_btn = _button("Continue")
	_continue_btn.pressed.connect(func() -> void: continue_pressed.emit())
	_main_col.add_child(_continue_btn)
	var new_btn := _button("New Campaign")
	new_btn.pressed.connect(func() -> void: new_game_pressed.emit())
	_main_col.add_child(new_btn)
	var sandbox_btn := _button("Free-Build Sandbox")
	sandbox_btn.pressed.connect(func() -> void: sandbox_pressed.emit())
	_main_col.add_child(sandbox_btn)
	var creatures_btn := _button("Creature Test Burrow")
	creatures_btn.pressed.connect(func() -> void: creatures_pressed.emit())
	_main_col.add_child(creatures_btn)
	var saves_btn := _button("Saves")
	saves_btn.pressed.connect(func() -> void: _show_panel(_saves_panel))
	_main_col.add_child(saves_btn)
	var coop_btn := _button("Co-op")
	coop_btn.pressed.connect(func() -> void: _show_panel(_coop_panel))
	_main_col.add_child(coop_btn)
	var opt_btn := _button("Options")
	opt_btn.pressed.connect(func() -> void: _show_panel(_options_panel))
	_main_col.add_child(opt_btn)
	var quit_btn := _button("Quit to Desktop")
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	_main_col.add_child(quit_btn)

	# Saves sub-panel.
	_saves_panel.add_theme_constant_override("separation", 10)
	outer.add_child(_saves_panel)
	_saves_panel.add_child(_label("Save Slots", 20, GOLD))
	_slot_list.add_theme_constant_override("separation", 8)
	_saves_panel.add_child(_slot_list)
	var s_back := _button("Back")
	s_back.pressed.connect(func() -> void: _show_panel(_main_col))
	_saves_panel.add_child(s_back)

	# Co-op sub-panel.
	_coop_panel.add_theme_constant_override("separation", 10)
	outer.add_child(_coop_panel)
	_coop_panel.add_child(_label("Co-op (Port 24567)", 20, GOLD))
	var host_btn := _button("Host Game (Port 24567)")
	host_btn.pressed.connect(func() -> void: host_pressed.emit())
	_coop_panel.add_child(host_btn)
	_coop_panel.add_child(_label("Join Address", 14, SOFT))
	_join_edit.text = "127.0.0.1"
	_join_edit.placeholder_text = "Host IP address"
	_coop_panel.add_child(_join_edit)
	var join_btn := _button("Join Game")
	join_btn.pressed.connect(func() -> void: join_pressed.emit(_join_edit.text.strip_edges()))
	_coop_panel.add_child(join_btn)
	_coop_msg = _label("", 14, GOLD)
	_coop_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coop_panel.add_child(_coop_msg)
	var c_back := _button("Back")
	c_back.pressed.connect(func() -> void: _show_panel(_main_col))
	_coop_panel.add_child(c_back)

	# Options sub-panel.
	_options_panel.add_theme_constant_override("separation", 10)
	outer.add_child(_options_panel)
	_options_panel.add_child(_label("Options", 20, GOLD))
	_options_panel.add_child(_slider_row("Master Volume", _vol_slider, _vol_val, 0.0, 1.0, 0.05))
	_vol_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "volume", v))
	_options_panel.add_child(_slider_row("Mouse Sensitivity", _sens_slider, _sens_val, 0.2, 3.0, 0.1))
	_sens_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("input", "mouse_sensitivity", v))
	_options_panel.add_child(_slider_row("Field of View", _fov_slider, _fov_val, 60.0, 110.0, 1.0))
	_fov_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("input", "fov", v))
	_qual_btn = _button("Graphics Quality: High")
	_qual_btn.pressed.connect(func() -> void:
		if settings_manager == null:
			return
		var q: Array[String] = ["low", "medium", "high"]
		var idx: int = q.find(str(settings_manager.settings.video.quality))
		settings_manager.update_setting("video", "quality", q[(idx + 1) % q.size()]))
	_options_panel.add_child(_qual_btn)
	var o_back := _button("Back")
	o_back.pressed.connect(func() -> void: _show_panel(_main_col))
	_options_panel.add_child(o_back)


func _refresh_slots() -> void:
	for ch in _slot_list.get_children():
		ch.queue_free()
	for i in range(1, 6):
		var path := "%s/slot_%d.json" % [SAVES_DIR, i]
		var exists: bool = FileAccess.file_exists(path)
		var summary := "Empty"
		if exists:
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				var d: Dictionary = parsed
				var mode_lbl: String = "Campaign" if bool(d.get("gated", false)) else "Free-Build"
				var ingots: int = int(d.get("iron", 0))
				var parts_n: int = (d.get("parts", {}) as Dictionary).size()
				summary = "%s • %d ingots • %d parts" % [mode_lbl, ingots, parts_n]
			else:
				summary = "Saved"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var info := _label("Slot %d — %s" % [i, summary], 14, TEXT if exists else SOFT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		if exists:
			var lbtn := Button.new()
			lbtn.text = "Load"
			lbtn.pressed.connect(func() -> void: load_slot_pressed.emit(path))
			row.add_child(lbtn)
		if has_active_game:
			var sbtn := Button.new()
			sbtn.text = "Save"
			sbtn.pressed.connect(func() -> void:
				save_slot_pressed.emit(path)
				_refresh_slots())
			row.add_child(sbtn)
		if exists:
			var dbtn := Button.new()
			dbtn.text = "Del"
			dbtn.pressed.connect(func() -> void:
				DirAccess.remove_absolute(path)
				_refresh_slots())
			row.add_child(dbtn)
		_slot_list.add_child(row)


func _sync_settings() -> void:
	if settings_manager == null:
		return
	var s: Dictionary = settings_manager.settings
	_vol_slider.set_value_no_signal(float(s.audio.volume))
	_vol_val.text = "%d%%" % roundi(float(s.audio.volume) * 100.0)
	_sens_slider.set_value_no_signal(float(s.input.mouse_sensitivity))
	_sens_val.text = "%.1fx" % float(s.input.mouse_sensitivity)
	_fov_slider.set_value_no_signal(float(s.input.fov))
	_fov_val.text = "%d°" % roundi(float(s.input.fov))
	_qual_btn.text = "Graphics Quality: " + str(s.video.quality).capitalize()


func _slider_row(name_text: String, slider: HSlider, val_label: Label, lo: float, hi: float, step: float) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	var top := HBoxContainer.new()
	var lbl := _label(name_text, 15, TEXT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_label.add_theme_font_size_override("font_size", 15)
	val_label.add_theme_color_override("font_color", SOFT)
	top.add_child(lbl)
	top.add_child(val_label)
	wrap.add_child(top)
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	wrap.add_child(slider)
	return wrap


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 40
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.20, 0.15, 0.10, 0.94)
	s.border_color = Color(0.55, 0.42, 0.24, 0.8)
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	b.add_theme_stylebox_override("normal", s)
	var h := s.duplicate() as StyleBoxFlat
	h.border_color = GOLD
	h.bg_color = Color(0.28, 0.21, 0.14, 0.96)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", TEXT)
	return b
