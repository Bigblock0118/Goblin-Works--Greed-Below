extends CanvasLayer
## The debug and test menu: every testing function in one place. It opens with the ` key, or from the
## pause menu. debug_tools.gd does the work. While it is shut, a line at the top says what is switched on.

const DebugTools := preload("res://debug_tools.gd")
const PackMenu := preload("res://menus/pack_menu.gd")
const Satchel := preload("res://menus/satchel.gd")

const PAGES := ["Build", "Give", "World", "Travel", "Testing", "Measure"]
const KEY := KEY_QUOTELEFT
const ACROSS := 8

var game: Node  # main.gd
var tools: Node  # debug_tools.gd

var _root := Control.new()
var _rail: VBoxContainer
var _pages: Array[Control] = []
var _page := 0
var _status := UiKit.label("", 15, UiKit.SOFT)
var _said := UiKit.label("", 15, UiKit.GOLD)
var _overlay := UiKit.label("", 15, UiKit.GOLD)
var _ask: Control
var _pending := Callable()
var _search: LineEdit
var _parts: Dictionary = {}  # Kind -> its pocket.
var _groups: Array[Array] = []  # [heading, grid]
var _counts: Dictionary = {}  # Good -> its pocket.
var _amount := 10
var _toggles: Array[Array] = []  # [button, whether it is on]
var _time: HSlider
var _time_text := UiKit.label("", 16, UiKit.SOFT)
var _quality := "high"
var _save_first := false
var _restore: Button


func _ready() -> void:
	layer = 12  # Over the pause menu.
	_overlay.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_overlay.offset_top = 4
	_overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.025))
	_overlay.add_theme_constant_override("outline_size", 6)
	add_child(_overlay)
	_build_ui()
	_root.hide()


func is_open() -> bool:
	return _root.visible


## Not over the main menu or the goblin creator, and not over another menu.
func may_open() -> bool:
	return not game.main_menu.is_open() and game._creator == null and not game.workbench_menu.is_open() \
			and not game.order_board.is_open() and not game.builder.hud.is_open()


func set_open(open: bool) -> void:
	if open == is_open() or (open and not may_open()):
		return
	if open and game.pause_menu.is_open():
		game.pause_menu.set_open(false)
	_root.visible = open
	_ask.hide()
	_pending = Callable()
	game._pause_player(open)
	if open:
		_said.text = ""
		_turn_to(_page)
	elif get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_get_focus_owner().release_focus()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY and (is_open() or may_open()):
		get_viewport().set_input_as_handled()
		set_open(not is_open())
	elif key.physical_keycode == KEY_ESCAPE and is_open():
		get_viewport().set_input_as_handled()
		if _ask.visible:
			_ask.hide()
		else:
			set_open(false)


func _process(_delta: float) -> void:
	var on: Array[String] = []
	if tools.tested and tools.in_campaign():
		on.append("TEST SAVE")
	if tools.held_time >= 0.0:
		on.append("time held at %s" % DebugTools.clock(tools.held_time))
	if Engine.time_scale != 1.0:
		on.append("speed %sx" % str(Engine.time_scale).trim_suffix(".0"))
	if tools.flying:
		on.append("flying (Space up, Ctrl down, Shift fast)")
	if tools.unharmed:
		on.append("unharmed")
	if tools.show_rate:
		on.append("%d fps" % Engine.get_frames_per_second())
	_overlay.text = "  |  ".join(on)
	_overlay.visible = not on.is_empty() and not tools.hide_hud and not is_open() and not game.main_menu.is_open()
	if is_open():
		_refresh()


# ------------------------------------------------------------ Doing things

## Runs a change, asking first if it would be the first one to a campaign. The action returns "" or
## why it could not be done.
func change(action: Callable, done := "", close := false) -> void:
	_said.text = ""
	_pending = func() -> void:
		var why: String = action.call()
		if why != "" or done != "":
			_said.text = why if why != "" else done
		if why == "" and close:
			set_open(false)
			game.builder.message = done
	if tools.needs_warning() and tools.refusal() == "":
		_ask.show()
	else:
		_confirmed()


