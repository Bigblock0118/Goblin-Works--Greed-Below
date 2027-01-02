class_name UiKit
## The pieces every menu and the HUD are built from: stitched leather, oak planks, iron and brass
## fittings, canvas and the fonts. Use these instead of a StyleBoxFlat or a color of your own, and a new screen matches the rest.
## docs/art-style.md says which piece is for what. art/ui/make_ui.py draws the pictures.

## Text on wood, iron and canvas.
const TEXT := Color(0.87, 0.81, 0.69)
const SOFT := Color(0.70, 0.62, 0.50)
const GOLD := Color(0.84, 0.63, 0.29)
const GOOD := Color(0.58, 0.75, 0.41)
const BAD := Color(0.93, 0.51, 0.39)
const FAINT := Color(0.55, 0.50, 0.44)

const FOLDER := "res://art/ui/%s.png"
## Name -> corner (width, height), space inside (left and right, top and bottom), all in pixels on a 720p
## screen. The pictures are twice that size.
const PIECES := {
	"button": [Vector2(32, 10), Vector2(22, 5)],
	"button_hover": [Vector2(32, 10), Vector2(22, 5)],
	"button_pressed": [Vector2(32, 10), Vector2(22, 5)],
	"button_on": [Vector2(32, 10), Vector2(22, 5)],
	"button_disabled": [Vector2(32, 10), Vector2(22, 5)],
	"tag": [Vector2(14, 14), Vector2(12, 7)],
	"tag_brass": [Vector2(14, 14), Vector2(14, 8)],
	"slot": [Vector2(20, 20), Vector2(7, 6)],
	"slot_on": [Vector2(20, 20), Vector2(7, 6)],
	"row": [Vector2(10, 10), Vector2(10, 6)],
	"field": [Vector2(10, 10), Vector2(10, 6)],
	"paper": [Vector2(28, 28), Vector2(24, 13)],
	"track": [Vector2(8, 5), Vector2(0, 5)],
	"track_full": [Vector2(8, 5), Vector2(0, 5)],
	"bar": [Vector2(6, 10), Vector2(6, 10)],
	"bar_hover": [Vector2(6, 10), Vector2(6, 10)],
	"key": [Vector2(12, 10), Vector2(9, 2)],
	"satchel": [Vector2(48, 48), Vector2(38, 34)],
	"pocket": [Vector2(20, 20), Vector2(9, 8)],
	"pocket_hover": [Vector2(20, 20), Vector2(9, 8)],
	"pocket_on": [Vector2(20, 20), Vector2(9, 8)],
	"pocket_empty": [Vector2(20, 20), Vector2(9, 8)],
	"tab": [Vector2(24, 24), Vector2(20, 8)],
	"tab_hover": [Vector2(24, 24), Vector2(20, 8)],
	"tab_on": [Vector2(24, 24), Vector2(20, 8)],
	"sheet": [Vector2(28, 28), Vector2(24, 22)],
	"chip": [Vector2(10, 10), Vector2(9, 4)],
	"chip_short": [Vector2(10, 10), Vector2(9, 4)],
}

static var _font: Font
static var _heading: Font
static var _theme: Theme
static var _boxes: Dictionary = {}


