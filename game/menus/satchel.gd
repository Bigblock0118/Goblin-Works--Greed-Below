class_name Satchel
extends Control
## The goblin's bag, opened out: the frame that every menu reached with Tab or C shares. The same five
## pages are always along its top in the same places, whichever menu happens to draw the one that is open.

signal turned(page: String)  # A tab was pressed. Whoever owns the page that is open answers it.

const PAGES := [["pack", "Pack", "canvas"], ["craft", "Craft", "tool_axe"], ["build", "Build", "gear"], ["book", "Handbook", ""], ["keys", "Controls", ""]]  # Id, name, and a picture of the HUD's.
const TABS_TALL := 46.0

var page := "pack"
var body := VBoxContainer.new()
var _tabs: Dictionary = {}
var _hints := HBoxContainer.new()


## `pictures` are the HUD's.
func _init(pictures: Dictionary = {}) -> void:
	theme = UiKit.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # A click must not recapture the mouse.
	var shade := UiKit.shade(0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.offset_top = 8
	add_child(row)
	row.add_child(_cap("Q"))
	for entry: Array in PAGES:
		var tab := Button.new()
		tab.focus_mode = Control.FOCUS_NONE
		tab.text = entry[1]
		tab.custom_minimum_size = Vector2(164, TABS_TALL)
		tab.add_theme_font_size_override("font_size", 19)
		tab.add_theme_stylebox_override("hover", UiKit.box("tab_hover"))
		tab.add_theme_stylebox_override("pressed", UiKit.box("tab_on"))
		tab.icon = pictures.get(entry[2]) if entry[2] != "" else UiKit.picture(entry[0])
		tab.add_theme_constant_override("icon_max_width", 30)
		tab.pressed.connect(func() -> void: turned.emit(entry[0]))
		row.add_child(tab)
		_tabs[entry[0]] = tab
	row.add_child(_cap("E"))

	# The bag comes after the tabs, so its rim covers their lower ends.
	body.add_theme_constant_override("separation", 10)
	var bag := UiKit.boxed(body, "satchel")
	bag.custom_minimum_size = Vector2(1220, 662)
	bag.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bag.offset_top = 48
	add_child(bag)
	_hints.add_theme_constant_override("separation", 6)
	_hints.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(_hints)


## Puts a page's contents above the line of keys.
func fill(contents: Control) -> void:
	contents.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(contents)
	body.move_child(_hints, -1)


func open_at(new_page: String) -> void:
	page = new_page
	for id: String in _tabs:
		_tabs[id].add_theme_stylebox_override("normal", UiKit.box("tab_on" if id == page else "tab"))
		_tabs[id].add_theme_color_override("font_color", UiKit.GOLD if id == page else UiKit.SOFT)


## The line along the bottom: pairs of a key and what it does here.
func say_keys(pairs: Array) -> void:
	for child in _hints.get_children():
		_hints.remove_child(child)
		child.queue_free()
	for pair: Array in pairs:
		_hints.add_child(_cap(pair[0]))
		var does := UiKit.label(pair[1], 14, UiKit.SOFT)
		does.custom_minimum_size.x = does.get_minimum_size().x + 14
		_hints.add_child(does)


## Q and E leaf through the pages, unless a search is being typed. True if it was one of them.
func flip(code: Key) -> bool:
	if not code in [KEY_Q, KEY_E] or typing():
		return false
	var ids := PAGES.map(func(entry: Array) -> String: return entry[0])
	turned.emit(ids[posmod(ids.find(page) + (1 if code == KEY_E else -1), ids.size())])
	return true


func typing() -> bool:
	return is_inside_tree() and get_viewport().gui_get_focus_owner() is LineEdit


static func _cap(text: String) -> Control:
	var words := UiKit.label(text, 13)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cap := UiKit.boxed(words, "key")
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return cap


## A search box that looks the same on every page.
static func search(hint: String) -> LineEdit:
	var made := LineEdit.new()
	made.placeholder_text = hint
	made.clear_button_enabled = true
	made.custom_minimum_size.y = 34
	made.focus_mode = Control.FOCUS_CLICK
	return made


## The list of groups down the left side. `picked` is given the number of the one pressed.
static func rail(titles: Array, picked: Callable, wide := 176.0) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.custom_minimum_size.x = wide
	made.add_theme_constant_override("separation", 4)
	for i in titles.size():
		var button := UiKit.button(titles[i], 16, 40)
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(func() -> void: picked.call(i))
		made.add_child(button)
	return made


static func mark_rail(made: VBoxContainer, chosen: int) -> void:
	for i in made.get_child_count():
		made.get_child(i).add_theme_stylebox_override("normal", UiKit.box("button_on" if i == chosen else "button"))
		made.get_child(i).add_theme_color_override("font_color", UiKit.GOLD if i == chosen else UiKit.TEXT)


## Something a recipe or a part uses up: how many you have out of how many it takes, and where to get
## more when that is not enough. In a free build nothing is charged, so only the amount is shown.
static func need(picture: Texture2D, title: String, have: int, wanted: int, where := "", free := false) -> Control:
	var short := have < wanted and not free
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(title, 15))
	if short and where != "":
		var line := UiKit.label(where, 13, UiKit.SOFT)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if picture != null:
		row.add_child(UiKit.image(picture, Vector2(30, 30)))
	row.add_child(words)
	row.add_child(UiKit.label(str(wanted) if free else "%d / %d" % [have, wanted], 17, UiKit.TEXT if free else UiKit.BAD if short else UiKit.GOOD))
	return UiKit.boxed(row, "chip_short" if short else "chip")


