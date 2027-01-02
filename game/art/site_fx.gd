class_name SiteFx
## Smoke, fire and dust from flipbook pictures. One flat card per particle, so a handful is enough.

static var _looks: Dictionary = {}


static func smoke(at: Vector3, amount: int) -> CPUParticles3D:
	var p := _cards(_look("smoke", Color(0.46, 0.43, 0.40, 0.75), 8, 8, false), at, amount, 0.7)
	p.lifetime = 3.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.spread = 14.0
	p.gravity = Vector3(0.05, 0.22, 0.0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.7
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	p.scale_amount_curve = _curve(0.45, 1.6)
	p.color_ramp = _fade()
	return p


static func flame(at: Vector3) -> CPUParticles3D:
	var p := _cards(_look("flame", Color(0.85, 0.62, 0.45, 1.0), 16, 4, true), at, 5, 0.42)
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.1
	p.spread = 6.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.12
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.1
	p.color_ramp = _fade()
	return p


## Pale steam, spray and the mist off falling water.
static func mist(at: Vector3, amount: int) -> CPUParticles3D:
	var p := _cards(_look("smoke", Color(0.78, 0.83, 0.86, 0.45), 8, 8, false), at, amount, 1.4)
	p.lifetime = 2.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.0
	p.direction = Vector3(0.0, 1.0, 0.25).normalized()
	p.spread = 48.0
	p.gravity = Vector3(0.0, 0.2, 0.0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.9
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.7
	p.color_ramp = _fade()
	return p


## Low brown dust, for a crusher at work.
static func dust(at: Vector3) -> CPUParticles3D:
	var p := _cards(_look("smoke", Color(0.47, 0.41, 0.33, 0.55), 8, 8, false), at, 6, 0.6)
	p.lifetime = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.spread = 70.0
	p.gravity = Vector3(0.0, -0.08, 0.0)
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.45
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.1
	p.scale_amount_curve = _curve(0.5, 1.4)
	p.color_ramp = _fade()
	return p


static func _cards(look: Material, at: Vector3, amount: int, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(size, size)
	p.mesh = card
	p.material_override = look
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	p.amount = amount
	p.direction = Vector3.UP
	# Each particle plays its flipbook once over its life.
	p.anim_speed_min = 1.0
	p.anim_speed_max = 1.0
	p.visibility_range_end = 90.0
	return p


static func _look(picture: String, tint: Color, across: int, down: int, glows: bool) -> StandardMaterial3D:
	var key := "%s %s" % [picture, tint]
	if not _looks.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/site/%s.png" % picture)
		m.albedo_color = tint
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glows else BaseMaterial3D.SHADING_MODE_PER_VERTEX
		if glows:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		# Fade where a card meets the ground or a wall, so no hard line shows.
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 0.4
		m.particles_anim_h_frames = across
		m.particles_anim_v_frames = down
		m.particles_anim_loop = false
		_looks[key] = m
	return _looks[key]


static func _curve(from: float, to: float) -> Curve:
	var c := Curve.new()
	c.max_value = maxf(from, to)
	c.add_point(Vector2(0, from))
	c.add_point(Vector2(1, to))
	return c


static func _fade() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.65, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	return g
