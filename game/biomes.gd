class_name Biomes
## Which kind of country each part of the valley is. Their borders wander and fade into each
## other. Every computer has to agree, so this uses only + - * / floor and sqrt.

enum { MEADOW, OAKWOOD, MARSH, MOUNTAIN, DEEP, CRAG, PINEWOOD, MOOR, CANYON, BURNT, STEAM, SNOW }

const NAMES := ["Camp Meadows", "Old Oakwood", "Bogmarsh", "Coal Mountain", "Glimmer Deep", "Runestone Crag",
	"Black Pinewood", "High Moor", "Rust Canyons", "Burnt Wood", "Steamfields", "Snowfields"]
## The middles of the biomes: x, z, how far each pushes its neighbours back, and which one it is.
## The Glimmer Deep is not here, because it lies under the others.
const PLACES := [
	[10, 10, 90, MEADOW], [165, 25, 90, MEADOW], [110, 110, 30, MEADOW], [255, 80, 40, MEADOW],
	[430, 10, 90, OAKWOOD], [350, -40, 40, OAKWOOD], [440, 180, 50, OAKWOOD],
	[140, 240, 90, MARSH], [30, 250, 60, MARSH], [250, 230, 30, MARSH],
	[130, -260, 110, MOUNTAIN], [110, -400, 60, MOUNTAIN], [240, -180, 40, MOUNTAIN],
	[520, -150, 80, CRAG], [720, -240, 110, CRAG], [850, -320, 90, CRAG],
	[-200, -60, 130, PINEWOOD], [-340, 60, 90, PINEWOOD], [-180, -230, 60, PINEWOOD],
	[330, -470, 130, MOOR], [560, -500, 110, MOOR], [330, -320, 40, MOOR],
	[730, 220, 130, CANYON], [800, 30, 80, CANYON], [600, 130, 50, CANYON], [760, 460, 90, CANYON],
	[240, 450, 110, BURNT], [440, 480, 110, BURNT], [330, 330, 40, BURNT],
	[-330, 360, 130, STEAM], [-120, 440, 100, STEAM], [-160, 240, 40, STEAM],
	[-280, -500, 130, SNOW], [-60, -560, 100, SNOW], [-400, -300, 50, SNOW],
]

## The color each gives its ground, as light from it, and how much of the ground takes that color.
const GROUND := [Color(0.07, 0.08, 0.03, 0.0), Color(0.040, 0.058, 0.020, 0.55), Color(0.036, 0.038, 0.024, 0.62), Color(0.088, 0.088, 0.084, 0.50), Color(0, 0, 0, 0),
	Color(0.066, 0.076, 0.092, 0.62), Color(0.056, 0.042, 0.026, 0.62), Color(0.084, 0.048, 0.062, 0.68), Color(0.150, 0.068, 0.038, 0.85),
	Color(0.064, 0.062, 0.061, 0.90), Color(0.205, 0.188, 0.148, 0.86), Color(0.300, 0.335, 0.385, 0.93)]
## What each does to the haze: its color, then how thick it is.
const AIR := [Color(1, 1, 1, 1), Color(0.92, 1.0, 0.84, 1.15), Color(0.94, 1.0, 0.86, 1.7), Color(1, 1, 1, 0.9), Color(1, 1, 1, 1),
	Color(0.94, 0.98, 1.08, 0.9), Color(0.84, 0.94, 0.98, 1.9), Color(1.0, 0.97, 1.02, 0.7), Color(1.14, 0.96, 0.82, 1.1),
	Color(1.02, 0.95, 0.90, 1.9), Color(1.08, 1.06, 0.98, 1.6), Color(1.10, 1.13, 1.18, 1.3)]
## How much undergrowth each has, from none to 1.
const GROWTH := [1.0, 1.0, 1.0, 0.7, 1.0, 0.7, 0.7, 1.0, 0.12, 0.10, 0.25, 0.06]
const LOW := Vector2(-512, -704)
const STEP := 16.0  # Metres between the places of the sheet.
const WIDE := 93
const ROWS := 89

