class_name Art
## Materials, light and the natural land. What each part looks like is in models.gd.
## The style is described in docs/art-style.md.

const FOLDER := "res://art/materials/%s.tres"

static var _materials: Dictionary = {}


## The typeface for all text, on the screen and on boards in the world.
static func ui_font() -> Font:
	return UiKit.font()


## The look of every menu and the HUD. The pieces are in ui.gd.
static func theme() -> Theme:
	return UiKit.theme()


## A material by name. A name with no material shows as bright pink and reports an error.
static func material(name: String) -> Material:
	if not _materials.has(name):
		if ResourceLoader.exists(FOLDER % name):
			_materials[name] = load(FOLDER % name)
		else:
			push_error("No material called '%s' in res://art/materials." % name)
			var missing := StandardMaterial3D.new()
			missing.albedo_color = Color.MAGENTA
			missing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_materials[name] = missing
	return _materials[name]


## Heaped grey cloud with gaps of blue, drawn over the sky.
static func _clouds() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 17
	noise.frequency = 0.008
	noise.fractal_octaves = 5
	var heaps := noise.get_seamless_image(1024, 512)
	var image := Image.create_empty(1024, 512, false, Image.FORMAT_RGBA8)
	for y in 512:
		for x in 1024:
			var thick := smoothstep(0.38, 0.75, heaps.get_pixel(x, y).r)
			var shade := lerpf(0.62, 0.30, smoothstep(0.55, 0.9, heaps.get_pixel(x, y).r))
			image.set_pixel(x, y, Color(shade, shade * 1.01, shade * 1.04, thick * smoothstep(0.52, 0.40, y / 512.0)))
	return ImageTexture.create_from_image(image)


## The sun stays low all day, in the south-east through the working hours, so it rakes the
## quarry face. `day` runs from 0 at first light to 1 at last light.
static func sun_angles(day: float) -> Vector3:
	return Vector3(lerpf(-30.0, -43.0, sin(clampf(day, 0.0, 1.0) * PI)), lerpf(58.0, -12.0, day), 0.0)


const SUN_ROTATION := Vector3(-42, 38, 0)
const SUN_COLOR := Color(1.0, 0.91, 0.78)
const SUN_ENERGY := 1.9
const HAZE_COLOR := Color(0.66, 0.69, 0.70)
const SKY_TOP := Color(0.31, 0.42, 0.55)
const SKY_HORIZON := Color(0.72, 0.74, 0.74)


## Late-afternoon quarry light: a warm low sun, cool shade and a little haze.
static func light(parent: Node) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = SUN_ROTATION
	sun.light_color = SUN_COLOR
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	parent.add_child(sun)
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = SKY_TOP
	sky_look.sky_horizon_color = SKY_HORIZON
	sky_look.sky_cover = _clouds()
	sky_look.ground_horizon_color = Color(0.62, 0.58, 0.5)
	sky_look.ground_bottom_color = Color(0.4, 0.36, 0.31)
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = sky_look
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = HAZE_COLOR
	env.fog_density = 0.002
	env.fog_sky_affect = 0.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	var world := WorldEnvironment.new()
	world.name = "WorldEnv"
	world.environment = env
	parent.add_child(world)