## A picture stretched over a box: the corners keep their shape and what is between them repeats.
class Stretched extends StyleBox:
	var picture: Texture2D
	var corner := Vector2.ZERO
	var fits_height := false  # A plank shrinks as a whole, so the caps on its ends stay in proportion.
	var crest: Texture2D  # Sits on the middle of the top edge.

	func _draw(item: RID, rect: Rect2) -> void:
		var whole := picture.get_size() / 2.0
		var c := corner
		if fits_height:
			c *= rect.size.y / whole.y
		c = c.min(rect.size / 2.0)
		var middle := whole - corner * 2.0
		var from_x := [0.0, corner.x, whole.x - corner.x, whole.x]
		var from_y := [0.0, corner.y, whole.y - corner.y, whole.y]
		var at_x := _cuts(rect.position.x, rect.size.x, c.x, middle.x * c.x / maxf(corner.x, 1.0))
		var at_y := _cuts(rect.position.y, rect.size.y, c.y, middle.y)
		for row in at_y.size() - 1:
			var sy := 0 if row == 0 else (2 if row == at_y.size() - 2 else 1)
			for column in at_x.size() - 1:
				var sx := 0 if column == 0 else (2 if column == at_x.size() - 2 else 1)
				var to := Rect2(at_x[column], at_y[row], at_x[column + 1] - at_x[column], at_y[row + 1] - at_y[row])
				var from := Rect2(from_x[sx], from_y[sy], from_x[sx + 1] - from_x[sx], from_y[sy + 1] - from_y[sy])
				if to.size.x > 0.0 and to.size.y > 0.0:
					RenderingServer.canvas_item_add_texture_rect_region(item, to, picture.get_rid(), Rect2(from.position * 2.0, from.size * 2.0))
		if crest != null:
			var size := crest.get_size() / 2.0
			crest.draw_rect(item, Rect2(rect.position + Vector2((rect.size.x - size.x) / 2.0, -size.y * 0.45), size), false)

	## Where each strip starts: a corner, as many repeats as fit best, a corner.
	func _cuts(start: float, length: float, edge: float, period: float) -> Array[float]:
		var cuts: Array[float] = [start, start + edge]
		var inner := length - edge * 2.0
		var repeats := maxi(1, roundi(inner / maxf(period, 1.0)))
		for i in range(1, repeats + 1):
			cuts.append(start + edge + inner * i / repeats)
		cuts.append(start + length)
		return cuts


## The typeface for all text, also on boards and over heads in the world. It comes with the game, so it
## looks the same on every computer.
static func font() -> Font:
	if _font == null:
		var tags := TextServerManager.get_primary_interface()
		var cut := FontVariation.new()
		cut.base_font = load("res://art/ui/vollkorn.ttf")
		cut.variation_opentype = {tags.name_to_tag("wght"): 560}
		cut.opentype_features = {tags.name_to_tag("lnum"): 1, tags.name_to_tag("tnum"): 1}  # Numbers of one height and width.
		_font = cut
	return _font


static func heading_font() -> Font:
	if _heading == null:
		var cut := FontVariation.new()
		cut.base_font = load("res://art/ui/almendra_bold.ttf")
		cut.spacing_glyph = 1
		cut.fallbacks = [font()]
		_heading = cut
	return _heading


static func picture(name: String) -> Texture2D:
	return load(FOLDER % name)


## The look of one of PIECES, for a theme or a theme override. It is shared, so don't change it.
static func box(name: String) -> StyleBox:
	if not _boxes.has(name):
		var skin := Stretched.new()
		skin.picture = picture(name)
		skin.corner = PIECES[name][0]
		skin.fits_height = name.begins_with("button")
		if name == "slot_on":
			skin.crest = picture("pointer")
		var inside: Vector2 = PIECES[name][1]
		skin.content_margin_left = inside.x
		skin.content_margin_right = inside.x
		skin.content_margin_top = inside.y
		skin.content_margin_bottom = inside.y
		_boxes[name] = skin
	return _boxes[name]