func _confirmed() -> void:
	_ask.hide()
	var run := _pending
	_pending = Callable()
	if run.is_valid():
		run.call()


# ------------------------------------------------------------ Building the screen

func _build_ui() -> void:
	_root.theme = UiKit.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.add_child(UiKit.shade(0.55))
	var whole := VBoxContainer.new()
	whole.add_theme_constant_override("separation", 8)
	var bag := UiKit.boxed(whole, "satchel")
	bag.mouse_filter = Control.MOUSE_FILTER_STOP
	bag.custom_minimum_size = Vector2(1220, 690)
	bag.set_anchors_preset(Control.PRESET_CENTER)
	bag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bag.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(bag)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(UiKit.heading("Debug and test", 28))
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_status)
	var shut := UiKit.button("Back to the game (`)", 16, 38)
	shut.pressed.connect(set_open.bind(false))
	top.add_child(shut)
	whole.add_child(top)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	whole.add_child(columns)
	_rail = Satchel.rail(PAGES, _turn_to, 150)
	columns.add_child(_rail)
	var sheet := UiKit.boxed(Control.new(), "sheet")
	sheet.get_child(0).queue_free()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.mouse_filter = Control.MOUSE_FILTER_PASS
	columns.add_child(sheet)
	for make: Callable in [_make_build, _make_give, _make_world, _make_travel, _make_testing, _make_measure]:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 8)
		scroll.add_child(page)
		sheet.add_child(scroll)
		make.call(page)
		_pages.append(scroll)

	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.custom_minimum_size.y = 22
	whole.add_child(_said)
	_make_question()


func _make_question() -> void:
	_ask = Control.new()
	_ask.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ask.mouse_filter = Control.MOUSE_FILTER_STOP
	_ask.hide()
	_root.add_child(_ask)
	_ask.add_child(UiKit.shade(0.6))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	var box := UiKit.boxed(column, "satchel")
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_ask.add_child(box)
	column.add_child(UiKit.heading("This is your campaign", 24))
	var words := UiKit.label("Changing it marks the save as a test save. A copy of how it is now is kept, and the Testing page can put it back.")
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 440
	column.add_child(words)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	var yes := UiKit.button("Make the change", 17, 42)
	yes.pressed.connect(_confirmed)
	buttons.add_child(yes)
	var no := UiKit.button("Cancel", 17, 42)
	no.pressed.connect(_ask.hide)
	buttons.add_child(no)


func _turn_to(page: int) -> void:
	_page = page
	Satchel.mark_rail(_rail, page)
	for i in _pages.size():
		_pages[i].visible = i == page
	_refresh()


func _refresh() -> void:
	var campaign: bool = tools.in_campaign()
	_status.text = "%s  ·  %s  ·  %s" % [
		("Campaign, marked as a test save" if tools.tested else "Campaign") if campaign else "Free build",
		DebugTools.clock(game.time_of_day), "only the host can change things" if game.net.is_guest else "the ` key opens and shuts this"]
	for toggle: Array in _toggles:
		var on: bool = toggle[1].call()
		toggle[0].add_theme_stylebox_override("normal", UiKit.box("button_on" if on else "button"))
		toggle[0].add_theme_color_override("font_color", UiKit.GOLD if on else UiKit.TEXT)
	if _page == 1:
		var stock: Dictionary = game.world.stock()
		for id: String in _counts:
			var have := int(stock.get("wood" if id == "timber" else id, 0))
			if id == "timber":
				have = game.world.components_left().timber
			_counts[id].count.text = str(have / 1000 if id == "stone" else have)
	elif _page == 2 and _time != null:
		_time.set_value_no_signal(game.time_of_day)
		_time_text.text = DebugTools.clock(game.time_of_day)
	elif _page == 4 and _restore != null:
		_restore.disabled = not tools.has_backup()


