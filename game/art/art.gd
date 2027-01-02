class_name Art
## Materials, light and the natural land. What each part looks like is in models.gd.
## The style is described in docs/art-style.md.

const FOLDER := "res://art/materials/%s.tres"

static var _materials: Dictionary = {}
static var _font: Font
static var _theme: Theme


## Shared medieval serif typeface across HUD, menus, NPC bubbles and 3D wooden boards.
static func ui_font() -> Font:
	if _font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Constantia", "Times New Roman"])
		sf.font_weight = 600
		sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		_font = sf
	return _font


## Unified hewn-timber & brass UI theme.
static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = ui_font()
		_theme.default_font_size = 16
		var panel_style := StyleBoxFlat.new()
		panel_style.bg_color = Color(0.10, 0.075, 0.05, 0.90)
		panel_style.border_color = Color(0.46, 0.34, 0.20, 0.85)
		panel_style.set_border_width_all(2)
		panel_style.set_corner_radius_all(5)
		panel_style.set_content_margin_all(10)
		_theme.set_stylebox("panel", "PanelContainer", panel_style)
		var btn_norm := StyleBoxFlat.new()
		btn_norm.bg_color = Color(0.19, 0.14, 0.095, 0.94)
		btn_norm.border_color = Color(0.50, 0.37, 0.22, 0.85)
		btn_norm.set_border_width_all(2)
		btn_norm.set_corner_radius_all(4)
		btn_norm.set_content_margin_all(8)
		var btn_hov := btn_norm.duplicate() as StyleBoxFlat
		btn_hov.bg_color = Color(0.28, 0.205, 0.13, 0.96)
		btn_hov.border_color = Color(0.88, 0.68, 0.30, 1.0)
		var btn_dis := btn_norm.duplicate() as StyleBoxFlat
		btn_dis.bg_color = Color(0.12, 0.10, 0.08, 0.72)
		btn_dis.border_color = Color(0.30, 0.24, 0.18, 0.6)
		_theme.set_stylebox("normal", "Button", btn_norm)
		_theme.set_stylebox("hover", "Button", btn_hov)
		_theme.set_stylebox("pressed", "Button", btn_hov)
		_theme.set_stylebox("disabled", "Button", btn_dis)
		_theme.set_color("font_color", "Button", Color(0.95, 0.90, 0.78))
		_theme.set_color("font_hover_color", "Button", Color(1.0, 0.85, 0.48))
		_theme.set_color("font_disabled_color", "Button", Color(0.58, 0.52, 0.44))
		var le_style := StyleBoxFlat.new()
		le_style.bg_color = Color(0.08, 0.06, 0.04, 0.95)
		le_style.border_color = Color(0.46, 0.34, 0.20, 0.9)
		le_style.set_border_width_all(2)
		le_style.set_corner_radius_all(4)
		le_style.set_content_margin_all(6)
		_theme.set_stylebox("normal", "LineEdit", le_style)
		_theme.set_color("font_color", "LineEdit", Color(0.95, 0.90, 0.78))
		_theme.set_color("font_color", "Label", Color(0.95, 0.90, 0.78))
	return _theme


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
