extends Satchel
## The pages of the bag that Tab opens: what you carry, the parts you can build, the handbook and the
## controls. Crafting has a menu of its own, which draws the same bag round itself (workbench_menu.gd).
## Like the HUD it belongs to, it shows what it is told and never changes the world.

const World := preload("res://world.gd")
const Guide := preload("res://guide.gd")
const Handbook := preload("res://handbook.gd")
const NotionsPage := preload("res://menus/notions_page.gd")
const Arms := preload("res://creatures/arms.gd")

## Groups of goods: stock id, and the HUD's picture of it.
const GOODS := [
	["Gathered", [["timber", "timber"], ["sticks", "sticks"], ["flint", "flint"], ["fiber", "fiber"], ["stone", "stone"], ["pitch", "pitch"],
		["silk", "silk"], ["clay", "clay"], ["slime", "slime"], ["rock_oil", "rock_oil"]]],
	["Ore and fuel", [["raw_ore", "ore"], ["charcoal", "charcoal"], ["coal", "coal"], ["limestone", "limestone"], ["copper_ore", "copper_ore"],
		["silver_ore", "silver_ore"], ["raw_crystal", "raw_crystal"]]],
	["Made by goblins", [["iron", "iron_ingot"], ["rope", "rope"], ["fittings", "fittings"], ["mechanisms", "mechanisms"], ["canvas", "canvas"],
		["torches", "torches"], ["brick", "brick"], ["cut_stone", "cut_stone"], ["copper", "copper_ingot"], ["brass", "brass"], ["steel", "steel_ingot"],
		["silver", "silver_ingot"], ["crystal", "crystal"], ["braided_cable", "cable"], ["slag", "slag"]]],
]
## Shown even at none, so that a new goblin sees what there is to look for.
const BASICS := ["timber", "sticks", "flint", "fiber", "stone", "raw_ore", "iron", "rope", "fittings", "charcoal"]
const MORE_ABOUT := {
	"stone": ["Stone", "filling holes and making ramps", "dig rock with the Pickaxe. The Shovel puts it down again"],
	"raw_ore": ["Carried ore", "feeding a Bin or Crusher: aim at one and press E", "mine the quarry floor with the Pickaxe. Each goblin carries their own"],
	"rock_oil": ["Rock oil", "", "pick it up in the marsh"],
	"brick": ["Furnace brick", "", "fire it from clay"],
	"cut_stone": ["Cut stone", "", "cut it from stone"],
	"limestone": ["Limestone", "making steel", "dig it with a Miner, or pick it up in the mountain"],
	"silver": ["Silver", "", "smelt silver ore"],
	"crystal": ["Cut crystal", "", "cut it from raw crystal"],
	"braided_cable": ["Braided cable", "lifting more than rope can", "braid it from silk"],
	"slag": ["Slag", "", "left over from making steel"],
}
## Tool, its key, its name, what it does, and the recipe key that says how good yours is.
const TOOLS := [
	["dig", "1", "Pickaxe", "Breaks rock and digs ore.", "pick"],
	["fill", "2", "Shovel", "Moves earth and puts it down.", "shovel"],
	["axe", "3", "Axe", "Chops trees and fallen logs for timber.", "axe"],
	["level", "4", "Rake", "Levels the ground.", "shovel"],
	["ramp", "5", "Grader", "Shapes a ramp between two heights.", "shovel"],
	["torch", "6", "Torch", "Lights the way. G throws one.", ""],
	["skillet", "7", "Skillet", "", "skillet"], ["boot", "8", "Spring boot", "", "boot"], ["kettle", "9", "Kettle", "", "kettle"],
	["jar", "0", "Slime jar", "", ""], ["keg", "0", "Blasting keg", "", ""],
]
const MADE_AS := {"jar": "slime_jar", "keg": "blasting_keg", "torch": "scouting_torch"}
const WORN := {"candle_cap_tier": "candle cap", "goggles_tier": "goggles", "pot_hat_tier": "cooking pot", "rag_chute_tier": "rag chute"}
const ACROSS := 7  # Goods in a row.
const PARTS_ACROSS := 5

