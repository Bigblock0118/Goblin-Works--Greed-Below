extends CanvasLayer
## Hearts, the warning and the grub's strength. Hidden while there is no danger.

const Den := preload("res://creatures/den.gd")

const RED := Color(0.86, 0.25, 0.18)
const EMPTY := Color(0.2, 0.15, 0.12, 0.8)
const GOLD := Color(1.0, 0.77, 0.32)

var _row := HBoxContainer.new()
var _text := Label.new()
var _box := VBoxContainer.new()
var _hearts: Array[Polygon2D] = []
var _soot := TextureRect.new()


func _ready() -> void:
	layer = 3
	_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.offset_top = 96.0
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_row)
	_text.add_theme_font_override("font", Art.ui_font())
	_text.add_theme_font_size_override("font_size", 22)
	_text.add_theme_color_override("font_color", GOLD)
	_text.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03))
	_text.add_theme_constant_override("outline_size", 8)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_text)


## Blackens the edges of the view for a while, after a keg goes off too close.
func soot() -> void:
	if _soot.texture == null:
		var smear := GradientTexture2D.new()
		smear.fill = GradientTexture2D.FILL_RADIAL
		smear.fill_from = Vector2(0.5, 0.5)
		smear.fill_to = Vector2(1.0, 0.95)
		smear.gradient = Gradient.new()
		smear.gradient.offsets = PackedFloat32Array([0.25, 0.7, 1.0])
		smear.gradient.colors = PackedColorArray([Color(0.05, 0.04, 0.03, 0.0), Color(0.05, 0.04, 0.03, 0.75), Color(0.03, 0.025, 0.02, 0.97)])
		_soot.texture = smear
		_soot.stretch_mode = TextureRect.STRETCH_SCALE
		_soot.set_anchors_preset(Control.PRESET_FULL_RECT)
		_soot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_soot)
		move_child(_soot, 0)
	_soot.modulate.a = 1.0
	create_tween().tween_property(_soot, "modulate:a", 0.0, 5.0)


func _heart() -> Polygon2D:
	var shape := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24.0
		points.append(Vector2(16, 14) + Vector2(pow(sin(t), 3.0) * 13.0, -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) * 0.8))
	shape.polygon = points
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(34, 30)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shape)
	_row.add_child(holder)
	return shape


func show_danger(hearts: Array, most: int, seen: Dictionary, deep: bool, friend_down: bool) -> void:
	while _hearts.size() < most:
		_hearts.append(_heart())
	_row.visible = deep or hearts[0] < most
	for i in most:
		_hearts[i].color = RED if i < hearts[0] else EMPTY
	_text.text = words(hearts, seen, deep, friend_down)
	_text.visible = _text.text != ""


func words(hearts: Array, seen: Dictionary, deep: bool, friend_down: bool) -> String:
	if hearts[1] >= 0.0:
		return "You're down. A friend can help you up, or you wake at camp in %d s." % ceili(hearts[1])
	if friend_down:
		return "Your friend is down! Stand next to them and press E."
	if not deep:
		return ""
	if not seen.beasts.is_empty():
		var lines: Array = seen.beasts.map(func(beast: Dictionary) -> String:
			return "%s   %s" % [Den.KINDS[beast.kind].title, "I".repeat(beast.hp)] if beast.hp > 0 else "It's beaten!")
		return "\n".join(lines)
	if seen.warning >= 0.0:
		return "Something is coming through the rock: %d s" % ceili(seen.warning)
	if seen.pressure >= 50.0:
		return "Dust falls from the roof. Something is listening."
	return ""
