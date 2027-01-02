class_name Daylight
extends Node3D
## The sun, the sky and the air, and how they change through the day. Everything about the mood
## of the light is set here. `Art.light()` adds one to a scene.

const SUN_COLOR := Color(1.0, 0.90, 0.78)
const SUN_ENERGY := 2.5
## Each part of the day, as [night, dusk, day].
const SKY_TOP := [Color(0.100, 0.150, 0.250), Color(0.22, 0.26, 0.35), Color(0.215, 0.270, 0.335)]
const HORIZON := [Color(0.190, 0.245, 0.340), Color(0.60, 0.46, 0.37), Color(0.470, 0.500, 0.520)]
const CLOUD_LIT := [Color(0.260, 0.315, 0.410), Color(0.68, 0.51, 0.41), Color(0.575, 0.565, 0.545)]
const CLOUD_DARK := [Color(0.090, 0.115, 0.170), Color(0.25, 0.24, 0.28), Color(0.255, 0.272, 0.298)]
const AIR := [Color(0.130, 0.170, 0.245), Color(0.38, 0.335, 0.33), Color(0.285, 0.322, 0.358)]
const MIST := [Color(0.190, 0.235, 0.315), Color(0.46, 0.39, 0.365), Color(0.375, 0.400, 0.415)]
## Light from all around, so that no shadow goes black.
const FILL := [Color(0.56, 0.66, 0.84), Color(0.56, 0.51, 0.51), Color(0.53, 0.565, 0.60)]
const FILL_ENERGY := 2.1
const AIR_THICK := 0.0011
const MIST_THICK := 0.0052

var sun := DirectionalLight3D.new()
var env := Environment.new()
var _sky := ShaderMaterial.new()
var _mist: MeshInstance3D
var _shown := -1.0  # The time of day that the sky was last drawn for.
var _local := Color(1, 1, 1, 1)  # What the biome around the player does to the haze.
var _rain: Rain
var _wet := 0.0
var _grey := 0.0  # How overcast the sky was last drawn.
var _shade := 1.0  # 1 under the open sky, 0 deep underground.

static var _noise: NoiseTexture2D


func _init(outdoors := false) -> void:
	name = "Daylight"
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.48
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.light_angular_distance = 0.5  # Shadows soften with distance from what casts them.
	sun.light_indirect_energy = 1.3
	sun.light_volumetric_fog_energy = 0.18
	add_child(sun)
	if _noise == null:
		var heaps := FastNoiseLite.new()
		heaps.seed = 17
		heaps.frequency = 0.0045
		heaps.fractal_octaves = 7
		heaps.fractal_gain = 0.52
		_noise = NoiseTexture2D.new()
		_noise.width = 1024
		_noise.height = 1024
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = heaps
	_sky.shader = load("res://art/sky.gdshader")
	_sky.set_shader_parameter("heaps", _noise)
	env.sky = Sky.new()
	env.sky.sky_material = _sky
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.98
	env.tonemap_agx_contrast = 1.22
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.4
	env.ssao_power = 1.7
	env.ssao_light_affect = 0.0
	env.ssao_ao_channel_affect = 0.6
	env.ssil_radius = 6.0
	env.ssil_intensity = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_hdr_threshold = 1.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 0.9
	env.adjustment_color_correction = _grade()
	var world := WorldEnvironment.new()
	world.name = "WorldEnv"
	world.environment = env
	add_child(world)
	if outdoors:
		var quad := QuadMesh.new()
		var air := ShaderMaterial.new()
		air.shader = load("res://art/mist.gdshader")
		air.set_shader_parameter("banks", _noise)
		air.render_priority = Material.RENDER_PRIORITY_MIN  # Before water, smoke and glass.
		quad.material = air
		_mist = MeshInstance3D.new()
		_mist.name = "Mist"
		_mist.mesh = quad
		_mist.extra_cull_margin = 16384.0
		_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mist.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(_mist)
		_rain = Rain.new()
		add_child(_rain)
	set_quality("medium")
	show_time(0.36, false, 1000.0)