var hud: CanvasLayer
var _pages: Dictionary = {}
var _stock: Dictionary = {}
var _shown := 0  # What the stock was when it was last put on the page.

var _goods: Dictionary = {}  # Stock id -> its pocket.
var _tools: Dictionary = {}
var _pack_sheet := Sheet.new(306.0)
var _picked := "timber"  # A good or "tool:<name>".
var _craft_button := UiKit.button("", 16, 42)
var _wearing := UiKit.label("", 14, UiKit.SOFT)
var _portrait: SubViewportContainer
var _notions: NotionsPage
var _goblin: Goblin
var _turn := PI + 0.4

var _parts: Dictionary = {}
var _groups: Array[Control] = []
var _group := 0
var _rail: VBoxContainer
var _search := Satchel.search("Search")
var _part_scroll := ScrollContainer.new()
var _nothing := UiKit.label("", 16, UiKit.SOFT)
var _part_sheet := Sheet.new(330.0)
var _hotbar: Array[Pocket] = []
var _copies := HFlowContainer.new()
var _copied: Dictionary = {}  # Name -> the parts of each copy.
var _nearby := UiKit.button("Cost of this place", 16, 42)


## Something being dragged to the hotbar, with its picture under the mouse.
class Drag extends RefCounted:
	static func start(from: Control, kind: String, texture: Texture2D) -> Dictionary:
		var held := Control.new()
		var image := UiKit.image(texture, Vector2(56, 56))
		image.size = Vector2(56, 56)
		image.position = Vector2(-28, -28)
		held.add_child(image)
		from.set_drag_preview(held)
		return {"part": kind}


func _init(owner_hud: CanvasLayer) -> void:
	hud = owner_hud
	super(hud.pictures())
	for made: Array in [["pack", _make_pack()], ["build", _make_build()], ["book", _make_book()], ["keys", _make_keys()]]:
		_pages[made[0]] = made[1]
		fill(made[1])


func open_at(new_page: String) -> void:
	if new_page == "craft":
		return  # Another menu's. The HUD passes the request on.
	super(new_page)
	for id: String in _pages:
		_pages[id].visible = id == page
	hud.pointed = ""
	match page:
		"pack":
			say_keys([["Click", "Look closer, or take a tool in hand"], ["Drag", "Turn your goblin"], ["Tab", "Back to work"]])
			_tell_good(_picked)
		"build":
			say_keys([["Click", "Hold it and start building"], ["Drag", "Put it on the hotbar below"], ["1 to 0", "Or point and press"], ["Tab", "Back to work"]])
			show_hotbar()
			tell_part("")
		_:
			say_keys([["Tab", "Back to work"]])


func opened(copies: Dictionary) -> void:
	_search.text = ""
	_fill_copies(copies)
	_notions.show_notions(hud.notions.call() if hud.notions.is_valid() else [])
	_choose_group(_group)
	_shown = 0
	show()
	if _goblin != null and hud.look_of_player.is_valid():
		GoblinLook.dress(_goblin, hud.look_of_player.call())
	if _portrait != null:
		_portrait.process_mode = Node.PROCESS_MODE_INHERIT


func closed() -> void:
	_search.release_focus()
	hide()
	if _portrait != null:
		_portrait.process_mode = Node.PROCESS_MODE_DISABLED


## Keys that only mean something while the bag is open. The search box would swallow them otherwise.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode in [KEY_TAB, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		hud.leave_wanted.emit()
	elif flip(key.physical_keycode):
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------ What you carry

