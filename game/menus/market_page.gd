extends VBoxContainer
## The selling and the buying pages of the order board. What sells, and for how much, is in
## factory/rules/src/market.rs.

const Guide := preload("res://guide.gd")
## What the stock and the HUD's pictures don't call the same.
const PICTURES := {"planks": "timber", "crew": "camp_bell", "frames": "frame", "steel": "steel_ingot", "copper": "copper_ingot", "silver": "silver_ingot"}

var world
var send: Callable  # Takes a command. Returns why not, or "".
var pictures: Dictionary = {}
var said := UiKit.label("", 16, UiKit.BAD)


## The offers, a sheet for each buyer.
func show_selling() -> void:
	_empty()
	var market: Dictionary = world.market()
	if market.is_empty():
		add_child(_line("Nobody buys yet. Buyers come once the quarry has sent 20 ingots up to the rim.", 17, UiKit.TEXT, 560))
		return
	add_child(_line("Sell from the stores, or let a rim cart take what reaches the chests on the quarry rim. Every sale lowers that price for a while.", 15, UiKit.SOFT, 960))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	for buyer: int in Orders.BUYERS:
		var column := VBoxContainer.new()
		column.custom_minimum_size = Vector2(330, 0)
		column.add_theme_constant_override("separation", 4)
		column.add_child(UiKit.heading(Orders.BUYERS[buyer].name, 22))
		column.add_child(_line(Orders.BUYERS[buyer].wants, 15, UiKit.SOFT, 306))
		for offer: Dictionary in market.offers:
			if int(offer.buyer) == buyer:
				column.add_child(_offer(offer))
		row.add_child(UiKit.boxed(column, "tag"))


func _offer(offer: Dictionary) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.add_child(_image(offer.good, 32))
	var title := UiKit.label(name_of(offer.good), 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var worn: bool = int(offer.price) < int(offer.full)
	top.add_child(UiKit.label("%d coin%s" % [offer.price, ", was %d" % offer.full if worn else " each"], 15, UiKit.SOFT if worn else UiKit.GOLD))
	column.add_child(top)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 5)
	if offer.good != "planks":  # In the stores they are timber like any other.
		var have := UiKit.label("Have %d" % offer.have, 14, UiKit.SOFT)
		have.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(have)
		for count: int in [1, 5]:
			var button := UiKit.button("Sell %d" % count, 14, 28)
			button.disabled = int(offer.have) < count
			button.pressed.connect(_do.bind({"c": "sell", "offer": offer.offer, "n": count}))
			buttons.add_child(button)
	else:
		var hint := UiKit.label("From the rim only", 14, UiKit.SOFT)
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(hint)
	if offer.always != null:
		var always := UiKit.button("Rim cart: %s" % ("on" if offer.always else "off"), 14, 28)
		always.tooltip_text = "Sells every one of these that reaches a chest on the quarry rim."
		if offer.always:
			always.add_theme_stylebox_override("normal", UiKit.box("button_on"))
		always.pressed.connect(_do.bind({"c": "sell_always", "offer": offer.offer, "on": not offer.always}))
		buttons.add_child(always)
	column.add_child(buttons)
	return UiKit.boxed(column, "row")


## What coin buys.
func show_buying() -> void:
	_empty()
	var market: Dictionary = world.market()
	if market.is_empty():
		add_child(_line("Nobody sells to you yet. Traders come once the quarry has sent 20 ingots up to the rim.", 17, UiKit.TEXT, 560))
		return
	add_child(_line("Coin saves you a walk. It never buys a machine: those you have to earn.", 15, UiKit.SOFT, 960))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for supply: Dictionary in market.supplies:
		grid.add_child(_goods(supply.what, "%d %s" % [supply.count, name_of(supply.what).to_lower()], "", supply.price, market.coin))
	if int(market.hire) > 0:
		grid.add_child(_goods("crew", "Room for one more goblin", "Then ring the camp bell.", market.hire, market.coin))
	else:
		grid.add_child(_line("Nobody else wants the work.", 15, UiKit.SOFT, 300))


func _goods(what: String, title: String, more: String, price: int, coin: int) -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(306, 56)
	row.add_theme_constant_override("separation", 8)
	row.add_child(_image(what, 38))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", -4)
	words.add_child(UiKit.label(title, 16))
	if more != "":
		words.add_child(UiKit.label(more, 13, UiKit.SOFT))
	row.add_child(words)
	var button := UiKit.button("%d coin" % price, 15, 34)
	button.disabled = coin < price
	button.pressed.connect(_do.bind({"c": "buy", "what": what}))
	row.add_child(button)
	return UiKit.boxed(row, "chip")


func _do(command: Dictionary) -> void:
	said.text = send.call(command)


static func name_of(good: String) -> String:
	return Guide.SOURCES[good][0] if Guide.SOURCES.has(good) else good.capitalize()


func _image(what: String, across: float) -> Control:
	return UiKit.image(pictures.get(what, pictures.get(PICTURES.get(what, what))), Vector2(across, across))


func _empty() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _line(text: String, size: int, color: Color, wide: float) -> Label:
	var label := UiKit.label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = wide
	return label
