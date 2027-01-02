extends RefCounted
## Every screen is built from the same pieces and fits a 1280 x 720 screen. Called from run_tests.gd.

const SCREEN := Rect2(-1, -1, 1282, 722)
const HudScene := preload("res://hud.gd")


static func run_all(suite: SceneTree) -> void:
	print("-- The look of the menus and the HUD")
	for piece: String in UiKit.PIECES:
		suite.check(ResourceLoader.exists(UiKit.FOLDER % piece), "the picture for '%s' exists" % piece)
	suite.check(UiKit.font().has_char("³".unicode_at(0)) and UiKit.font().has_char("°".unicode_at(0)), "the typeface has every sign the HUD uses")
	var settings := preload("res://menus/settings_manager.gd")
	var saved := ConfigFile.new()
	saved.set_value("input", "fov", 75.0)
	suite.check(settings.view_in(saved, 60.0) == 60.0, "a view nobody changed moves to the new narrower one")
	saved.set_value("input", "fov", 90.0)
	suite.check(settings.view_in(saved, 60.0) == 90.0, "a view somebody chose in an older game is kept")
	saved.set_value("input", "view", 66.0)
	suite.check(settings.view_in(saved, 60.0) == 66.0, "a newly chosen view wins over an older one")
	var window := SubViewport.new()
	window.size = Vector2i(1280, 720)
	suite.root.add_child(window)

	var menu: CanvasLayer = preload("res://menus/main_menu.gd").new()
	window.add_child(menu)
	menu.open(true)
	menu._continue_btn.show()
	for panel: String in ["_main_col", "_saves_panel", "_coop_panel", "_options_panel"]:
		menu._show_panel(menu.get(panel))
		await _fits(suite, menu._root, "main menu, " + panel.trim_prefix("_"))
	menu.queue_free()

	var pause: CanvasLayer = preload("res://menus/pause_menu.gd").new()
	window.add_child(pause)
	pause.set_open(true)
	await _fits(suite, pause._panel, "pause menu")
	pause.queue_free()

	var craft: CanvasLayer = preload("res://menus/workbench_menu.gd").new()
	window.add_child(craft)
	craft._panel.show()
	for group in craft.GROUPS.size():
		craft._choose_group(group)
		await _fits(suite, craft._panel, "crafting menu, " + craft.GROUPS[group])
	craft.queue_free()

	var hud: CanvasLayer = HudScene.new()
	window.add_child(hud)
	hud.open({"lift": {}, "bridge": {}})
	for page: String in ["pack", "build", "book", "keys"]:
		hud._inventory.turned.emit(page)
		await _fits(suite, hud._inventory, "inventory, page " + page)
	hud.cost_of_part = func(_kind: String) -> Array: return [["timber", 12, 2], ["flint", 20, 4], ["rope", 1, 2], ["fittings", 0, 2], ["mechanisms", 0, 2]]
	hud._inventory.turned.emit("build")
	hud._inventory.tell_part("trip_hammer")
	await _fits(suite, hud._inventory, "inventory with a long parts list")
	hud.close()
	hud.show_part("beam", "4 m")
	hud.show_quarry(true, 3, 60, 30, 61.0, {"bottleneck": "No quarry line built yet"})
	var guide := Node3D.new()
	window.add_child(guide)
	hud.show_tutorial({"chapter": "3 of 7", "title": "The washed-out ditch", "do": Tutorial.STEPS[7].do, "count": "1 / 3 filled, 12.5 m³ of earth and stone in hand", "toward": Vector3(3, 0, -40),
			"steps": [{"text": "Gather scraps", "done": true, "now": false}, {"text": "Craft a spade", "done": true, "now": false}, {"text": "Fill the ditch", "done": false, "now": true}, {"text": "Walk across", "done": false, "now": false}]}, guide)
	hud.show_stock({"gated": true, "power": true, "stone": 12500, "sticks": 4, "flint": 20, "fiber": 11, "raw_ore": 2, "iron": 1, "silk": 1, "ore": 60, "charcoal": 2, "rope": 1, "fittings": 2}, 12)
	hud.show_subtitle("quartermaster", "Oi! Ten ingots up the rim!")
	hud.show_prompts("Winch\nStalled: the load is too heavy.", "T: crank it", "")
	hud.show_bill("Built around you", "Within 40 m: 142 parts. In a campaign:\n210 timber, 64 flint, 31 rope, 88 iron fittings, 19 iron mechanisms\nFrom scratch: 229 timber, 64 flint, 62 reeds, 49 iron ingots\nKits to unlock once: Water & Wind Power, Winch, Lift & Steam, Gears & Heavy Forge, Auto-Miner, Mechanical Controls (38 timber, 10 iron ingots)\nStrengthening and silk cable are not counted.")
	await _fits(suite, hud._centre, "the HUD")
	hud.show_pin("Trip-Hammer", "4 timber\n4 flint")
	await suite.process_frame
	hud.show_bill("Built around you", "2 parts")
	suite.check(not hud._bill_box.get_global_rect().intersects(hud._pin_box.get_global_rect()), "a pinned recipe and the cost sheet stand clear of each other")
	hud.show_bill("", "")
	var jobs: Array = hud._sheet_jobs.get_children().map(func(line: Label) -> String: return line.text)
	suite.check(jobs == ["Done: Craft a spade", "Now: Fill the ditch  (3 of 4)", "Next: Walk across"], "the objective panel shows the job done, the one in hand and the next")
	var order: Rect2 = hud._quarry_box.get_global_rect()
	suite.check(not order.intersects(hud._stock_bar.get_global_rect()) and not order.intersects(hud._sheet_box.get_global_rect()), "the quarry order hides no stock and no tutorial")
	suite.check(not hud._dialogue_box.get_global_rect().intersects(hud._hint.get_parent().get_global_rect()) and not hud._about_box.visible, "speech hides no prompt")
	suite.check(hud._slot_boxes[0].get_theme_stylebox("panel") == UiKit.box("slot_on") and UiKit.box("slot_on").crest != null, "the slot in use has a pointer as well as a brass rim")
	hud._pin_box.visible = false
	for factor: float in [HudScene.SMALLEST, HudScene.LARGEST]:
		hud.set_size_factor(factor)
		hud.show_quarry(false, 3, 60, 30, 61.0)
		hud.show_stock({"gated": true, "power": true, "stone": 12500, "sticks": 4, "flint": 20, "fiber": 11, "raw_ore": 2, "iron": 1, "silk": 1, "ore": 60, "charcoal": 2, "rope": 1, "fittings": 2}, 12)
		await suite.process_frame
		hud.show_tutorial({"chapter": "3 of 7", "title": "The washed-out ditch", "do": Tutorial.STEPS[7].do, "count": "1 / 3 filled", "toward": Vector3(3, 0, -40)}, guide)
		await _fits(suite, hud._play, "the HUD at %d%% size" % roundi(factor * 100.0))
		suite.check(not hud._sheet_box.get_global_rect().intersects(hud._stock_bar.get_global_rect()), "and the stock bar does not cover the tutorial")
	hud.queue_free()
	window.queue_free()
	await suite.process_frame


static func _fits(suite: SceneTree, screen: Control, title: String) -> void:
	for i in 3:  # Text that wraps settles over a few frames.
		await suite.process_frame
	var out := ""
	for control: Control in screen.find_children("*", "Control", true, false):
		var clipped := false
		var above := control.get_parent()
		while above != screen and above != null:
			clipped = clipped or above is ScrollContainer
			above = above.get_parent()
		if (control is Button or control is Label or control is PanelContainer) and control.is_visible_in_tree() and not clipped and not SCREEN.encloses(control.get_global_rect()):
			out = "%s %s" % [control.get("text") if control.get("text") != null else control.name, control.get_global_rect()]
	suite.check(out == "", "%s fits the screen%s" % [title, "" if out == "" else ": " + out])
