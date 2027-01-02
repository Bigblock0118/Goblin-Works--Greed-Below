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