func _make_pack() -> Control:
	var columns := _columns()
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 236
	left.add_theme_constant_override("separation", 4)
	columns.add_child(left)
	_portrait = _make_portrait()
	left.add_child(_portrait)
	_wearing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wearing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_wearing)
	var belt := GridContainer.new()
	belt.columns = 4
	belt.add_theme_constant_override("h_separation", 2)
	belt.add_theme_constant_override("v_separation", 2)
	for tool: Array in TOOLS:
		var pocket := Pocket.new(hud.pictures()["tool_" + tool[0]], "", Vector2(57, 57), 43.0)
		pocket.count.text = tool[1]
		pocket.count.add_theme_font_size_override("font_size", 13)
		_wire(pocket, "tool:" + tool[0])
		pocket.pressed.connect(func() -> void:
			if _has_tool(tool[0]):
				hud.tool_picked.emit(tool[0])
				_show_stock_now())
		belt.add_child(pocket)
		_tools[tool[0]] = pocket
	left.add_child(belt)

	var scroll := _scroll(ACROSS * 80.0 + 14.0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(scroll)
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", 3)
	scroll.add_child(middle)
	for group: Array in GOODS:
		middle.add_child(UiKit.heading(group[0], 20))
		var grid := GridContainer.new()
		grid.columns = ACROSS
		grid.add_theme_constant_override("h_separation", 2)
		grid.add_theme_constant_override("v_separation", 2)
		middle.add_child(grid)
		for good: Array in group[1]:
			var pocket := Pocket.new(hud.pictures()[good[1]], _good_name(good[0]), Vector2(78, 96), 50.0)
			_wire(pocket, good[0])
			grid.add_child(pocket)
			_goods[good[0]] = pocket
	_craft_button.focus_mode = Control.FOCUS_NONE
	_craft_button.pressed.connect(func() -> void: hud.craft_wanted.emit(_good_name(_picked) if not _picked.begins_with("tool:") else ""))
	_pack_sheet.actions.add_child(_craft_button)
	columns.add_child(_pack_sheet)
	return columns


## Pointing at a pocket tells about it. Clicking keeps the page on it.
func _wire(pocket: Pocket, id: String) -> void:
	pocket.mouse_entered.connect(_tell_good.bind(id))
	pocket.mouse_exited.connect(func() -> void: _tell_good(_picked))
	pocket.pressed.connect(func() -> void:
		_picked = id
		_tell_good(id))


## Your goblin, as others see it. Drag to turn it round.
func _make_portrait() -> SubViewportContainer:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size.y = 200
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.process_mode = Node.PROCESS_MODE_DISABLED
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	frame.add_child(view)
	_goblin = Goblin.new()
	view.add_child(_goblin)
	_goblin.go(Vector3.ZERO, _turn)
	for lamp: Array in [[Vector3(-38, 200, 0), Color(1.0, 0.82, 0.6), 1.5], [Vector3(-20, 30, 0), Color(0.6, 0.75, 1.0), 0.7]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		view.add_child(light)
	var camera := Camera3D.new()
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color(1.0, 0.92, 0.82)
	camera.environment.ambient_light_energy = 0.35
	camera.fov = 27
	camera.position = Vector3(0, 0.72, 3.3)
	view.add_child(camera)
	frame.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_turn += event.relative.x * 0.01
			_goblin.go(Vector3.ZERO, _turn))
	return frame


func _good_name(id: String) -> String:
	return MORE_ABOUT[id][0] if MORE_ABOUT.has(id) else Guide.SOURCES[id][0]


func _has_tool(tool: String) -> bool:
	if tool in Arms.ALL:
		return Arms.count(_stock, tool) != 0
	return not bool(_stock.get("gated", false)) or tool in hud.tools_unlocked or tool == "torch" and int(_stock.get("torches", 0)) > 0


## `stock` has what is left of each good after what the standing parts use up.
func show_stock(stock: Dictionary) -> void:
	_stock = stock
	var now := hash([stock, hud.tools_unlocked, hud.tool_in_hand, page])
	if visible and now != _shown:
		_shown = now
		_show_stock_now()


func _show_stock_now() -> void:
	var gated := bool(_stock.get("gated", false))
	for id: String in _goods:
		var pocket: Pocket = _goods[id]
		var amount := int(_stock.get(id, 0))
		pocket.visible = amount > 0 or id in BASICS or id == _picked
		pocket.set_empty(amount <= 0)
		pocket.count.text = _amount(id, gated)
	var worn: Array[String] = []
	for key: String in WORN:
		if int(_stock.get(key, 0)) > 0:
			worn.append(WORN[key])
	_wearing.text = "" if worn.is_empty() else "Wearing: " + ", ".join(worn)
	_wearing.visible = not worn.is_empty()
	for tool: String in _tools:
		_tools[tool].set_empty(not _has_tool(tool))
		_tools[tool].picture.texture = _tool_picture(tool)
		_tools[tool].count.add_theme_color_override("font_color", UiKit.GOLD if tool == hud.tool_in_hand else UiKit.SOFT)
	if page == "pack":
		_tell_good(_picked)
	elif page == "build":
		_show_costs()


func _amount(id: String, gated: bool) -> String:
	var amount := int(_stock.get(id, 0))
	if id == "stone":
		return "%.1f" % (amount / 1000.0) if amount > 0 else ""
	if id == "raw_ore" and gated:
		return "%d/%d" % [amount, World.ARMFUL]
	return str(amount) if amount > 0 else ""


func _tell_good(id: String) -> void:
	for other: String in _goods:
		_goods[other].choose(other == id)
	for other: String in _tools:
		_tools[other].choose("tool:" + other == id)
	if id.begins_with("tool:"):
		_tell_tool(id.trim_prefix("tool:"))
		return
	var gated := bool(_stock.get("gated", false))
	var recipes: Array = GoblinFactory.catalog().craft_recipes
	var lines: Array[String] = []
	if MORE_ABOUT.has(id):
		if MORE_ABOUT[id][1] != "":
			lines.append("Used for: %s." % MORE_ABOUT[id][1])
		lines.append("To get more: %s." % MORE_ABOUT[id][2])
	else:
		lines.assign(Array(Guide.about(id, recipes).split("\n")).slice(1))
	var amount := int(_stock.get(id, 0))
	var have := "You have %s" % (_amount(id, gated) if amount > 0 else "none")
	if id == "stone" and amount > 0:
		have += " m³"
	_pack_sheet.say(_goods[id].picture.texture, _good_name(id), have, "\n\n".join(lines))
	var used := recipes.any(func(recipe: Dictionary) -> bool: return int(recipe.get(id, 0)) > 0 or (recipe.extra_in as Dictionary).has(id))
	_craft_button.visible = used
	_craft_button.text = "What can I make with it?"


## A tool of the first tier is a stick with a stone on it, and looks it.
func _tool_picture(tool: String) -> Texture2D:
	var about: Array = TOOLS[TOOLS.find_custom(func(entry: Array) -> bool: return entry[0] == tool)]
	var crude := tool in ["dig", "fill", "axe"] and bool(_stock.get("gated", false)) and int(_stock.get(about[4] + "_tier", 0)) <= 1
	return hud.pictures()["tool_" + tool + ("_crude" if crude else "")]


func _tell_tool(tool: String) -> void:
	var about: Array = TOOLS[TOOLS.find_custom(func(entry: Array) -> bool: return entry[0] == tool)]
	var gated := bool(_stock.get("gated", false))
	var tier := int(_stock.get(about[4] + "_tier", 0)) if about[4] != "" else 0
	var title: String = about[2]
	var next := ""
	for recipe: Dictionary in GoblinFactory.catalog().craft_recipes:
		if about[4] != "" and recipe.tool_key == about[4] and gated:
			if int(recipe.tool_tier) == tier and not tool in ["level", "ramp"]:
				title = str(recipe.title).get_slice(" (", 0)
			elif int(recipe.tool_tier) > tier and next == "":
				next = str(recipe.title).get_slice(" (", 0)
		elif MADE_AS.get(tool, "") == recipe.id and not _has_tool(tool):
			next = str(recipe.title).get_slice(" (", 0)
	var has := _has_tool(tool)
	var lines: Array[String] = [about[3] if about[3] != "" else Arms.HINTS[tool].replace("  •  ", ".\n") + "."]
	if next != "":
		lines.append(("Next one up: %s." if has else "To get one, craft: %s.") % next)
	var state := "In your hand" if hud.tool_in_hand == tool else "Key %s. Click to take it in hand" % about[1] if has else "You don't have one yet"
	_pack_sheet.say(_tool_picture(tool), title, state, "\n\n".join(lines))
	_craft_button.visible = next != ""
	_craft_button.text = "Go to crafting"


# ------------------------------------------------------------ Parts to build with

func _make_build() -> Control:
	var whole := _columns()
	var page_box := VBoxContainer.new()
	page_box.add_theme_constant_override("separation", 8)
	page_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	whole.add_child(page_box)
	whole.add_child(_part_sheet)
	var columns := _columns()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_box.add_child(columns)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	_search.text_changed.connect(func(_words: String) -> void: _choose_group(_group))
	left.add_child(_search)
	var titles: Array = hud.CATEGORIES.map(func(category: Array) -> String: return category[0])
	_rail = Satchel.rail(titles + ["Your copies"], func(at: int) -> void:
		_search.text = ""
		_search.release_focus()
		_choose_group(at), 190)
	left.add_child(_rail)
	_nearby.focus_mode = Control.FOCUS_NONE
	_nearby.pressed.connect(_tell_nearby)
	left.add_child(_nearby)

	_part_scroll = _scroll(PARTS_ACROSS * 114.0 + 14.0)
	_part_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(_part_scroll)
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", 2)
	_part_scroll.add_child(middle)
	middle.add_child(_nothing)
	for category: Array in hud.CATEGORIES:
		var box := VBoxContainer.new()
		box.add_child(UiKit.heading(category[0], 20))
		var grid := GridContainer.new()
		grid.columns = PARTS_ACROSS
		grid.add_theme_constant_override("h_separation", 2)
		grid.add_theme_constant_override("v_separation", 2)
		box.add_child(grid)
		for kind: String in category[1]:
			var pocket := Pocket.new(hud.pictures()[kind], hud.PARTS[kind][0], Vector2(112, 122), 56.0)
			pocket.mouse_entered.connect(tell_part.bind(kind))
			pocket.mouse_exited.connect(_untell.bind(kind))
			pocket.pressed.connect(func() -> void: hud.part_picked.emit(kind))
			pocket.set_drag_forwarding(func(_at: Vector2) -> Variant: return Drag.start(pocket, kind, hud.pictures()[kind]), Callable(), Callable())
			grid.add_child(pocket)
			_parts[kind] = pocket
		middle.add_child(box)
		_groups.append(box)
	var copies := VBoxContainer.new()
	copies.add_child(UiKit.heading("Your copies", 20))
	_copies.add_theme_constant_override("h_separation", 2)
	_copies.add_theme_constant_override("v_separation", 2)
	_copies.custom_minimum_size.x = PARTS_ACROSS * 114.0
	copies.add_child(_copies)
	middle.add_child(copies)
	_groups.append(copies)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 2)
	page_box.add_child(bar)
	for i in hud.SLOT_KEYS.size():
		var pocket := Pocket.new(null, " ", Vector2(76, 76), 42.0)
		pocket.count.text = hud._key_name(hud.SLOT_KEYS[i])
		pocket.caption.add_theme_font_size_override("font_size", 12)
		pocket.caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		pocket.caption.get_parent().offset_left = 3
		pocket.caption.get_parent().offset_right = -3
		pocket.caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pocket.mouse_entered.connect(func() -> void: tell_part(hud.slots[i]))
		pocket.mouse_exited.connect(func() -> void: _untell(hud.slots[i]))
		pocket.pressed.connect(func() -> void:
			var held: String = hud.slots[i]
			if held.begins_with("bp:"):
				hud.copy_picked.emit(held.trim_prefix("bp:"))
			else:
				hud.part_picked.emit(held))
		pocket.set_drag_forwarding(func(_at: Vector2) -> Variant: return Drag.start(pocket, hud.slots[i], pocket.picture.texture),
				func(_at: Vector2, data: Variant) -> bool: return data is Dictionary and data.has("part"),
				func(_at: Vector2, data: Variant) -> void: hud.assign(data.part, i))
		bar.add_child(pocket)
		_hotbar.append(pocket)
	return whole


