extends HBoxContainer
## The settings, for the pause menu and the main menu alike: what they are about on the left, and the
## settings themselves on the right. A change counts at once.

const GROUPS := ["Sound", "Mouse & View", "Picture"]
## Group, section, key, name, and for a slider its lowest, highest, step and how its value is written.
const SLIDERS := [
	[0, "audio", "volume", "Everything", 0.0, 1.0, 0.05, "%"],
	[0, "audio", "effects_volume", "Tools and footsteps", 0.0, 1.0, 0.05, "%"],
	[0, "audio", "machines_volume", "Machines", 0.0, 1.0, 0.05, "%"],
	[0, "audio", "voices_volume", "Voices", 0.0, 1.0, 0.05, "%"],
	[0, "audio", "music_volume", "Music", 0.0, 1.0, 0.05, "%"],
	[1, "input", "mouse_sensitivity", "Mouse speed", 0.2, 3.0, 0.1, "x"],
	[1, "input", "view", "How much you see, up and down", 50.0, 110.0, 1.0, "°"],
	[2, "video", "hud_size", "Size of what is on screen while you play", 0.7, 1.25, 0.05, "%"],
]
const QUALITIES := ["low", "medium", "high"]

var manager: Node
var _rail: VBoxContainer
var _pages: Array[VBoxContainer] = []
var _rows: Array[Dictionary] = []  # {section, key, slider, value, unit}
var _qualities: Array[Button] = []
var _switches: Array[Dictionary] = []  # {section, key, button, title}


func _init() -> void:
	add_theme_constant_override("separation", 14)
	_rail = Satchel.rail(GROUPS, turn_to, 170)
	add_child(_rail)
	var inner := MarginContainer.new()
	inner.custom_minimum_size = Vector2(400, 300)
	add_child(UiKit.boxed(inner, "sheet"))
	for i in GROUPS.size():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 10)
		inner.add_child(page)
		_pages.append(page)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 4)
	_pages[2].add_child(UiKit.label("How fine the picture is. Lower runs faster"))
	_pages[2].add_child(choices)
	for quality: String in QUALITIES:
		var button := UiKit.button(quality.capitalize(), 16, 38)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_set_one.bind("video", "quality", quality))
		choices.add_child(button)
		_qualities.append(button)
	for entry: Array in SLIDERS:
		var slider := HSlider.new()
		var value := Label.new()
		_pages[entry[0]].add_child(UiKit.slider_row(entry[3], slider, value, entry[4], entry[5], entry[6]))
		slider.value_changed.connect(func(now: float) -> void: _set_one(entry[1], entry[2], now))
		_rows.append({"section": entry[1], "key": entry[2], "slider": slider, "value": value, "unit": entry[7]})
	_switch(1, "input", "lift_comfort", "Keep the view steady on lifts")
	if OS.is_debug_build():  # The released game has nothing to switch.
		_switch(1, "input", "dev_shortcuts", "Developer shortcuts, F1 to F6")
	turn_to(0)


func use(new_manager: Node) -> void:
	manager = new_manager
	if manager != null:
		sync()
		manager.settings_changed.connect(sync)


func turn_to(at: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == at
	Satchel.mark_rail(_rail, at)


func sync() -> void:
	if manager == null:
		return
	for row: Dictionary in _rows:
		var now := float(manager.settings[row.section][row.key])
		row.slider.set_value_no_signal(now)
		row.value.text = "%d%%" % roundi(now * 100.0) if row.unit == "%" else "%.1fx" % now if row.unit == "x" else "%d°" % roundi(now)
	for i in _qualities.size():
		_light(_qualities[i], manager.settings.video.quality == QUALITIES[i])
	for one: Dictionary in _switches:
		var on := bool(manager.settings[one.section][one.key])
		one.button.text = "%s: %s" % [one.title, "On" if on else "Off"]
		_light(one.button, on)


static func _light(button: Button, on: bool) -> void:
	button.add_theme_stylebox_override("normal", UiKit.box("button_on" if on else "button"))
	button.add_theme_color_override("font_color", UiKit.GOLD if on else UiKit.TEXT)


func _switch(group: int, section: String, key: String, title: String) -> void:
	var button := UiKit.button(title, 15, 38)
	button.pressed.connect(func() -> void:
		if manager != null:
			_set_one(section, key, not bool(manager.settings[section][key])))
	_pages[group].add_child(button)
	_switches.append({"section": section, "key": key, "button": button, "title": title})


func _set_one(section: String, key: String, value: Variant) -> void:
	if manager != null:
		manager.update_setting(section, key, value)
