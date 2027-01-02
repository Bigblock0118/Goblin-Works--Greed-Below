class_name Rain
extends MeshInstance3D
## Rain around the eye, or snow where it is cold, with splashes where it lands. One mesh, moved by
## its shader. Rays look up what stands in its way, so that it stays dry under a roof and in a cave.

const STREAKS := 5200
const SPLASHES := 900
const SIDE := 32  # Metres of the roof map, which repeats. The shader fills 26 m.
const RAYS := 24  # Cells of it looked up in a tick, so that all of it is new every 0.7 s.
const ABOVE := 30.0  # How far over the eye a roof is looked for.
const BELOW := 25.0

static var thick := 1.0  # The graphics setting changes this.
## What the player hears goes by these: a roof over the eye, and snow in place of rain.
static var roofed := false
static var cold := false

var _roofs := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RF)
var _shown := ImageTexture.create_from_image(_roofs)
var _next := 0
var _fallen := 0.0
var _snow := 0.0
var _look := look()


func _init() -> void:
	name = "Rain"
	_look.set_shader_parameter("roofs", _shown)
	mesh = drops()
	mesh.surface_set_material(0, _look)
	extra_cull_margin = 16384.0
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	gi_mode = GI_MODE_DISABLED
	visible = false


## Call every tick with how hard it rains, from 0 to 1, and how cold it is where the eye is.
func fall(much: float, freezing: bool, eye: Vector3, delta: float) -> void:
	var was := visible
	cold = freezing
	visible = much > 0.01
	if not visible:
		return
	_fallen = fmod(_fallen + delta, 3600.0)
	_snow = move_toward(_snow, float(cold), delta * 0.5) if was else float(cold)
	_look.set_shader_parameter("much", much * thick)
	_look.set_shader_parameter("snow", _snow)
	_look.set_shader_parameter("fallen", _fallen)
	look_up(eye, RAYS if was else SIDE * SIDE)
	roofed = roof_at(eye.x, eye.z) > eye.y + 0.2


## Finds what the rain lands on in the next few cells.
func look_up(eye: Vector3, cells: int) -> void:
	var space := get_world_3d().direct_space_state
	var corner := Vector2i(floori(eye.x), floori(eye.z)) - Vector2i.ONE * (SIDE / 2)
	for i in cells:
		_next = (_next + 1) % (SIDE * SIDE)
		var cell := corner + Vector2i(_next % SIDE, _next / SIDE)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(cell.x + 0.5, eye.y + ABOVE, cell.y + 0.5), Vector3(cell.x + 0.5, eye.y - BELOW, cell.y + 0.5))
		var hit := space.intersect_ray(ray)
		_roofs.set_pixel(posmod(cell.x, SIDE), posmod(cell.y, SIDE), Color(hit.position.y if hit else eye.y - 1000.0, 0, 0))
	_shown.update(_roofs)


func roof_at(x: float, z: float) -> float:
	return _roofs.get_pixel(posmod(floori(x), SIDE), posmod(floori(z), SIDE)).r


static func look() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load("res://art/rain.gdshader")
	return made


## Four corners for each streak and splash. COLOR is its luck, its turn, how hard it must rain for it,
## and whether it is a splash. UV2 is where it belongs.
static func drops() -> ArrayMesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 90
	var places := PackedVector3Array()
	var corners := PackedVector2Array()
	var spots := PackedVector2Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for i in STREAKS + SPLASHES:
		var spot := Vector2(luck.randf(), luck.randf())
		var color := Color(luck.randf(), luck.randf(), luck.randf(), float(i >= STREAKS))
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			places.append(Vector3.ZERO)
			corners.append(corner)
			spots.append(spot)
			colors.append(color)
		for k: int in [0, 1, 2, 0, 2, 3]:
			order.append(i * 4 + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = spots
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
