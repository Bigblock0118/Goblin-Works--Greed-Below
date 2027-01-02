extends Node3D
## Gets ready what first shows up in the middle of play: puffs of dust, blasts, weapons and creatures.
## The graphics card needs a moment to prepare the shader of anything it hasn't drawn before, and
## the game stands still for that moment. So this draws one example of each while the main menu is up
## or the game loads, in front of the camera but far too small to see. A hidden one isn't enough.
## Add an example here for any new effect that uses its own material or shape.

const ArmsModels := preload("res://creatures/arms_models.gd")
const ArmsView := preload("res://creatures/arms_view.gd")
const GrubView := preload("res://creatures/grub_view.gd")
const BeltView := preload("res://belt_view.gd")
const LegsView := preload("res://creatures/legs_view.gd")
const MarksView := preload("res://creatures/marks_view.gd")
const Library := preload("res://audio/library.gd")

const SIZE := 0.0005  # A creature is then a millimetre long, and a puff a tenth of that.
const AWAY := 4.0  # Metres in front of the camera.
const FRAMES := 30  # Frames that they stay, for what is prepared in the background.

var game: Node  # main.gd
var _steps: Array[Callable] = []
var _files: PackedStringArray = [GrubView.MODEL]
var _models: Dictionary = {}  # Kept, so that they are still loaded when a creature comes.
var _left := FRAMES
var _lamp := OmniLight3D.new()  # Lamplight takes other shaders, so they are drawn with and without.
var _smooth := -1  # The edge smoothing that the shaders were made for.


func _ready() -> void:
	_lamp.omni_range = 0.05
	_lamp.light_energy = 0.001
	_lamp.visible = false
	add_child(_lamp)
	for file: String in LegsView.MODELS.values():
		_files.append(file)
	for file in _files:
		ResourceLoader.load_threaded_request(file)
	# What the puffs of creatures, weapons and machines are made of.
	for look: String in ["gravel", "marsh_slime", "charcoal", "embers"]:
		_steps.append(func() -> void: _puff(Art.material(look), Models.smoke_puff()))
	_steps.append(func() -> void: _puff(ArmsView.fog(), Models.smoke_puff()))
	_steps.append(func() -> void: _puff(game.view.spark_look(), game.view.spark_mesh()))
	_steps.append(func() -> void: _tiny(game.view._make_puff_particles(Vector3.ZERO, false, 1)))
	_steps.append(func() -> void: _tiny(game.view._make_puff_particles(Vector3.ZERO, true, 1)))
	_steps.append(func() -> void: _tiny(SiteFx.flame(Vector3.ZERO)))
	_steps.append(func() -> void: _shape(Water.strip([[Vector3.ZERO, 1.0, 0.2], [Vector3(0, -1, 1), 1.0, 0.9]], 1), Water.look()))
	_steps.append(func() -> void: _shape(QuadMesh.new(), River.wake()))
	_steps.append(func() -> void: _tiny(Wading.drops()))
	_steps.append(func() -> void: add_child(Grime.mark(Grime.Kind.SOOT, Vector3.ZERO, 0.1)))
	_steps.append(func() -> void: _tiny(SiteFx.dust(Vector3.ZERO)))
	for look: String in ["sparks", "oak_end", "cut_stone"]:
		_steps.append(func() -> void:
			var chips := CraftShow.chips_of(look)
			chips.one_shot = false
			_tiny(chips)
			chips.emitting = true)
	_steps.append(func() -> void: _puff(Art.material("embers"), SphereMesh.new(), true))
	for kind: String in ["skillet", "lid", "boot", "worn_boot", "kettle", "jar", "keg", "slime"]:
		_steps.append(func() -> void: _shape(ArmsModels.mesh(kind)))
	_steps.append(func() -> void: _shape(CylinderMesh.new(), Art.material("rope")))
	_steps.append(func() -> void: _shape(QuadMesh.new(), Trees._swapping(Art.material("pine_bark"), Trees.FAR, false)))
	# What is built, and the travelling slats of a belt.
	_steps.append(func() -> void: _shape(Models.part("crusher", Vector3.ONE)))
	_steps.append(func() -> void: _shape(Models.tool("torch_item")))  # Flame and lantern glass.
	_steps.append(func() -> void: BeltView.add_slats(self, Transform3D.IDENTITY, 1.0))
	_steps.append(func() -> void: _shape(MarksView.cocoon(Vector3.ONE, 1)))
	for sound in Library.DEEP:
		_steps.append(func() -> void: game.sounds.stream_for(sound))


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var at := camera.global_transform
		global_transform = Transform3D(at.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * SIZE), at * Vector3(0, 0, -AWAY))
	if not _steps.is_empty():
		_steps.pop_front().call()
		return
	for file in _files:
		if not _models.has(file):
			if ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return
			_models[file] = ResourceLoader.load_threaded_get(file)
	if get_node_or_null("Grub") == null:
		_creature(GrubView.new(), "Grub")
		return
	for kind: String in LegsView.MODELS:
		if get_node_or_null(kind) == null:
			var legs := LegsView.new()
			legs.kind = kind
			_creature(legs, kind)
			return
	_left -= 1
	_lamp.visible = _left < FRAMES / 2
	if _left <= 0:
		visible = false
		set_process(false)


## Other edge smoothing needs other shaders. Call it when the settings change.
func again() -> void:
	if get_viewport().msaa_3d == _smooth:
		return
	_smooth = get_viewport().msaa_3d
	_left = FRAMES
	visible = true
	set_process(true)


func is_done() -> bool:
	return not is_processing()


## Creatures hide themselves until they are told where they are.
func _creature(body: Node3D, title: String) -> void:
	body.name = title
	add_child(body)
	body.visible = true
	for part: Node3D in body.find_children("*", "Node3D", true, false):
		part.visible = true


func _tiny(puff: CPUParticles3D) -> void:
	puff.local_coords = true
	add_child(puff)


func _puff(look: Material, mesh: Mesh, shadow := false) -> void:
	var puff := CPUParticles3D.new()
	puff.mesh = mesh
	puff.material_override = look
	puff.amount = 1
	puff.local_coords = true  # Loose in the world they would show at full size.
	if not shadow:
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)


func _shape(mesh: Mesh, look: Material = null) -> void:
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = look
	add_child(shape)
