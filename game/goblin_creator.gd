class_name GoblinCreator
extends CanvasLayer
## The screen where a player makes their goblin. Set `look`, add it to the scene and wait for `closed`.

signal closed(look: Dictionary)

const TITLES := {"body": "Body", "skin": "Skin", "hair": "Hair", "shirt": "Shirt", "trousers": "Trousers", "leather": "Apron and boots",
		"ears": "Ears", "nose": "Nose", "head": "Head", "belly": "Belly", "height": "Height",
		"hat": "Hat", "eyewear": "Eyewear", "beard": "Beard"}

var look: Dictionary = GoblinLook.plain()
var goblin := Goblin.new()
var _before: Dictionary
var _rows := VBoxContainer.new()
var _turn := PI + 0.35


func _ready() -> void:
	layer = 10
	_before = look.duplicate()
	add_child(UiKit.shade(1.0))
	var screen := HBoxContainer.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_theme_constant_override("separation", 0)
	screen.theme = UiKit.theme()
	add_child(screen)
	screen.add_child(_stage())
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 500
	screen.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(UiKit.heading("Your goblin", 34))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	var clear := MarginContainer.new()  # Keeps the sliders off the scroll bar.
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.add_theme_constant_override("margin_right", 14)
	clear.add_child(_rows)
	scroll.add_child(clear)
	var buttons := GridContainer.new()
	buttons.columns = 2
	buttons.add_theme_constant_override("h_separation", 8)
	buttons.add_theme_constant_override("v_separation", 6)
	column.add_child(buttons)
	_button(buttons, "Surprise me", func() -> void: _change(GoblinLook.random()))
	_button(buttons, "Start over", func() -> void: _change(GoblinLook.plain()))
	_button(buttons, "Cancel", func() -> void: closed.emit(_before))
	_button(buttons, "Done", func() -> void: closed.emit(look)).add_theme_stylebox_override("normal", UiKit.box("button_on"))
	for button: Button in buttons.get_children():
		button.custom_minimum_size.y = 40
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_change(look)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit(_before)


## The goblin on a stump, in the game's own light. Drag to turn it.
func _stage() -> Control:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_turn += event.relative.x * 0.01
			goblin.go(Vector3.ZERO, _turn))
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	frame.add_child(view)
	Art.light(view)
	var kit := Shapes.new(3)
	kit.turned(Vector3(0, -0.3, 0), Vector3.UP, [Vector2(0, 0.86), Vector2(0.26, 0.78), Vector2(0.3, 0.74)], "oak_beam", 26, 0.02)
	kit.turned(Vector3(0, -0.3, 0), Vector3.UP, [Vector2(0.3, 0.76), Vector2(0.3, 0)], "oak_planks", 26)
	var stump := MeshInstance3D.new()
	stump.mesh = kit.build()
	stump.rotation.y = 2.0  # Turns the seam in the wood away.
	view.add_child(stump)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(60, 60)
	var soil: BaseMaterial3D = Art.material("earth").duplicate()
	soil.uv1_scale = Vector3(30, 30, 1)
	ground.material_override = soil
	ground.position.y = -0.3
	view.add_child(ground)
	view.add_child(goblin)
	goblin.go(Vector3.ZERO, _turn)
	var camera := Camera3D.new()
	camera.fov = 32
	camera.position = Vector3(0, 1.15, 3.5)
	camera.rotation.x = -0.12
	view.add_child(camera)
	return frame


func _change(new_look: Dictionary) -> void:
	look = new_look
	GoblinLook.dress(goblin, look)
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_choice_row("body", GoblinBody.KINDS)
	for part: String in GoblinLook.COLORS:
		_color_row(part)
	for shape in GoblinLook.SHAPES:
		_shape_row(shape)
	for slot: String in GoblinGear.SLOTS:
		_choice_row(slot, GoblinGear.SLOTS[slot])


func _set_one(key: String, value: Variant) -> void:
	look[key] = value
	GoblinLook.dress(goblin, look)


func _color_row(part: String) -> void:
	var colors: Array = GoblinLook.COLORS[part]
	var chosen := _heading(part, colors[look[part]][0])
	var swatches := HBoxContainer.new()
	_rows.add_child(swatches)
	var group := ButtonGroup.new()
	for i in colors.size():
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(40, 32)
		swatch.toggle_mode = true
		swatch.button_group = group
		swatch.button_pressed = i == look[part]
		swatch.tooltip_text = colors[i][0]
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = colors[i][1]
			box.set_corner_radius_all(4)
			box.set_border_width_all(2 if state == "normal" else 4)
			box.border_color = Color(0.11, 0.08, 0.06) if state == "normal" else (UiKit.SOFT if state == "hover" else UiKit.GOLD)
			swatch.add_theme_stylebox_override(state, box)
		swatch.pressed.connect(func() -> void:
			_set_one(part, i)
			chosen.text = colors[i][0])
		swatches.add_child(swatch)


func _shape_row(shape: String) -> void:
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var title := Label.new()
	title.text = TITLES[shape]
	title.custom_minimum_size.x = 90
	row.add_child(title)
	var slider := HSlider.new()
	slider.min_value = -1
	slider.max_value = 1
	slider.step = 0.05
	slider.value = look[shape]
	slider.tooltip_text = TITLES[shape]
	slider.scrollable = false  # The wheel scrolls the list.
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(amount: float) -> void: _set_one(shape, amount))
	row.add_child(slider)


func _choice_row(slot: String, kinds: Dictionary) -> void:
	_heading(slot, "")
	var choices := HFlowContainer.new()
	_rows.add_child(choices)
	var group := ButtonGroup.new()
	for kind: String in kinds:
		var choice := _button(choices, kinds[kind], func() -> void: _set_one(slot, kind))
		choice.toggle_mode = true
		choice.button_group = group
		choice.button_pressed = look[slot] == kind


func _heading(key: String, value: String) -> Label:
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var title := UiKit.heading(TITLES[key], 19)
	row.add_child(title)
	var chosen := Label.new()
	chosen.text = value
	chosen.add_theme_color_override("font_color", UiKit.SOFT)
	row.add_child(chosen)
	return chosen


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := UiKit.button(text, 15, 32)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