func _fill_copies(copies: Dictionary) -> void:
	_copied = copies
	for child in _copies.get_children():
		_copies.remove_child(child)
		child.queue_free()
	for copy: String in copies:
		var kind := "bp:" + copy
		var pocket := Pocket.new(hud.pictures().workbench, copy.capitalize(), Vector2(112, 122), 56.0)
		pocket.tooltip_text = "%d parts" % copies[copy].size()
		pocket.mouse_entered.connect(tell_part.bind(kind))
		pocket.mouse_exited.connect(_untell.bind(kind))
		pocket.pressed.connect(func() -> void: hud.copy_picked.emit(copy))
		pocket.set_drag_forwarding(func(_at: Vector2) -> Variant: return Drag.start(pocket, kind, hud.pictures().workbench), Callable(), Callable())
		_copies.add_child(pocket)
	if copies.is_empty():
		_copies.add_child(UiKit.label("None yet. Aim at something you built and press K to copy it.", 16, UiKit.SOFT))


## Shows one group, or whatever matches the search in all of them.
func _choose_group(at: int) -> void:
	_group = at
	var wanted := _search.text.strip_edges().to_lower()
	Satchel.mark_rail(_rail, at if wanted == "" else -1)
	var found := false
	for i in _groups.size():
		_groups[i].visible = i == at if wanted == "" else false
		if i >= hud.CATEGORIES.size():
			continue
		for kind: String in hud.CATEGORIES[i][1]:
			var says := ("%s %s" % [hud.PARTS[kind][0], hud.PARTS[kind][1]]).to_lower()
			_parts[kind].visible = wanted == "" or says.contains(wanted)
			if wanted != "" and _parts[kind].visible:
				_groups[i].show()
				found = true
	_nothing.visible = wanted != "" and not found
	_nothing.text = "Nothing matches \"%s\"." % _search.text.strip_edges()
	_part_scroll.scroll_vertical = 0


