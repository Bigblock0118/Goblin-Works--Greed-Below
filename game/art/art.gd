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


## Late-afternoon quarry light: a warm low sun, cool shade and a little haze.
static func light(parent: Node) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	parent.add_child(sun)
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = Color(0.25, 0.43, 0.63)
	sky_look.sky_horizon_color = Color(0.78, 0.76, 0.68)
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
	env.fog_light_color = Color(0.72, 0.7, 0.64)
	env.fog_density = 0.002
	env.fog_sky_affect = 0.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	var world := WorldEnvironment.new()
	world.name = "WorldEnv"
	world.environment = env
	parent.add_child(world)
