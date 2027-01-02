extends CanvasLayer
## In-game pause menu and settings screen (Esc).

signal resumed
signal save_requested
signal load_requested
signal main_menu_requested

var settings_manager: Node

var _panel := Control.new()
var _volume_slider := HSlider.new()
var _volume_val := Label.new()
var _effects_slider := HSlider.new()
var _effects_val := Label.new()
var _machines_slider := HSlider.new()
var _machines_val := Label.new()
var _voices_slider := HSlider.new()
var _voices_val := Label.new()
var _music_slider := HSlider.new()
var _music_val := Label.new()
var _mouse_slider := HSlider.new()
var _mouse_val := Label.new()
var _fov_slider := HSlider.new()
var _fov_val := Label.new()
var _size_slider := HSlider.new()
var _size_val := Label.new()
var _quality_button := UiKit.button("", 15, 34)
var _comfort_button := UiKit.button("", 15, 34)
var creatures: Node  # creatures.gd, for how they treat goblins in this game.
var _creatures_button := UiKit.button("", 15, 34)
var _creatures_note := UiKit.label("", 14)
var _dev_button := UiKit.button("", 15, 34)


func _ready() -> void:
	layer = 10
	_build_ui()
	_panel.hide()
	if settings_manager == null:
		settings_manager = get_tree().get_first_node_in_group("settings_manager")
	if settings_manager != null:
		_sync_ui()
		settings_manager.settings_changed.connect(_sync_ui)


func is_open() -> bool:
	return _panel.visible


func set_open(opened: bool) -> void:
	_panel.visible = opened
	if opened:
		_sync_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_on_resume_pressed()


func _build_ui() -> void:
	_panel.theme = UiKit.theme()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_panel.add_child(UiKit.shade(0.5))

	# What to do on the left, settings on the right. One column was taller than the screen.
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	var box := UiKit.boxed(columns, "board")
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.add_child(box)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 270
	actions.add_theme_constant_override("separation", 10)
	columns.add_child(actions)
	var title := UiKit.heading("Paused", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actions.add_child(title)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 430
	col.add_theme_constant_override("separation", 6)
	columns.add_child(col)
	col.add_child(UiKit.heading("Settings", 26))

	col.add_child(UiKit.slider_row("Master Volume", _volume_slider, _volume_val, 0.0, 1.0, 0.05))
	_volume_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "volume", v))

	col.add_child(UiKit.slider_row("Effects Volume", _effects_slider, _effects_val, 0.0, 1.0, 0.05))
	_effects_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "effects_volume", v))

	col.add_child(UiKit.slider_row("Machines Volume", _machines_slider, _machines_val, 0.0, 1.0, 0.05))
	_machines_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "machines_volume", v))

	col.add_child(UiKit.slider_row("Voices Volume", _voices_slider, _voices_val, 0.0, 1.0, 0.05))
	_voices_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "voices_volume", v))

	col.add_child(UiKit.slider_row("Music Volume", _music_slider, _music_val, 0.0, 1.0, 0.05))
	_music_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "music_volume", v))

	col.add_child(UiKit.slider_row("Mouse Sensitivity", _mouse_slider, _mouse_val, 0.2, 3.0, 0.1))
	_mouse_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("input", "mouse_sensitivity", v))

	col.add_child(UiKit.slider_row("Field of View (Up and Down)", _fov_slider, _fov_val, 50.0, 110.0, 1.0))
	_fov_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("input", "view", v))

	col.add_child(UiKit.slider_row("HUD Size", _size_slider, _size_val, 0.7, 1.25, 0.05))
	_size_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("video", "hud_size", v))

	_quality_button.pressed.connect(_on_quality_pressed)
	col.add_child(_quality_button)

	_comfort_button.pressed.connect(_on_comfort_pressed)
	col.add_child(_comfort_button)

	# Unlike the rest this belongs to the game being played, and is saved with it.
	_creatures_button.pressed.connect(func() -> void:
		creatures.next_manner()
		_sync_creatures())
	col.add_child(_creatures_button)
	_creatures_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_creatures_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_creatures_note)

	_dev_button.pressed.connect(_on_dev_pressed)
	_dev_button.visible = OS.is_debug_build()  # The released game has nothing to switch.
	col.add_child(_dev_button)

	var resume_btn := UiKit.button("Resume (Esc)")
	resume_btn.pressed.connect(_on_resume_pressed)
	actions.add_child(resume_btn)

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	actions.add_child(save_row)
	var save_btn := UiKit.button("Save (F5)")
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(func() -> void: save_requested.emit())
	var load_btn := UiKit.button("Load (F9)")
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_btn.pressed.connect(func() -> void: load_requested.emit())
	save_row.add_child(save_btn)
	save_row.add_child(load_btn)

	var menu_btn := UiKit.button("Main Menu")
	menu_btn.pressed.connect(func() -> void:
		set_open(false)
		main_menu_requested.emit())
	actions.add_child(menu_btn)

	var quit_btn := UiKit.button("Quit to Desktop")
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	actions.add_child(quit_btn)


