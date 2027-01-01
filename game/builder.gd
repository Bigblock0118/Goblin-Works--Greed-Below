extends Node3D
## First-person building: aim, preview, place and remove.

const BuildModel := preload("res://build_model.gd")
const SAVE_PATH := "user://build.json"
const REACH := 8.0
const GRID := 0.25
const TURN := 15

var model: BuildModel
var player: CharacterBody3D
var camera: Camera3D

var kind := "deck"
var yaw := 0
var upright := false
var snap := true
var candidate: Dictionary = {}
var can_place := false
var aimed_id := 0
var message := ""

var _ghost := MeshInstance3D.new()
var _ghost_material := StandardMaterial3D.new()
var _hud := Label.new()


func _ready() -> void:
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost.material_override = _ghost_material
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghost)
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud.position = Vector2(12, 12)
	layer.add_child(_hud)
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	layer.add_child(crosshair)


func _physics_process(_delta: float) -> void:
	aim()
	_hud.text = "\n".join([
		"Timber: %d    Part: %s (cost %d)" % [model.timber_left(), kind, BuildModel.KINDS[kind].cost],
		"Angle: %d    %s    Snap: %s" % [yaw, "upright" if upright else "flat", "on" if snap else "off"],
		"1 beam  2 deck  |  Left click place  Right click remove",
		"Wheel/R turn  V upright  G snap  |  Ctrl+Z undo  Ctrl+Y redo",
		"F5 save  F9 load  |  WASD move  Space jump  Esc free mouse",
		message,
	])


## Works out where the selected part would go.
func aim() -> void:
	candidate = {}
	can_place = false
	aimed_id = 0
	_ghost.visible = false
	var from := camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH)
	ray.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	aimed_id = hit.collider.get_meta("part_id", 0)
	var size: Vector3 = BuildModel.KINDS[kind].size
	var turned := BuildModel.part_basis(yaw, upright)
	var normal: Vector3 = hit.normal
	# Push the part out along the surface so that it rests flush against it.
	var extent := (absf(normal.dot(turned.x)) * size.x + absf(normal.dot(turned.y)) * size.y
			+ absf(normal.dot(turned.z)) * size.z) / 2.0
	var at: Vector3 = hit.position + normal * extent
	if snap:
		for axis in 3:
			if absf(normal[axis]) < 0.5:
				at[axis] = snappedf(at[axis], GRID)
	candidate = {"kind": kind, "position": at, "yaw": yaw, "upright": upright}
	can_place = model.timber_left() >= int(BuildModel.KINDS[kind].cost) and not _overlaps(size, Transform3D(turned, at))
	var mesh := BoxMesh.new()
	mesh.size = size
	_ghost.mesh = mesh
	_ghost.global_transform = Transform3D(turned, at)
	_ghost_material.albedo_color = Color(0.3, 1.0, 0.4, 0.4) if can_place else Color(1.0, 0.25, 0.2, 0.4)
	_ghost.visible = true


func try_place() -> int:
	aim()
	if not can_place:
		message = "Can't place: blocked or not enough timber." if not candidate.is_empty() else "Nothing in reach."
		return 0
	message = ""
	return model.place(candidate)


func try_remove() -> bool:
	aim()
	return model.remove(aimed_id)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		match button.button_index:
			MOUSE_BUTTON_LEFT: try_place()
			MOUSE_BUTTON_RIGHT: try_remove()
			MOUSE_BUTTON_WHEEL_UP: yaw = posmod(yaw + TURN, 360)
			MOUSE_BUTTON_WHEEL_DOWN: yaw = posmod(yaw - TURN, 360)
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1: kind = "beam"
		KEY_2: kind = "deck"
		KEY_R: yaw = posmod(yaw + TURN, 360)
		KEY_V: upright = not upright
		KEY_G: snap = not snap
		KEY_Z:
			if key.ctrl_pressed:
				model.undo()
		KEY_Y:
			if key.ctrl_pressed:
				model.redo()
		KEY_F5: message = "Saved." if model.save_to(SAVE_PATH) else "Save failed."
		KEY_F9: message = "Loaded." if model.load_from(SAVE_PATH) else "No usable save found."


func _overlaps(size: Vector3, where: Transform3D) -> bool:
	var box := BoxShape3D.new()
	box.size = size - Vector3.ONE * 0.02  # Touching is allowed.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = where
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