static var _sheet: PackedByteArray  # The biome at every place of the sheet.
static var _tints: Image


static func _lay() -> void:
	_tints = Image.create_empty(WIDE, ROWS, false, Image.FORMAT_RGBAH)
	_sheet.resize(WIDE * ROWS)
	for row in ROWS:
		for column in WIDE:
			var here := mix(LOW.x + column * STEP, LOW.y + row * STEP)
			_sheet[row * WIDE + column] = here[0]
			var a: Color = GROUND[here[0]]
			var b: Color = GROUND[here[1]]
			var all: float = a.a * here[2] + b.a * (1.0 - here[2])
			var color: Color = a * (a.a * here[2]) + b * (b.a * (1.0 - here[2]))
			color = color / maxf(all, 0.001)
			color.a = all
			_tints.set_pixel(column, row, color)


## The tints of the whole valley as a picture for the ground shader.
static func tints() -> ImageTexture:
	if _sheet.is_empty():
		_lay()
	return ImageTexture.create_from_image(_tints)


## Quicker than at(), from the sheet, with a border so many metres ragged. `salt` picks the side.
static func quick(x: float, z: float, salt: int) -> int:
	if _sheet.is_empty():
		_lay()
	var column := int((x - LOW.x) / STEP + 0.5 + (Wilds.chance(salt, 31) - 0.5) * 1.6)
	var row := int((z - LOW.y) / STEP + 0.5 + (Wilds.chance(salt, 32) - 0.5) * 1.6)
	return _sheet[clampi(row, 0, ROWS - 1) * WIDE + clampi(column, 0, WIDE - 1)]


## What the air is like at a place.
static func air(at: Vector3) -> Color:
	var here := mix(at.x, at.z)
	return (AIR[here[0]] as Color) * here[2] + (AIR[here[1]] as Color) * (1.0 - here[2])


## The biome at a place, the one next to it, and how much of each there is there.
static func mix(x: float, z: float) -> Array:
	var u := x + (_lumps(x, z, 120.0, 21) - 0.5) * 110.0 + (_lumps(x, z, 31.0, 22) - 0.5) * 26.0
	var v := z + (_lumps(x, z, 120.0, 23) - 0.5) * 110.0 + (_lumps(x, z, 31.0, 24) - 0.5) * 26.0
	var near: Array[float] = []
	near.resize(NAMES.size())
	near.fill(INF)
	for spot: Array in PLACES:
		var dx: float = u - spot[0]
		var dz: float = v - spot[1]
		near[spot[3]] = minf(near[spot[3]], sqrt(dx * dx + dz * dz) - spot[2])
	var first := 0
	for i in near.size():
		if near[i] < near[first]:
			first = i
	var second := 1 if first == 0 else 0
	for i in near.size():
		if i != first and near[i] < near[second]:
			second = i
	return [first, second, clampf(0.5 + (near[second] - near[first]) / 50.0, 0.5, 1.0)]


static func at(x: float, z: float) -> int:
	return mix(x, z)[0]


## Soft lumps from 0 to 1, each about so wide.
static func _lumps(x: float, z: float, wide: float, salt: int) -> float:
	var u := (x + 2000.0) / wide
	var v := (z + 2000.0) / wide
	var i := int(u)
	var j := int(v)
	var a := u - i
	var b := v - j
	a = a * a * (3.0 - 2.0 * a)
	b = b * b * (3.0 - 2.0 * b)
	return lerpf(lerpf(Wilds.chance(i * 4096 + j, salt), Wilds.chance((i + 1) * 4096 + j, salt), a),
			lerpf(Wilds.chance(i * 4096 + j + 1, salt), Wilds.chance((i + 1) * 4096 + j + 1, salt), a), b)
