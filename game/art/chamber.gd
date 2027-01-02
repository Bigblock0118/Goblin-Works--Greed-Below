class_name Chamber
extends Node3D
## The collapsed chamber where a campaign starts: daylight through a crack over the rockfall, which shows
## the way out, and what the crew before left behind. Positions are from the yard's middle.

const Daylight := preload("res://art/daylight.gd")
const CRACK := Vector3(16.75, 2.82, 13.62)
const FLOOR := Vector3(15.75, 0.03, 16.1)
const SEAL := [Vector3(16.3, 1.2, 12.0), Vector3(16.3, 2.0, 12.0), Vector3(15.6, 1.4, 12.0), Vector3(17.0, 1.4, 12.0)]
const WARM := Color(1.0, 0.80, 0.52)
const SIDES := 18

var time: Callable  # The time of day, 0 to 1.
var is_dug: Callable  # (spot) -> true where there is no rock.
var _light := SpotLight3D.new()
var _dust := CPUParticles3D.new()
var _beam := ShaderMaterial.new()
var _gap := StandardMaterial3D.new()
var _shine := 1.0
var _open := false
var _wait := 0.0


func _init(time_now: Callable, dug: Callable, patches: Texture2D) -> void:
	name = "Chamber"
	time = time_now
	is_dug = dug
	_daylight(patches)
	_belongings()


func _daylight(patches: Texture2D) -> void:
	_beam.shader = preload("res://art/light_shaft.gdshader")
	_beam.set_shader_parameter("patches", patches)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		for corner: Array in [[i, 0], [i + 1, 1], [i, 1], [i, 0], [i + 1, 0], [i + 1, 1]]:
			var turn: float = TAU * corner[0] / SIDES
			var out := Vector3(cos(turn), 0, sin(turn))
			st.set_normal(out)
			st.set_uv(Vector2(float(corner[0]) / SIDES, corner[1]))
			st.add_vertex(CRACK + Vector3(out.x * 0.26, out.z * 0.07, 0) if corner[1] == 0 else FLOOR + out * Vector3(0.62, 0, 0.8))
	_show(st.commit(), _beam)
	# The gap itself: a ragged slit that is brighter than anything else in the dark.
	_gap.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gap.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := [Vector2(-0.34, 0.0), Vector2(-0.17, 0.07), Vector2(-0.04, 0.05), Vector2(0.1, 0.11), Vector2(0.22, 0.05), Vector2(0.36, 0.03),
		Vector2(0.2, -0.05), Vector2(0.06, -0.03), Vector2(-0.1, -0.09), Vector2(-0.22, -0.04)]
	for i in rim.size():
		for at: Vector2 in [Vector2.ZERO, rim[i], rim[(i + 1) % rim.size()]]:
			st.add_vertex(CRACK + Vector3(at.x, at.y, 0.0))
	_show(st.commit(), _gap)
	var kit := Shapes.new(hash("crack"))
	for i in 9:
		var turn := TAU * i / 9.0
		var size := 0.13 + 0.07 * absf(sin(i * 2.3))
		kit.stone(CRACK + Vector3(cos(turn) * 0.44, sin(turn) * 0.2, -0.02), Vector3(size * 1.3, size * 0.8, size), "quarry_rock", 0.5, 0.2, Basis(Vector3.BACK, turn), 3)
	_show(kit.build())
	_light.position = CRACK + Vector3(0, 0, 0.08)
	_light.look_at_from_position(_light.position, FLOOR)
	_light.spot_range = 5.5
	_light.spot_angle = 15.0
	_light.spot_attenuation = 0.5
	_light.light_color = WARM
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 18.0
	_light.distance_fade_length = 6.0
	add_child(_light)
	_dust.amount = 26
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.28, 0.28, 1.2)
	_dust.direction = Vector3(0.2, 1.0, 0.1)
	_dust.initial_velocity_min = 0.01
	_dust.initial_velocity_max = 0.05
	_dust.gravity = Vector3(0, -0.004, 0)
	_dust.scale_amount_min = 0.5
	var mote := QuadMesh.new()
	mote.size = Vector2(0.018, 0.018)
	_dust.mesh = mote
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.albedo_color = Color(WARM, 0.5)
	# Round and soft, and gone before one drifts into the eye.
	var blur := GradientTexture2D.new()
	blur.fill = GradientTexture2D.FILL_RADIAL
	blur.fill_from = Vector2(0.5, 0.5)
	blur.fill_to = Vector2(1.0, 0.5)
	blur.width = 32
	blur.height = 32
	blur.gradient = Gradient.new()
	blur.gradient.set_color(0, Color.WHITE)
	blur.gradient.set_color(1, Color(1, 1, 1, 0))
	look.albedo_texture = blur
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.5
	look.distance_fade_max_distance = 1.3
	_dust.material_override = look
	_dust.position = CRACK.lerp(FLOOR, 0.5)
	_dust.look_at_from_position(_dust.position, FLOOR)
	add_child(_dust)


