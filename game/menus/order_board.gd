extends CanvasLayer
## The order board: a letter from each buyer. The crew works on one order at a time and can swap
## whenever it likes, because what was handed over stays counted. Behind the letters are what the buyers
## pay for anything else, and what coin buys.

signal closed

const MarketPage := preload("res://menus/market_page.gd")
const ButtonPage := preload("res://menus/button_page.gd")
const PAGES := ["Orders", "Sell", "Buy", "Button Cart"]
const CART := 3

var world
var on_take: Callable  # Takes an order's number, or 0 to put it back. Returns why not, or "".

var send: Callable  # Takes a command. Returns why not, or "".
var pictures: Dictionary = {}  # The HUD's.
var page := 0

var _panel := Control.new()
var _market := MarketPage.new()
var _cart := ButtonPage.new()
var _title := UiKit.heading("Order Board", 28)
var _tabs: Array[Button] = []
var _coin := UiKit.label("", 17, UiKit.GOLD)
var _letters := HBoxContainer.new()
var _message := UiKit.label("", 16, UiKit.BAD)
var _shown := 0


func _ready() -> void:
	layer = 9
	_panel.theme = UiKit.theme()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	_panel.add_child(UiKit.shade())
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(middle)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	middle.add_child(UiKit.boxed(column, "satchel"))
	var top := HBoxContainer.new()
	_title.custom_minimum_size.x = 210
	top.add_theme_constant_override("separation", 8)
	top.add_child(_title)
	for i in PAGES.size():
		var tab := UiKit.button(PAGES[i], 16, 36)
		tab.custom_minimum_size.x = 110
		tab.pressed.connect(turn_to.bind(i))
		top.add_child(tab)
		_tabs.append(tab)
	_coin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coin.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_coin)
	var leave := UiKit.button("Close")
	leave.pressed.connect(close)
	top.add_child(leave)
	column.add_child(top)
	_letters.add_theme_constant_override("separation", 12)
	column.add_child(_letters)
	_market.add_theme_constant_override("separation", 10)
	column.add_child(_market)
	column.add_child(_cart)
	column.add_child(_message)
	column.add_child(_market.said)
	column.add_child(_cart.said)
	_panel.hide()


func is_open() -> bool:
	return _panel.visible


func open(at := 0) -> void:
	turn_to(at)
	_panel.show()


func close() -> void:
	_panel.hide()
	closed.emit()


func _process(_delta: float) -> void:
	# A friend may hand something over or pick an order meanwhile.
	if is_open() and _seen() != _shown:
		refresh()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if is_open() and key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_ESCAPE, KEY_TAB, KEY_E]:
		close()
		get_viewport().set_input_as_handled()


func turn_to(to: int) -> void:
	page = to
	_message.text = ""
	_market.said.text = ""
	_cart.said.text = ""
	refresh()


## Changes whenever something on the open page does.
func _seen() -> int:
	return hash([page, world.orders() if page == 0 else world.market() if page < CART else [world.button_cart(), world.unlocks()]])


func refresh() -> void:
	for i in _tabs.size():
		_tabs[i].add_theme_stylebox_override("normal", UiKit.box("button_on" if i == page else "button"))
	_shown = _seen()
	_coin.text = "%d coin" % int(world.stock().get("coin", 0)) if page != CART else ""
	_letters.visible = page == 0
	_market.visible = page in [1, 2]
	_cart.visible = page == CART
	_title.text = "Tolliver's Cart" if page == CART else "Order Board"
	if page == CART:
		_cart.world = world
		_cart.send = send
		_cart.pictures = pictures
		_cart.fill()
		return
	if page > 0:
		_market.world = world
		_market.send = send
		_market.pictures = pictures
		if page == 1:
			_market.show_selling()
		else:
			_market.show_buying()
		return
	for child in _letters.get_children():
		_letters.remove_child(child)
		child.queue_free()
	var orders: Array[Dictionary] = world.orders()
	if orders.is_empty():
		_letters.add_child(_line("Nothing pinned up yet. Buyers write once the quarry has sent 20 ingots up to the rim.", 17, UiKit.TEXT, 560))
	for order: Dictionary in orders:
		_letters.add_child(_letter(order))


func _letter(order: Dictionary) -> Control:
	var from := Orders.letter(order.id)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(306, 430)
	column.add_theme_constant_override("separation", 8)
	column.add_child(UiKit.heading(from.title, 22))
	column.add_child(_line("%s. %s." % [from.from, from.trade], 15, UiKit.SOFT))
	column.add_child(_line("\"%s\"" % from.says, 16, UiKit.TEXT))
	column.add_child(_line(from.how, 15, UiKit.SOFT))
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	column.add_child(_line("\n".join(Orders.counts(order)), 17, UiKit.GOOD if order.done else UiKit.GOLD))
	column.add_child(_line(("Paid: " if order.done else "Pays: ") + Orders.pay(order), 15, UiKit.TEXT))
	var button := UiKit.button("Filled" if order.done else "Put it back" if order.active else "Take this order")
	button.disabled = order.done
	button.pressed.connect(func() -> void:
		_message.text = on_take.call(0 if order.active else order.id)
		refresh())
	column.add_child(button)
	if order.active:
		button.add_theme_stylebox_override("normal", UiKit.box("button_on"))
		column.add_child(_line("Your crew is working on this one", 15, UiKit.GOLD))
		column.move_child(column.get_child(-1), 0)
	return UiKit.boxed(column, "sheet")


func _line(text: String, size: int, color: Color, wide := 306) -> Label:
	var label := UiKit.label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = wide
	return label
