extends CanvasLayer
## In-game pause menu (Esc): what to do on the left, the settings on the right.

signal resumed
signal save_requested
signal load_requested
signal main_menu_requested
signal debug_requested

const SettingsSheet := preload("res://menus/settings_sheet.gd")

var settings_manager: Node
var creatures: Node  # creatures.gd, for how they treat goblins in this game.

var _panel := Control.new()
var _settings := SettingsSheet.new()
var _creatures_button: Button
var _creatures_note := UiKit.label("", 14)


func _ready() -> void:
	layer = 10
	_build_ui()
	_panel.hide()
	if settings_manager == null:
		settings_manager = get_tree().get_first_node_in_group("settings_manager")
	_settings.use(settings_manager)


func is_open() -> bool:
	return _panel.visible


func set_open(opened: bool) -> void:
	_panel.visible = opened
	if opened:
		_settings.sync()
		_sync_creatures()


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
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 34)
	var box := UiKit.boxed(columns, "satchel")
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.add_child(box)

	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 260
	actions.add_theme_constant_override("separation", 8)
	columns.add_child(actions)
	var title := UiKit.heading("Paused", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actions.add_child(title)
	_action(actions, "Back to work (Esc)", _on_resume_pressed, 48).add_theme_stylebox_override("normal", UiKit.box("button_on"))
	_action(actions, "Save (F5)", func() -> void: save_requested.emit())
	_action(actions, "Load (F9)", func() -> void: load_requested.emit())
	# This belongs to the game being played and is saved with it, so it is not with the settings.
	_creatures_button = _action(actions, "", func() -> void:
		creatures.next_manner()
		_sync_creatures())
	_creatures_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_creatures_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_creatures_note.custom_minimum_size = Vector2(260, 62)  # Room for the longest, so that nothing jumps.
	actions.add_child(_creatures_note)
	_action(actions, "Debug and test (`)", func() -> void: debug_requested.emit())
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.custom_minimum_size.y = 20
	actions.add_child(space)
	_action(actions, "Main Menu", func() -> void:
		set_open(false)
		main_menu_requested.emit())
	_action(actions, "Quit to Desktop", func() -> void: get_tree().quit())

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	columns.add_child(right)
	right.add_child(UiKit.heading("Settings", 26))
	right.add_child(_settings)


func _sync_creatures() -> void:
	_creatures_button.visible = creatures != null
	_creatures_note.visible = creatures != null
	if creatures == null:
		return
	var said: Array = creatures.manner_words()
	_creatures_button.text = "Creatures: " + said[0]
	_creatures_button.disabled = not creatures.may_change_manner()
	_creatures_note.text = said[1] if not _creatures_button.disabled else said[1] + " The host chooses."


func _action(into: VBoxContainer, text: String, does: Callable, tall := 42.0) -> Button:
	var button := UiKit.button(text, 17, tall)
	button.pressed.connect(does)
	into.add_child(button)
	return button


func _on_resume_pressed() -> void:
	set_open(false)
	resumed.emit()
