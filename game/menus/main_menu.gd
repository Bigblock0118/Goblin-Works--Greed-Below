extends CanvasLayer
## The main menu: a sign and planks hung from chains at the left, with the live quarry beside them.

signal continue_pressed
signal new_game_pressed
signal skip_tutorial_pressed
signal sandbox_pressed
signal creatures_pressed
signal load_slot_pressed(path: String)
signal save_slot_pressed(path: String)
signal host_pressed
signal join_pressed(address: String)

const SAVES_DIR := "user://saves"

var settings_manager: Node
var campaign_path := "user://goblinworks.json"
var saves_dir := SAVES_DIR
var has_active_game := false

var _root := Control.new()
var _hung := Control.new()  # The chains the planks hang from.
var _card: PanelContainer
var _main_col := VBoxContainer.new()
var _saves_panel := VBoxContainer.new()
var _coop_panel := VBoxContainer.new()
var _options_panel := VBoxContainer.new()
var _continue_btn := Button.new()
var _slot_list := VBoxContainer.new()
var _slot_msg: Label
var _question: Control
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
	_continue_btn.visible = FileAccess.file_exists(campaign_path) or FileAccess.file_exists(campaign_path + ".bak")
	_dismiss()
	_coop_msg.text = ""
	_show_panel(_main_col)
	_root.show()


func close() -> void:
	_dismiss()
	_root.hide()


## Says how saving or loading a slot went.
func report(text: String) -> void:
	_slot_msg.text = text


## Puts a question over the menu. Each choice is [label], [label, what it does] or
## [label, what it does, whether it can be pressed].
func ask(title: String, text: String, choices: Array) -> void:
	_dismiss()
	_question = Control.new()
	_question.set_anchors_preset(Control.PRESET_FULL_RECT)
	_question.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_question)
	_question.add_child(UiKit.shade(0.6))
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 460
	col.add_theme_constant_override("separation", 12)
	col.add_child(UiKit.heading(title, 26))
	var words := UiKit.label(text)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(words)
	for choice: Array in choices:
		var button := UiKit.button(choice[0])
		button.disabled = choice.size() > 2 and not choice[2]
		button.pressed.connect(func() -> void:
			_dismiss()
			if choice.size() > 1:
				(choice[1] as Callable).call())
		col.add_child(button)
	var card := UiKit.boxed(col, "board")
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_question.add_child(card)


func _dismiss() -> void:
	if _question != null:
		_question.queue_free()
		_question = null


## A new campaign saves over the old one, so say so first.
func _ask_if_saved(start: Callable) -> void:
	if not FileAccess.file_exists(campaign_path):
		start.call()
		return
	ask("New Campaign", "You have a saved campaign. Once you save the new one, the old one is only its backup, and the save after that replaces it. Copy it to a save slot to keep it.", [
		["Start New Campaign", start],
		["Start at the quarry, without the tutorial", skip_tutorial_pressed.emit],
		["Cancel"]])


func set_coop_status(text: String) -> void:
	_coop_msg.text = text


func _show_panel(target: Control) -> void:
	_slot_msg.text = ""
	for p: Control in [_main_col, _saves_panel, _coop_panel, _options_panel]:
		p.visible = (p == target)
	_card.visible = target != _main_col
	_hung.visible = target == _main_col
	if target == _saves_panel:
		_refresh_slots()
	elif target == _options_panel:
		_sync_settings()


