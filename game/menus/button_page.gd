extends "res://menus/market_page.gd"
## Old Tolliver's page of the order board: what he takes for buttons, and what he sells for them.
## What either is worth is in factory/rules/src/tips.rs and unlocks.rs.


func fill() -> void:
	_empty()
	var cart: Dictionary = world.button_cart()
	var gated := bool(world.stock().get("gated", false))
	add_child(_line("\"Leave something nice. Take a button. I count them.\" The next button takes %d worth of goods, and he has %d so far." % [cart.takes, cart.tipped], 15, UiKit.SOFT, 1100))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 14)
	add_child(sides)
	sides.add_child(_tips(cart))
	sides.add_child(_shelf(cart, gated))


func _tips(cart: Dictionary) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 470
	column.add_theme_constant_override("separation", 3)
	column.add_child(UiKit.heading("Tip him", 22))
	for tip: Dictionary in cart.tips:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(_image(tip.name, 28))
		var words := UiKit.label(name_of(tip.name), 15)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		row.add_child(UiKit.label("worth %d" % tip.worth, 14, UiKit.GOLD))
		if tip.name == "planks":  # In the stores they are timber like any other.
			row.add_child(UiKit.label("From the rim only", 14, UiKit.SOFT))
		else:
			var have := UiKit.label("Have %d" % tip.have, 14, UiKit.SOFT)
			have.custom_minimum_size.x = 62
			have.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(have)
			for count: int in [1, 5]:
				var button := UiKit.button("Tip 1" if count == 1 else str(count), 14, 28)
				button.disabled = int(tip.have) < count
				button.pressed.connect(_do.bind({"c": "tip", "good": tip.good, "n": count}))
				row.add_child(button)
		var always := UiKit.button("Rim: %s" % ("on" if tip.always else "off"), 14, 28)
		always.custom_minimum_size.x = 78
		always.disabled = tip.always == null or not cart.rim
		always.tooltip_text = "Belts don't carry this." if tip.always == null else "He takes every one that reaches a chest on the quarry rim. The rim cart runs once 20 ingots have gone up."
		if tip.always:
			always.add_theme_stylebox_override("normal", UiKit.box("button_on"))
		always.pressed.connect(_do.bind({"c": "tip_always", "good": tip.good, "on": not tip.always}))
		row.add_child(always)
		column.add_child(UiKit.boxed(row, "row"))
	return UiKit.boxed(column, "tag")


func _shelf(cart: Dictionary, gated: bool) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	var title := UiKit.heading("On the shelves", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_theme_constant_override("separation", 6)
	top.add_child(_image("buttons", 30))
	top.add_child(UiKit.label("%d button%s" % [cart.buttons, "" if int(cart.buttons) == 1 else "s"], 17, UiKit.GOLD))
	column.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for group: Dictionary in world.unlocks():
		if Unlocks.WARES.has(int(group.kit)):
			grid.add_child(_ware(group, gated))
	return UiKit.boxed(column, "tag")


func _ware(group: Dictionary, gated: bool) -> Control:
	var ware: Dictionary = Unlocks.WARES[int(group.kit)]
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(246, 80)
	column.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_image(ware.image, 42))
	var title := UiKit.label(ware.title, 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var free := not gated and ware.has("hat")  # Free-Build has the parts already, and can try the hats on.
	if group.bought or group.open and not free:
		row.add_child(UiKit.label("Yours", 15, UiKit.GOOD))
	else:
		var price := int(group.goods[0][1])
		var button := UiKit.button("Free" if free else str(price), 15, 32)
		if not free:
			button.icon = pictures.buttons
			button.add_theme_constant_override("icon_max_width", 22)
			button.tooltip_text = "%d buttons" % price
		button.disabled = not free and int(group.goods[0][2]) < price
		button.pressed.connect(_do.bind({"c": "unlock_kit", "kit": group.kit}))
		row.add_child(button)
	column.add_child(row)
	column.add_child(UiKit.label(ware.why, 14, UiKit.SOFT))
	return UiKit.boxed(column, "chip")