## One thing in the bag: its picture on a lit patch, its name, and perhaps how many there are or what it costs.
class Pocket extends Button:
	var picture: TextureRect
	var caption := UiKit.label("", 13)
	var count := UiKit.label("", 16)
	var costs := HBoxContainer.new()
	var lock: TextureRect
	var _chosen := false
	var _empty := false

	func _init(texture: Texture2D, title: String, across := Vector2(92, 92), image := 50.0) -> void:
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = across
		add_theme_stylebox_override("hover", UiKit.box("pocket_hover"))
		add_theme_stylebox_override("pressed", UiKit.box("pocket_on"))
		var stack := VBoxContainer.new()
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
		stack.offset_left = 7
		stack.offset_right = -7
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", -1)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(stack)
		picture = UiKit.image(texture, Vector2(image, image))
		var lamp := UiKit.image(UiKit.picture("glow"), Vector2.ZERO)
		lamp.show_behind_parent = true
		lamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.add_child(lamp)
		stack.add_child(picture)
		caption.text = title
		caption.visible = title != ""
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.add_theme_constant_override("line_spacing", -7)
		stack.add_child(caption)
		costs.alignment = BoxContainer.ALIGNMENT_CENTER
		costs.add_theme_constant_override("separation", 1)
		costs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		costs.hide()
		stack.add_child(costs)
		count.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		count.position = Vector2(-9, 4)
		count.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.025))
		count.add_theme_constant_override("outline_size", 6)
		add_child(count)
		lock = UiKit.image(UiKit.picture("lock"), Vector2(20, 24))
		lock.position = Vector2(8, 6)
		lock.hide()
		add_child(lock)
		_dress()

	func choose(chosen: bool) -> void:
		if _chosen != chosen:
			_chosen = chosen
			_dress()

	## Something you don't have: its shape is there, and the rest is dark.
	func set_empty(empty: bool) -> void:
		if _empty != empty:
			_empty = empty
			_dress()

	func _dress() -> void:
		add_theme_stylebox_override("normal", UiKit.box("pocket_on" if _chosen else "pocket_empty" if _empty else "pocket"))
		picture.self_modulate = Color(0.34, 0.32, 0.30) if _empty else Color.WHITE
		caption.add_theme_color_override("font_color", UiKit.GOLD if _chosen else UiKit.FAINT if _empty else UiKit.TEXT)

	## `needs` is a list of [picture, have, wanted]. Too little is said in numbers as well as in red.
	func show_costs(needs: Array) -> void:
		for child in costs.get_children():
			costs.remove_child(child)
			child.queue_free()
		costs.visible = true
		if needs.is_empty():
			costs.add_child(UiKit.label("Free", 12, UiKit.SOFT))
		for one: Array in needs:
			var short: bool = one[1] < one[2]
			costs.add_child(UiKit.image(one[0], Vector2(15, 15) if needs.size() < 4 else Vector2(12, 12)))
			costs.add_child(UiKit.label("%d/%d" % [one[1], one[2]] if short else str(one[2]), 12 if needs.size() < 4 else 11, UiKit.BAD if short else UiKit.SOFT))

	## One word where the costs would be, for something you have already.
	func say_instead(words: String, color := UiKit.GOOD) -> void:
		show_costs([])
		(costs.get_child(0) as Label).text = words
		(costs.get_child(0) as Label).add_theme_color_override("font_color", color)


## The sheet on the right that says more about one thing. Every page with pockets has one.
class Sheet extends PanelContainer:
	var title := UiKit.heading("", 26)
	var under := UiKit.label("", 15, UiKit.SOFT)
	var text := UiKit.label("", 16)
	var rows := VBoxContainer.new()
	var actions := VBoxContainer.new()
	var _picture := UiKit.image(null, Vector2(128, 128))
	var _scroll := ScrollContainer.new()

	func _init(wide := 340.0) -> void:
		custom_minimum_size.x = wide
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_theme_stylebox_override("panel", UiKit.box("sheet"))
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		add_child(column)
		var lamp := UiKit.image(UiKit.picture("glow"), Vector2.ZERO)
		lamp.show_behind_parent = true
		lamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -14)
		_picture.add_child(lamp)
		column.add_child(_picture)
		for label: Label in [title, under, text]:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_constant_override("line_spacing", -8)
		column.add_child(title)
		column.add_child(under)
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(_scroll)
		var inner := VBoxContainer.new()
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.add_theme_constant_override("separation", 8)
		_scroll.add_child(inner)
		rows.add_theme_constant_override("separation", 3)
		inner.add_child(text)
		inner.add_child(rows)
		actions.add_theme_constant_override("separation", 6)
		column.add_child(actions)

	func say(picture: Texture2D, heading: String, line: String, words: String, needs: Array = []) -> void:
		if title.text != heading:
			_scroll.scroll_vertical = 0
		_picture.texture = picture
		title.text = heading
		under.text = line
		under.visible = line != ""
		text.text = words
		for child in rows.get_children():
			rows.remove_child(child)
			child.queue_free()
		for row: Control in needs:
			rows.add_child(row)

	## The picture hops, for something just made.
	func bounce() -> void:
		_picture.pivot_offset = _picture.size / 2.0
		var hop := create_tween()
		hop.tween_property(_picture, "scale", Vector2.ONE * 1.18, 0.08).set_ease(Tween.EASE_OUT)
		hop.tween_property(_picture, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