func _grid(into: Control, across: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = across
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	into.add_child(grid)
	return grid


func _button(into: Control, text: String, does: Callable, wide := 240.0) -> Button:
	var button := UiKit.button(text, 16, 38)
	button.custom_minimum_size.x = wide
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(does)
	into.add_child(button)
	return button


func _toggle(into: Control, text: String, is_on: Callable, does: Callable, wide := 240.0) -> void:
	_toggles.append([_button(into, text, does, wide), is_on])


# ------------------------------------------------------------ Build

func _make_build(page: VBoxContainer) -> void:
	var words := UiKit.label("Click a part to take it in hand. In a campaign this also unlocks the machine kits and hands you what one costs.", 14, UiKit.SOFT)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(words)
	_search = Satchel.search("Search parts")
	_search.text_changed.connect(_filter)
	page.add_child(_search)
	var hud: CanvasLayer = game.builder.hud
	for category: Array in hud.CATEGORIES:
		var heading := UiKit.heading(category[0], 20)
		page.add_child(heading)
		var grid := _grid(page, ACROSS)
		for kind: String in category[1]:
			var pocket := Satchel.Pocket.new(hud.pictures()[kind], hud.PARTS[kind][0], Vector2(120, 114), 52.0)
			pocket.tooltip_text = hud.PARTS[kind][1]
			pocket.pressed.connect(func() -> void:
				change(tools.pull_part.bind(kind), "Holding %s. Click to put it down." % hud.PARTS[kind][0], true))
			grid.add_child(pocket)
			_parts[kind] = pocket
		_groups.append([heading, grid])


func _filter(words: String) -> void:
	var wanted := words.strip_edges().to_lower()
	for group: Array in _groups:
		var any := false
		for pocket: Node in group[1].get_children():
			pocket.visible = wanted == "" or wanted in pocket.caption.text.to_lower()
			any = any or pocket.visible
		group[0].visible = any
		group[1].visible = any


# ------------------------------------------------------------ Give

func _make_give(page: VBoxContainer) -> void:
	var how := HBoxContainer.new()
	how.add_theme_constant_override("separation", 6)
	page.add_child(how)
	how.add_child(UiKit.label("Each click gives"))
	for amount: int in [1, 10, 100, 1000]:
		_toggle(how, str(amount), func() -> bool: return _amount == amount, func() -> void: _amount = amount, 70)
	_button(how, "That much of everything", func() -> void:
		change(tools.give_everything.bind(_amount), "Gave %d of everything." % _amount))
	var pictures: Dictionary = game.builder.hud.pictures()
	var grid := _grid(page, 10)
	for group: Array in PackMenu.GOODS:
		for good: Array in group[1]:
			var title: String = str(good[0]).capitalize()
			var pocket := Satchel.Pocket.new(pictures.get(good[1]), title, Vector2(96, 96), 40.0)
			pocket.pressed.connect(func() -> void:
				change(tools.give.bind(good[0], _amount), "Gave %d: %s." % [_amount, title]))
			grid.add_child(pocket)
			_counts[good[0]] = pocket
	_button(page, "Coin", func() -> void: change(tools.give.bind("coin", _amount), "Gave %d coin." % _amount))
	page.add_child(UiKit.heading("Tools and gear", 20))
	_button(page, "Unlock everything: tools, gear, kits and building", func() -> void:
		change(tools.unlock_everything, "Everything is unlocked."), 420)
	var gear_grid := _grid(page, 4)
	for gear: Array in DebugTools.GEAR:
		_button(gear_grid, gear[1], func() -> void: change(tools.give_gear.bind(gear[0]), "Gave: %s." % gear[1]))


# ------------------------------------------------------------ Time and weather

func _make_world(page: VBoxContainer) -> void:
	page.add_child(UiKit.heading("Time of day", 20))
	_time = HSlider.new()
	_time.focus_mode = Control.FOCUS_NONE
	page.add_child(UiKit.slider_row("Drag to set the clock", _time, _time_text, 0.0, 0.999, 0.001))
	_time.value_changed.connect(func(now: float) -> void: change(tools.set_time.bind(now)))
	var times := _grid(page, 5)
	for preset: Array in [["Dawn", 0.24], ["Morning", 0.34], ["Noon", 0.5], ["Dusk", 0.8], ["Night", 0.0]]:
		_button(times, preset[0], func() -> void: change(tools.set_time.bind(preset[1])), 140)
	_toggle(page, "Hold the time still", func() -> bool: return tools.held_time >= 0.0,
			func() -> void: change(func() -> String: return tools.hold_time(tools.held_time < 0.0)))
	page.add_child(UiKit.heading("Game speed", 20))
	var speeds := _grid(page, DebugTools.SPEEDS.size())
	for speed: float in DebugTools.SPEEDS:
		_toggle(speeds, "%sx" % str(speed).trim_suffix(".0"), func() -> bool: return is_equal_approx(Engine.time_scale, speed),
				func() -> void: change(tools.change_speed.bind(speed)), 140)
	page.add_child(UiKit.heading("Weather", 20))
	var kinds: Array = DebugTools.weathers()
	if kinds.is_empty():
		page.add_child(UiKit.label("Weather is not in this build yet. The switches show up here when it is.", 14, UiKit.SOFT))
		return
	var skies := _grid(page, 5)
	for kind: String in kinds:
		_button(skies, kind.capitalize(), func() -> void: change(tools.set_weather.bind(kind), "Weather: %s." % kind), 140)
	_button(skies, "Let it change", func() -> void: change(tools.set_weather.bind(""), "The weather goes on by itself."), 140)


# ------------------------------------------------------------ Travel

func _make_travel(page: VBoxContainer) -> void:
	var moves := _grid(page, 3)
	_button(moves, "Back to where I was", func() -> void: change(tools.go_back, "Back again.", true))
	_toggle(moves, "Fly", func() -> bool: return tools.flying, func() -> void: change(tools.toggle_flying))
	for group: Array in tools.places():
		page.add_child(UiKit.heading(group[0], 20))
		var grid := _grid(page, 4)
		for place: Array in group[1]:
			_button(grid, place[0], func() -> void: change(tools.teleport.bind(place[1]), "Jumped to %s." % place[0], true), 240)


# ------------------------------------------------------------ Testing

func _make_testing(page: VBoxContainer) -> void:
	page.add_child(UiKit.heading("Building and machines", 20))
	var build := _grid(page, 4)
	_button(build, "Example machine here", func() -> void:
		change(func() -> String: return game.send({"c": "example", "site": game.Geo.site_at(game.player.position)}), "Example built.", true))
	_button(build, "Reset the quarry test", func() -> void:
		change(func() -> String: return game.send({"c": "reset_test"}), "Quarry test stock reset."))
	_toggle(build, "Bottleneck inspector", func() -> bool: return game.builder.inspector_mode,
			func() -> void: game.builder.inspector_mode = not game.builder.inspector_mode)
	_toggle(build, "Campaign cost sheet", func() -> bool: return game.builder.show_bill and not tools.in_campaign(), func() -> void:
		if tools.in_campaign():
			_said.text = "The cost sheet is for planning in free build."
		else:
			game.builder.show_bill = not game.builder.show_bill
			game.builder._next_bill = 0.0)

	page.add_child(UiKit.heading("Creatures", 20))
	var creatures := _grid(page, 4)
	for kind: Array in [["grub", "Spawn a grub"], ["stalker", "Spawn a stalker"], ["delver", "Spawn a delver"], ["swagback", "Spawn a swagback"]]:
		_button(creatures, kind[1], func() -> void: change(tools.spawn.bind(kind[0]), "It is in front of you.", true))
	_button(creatures, "Clear all creatures", func() -> void: change(tools.clear_creatures, "Gone."))
	_toggle(creatures, "Creatures can't hurt me", func() -> bool: return tools.unharmed,
			func() -> void: change(tools.toggle_unharmed))
	var manner := _button(creatures, "How creatures act", func() -> void:
		change(func() -> String:
			var why: String = tools.mark()
			if why == "":
				game.creatures.next_manner()
				_said.text = "Creatures: %s." % game.creatures.manner_words()[0]
			return why))
	manner.tooltip_text = "Steps through attack, only hit back, and peaceful."

	page.add_child(UiKit.heading("Worlds (what you haven't saved is lost)", 20))
	var worlds := _grid(page, 4)
	_button(worlds, "New free-build sandbox", func() -> void: _leave_for(game.start_sandbox_game))
	_button(worlds, "Creature test burrow", func() -> void: _leave_for(game.start_creature_practice))
	_button(worlds, "New campaign, no tutorial", func() -> void: _leave_for(game.start_past_tutorial))
	_restore = _button(worlds, "Undo testing on campaign", func() -> void:
		var why: String = tools.restore_backup()
		_said.text = why if why != "" else "The campaign is as it was before testing. Save (F5) to keep it that way.")

	page.add_child(UiKit.heading("Pictures", 20))
	var pictures := _grid(page, 4)
	_button(pictures, "Take a screenshot", _screenshot.bind(false))
	_button(pictures, "Screenshot without the HUD", _screenshot.bind(true))
	_toggle(pictures, "Hide the HUD", func() -> bool: return tools.hide_hud,
			func() -> void: tools.set_hud_hidden(not tools.hide_hud))
	_button(pictures, "Open the screenshots", func() -> void: _open_folder("screenshots"))
	_toggle(pictures, "Show the frame rate", func() -> bool: return tools.show_rate,
			func() -> void: tools.show_rate = not tools.show_rate)


## Another world, made the way the main menu makes it. A guest stays with the host.
func _leave_for(start: Callable) -> void:
	if tools.refusal() != "":
		_said.text = tools.refusal()
		return
	set_open(false)
	start.call()


func _screenshot(bare: bool) -> void:
	set_open(false)
	var was: bool = tools.hide_hud
	if bare:
		tools.set_hud_hidden(true)
	_overlay.visible = false
	set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var file: String = tools.screenshot()
	set_process(true)
	if bare and not was:
		tools.set_hud_hidden(false)
	game.builder.message = "Saved %s" % file.get_file() if file != "" else "Could not take the screenshot."


func _open_folder(which: String) -> void:
	var folder := DebugTools.results_folder(which)
	DirAccess.make_dir_recursive_absolute(folder)
	OS.shell_open(folder)


# ------------------------------------------------------------ Measure

func _make_measure(page: VBoxContainer) -> void:
	var words := UiKit.label("A run needs the computer to itself, so the game closes and starts again to measure. Your save is not touched. Leave the mouse and keyboard alone while it runs. Esc stops it.", 14, UiKit.SOFT)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(words)
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override("separation", 6)
	page.add_child(levels)
	levels.add_child(UiKit.label("Picture quality"))
	for level: String in ["low", "medium", "high"]:
		_toggle(levels, level.capitalize(), func() -> bool: return _quality == level, func() -> void: _quality = level, 110)
	_toggle(page, "Save my game first", func() -> bool: return _save_first, func() -> void: _save_first = not _save_first)
	for run: Array in [["Frame rates in busy places (about 4 minutes)", ["--benchmark"]],
			["Photos of every place and close-up", ["--benchmark", "--pictures"]],
			["What each effect costs (about 3 minutes)", ["--costs"]],
			["What each effect costs, every place (about 6 minutes)", ["--costs", "--full"]]]:
		_button(page, run[0], _measure.bind(PackedStringArray(run[1])), 460)
	_button(page, "Open the results", func() -> void: _open_folder("benchmark-results"), 460)


func _measure(flags: PackedStringArray) -> void:
	if _save_first:
		var problem: String = game.send({"c": "save"})
		if problem != "":
			_said.text = problem
			return
	flags.append("--quality=" + _quality)
	var why: String = tools.measure(flags)
	if why != "":
		_said.text = why
