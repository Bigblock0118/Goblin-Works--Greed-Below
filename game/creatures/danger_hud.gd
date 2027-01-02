extends CanvasLayer
## Hearts, the warning and the grub's strength. Hidden while there is no danger.

const Den := preload("res://creatures/den.gd")

var _row := HBoxContainer.new()
var _text := UiKit.label("", 19)
var _plate: PanelContainer
var _box := VBoxContainer.new()
var _hearts: Array[TextureRect] = []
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
	_box.theme = UiKit.theme()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plate = UiKit.boxed(_text, "tag_brass")
	_plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(_plate)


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


func _heart() -> TextureRect:
	var heart := UiKit.image(UiKit.picture("heart"), Vector2(34, 34))
	_row.add_child(heart)
	return heart


func show_danger(hearts: Array, most: int, seen: Dictionary, deep: bool, friend_down: bool) -> void:
	while _hearts.size() < most:
		_hearts.append(_heart())
	_row.visible = deep or hearts[0] < most
	for i in most:
		_hearts[i].texture = UiKit.picture("heart" if i < hearts[0] else "heart_lost")  # A lost one is cracked too.
	_text.text = words(hearts, seen, deep, friend_down)
	_plate.visible = _text.text != ""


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
	if seen.calm > 0.0:
		return "All quiet, for now."
	return ""