func _show_costs() -> void:
	_nearby.visible = hud.free_build and hud.bill_nearby.is_valid()
	for kind: String in _parts:
		var needs: Array = hud.costs(kind)
		_parts[kind].show_costs(needs.map(func(one: Array) -> Array: return [hud.pictures()[one[0]], one[2] if hud.free_build else one[1], one[2]]))
		var locked: bool = hud.is_unlocked.is_valid() and not bool(hud.is_unlocked.call(kind))
		_parts[kind].lock.visible = locked
		_parts[kind].set_empty(locked)
	tell_part(hud.pointed)


func show_hotbar() -> void:
	for i in _hotbar.size():
		var kind := str(hud.slots[i])
		var copy := kind.begins_with("bp:")
		_hotbar[i].picture.texture = hud.pictures()["workbench" if copy else kind]
		_hotbar[i].caption.text = kind.trim_prefix("bp:").capitalize() if copy else hud.PARTS[kind][0]


## Tells about the part pointed at, or the one in hand if that is none.
func tell_part(kind: String) -> void:
	hud.pointed = kind
	var about: String = kind if kind != "" else hud.chosen() if hud.chosen() != "" else "beam"
	for other: String in _parts:
		_parts[other].choose(other == hud.chosen())
	if about.begins_with("bp:"):
		var copy := about.trim_prefix("bp:")
		_tell_bill(copy.capitalize(), "A copy of something you built", "Click to take it in hand. M mirrors it.", GoblinFactory.bill_of(_copied[copy]) if _copied.has(copy) else {})
		return
	var key: String = hud._key_name(hud.SLOT_KEYS[hud.slots.find(about)]) if about in hud.slots else ""
	var lines: Array[String] = [hud.PARTS[about][1]]
	if hud.needs(about) != "":
		lines.append(hud.needs(about))
	var under := "On hotbar key %s" % key if key != "" else ""
	if hud.is_unlocked.is_valid() and not bool(hud.is_unlocked.call(about)):
		under = "Locked. Unlock the %s at the Camp Workbench" % Unlocks.title(GoblinFactory.part_kit(about))
	var rows: Array = []
	var needs: Array = hud.costs(about)
	if hud.free_build and not needs.is_empty():
		rows.append(UiKit.label("Free here. In a campaign it costs:", 15, UiKit.SOFT))
	for one: Array in needs:
		rows.append(Satchel.need(hud.pictures()[one[0]], Guide.SOURCES[one[0]][0], one[1], one[2], "To get more: %s." % Guide.SOURCES[one[0]][1], hud.free_build))
	_part_sheet.say(hud.pictures()[about], hud.PARTS[about][0], under, "\n\n".join(lines), rows)


