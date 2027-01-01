extends CanvasLayer
## What the builder shows on screen: the parts bar, what the chosen part is for,
## and what can be done with whatever is under the crosshair.

const PARTS := {
	"beam": ["1", "Beam", "Posts, frames and arms. V stands it up, [ and ] change its length."],
	"deck": ["2", "Deck", "Floors, bridges and lift platforms. V stands it up as a wall or door."],
	"hinge": ["3", "Hinge", "Put it at an edge, then place a part against it. That part swings. V makes it swing like a door."],
	"ram": ["4", "Ram", "Pushes the part you place against its end, or powers a hinge within 4 m. Needs a waterwheel."],
	"winch": ["5", "Winch", "Put it up high. It lifts the deck or bin below it, or pulls a hinge open. Needs a waterwheel."],
	"wheel": ["6", "Waterwheel", "Powers every machine within 30 m. No connecting needed."],
	"miner": ["7", "Miner", "Digs ore from the quarry floor and passes it to a bin or crusher."],
	"crusher": ["8", "Crusher", "Crushes ore and passes it to a smelter."],
	"smelter": ["9", "Smelter", "Turns crushed ore and charcoal into ingots and passes them to a chest."],
	"chest": ["0", "Chest", "Holds finished ingots. E collects them."],
	"bin": ["B", "Bin", "Carries ore. On a lift or a powered hinge, it goes up when full and comes back empty."],
}
const CONTROLS := ["""BUILD
Number keys or B   choose a part
Left click   place        Right click   remove
Wheel or R   turn         V   stand up or lay flat
[ ]   length, or a part's setting
; '   deck width          G   snapping on or off
Ctrl+Z   undo             Ctrl+Y   redo

CONNECT AND MOVE
L   connect: press on one part, then the other
O   disconnect            T   move it, or send it back
P   all power on or off   I   fit a silk cable

COPY
F   select                N   group      U   ungroup
K   copy                  J   paste      H   next copy""", """WORLD
WASD   walk               Space   jump
E   use or collect

DIG
X   dig, hold to go on    C   fill
M   level to your feet    , .   size
Q   ramp: press at one end, then at the other

F1 yard   F2 quarry   F3 grove
F5 save   F9 load   F4 restart the quarry test
F6   build a finished example here
F7   change your goblin
Esc   free the mouse      Tab   close this"""]

var stock := Label.new()
var _prompt := Label.new()
var _about := Label.new()
var _controls := PanelContainer.new()
var _slots: Dictionary = {}
var _chosen := StyleBoxFlat.new()
var _plain := StyleBoxFlat.new()


func _ready() -> void:
	for look: StyleBoxFlat in [_plain, _chosen]:
		look.bg_color = Color(0.09, 0.07, 0.05, 0.7)
		look.set_corner_radius_all(4)
		look.set_content_margin_all(6)
	_chosen.bg_color = Color(0.62, 0.38, 0.12, 0.95)

	stock.position = Vector2(12, 10)
	_outline(stock, 15)
	add_child(stock)

	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(crosshair)

	_outline(_prompt, 17)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.offset_top = 28
	add_child(_prompt)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -10
	_outline(_about, 16)
	_about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_about)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 4)
	for kind: String in PARTS:
		var slot := Label.new()
		slot.text = "%s\n%s" % [PARTS[kind][0], PARTS[kind][1]]
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.custom_minimum_size.x = 76
		slot.add_theme_font_size_override("font_size", 13)
		bar.add_child(slot)
		_slots[kind] = slot
	bottom.add_child(bar)
	add_child(bottom)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	for column: String in CONTROLS:
		var text := Label.new()
		text.text = column
		text.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		text.add_theme_font_size_override("font_size", 15)
		columns.add_child(text)
	_controls.add_theme_stylebox_override("panel", _plain.duplicate())
	_controls.get_theme_stylebox("panel").bg_color.a = 0.92
	_controls.get_theme_stylebox("panel").set_content_margin_all(16)
	_controls.add_child(columns)
	_controls.position = Vector2(12, 40)
	_controls.hide()
	add_child(_controls)


static func title(kind: String) -> String:
	return PARTS[kind][1].to_lower() if PARTS.has(kind) else kind


func toggle_controls() -> void:
	_controls.visible = not _controls.visible


func show_part(kind: String, shape: String) -> void:
	for each: String in _slots:
		_slots[each].add_theme_stylebox_override("normal", _chosen if each == kind else _plain)
	_about.text = "%s\n%s" % [PARTS[kind][2], shape]


func show_prompt(text: String) -> void:
	_prompt.text = text


func _outline(label: Label, size: int) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