## Three bedrolls for a crew of three, one of them never rolled up, and the days they counted.
func _belongings() -> void:
	var kit := Shapes.new(hash("crew 3"))
	for bed: Array in [[Vector3(15.3, 0.0, 18.9), 0.06, true], [Vector3(16.25, 0.0, 18.95), -0.05, true], [Vector3(17.05, 0.0, 18.8), 0.12, false]]:
		var at: Vector3 = bed[0]
		var along := Vector3(sin(bed[1]), 0, cos(bed[1])) * 0.62
		if bed[2]:
			# Cloth bulges between its ties, and the roll sags where it lies.
			var roll: Array[Vector2] = [Vector2(0, 0.0), Vector2(0.01, 0.1), Vector2(0.07, 0.13), Vector2(0.15, 0.1), Vector2(0.25, 0.135), Vector2(0.36, 0.14),
				Vector2(0.45, 0.1), Vector2(0.54, 0.125), Vector2(0.6, 0.095), Vector2(0.605, 0.0)]
			var across := Vector3(cos(bed[1] * 5.0), 0, sin(bed[1] * 5.0))
			kit.turned(at - across * 0.3 + Vector3(0, 0.11, 0.1), across, roll, "leather", 11, 0.02)
			for side: float in [-0.15, 0.15]:
				kit.hoop(at + across * side + Vector3(0, 0.11, 0.1), across, 0.115, 0.026, 0.016, "rope", 11)
		else:
			# Left as somebody got out of it: a hide mat, a blanket shoved down in folds, and a pack for a pillow.
			kit.bar(at - along + Vector3.UP * 0.02, at + along + Vector3.UP * 0.02, 0.6, 0.025, Vector3.UP, "leather", 0.02)
			for i in 9:
				var on: Vector3 = at - along * (0.95 - i * 0.13) + Vector3(0.03 * sin(i * 2.1), 0.045 + 0.02 * absf(sin(i * 1.7)), 0)
				var half := 0.3 + 0.03 * sin(i * 1.3)
				kit.stone(on, Vector3(half, 0.032 + 0.016 * absf(sin(i * 2.6)), 0.075), "red_cloth", 0.35, 0.16, Basis(Vector3.UP, bed[1] + 0.1 * sin(i * 1.9)), 4)
			kit.stone(at + along * 0.8 + Vector3.UP * 0.07, Vector3(0.22, 0.075, 0.13), "leather", 0.4, 0.14, Basis(Vector3.UP, 0.2), 4)
	# Tally marks on the prop by the rockfall: two weeks, and then no more.
	for i in 14:
		var x := 14.09 + (i % 5) * 0.045
		var y := 1.72 - floori(i / 5.0) * 0.17
		if i % 5 == 4:
			kit.bar(Vector3(14.07, y - 0.05, 14.325), Vector3(14.26, y + 0.05, 14.325), 0.012, 0.006, Vector3.BACK, "oak_end", 0.0)
		else:
			kit.bar(Vector3(x, y - 0.06, 14.325), Vector3(x + 0.008, y + 0.06, 14.325), 0.012, 0.006, Vector3.BACK, "oak_end", 0.0)
	_show(kit.build())


func _show(mesh: Mesh, look: Material = null) -> void:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	if look != null:
		shown.material_override = look
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.5
		_open = SEAL.any(func(spot: Vector3) -> bool: return is_dug.call(position + spot))
	var part := Daylight.parts(time.call())
	# Once the way is open, daylight comes in by the door.
	_shine = move_toward(_shine, 0.0 if _open else clampf(part.z + part.y * 0.4, 0.0, 1.0) * 0.94 + 0.06, delta * 0.5)
	_beam.set_shader_parameter("strength", _shine)
	_gap.albedo_color = Color(0.02, 0.02, 0.025).lerp(WARM * 1.5, _shine)
	_light.light_energy = 5.0 * _shine
	_light.visible = _shine > 0.01
	_dust.visible = _shine > 0.2