## What everything standing around you would cost in a campaign, to plan one from a free build.
func _tell_nearby() -> void:
	var bill: Dictionary = hud.bill_nearby.call()
	var parts := int(bill.get("parts", 0))
	_tell_bill("Built around you", "%d part%s within %d m" % [parts, "" if parts == 1 else "s", Bill.NEAR],
			"Nothing stands here yet. Build something, then look again." if parts == 0 else "", bill)


func _tell_bill(title: String, under: String, words: String, bill: Dictionary) -> void:
	var rows: Array = []
	var lines: Array[String] = []
	if words != "":
		lines.append(words)
	if int(bill.get("parts", 0)) > 0:
		if hud.free_build:
			rows.append(UiKit.label("Free here. In a campaign it costs:", 15, UiKit.SOFT))
		for id: String in Guide.COSTS:
			if int(bill.get(id, 0)) > 0:
				rows.append(Satchel.need(hud.pictures()[id], Guide.SOURCES[id][0], int(_stock.get(id, 0)), int(bill[id]), "To get more: %s." % Guide.SOURCES[id][1], hud.free_build))
		lines.append_array(Array(Bill.text(bill, GoblinFactory.catalog().craft_recipes).split("\n")).slice(2))
	_part_sheet.say(hud.pictures().workbench, title, under, "\n".join(lines), rows)