func _build_ui() -> void:
	_root.theme = UiKit.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# Dark behind the sign, clear over the quarry.
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.34, 0.72])
	fade.gradient.colors = PackedColorArray([Color(0.035, 0.025, 0.02, 0.78), Color(0.035, 0.025, 0.02, 0.5), Color(0.035, 0.025, 0.02, 0.0)])
	var shade := TextureRect.new()
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)

	_hung.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_hung.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hung)
	for x: float in [150.0, 388.0]:
		var chain := TextureRect.new()
		chain.texture = UiKit.picture("chain")
		chain.stretch_mode = TextureRect.STRETCH_TILE
		chain.scale = Vector2(0.5, 0.5)
		chain.position = Vector2(x, 150)
		chain.size = Vector2(24, 980)
		chain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hung.add_child(chain)

	var outer := VBoxContainer.new()
	outer.position = Vector2(44, 0)
	outer.custom_minimum_size.x = 460
	outer.add_theme_constant_override("separation", 6)
	_root.add_child(outer)
	outer.add_child(UiKit.image(UiKit.picture("logo"), Vector2(460, 198)))

	# Main buttons.
	_main_col.add_theme_constant_override("separation", 10)
	_main_col.custom_minimum_size.x = 330
	_main_col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	outer.add_child(_main_col)
	_continue_btn = UiKit.button("Continue")
	_continue_btn.pressed.connect(func() -> void: continue_pressed.emit())
	_main_col.add_child(_continue_btn)
	var new_btn := UiKit.button("New Campaign")
	new_btn.pressed.connect(_ask_if_saved.bind(new_game_pressed.emit))
	_main_col.add_child(new_btn)
	var sandbox_btn := UiKit.button("Free-Build Sandbox")
	sandbox_btn.pressed.connect(func() -> void: sandbox_pressed.emit())
	_main_col.add_child(sandbox_btn)
	var creatures_btn := UiKit.button("Creature Test Burrow")
	creatures_btn.pressed.connect(func() -> void: creatures_pressed.emit())
	_main_col.add_child(creatures_btn)
	var saves_btn := UiKit.button("Saves")
	saves_btn.pressed.connect(func() -> void: _show_panel(_saves_panel))
	_main_col.add_child(saves_btn)
	var coop_btn := UiKit.button("Co-op")
	coop_btn.pressed.connect(func() -> void: _show_panel(_coop_panel))
	_main_col.add_child(coop_btn)
	var opt_btn := UiKit.button("Options")
	opt_btn.pressed.connect(func() -> void: _show_panel(_options_panel))
	_main_col.add_child(opt_btn)
	var quit_btn := UiKit.button("Quit to Desktop")
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	_main_col.add_child(quit_btn)

	var inner := VBoxContainer.new()
	_card = UiKit.boxed(inner, "board")
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	outer.add_child(_card)

	# Saves sub-panel.
	_saves_panel.add_theme_constant_override("separation", 10)
	inner.add_child(_saves_panel)
	_saves_panel.add_child(UiKit.heading("Save Slots"))
	_slot_list.add_theme_constant_override("separation", 8)
	_saves_panel.add_child(_slot_list)
	_slot_msg = UiKit.label("", 14, UiKit.GOLD)
	_slot_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_saves_panel.add_child(_slot_msg)
	var s_back := UiKit.button("Back")
	s_back.pressed.connect(func() -> void: _show_panel(_main_col))
	_saves_panel.add_child(s_back)

	# Co-op sub-panel.
	_coop_panel.add_theme_constant_override("separation", 10)
	inner.add_child(_coop_panel)
	_coop_panel.add_child(UiKit.heading("Co-op"))
	var host_btn := UiKit.button("Host Game (Port 24567)")
	host_btn.pressed.connect(_ask_if_saved.bind(host_pressed.emit))
	_coop_panel.add_child(host_btn)
	_coop_panel.add_child(UiKit.label("Join Address", 14, UiKit.SOFT))
	_join_edit.text = "127.0.0.1"
	_join_edit.placeholder_text = "Host IP address"
	_coop_panel.add_child(_join_edit)
	var join_btn := UiKit.button("Join Game")
	join_btn.pressed.connect(func() -> void: join_pressed.emit(_join_edit.text.strip_edges()))
	_coop_panel.add_child(join_btn)
	_coop_msg = UiKit.label("", 14, UiKit.GOLD)
	_coop_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coop_panel.add_child(_coop_msg)
	var c_back := UiKit.button("Back")
	c_back.pressed.connect(func() -> void: _show_panel(_main_col))
	_coop_panel.add_child(c_back)

	# Options sub-panel.
	_options_panel.add_theme_constant_override("separation", 10)
	inner.add_child(_options_panel)
	_options_panel.add_child(UiKit.heading("Options"))
	_options_panel.add_child(UiKit.slider_row("Master Volume", _vol_slider, _vol_val, 0.0, 1.0, 0.05))
	_vol_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "volume", v))
	_options_panel.add_child(UiKit.slider_row("Mouse Sensitivity", _sens_slider, _sens_val, 0.2, 3.0, 0.1))
	_sens_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("input", "mouse_sensitivity", v))
	_options_panel.add_child(UiKit.slider_row("Field of View (Up and Down)", _fov_slider, _fov_val, 50.0, 110.0, 1.0))
	_fov_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("input", "view", v))
	_qual_btn = UiKit.button("Graphics Quality: High")
	_qual_btn.pressed.connect(func() -> void:
		if settings_manager == null:
			return
		var q: Array[String] = ["low", "medium", "high"]
		var idx: int = q.find(str(settings_manager.settings.video.quality))
		settings_manager.update_setting("video", "quality", q[(idx + 1) % q.size()]))
	_options_panel.add_child(_qual_btn)
	var o_back := UiKit.button("Back")
	o_back.pressed.connect(func() -> void: _show_panel(_main_col))
	_options_panel.add_child(o_back)


func _refresh_slots() -> void:
	for ch in _slot_list.get_children():
		ch.queue_free()
	for i in range(1, 6):
		var path := "%s/slot_%d.json" % [saves_dir, i]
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
		var info := UiKit.label("Slot %d — %s" % [i, summary], 14, UiKit.TEXT if exists else UiKit.SOFT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		if exists:
			var lbtn := UiKit.button("Load", 14, 30)
			lbtn.pressed.connect(func() -> void: load_slot_pressed.emit(path))
			row.add_child(lbtn)
		if has_active_game:
			var sbtn := UiKit.button("Save", 14, 30)
			var save := func() -> void:
				save_slot_pressed.emit(path)
				_refresh_slots()
			sbtn.pressed.connect(func() -> void:
				if not FileAccess.file_exists(path):
					save.call()
					return
				ask("Overwrite Slot %d?" % i, "The game saved there will be replaced.", [["Overwrite", save], ["Cancel"]]))
			row.add_child(sbtn)
		if exists:
			var dbtn := UiKit.button("Del", 14, 30)
			var delete := func() -> void:
				report("Deleted." if DirAccess.remove_absolute(path) == OK else "Could not delete that slot.")
				_refresh_slots()
			dbtn.pressed.connect(func() -> void:
				ask("Delete Slot %d?" % i, "This cannot be undone.", [["Delete", delete], ["Cancel"]]))
			row.add_child(dbtn)
		_slot_list.add_child(UiKit.boxed(row, "row"))


func _sync_settings() -> void:
	if settings_manager == null:
		return
	var s: Dictionary = settings_manager.settings
	_vol_slider.set_value_no_signal(float(s.audio.volume))
	_vol_val.text = "%d%%" % roundi(float(s.audio.volume) * 100.0)
	_sens_slider.set_value_no_signal(float(s.input.mouse_sensitivity))
	_sens_val.text = "%.1fx" % float(s.input.mouse_sensitivity)
	_fov_slider.set_value_no_signal(float(s.input.view))
	_fov_val.text = "%d°" % roundi(float(s.input.view))
	_qual_btn.text = "Graphics Quality: " + str(s.video.quality).capitalize()