func _sync_creatures() -> void:
	_creatures_button.visible = creatures != null
	_creatures_note.visible = creatures != null
	if creatures == null:
		return
	var said: Array = creatures.manner_words()
	_creatures_button.text = "Creatures: " + said[0]
	_creatures_button.disabled = not creatures.may_change_manner()
	_creatures_note.text = said[1] if not _creatures_button.disabled else said[1] + " The host chooses."


func _sync_ui() -> void:
	_sync_creatures()
	if settings_manager == null:
		return
	var s: Dictionary = settings_manager.settings
	_volume_slider.set_value_no_signal(s.audio.volume)
	_volume_val.text = "%d%%" % roundi(s.audio.volume * 100.0)
	_effects_slider.set_value_no_signal(float(s.audio.get("effects_volume", 0.9)))
	_effects_val.text = "%d%%" % roundi(float(s.audio.get("effects_volume", 0.9)) * 100.0)
	_machines_slider.set_value_no_signal(float(s.audio.get("machines_volume", 0.85)))
	_machines_val.text = "%d%%" % roundi(float(s.audio.get("machines_volume", 0.85)) * 100.0)
	_voices_slider.set_value_no_signal(float(s.audio.get("voices_volume", 0.95)))
	_voices_val.text = "%d%%" % roundi(float(s.audio.get("voices_volume", 0.95)) * 100.0)
	_music_slider.set_value_no_signal(float(s.audio.get("music_volume", 0.5)))
	_music_val.text = "%d%%" % roundi(float(s.audio.get("music_volume", 0.5)) * 100.0)
	_mouse_slider.set_value_no_signal(s.input.mouse_sensitivity)
	_mouse_val.text = "%.1fx" % s.input.mouse_sensitivity
	_fov_slider.set_value_no_signal(s.input.view)
	_fov_val.text = "%d°" % roundi(s.input.view)
	_size_slider.set_value_no_signal(float(s.video.hud_size))
	_size_val.text = "%d%%" % roundi(float(s.video.hud_size) * 100.0)
	_quality_button.text = "Graphics Quality: " + str(s.video.quality).capitalize()
	_comfort_button.text = "Lift Camera Stabilization: " + ("On" if bool(s.input.get("lift_comfort", true)) else "Off")
	_dev_button.text = "Developer Shortcuts (F1-F6): " + ("On" if bool(s.input.get("dev_shortcuts", true)) else "Off")


func _on_comfort_pressed() -> void:
	if settings_manager == null:
		return
	var cur: bool = bool(settings_manager.settings.input.get("lift_comfort", true))
	settings_manager.update_setting("input", "lift_comfort", not cur)


func _on_dev_pressed() -> void:
	if settings_manager == null:
		return
	var cur: bool = bool(settings_manager.settings.input.get("dev_shortcuts", true))
	settings_manager.update_setting("input", "dev_shortcuts", not cur)


func _on_quality_pressed() -> void:
	if settings_manager == null:
		return
	var qualities := ["low", "medium", "high"]
	var idx := qualities.find(settings_manager.settings.video.quality)
	settings_manager.update_setting("video", "quality", qualities[(idx + 1) % qualities.size()])


func _on_resume_pressed() -> void:
	set_open(false)
	resumed.emit()
