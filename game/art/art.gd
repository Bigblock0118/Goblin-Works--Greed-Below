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


## The sun stays low all day, in the south-east through the working hours, so it rakes the
## quarry face. `day` runs from 0 at first light to 1 at last light.
static func sun_angles(day: float) -> Vector3:
	return Vector3(lerpf(-20.0, -34.0, sin(clampf(day, 0.0, 1.0) * PI)), lerpf(66.0, -24.0, day), 0.0)


## The light for pictures of items in the HUD. The valley has its own, in daylight.gd.
const SUN_ROTATION := Vector3(-42, 38, 0)
const SUN_COLOR := Color(1.0, 0.91, 0.78)
const SUN_ENERGY := 1.9


## The game's own light: a warm low sun, cool shade and haze. See daylight.gd. `outdoors` adds
## the mist that lies in the valley.
static func light(parent: Node, outdoors := false) -> Daylight:
	var day := Daylight.new(outdoors)
	parent.add_child(day)
	return day
