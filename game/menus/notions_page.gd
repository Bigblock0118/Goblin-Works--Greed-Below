extends VBoxContainer
## The handbook's page of scribbles: each thing the goblin has worked out, drawn from the game's own
## picture of it, and half drawn while it is still only a notion. See thoughts.gd.

const UiKit := preload("res://art/ui.gd")
const SKETCH := preload("res://menus/sketch.gdshader")
const SIZE := Vector2(132, 132)
const NOTHING := "Nothing scribbled yet. Carry enough heavy things about and an idea will turn up."

var pictures: Dictionary


func _init(shown: Dictionary) -> void:
	pictures = shown
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## `notions` as thoughts.gd gives them.
func show_notions(notions: Array) -> void:
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	if notions.is_empty():
		add_child(_words(NOTHING, 17, UiKit.SOFT))
	for one: Dictionary in notions:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var drawing := UiKit.image(pictures.get(one.part), SIZE)
		var pencil := ShaderMaterial.new()
		pencil.shader = SKETCH
		pencil.set_shader_parameter("half_drawn", 1.0 if one.half else 0.0)
		drawing.material = pencil
		drawing.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(drawing)
		var beside := VBoxContainer.new()
		beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		beside.add_child(UiKit.heading(one.title, 22))
		beside.add_child(_words("\"%s\"" % one.words, 17, UiKit.TEXT if not one.half else UiKit.SOFT))
		beside.add_child(_words(one.under, 14, UiKit.SOFT))
		row.add_child(beside)
		add_child(row)


static func _words(text: String, size: int, color: Color) -> Label:
	var label := UiKit.label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