static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = font()
		_theme.default_font_size = 16
		_theme.set_color("font_color", "Label", TEXT)
		_theme.set_constant("line_spacing", "Label", -5)  # The typeface is tall.
		_theme.set_stylebox("panel", "PanelContainer", box("satchel"))
		_theme.set_stylebox("panel", "TooltipPanel", box("tag"))
		for state: Array in [["normal", "button"], ["hover", "button_hover"], ["pressed", "button_on"], ["hover_pressed", "button_on"], ["disabled", "button_disabled"]]:
			_theme.set_stylebox(state[0], "Button", box(state[1]))
		var ring := StyleBoxFlat.new()  # Shows where the keyboard is.
		ring.draw_center = false
		ring.border_color = GOLD
		ring.set_border_width_all(2)
		ring.set_corner_radius_all(4)
		_theme.set_stylebox("focus", "Button", ring)
		_theme.set_stylebox("focus", "LineEdit", ring)
		_theme.set_color("font_color", "Button", TEXT)
		_theme.set_color("font_hover_color", "Button", Color(0.97, 0.91, 0.78))
		_theme.set_color("font_pressed_color", "Button", GOLD)
		_theme.set_color("font_hover_pressed_color", "Button", GOLD)
		_theme.set_color("font_focus_color", "Button", TEXT)
		_theme.set_color("font_disabled_color", "Button", FAINT)
		_theme.set_color("font_outline_color", "Button", Color(0.09, 0.055, 0.03))  # Keeps letters clear of the grain.
		_theme.set_constant("outline_size", "Button", 4)
		_theme.set_stylebox("normal", "LineEdit", box("field"))
		_theme.set_color("font_color", "LineEdit", TEXT)
		_theme.set_color("caret_color", "LineEdit", GOLD)
		_theme.set_stylebox("slider", "HSlider", box("track"))
		_theme.set_stylebox("grabber_area", "HSlider", box("track_full"))
		_theme.set_stylebox("grabber_area_highlight", "HSlider", box("track_full"))
		for state: Array in [["grabber", "knob"], ["grabber_highlight", "knob_hover"], ["grabber_disabled", "knob"]]:
			_theme.set_icon(state[0], "HSlider", _half(state[1]))
		for kind: String in ["VScrollBar", "HScrollBar"]:
			_theme.set_stylebox("scroll", kind, box("track") if kind == "HScrollBar" else _groove())
			_theme.set_stylebox("grabber", kind, box("bar"))
			_theme.set_stylebox("grabber_highlight", kind, box("bar_hover"))
			_theme.set_stylebox("grabber_pressed", kind, box("bar_hover"))
	return _theme


static func _groove() -> StyleBox:
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.05, 0.035, 0.025, 0.7)
	groove.set_corner_radius_all(5)
	groove.content_margin_left = 6
	groove.content_margin_right = 6
	return groove


## An icon at the size it is drawn for.
static func _half(name: String) -> Texture2D:
	var image := picture(name).get_image()
	if image.is_compressed():
		image.decompress()
	var icon := ImageTexture.create_from_image(image)
	icon.set_size_override(Vector2i(picture(name).get_size() / 2.0))
	return icon


static func label(text: String, size := 16, color := TEXT) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	return made


static func heading(text: String, size := 22, color := GOLD) -> Label:
	var made := label(text, size, color)
	made.add_theme_font_override("font", heading_font())
	return made


static func button(text: String, size := 17, tall := 40.0) -> Button:
	var made := Button.new()
	made.text = text
	made.custom_minimum_size.y = tall
	made.add_theme_font_size_override("font_size", size)
	return made


## Puts something inside one of PIECES.
static func boxed(inside: Control, piece := "tag") -> PanelContainer:
	var made := PanelContainer.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_stylebox_override("panel", box(piece))
	made.add_child(inside)
	return made


static func image(texture: Texture2D, size: Vector2) -> TextureRect:
	var made := TextureRect.new()
	made.texture = texture
	made.custom_minimum_size = size
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## A name, its value and a slider under them. Settings screens are made of these.
static func slider_row(title: String, slider: HSlider, value: Label, low: float, high: float, step: float) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.add_theme_constant_override("separation", 0)
	var top := HBoxContainer.new()
	var words := label(title)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.add_theme_font_size_override("font_size", 16)
	value.add_theme_color_override("font_color", SOFT)
	top.add_child(words)
	top.add_child(value)
	made.add_child(top)
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size.y = 24
	made.add_child(slider)
	return made


## Darkens what is behind a menu.
static func shade(strength := 0.5) -> ColorRect:
	var made := ColorRect.new()
	made.color = Color(0.035, 0.025, 0.02, strength)
	made.set_anchors_preset(Control.PRESET_FULL_RECT)
	return made
