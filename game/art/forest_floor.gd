class_name ForestFloor
## What time and use have left on the ground: fallen leaves and needles under the trees, and how
## wet the roads are in each biome. Only for looks. land.gdshader draws it.

const Geo := preload("res://geo.gd")
const STEP := 2.0  # Metres between the points of the map of fallen leaves.
const WIDE := int((Forest.HIGH.x - Forest.LOW.x) / STEP)
const ROWS := int((Forest.HIGH.y - Forest.LOW.y) / STEP)
## How thickly leaves and needles lie under the trees of each biome, in the order of Biomes.NAMES.
const LITTER := [0.85, 1.2, 0.6, 0.6, 0.0, 0.6, 1.2, 0.35, 0.3, 0.4, 0.0, 0.0]
## The color of the mud on each biome's roads, as light from it, and how wet it is, from 0 to 1.
const MUD := [Color(0.36, 0.32, 0.29, 0.60), Color(0.34, 0.31, 0.27, 0.66), Color(0.27, 0.25, 0.22, 0.85), Color(0.36, 0.34, 0.33, 0.42),
	Color(0.36, 0.32, 0.29, 0.6), Color(0.35, 0.34, 0.34, 0.42), Color(0.31, 0.28, 0.25, 0.66), Color(0.34, 0.30, 0.28, 0.48),
	Color(0.62, 0.35, 0.22, 0.0), Color(0.29, 0.29, 0.30, 0.0), Color(0.62, 0.58, 0.50, 0.0), Color(0.50, 0.51, 0.54, 0.0)]
## Old oaks of the first areas, as x and z from the middle of each. view.gd plants them.
const OAKS := {"yard": [[-16.0, -2.5], [-13.0, 9.5], [11.0, -10.5], [10.8, 12.2]],
	"quarry": [[-15.5, 18.0], [-13.8, 21.0], [-24.8, 17.5], [22.5, 13.5]]}

static var _fallen: PackedByteArray  # Leaves, then needles, at every point of the map.
static var _map: ImageTexture


## Gives the ground its textures. The map of fallen leaves stays empty until the woods have grown.
static func dress(look: ShaderMaterial) -> void:
	if _map == null:
		_map = ImageTexture.create_from_image(Image.create_empty(WIDE, ROWS, false, Image.FORMAT_RG8))
	for slot: String in ["leaf_litter", "needle_litter", "road_mud"]:
		for map: String in ["albedo", "normal", "orm"]:
			look.set_shader_parameter("%s_%s" % [slot.get_slice("_", 1) if slot == "road_mud" else slot.get_slice("_", 0), map],
					load("res://art/textures/%s_%s.%s" % [slot, map, "webp" if map == "normal" else "jpg"]))
	look.set_shader_parameter("fallen", _map)
	look.set_shader_parameter("fallen_sheet", Vector4(Forest.LOW.x - STEP / 2.0, Forest.LOW.y - STEP / 2.0, WIDE * STEP, ROWS * STEP))
	var ways := Image.create_empty(Biomes.WIDE, Biomes.ROWS, false, Image.FORMAT_RGBA8)
	for row in Biomes.ROWS:
		for column in Biomes.WIDE:
			ways.set_pixel(column, row, MUD[Biomes.quick(Biomes.LOW.x + column * Biomes.STEP, Biomes.LOW.y + row * Biomes.STEP, 0)])
	look.set_shader_parameter("road_looks", ImageTexture.create_from_image(ways))


## Lets leaves and needles fall around every tree. Trees that are cut later leave theirs behind.
static func cover(places: PackedVector3Array, sizes: PackedFloat32Array, kinds: PackedByteArray) -> void:
	_fallen = PackedByteArray()
	_fallen.resize(WIDE * ROWS * 2)
	for site: String in OAKS:
		for oak: Array in OAKS[site]:
			_fall(Geo.origin(site).x + oak[0], Geo.origin(site).z + oak[1], 6.0, 1.0, 0)
	for i in places.size():
		var at := places[i]
		var much: float = LITTER[Biomes.quick(at.x, at.z, i)]
		var kind := kinds[i]
		if much > 0.0 and (kind < BiomeTrees.CHARRED or kind >= BiomeTrees.OAK):
			_fall(at.x, at.z, 3.6 + sizes[i] * 2.0, much, 0 if kind >= BiomeTrees.OAK else 1)
	if _map != null:
		_map.update(Image.create_from_data(WIDE, ROWS, false, Image.FORMAT_RG8, _fallen))


static func _fall(x: float, z: float, reach: float, much: float, kind: int) -> void:
	var u := (x - Forest.LOW.x) / STEP
	var v := (z - Forest.LOW.y) / STEP
	var far := reach / STEP
	for row in range(maxi(ceili(v - far), 0), mini(floori(v + far), ROWS - 1) + 1):
		for column in range(maxi(ceili(u - far), 0), mini(floori(u + far), WIDE - 1) + 1):
			var off := sqrt((column - u) * (column - u) + (row - v) * (row - v)) / far
			var slot := (row * WIDE + column) * 2 + kind
			_fallen[slot] = maxi(_fallen[slot], int(clampf((1.0 - off) * much, 0.0, 1.0) * 255.0))


## How much of the ground lies under leaves or needles at a place, from 0 to 1.
static func at(x: float, z: float) -> float:
	var column := roundi((x - Forest.LOW.x) / STEP)
	var row := roundi((z - Forest.LOW.y) / STEP)
	if _fallen.is_empty() or column < 0 or row < 0 or column >= WIDE or row >= ROWS:
		return 0.0
	var slot := (row * WIDE + column) * 2
	return smoothstep(0.25, 0.6, maxi(_fallen[slot], _fallen[slot + 1]) / 255.0)