func _untell(kind: String) -> void:
	if hud.pointed == kind:
		tell_part("")


# ------------------------------------------------------------ The handbook and the controls

func _make_book() -> Control:
	var texts: Array[Control] = []
	var pages := Handbook.pages()
	for one: Dictionary in pages:
		var words := UiKit.label(one.text, 17)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_theme_constant_override("line_spacing", -2)
		texts.append(words)
	var titles := pages.map(func(one: Dictionary) -> String: return one.title)
	_notions = NotionsPage.new(hud.pictures())
	titles.append("Scribbles")
	texts.append(_notions)
	return _leaves(titles, texts)


func _make_keys() -> Control:
	var lists: Array[Control] = []
	for group: Array in hud.CONTROLS:
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 5)
		for line: Array in group[1]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			var holder := HBoxContainer.new()
			holder.custom_minimum_size.x = 150
			holder.alignment = BoxContainer.ALIGNMENT_END
			holder.add_child(_cap(line[0]))
			row.add_child(holder)
			var does := UiKit.label(line[1], 17)
			does.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			does.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			does.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(does)
			list.add_child(row)
		lists.append(list)
	return _leaves(hud.CONTROLS.map(func(group: Array) -> String: return group[0]), lists)


## Subjects on the left and a sheet about the chosen one on the right.
func _leaves(titles: Array, contents: Array[Control]) -> Control:
	var columns := _columns()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var heading := UiKit.heading("", 28)
	column.add_child(heading)
	var scroll := _scroll(0.0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var inner := MarginContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("margin_right", 20)
	scroll.add_child(inner)
	for one: Control in contents:
		inner.add_child(one)
	var list: Array[VBoxContainer] = []  # So that the function below can reach what is made after it.
	var turn := func(at: int) -> void:
		for i in contents.size():
			contents[i].visible = i == at
		heading.text = titles[at]
		scroll.scroll_vertical = 0
		Satchel.mark_rail(list[0], at)
	list.append(Satchel.rail(titles, turn, 250))
	columns.add_child(list[0])
	var page_sheet := UiKit.boxed(column, "sheet")
	page_sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(page_sheet)
	turn.call(0)
	return columns


static func _columns() -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", 14)
	return made


static func _scroll(wide: float) -> ScrollContainer:
	var made := ScrollContainer.new()
	made.custom_minimum_size.x = wide
	made.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return made