## Shade leans blue and light leans gold, as in the concept paintings.
static func _grade() -> GradientTexture1D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(0.0, 0.006, 0.016), Color(0.238, 0.248, 0.262), Color(0.612, 0.600, 0.584), Color(1.0, 0.992, 0.965)])
	var out := GradientTexture1D.new()
	out.gradient = ramp
	return out


func _process(delta: float) -> void:
	Wind.blow(delta, Time.get_ticks_msec() / 1000.0)


## What each quality setting pays for. Light that bounces off the land (SDFGI) is left out: it takes
## the place of FILL and turns the shade black.
func set_quality(quality: String) -> void:
	var low := quality == "low"
	var high := quality == "high"
	env.ssao_enabled = not low
	env.ssil_enabled = not low
	env.volumetric_fog_enabled = not low
	env.volumetric_fog_density = 0.0022
	env.volumetric_fog_albedo = Color(0.86, 0.90, 0.95)
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_length = 96.0
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.0
	env.ssr_enabled = high
	env.ssr_max_steps = 48
	RenderingServer.directional_shadow_atlas_set_size(2048 if low else 4096, true)
	# A finer map and blur, and shadows past 110 m, changed under 1% of the picture.
	RenderingServer.directional_soft_shadow_filter_set_quality(
			RenderingServer.SHADOW_QUALITY_SOFT_LOW if low else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	sun.directional_shadow_max_distance = 90.0 if low else 110.0
	Undergrowth.thick = 0.45 if low else (2.0 if high else 1.0)
	Rain.thick = 0.5 if low else 1.0
	FarGrowth.thick = 0.0 if low else (1.0 if high else 0.5)
	Land.material().set_shader_parameter("crack_deep", 0.0 if low else 0.28)
	Land.material().set_shader_parameter("litter_on", not low)
	Land.material().set_shader_parameter("mud_on", not low)
	Water.set_quality(quality)
	Land.material().set_shader_parameter("edges_on", not low)


## Which share of night, dusk and day a time has. Times run from 0 to 1 and noon is 0.5.
static func parts(time: float) -> Vector3:
	var day := 1.0
	if time >= 0.82:
		day = 1.0 - clampf((time - 0.82) / 0.08, 0.0, 1.0)
	elif time <= 0.16:
		day = clampf((time - 0.08) / 0.08, 0.0, 1.0)
	var dusk := clampf(exp(-pow((time - 0.82) / 0.06, 2.0)) + exp(-pow((time - 0.16) / 0.05, 2.0)), 0.0, 1.0)
	return Vector3(1.0 - day, dusk, day)


static func _mix(colors: Array, part: Vector3, warm: float) -> Color:
	return (colors[0] as Color).lerp(colors[2], part.z).lerp(colors[1], part.y * warm)


## Sets the light for a time of day. `delta` eases the change when somebody walks into a cave.
func show_time(time: float, in_cave: bool, delta: float, here := Vector3.ZERO) -> void:
	_local = _local.lerp(Biomes.air(here), 1.0 - exp(-0.7 * delta))
	var part := parts(time)
	# Only outdoors is there any weather.
	var rain := Weather.much(Weather.Kind.RAIN) if _mist != null else 0.0
	var fog := Weather.much(Weather.Kind.MIST) if _mist != null else 0.0
	var clear := Weather.much(Weather.Kind.CLEAR) if _mist != null else 0.0
	var grey := rain + fog * 0.6 - clear
	_shade = lerpf(_shade, 0.0 if in_cave else 1.0, 1.0 - exp(-6.0 * delta))
	sun.rotation_degrees = Art.sun_angles((time - 0.16) / 0.66)
	sun.light_color = Color(0.58, 0.72, 1.0).lerp(SUN_COLOR, part.z).lerp(Color(1.0, 0.63, 0.40), part.y * 0.75)
	sun.light_energy = lerpf(1.5, SUN_ENERGY, part.z) * lerpf(1.0, 0.8, part.y) * lerpf(0.14, 1.0, _shade) * (1.0 - rain * 0.62 - fog * 0.45 + clear * 0.12)
	env.ambient_light_color = _mix(FILL, part, 0.7)
	env.ambient_light_energy = FILL_ENERGY * lerpf(0.09, 1.0, _shade) * (1.0 - rain * 0.16)
	env.ambient_light_sky_contribution = 0.5 * _shade
	if _mist != null:
		_mist.visible = _shade > 0.02
		var from := sun.basis.z
		var air := _mix(AIR, part, 0.7).srgb_to_linear()
		var mist := _mix(MIST, part, 0.7).srgb_to_linear()
		var glow := sun.light_color.srgb_to_linear()
		RenderingServer.global_shader_parameter_set("haze_air", Vector4(air.r * _local.r, air.g * _local.g, air.b * _local.b, AIR_THICK * _shade * _local.a * (1.0 + rain * 2.2 + fog * 5.0 - clear * 0.45)))
		RenderingServer.global_shader_parameter_set("haze_mist", Vector4(mist.r * _local.r, mist.g * _local.g, mist.b * _local.b, MIST_THICK * _shade * (1.0 + part.y * 0.5) * (1.0 + rain * 0.5 + fog * 8.0 - clear * 0.7)))
		RenderingServer.global_shader_parameter_set("haze_sun", Vector4(glow.r, glow.g, glow.b, lerpf(0.03, 0.10, part.z) * (1.0 - rain * 0.8)))
		RenderingServer.global_shader_parameter_set("haze_sun_from", from)
		(_mist.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("even", fog * 0.85 + rain * 0.5)
		(_mist.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("drift", Vector2(time * 2.0, time * 1.1))
		var cold := Biomes.at(here.x, here.z) == Biomes.NAMES.size() - 1  # It snows in the Snowfields.
		_wet = move_toward(_wet, 0.0 if cold else Weather.soaked(), delta * 0.1)
		RenderingServer.global_shader_parameter_set("rained", _wet * _shade)
		var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
		if eye != null:
			_rain.fall(0.0 if in_cave else rain, cold, eye.global_position, delta)
	# Redrawing the sky relights the whole scene from it, so it moves in small steps.
	if absf(time - _shown) < 0.0008 and absf(grey - _grey) < 0.02:
		return
	_shown = time
	_grey = grey
	var heavy := clampf(grey, 0.0, 1.0)
	var bare := clampf(-grey, 0.0, 1.0)
	_sky.set_shader_parameter("cover", lerpf(lerpf(0.78, 1.25, heavy), 0.45, bare))
	_sky.set_shader_parameter("veil", clampf(rain * 0.7 + fog, 0.0, 1.0) * 0.96)
	_sky.set_shader_parameter("veil_color", _mix(AIR, part, 0.7).lerp(_mix(MIST, part, 0.7), fog * 0.45))
	_sky.set_shader_parameter("top", _mix(SKY_TOP, part, 0.5))
	_sky.set_shader_parameter("horizon", _mix(HORIZON, part, 0.75))
	_sky.set_shader_parameter("cloud_lit", _mix(CLOUD_LIT, part, 0.8).lerp(_mix(CLOUD_DARK, part, 0.7), heavy * 0.8))
	_sky.set_shader_parameter("cloud_dark", _mix(CLOUD_DARK, part, 0.7))
	_sky.set_shader_parameter("sun_color", sun.light_color)
	_sky.set_shader_parameter("sun_strength", lerpf(0.12, 0.6, part.z) * (1.0 - heavy * 0.8))
	_sky.set_shader_parameter("sun_from", sun.basis.z)
	_sky.set_shader_parameter("drift", Vector2(time * 0.9, time * 0.35))


## Underground the valley's air is left out. cave.gd brings its own, and asks for it here.
func show_air() -> void:
	if _mist != null:
		_mist.visible = true
