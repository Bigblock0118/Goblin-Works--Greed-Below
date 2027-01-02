extends CanvasLayer
## In-game pause menu and settings screen (Esc).

signal resumed
signal save_requested
signal load_requested
signal main_menu_requested

const TEXT := Color(0.95, 0.91, 0.82)
const SOFT := Color(0.76, 0.7, 0.6)
const GOLD := Color(1.0, 0.77, 0.32)
const BACK := Color(0.08, 0.06, 0.045, 0.92)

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
var _quality_button := Button.new()
var _comfort_button := Button.new()
var _dev_button := Button.new()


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
	_panel.theme = Art.theme()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(shade)

	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = BACK
	style.border_color = GOLD * Color(1, 1, 1, 0.45)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(24)
	box.add_theme_stylebox_override("panel", style)
	box.custom_minimum_size = Vector2(440, 0)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.add_child(box)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	box.add_child(col)

	var title := _label("Paused", 26, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	col.add_child(_slider_row("Master Volume", _volume_slider, _volume_val, 0.0, 1.0, 0.05))
	_volume_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "volume", v))

	col.add_child(_slider_row("Effects Volume", _effects_slider, _effects_val, 0.0, 1.0, 0.05))
	_effects_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "effects_volume", v))

	col.add_child(_slider_row("Machines Volume", _machines_slider, _machines_val, 0.0, 1.0, 0.05))
	_machines_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "machines_volume", v))

	col.add_child(_slider_row("Voices Volume", _voices_slider, _voices_val, 0.0, 1.0, 0.05))
	_voices_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "voices_volume", v))

	col.add_child(_slider_row("Music Volume", _music_slider, _music_val, 0.0, 1.0, 0.05))
	_music_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("audio", "music_volume", v))

	col.add_child(_slider_row("Mouse Sensitivity", _mouse_slider, _mouse_val, 0.2, 3.0, 0.1))
	_mouse_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("input", "mouse_sensitivity", v))

	col.add_child(_slider_row("Field of View", _fov_slider, _fov_val, 60.0, 110.0, 1.0))
	_fov_slider.value_changed.connect(func(v: float) -> void:
		if settings_manager: settings_manager.update_setting("input", "fov", v))

	_quality_button.custom_minimum_size.y = 34
	_quality_button.pressed.connect(_on_quality_pressed)
	col.add_child(_quality_button)

	_comfort_button.custom_minimum_size.y = 34
	_comfort_button.pressed.connect(_on_comfort_pressed)
	col.add_child(_comfort_button)

	_dev_button.custom_minimum_size.y = 34
	_dev_button.pressed.connect(_on_dev_pressed)
	col.add_child(_dev_button)

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	col.add_child(save_row)
	var save_btn := _button("Save (F5)")
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(func() -> void: save_requested.emit())
	var load_btn := _button("Load (F9)")
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_btn.pressed.connect(func() -> void: load_requested.emit())
	save_row.add_child(save_btn)
	save_row.add_child(load_btn)

	var resume_btn := _button("Resume (Esc)")
	resume_btn.pressed.connect(_on_resume_pressed)
	col.add_child(resume_btn)

	var menu_btn := _button("Main Menu")
	menu_btn.pressed.connect(func() -> void:
		set_open(false)
		main_menu_requested.emit())
	col.add_child(menu_btn)

	var quit_btn := _button("Quit to Desktop")
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	col.add_child(quit_btn)


func _slider_row(name_text: String, slider: HSlider, val_label: Label, lo: float, hi: float, step: float) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	var lbl := _label(name_text, 16, TEXT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_label.add_theme_font_size_override("font_size", 16)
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
	b.custom_minimum_size.y = 38
	return b


func _sync_ui() -> void:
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
	_fov_slider.set_value_no_signal(s.input.fov)
	_fov_val.text = "%d°" % roundi(s.input.fov)
	_quality_button.text = "Graphics Quality: " + str(s.video.quality).capitalize()
	_comfort_button.text = "Lift Camera Stabilization: " + ("On" if bool(s.input.get("lift_comfort", true)) else "Off")
	_dev_button.text = "Dev/Sandbox Shortcuts (F1-F6): " + ("On" if bool(s.input.get("dev_shortcuts", true)) else "Off")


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
