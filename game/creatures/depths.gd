extends RefCounted
## How deep a place is, and so how dangerous. The zones are those of docs/map-plan.md, section 7.

const Geo := preload("res://geo.gd")

enum Zone { SAFE, TREMOR, DEEP, GREED }

const TREMOR_AT := 16.0  # Metres of cover over a place.
const DEEP_AT := 30.0
const GREED_AT := 60.0
## The scored quarry never has creatures.
const QUARRY_SIDE := 64.0
const QUARRY_FLOOR := -18.0

static var _blocks: Array[Dictionary] = []
static var _carves: Array[Dictionary] = []


## `practice` is a space that counts as deep wherever it is, for trying creatures out.
static func zone_at(at: Vector3, world: RefCounted = null, practice := AABB()) -> Zone:
	if practice.has_volume() and practice.has_point(at):
		return Zone.DEEP
	var off: Vector3 = at - Geo.origin("quarry")
	if absf(off.x) <= QUARRY_SIDE and absf(off.z) <= QUARRY_SIDE and at.y >= QUARRY_FLOOR:
		return Zone.SAFE
	# The land knows its own top once the valley's ground is joined up. Until then, work it out.
	var top: float = world.land_top(at.x, at.z) if world != null and world.has_method("land_top") else surface_y(at.x, at.z)
	var cover: float = top - at.y
	if cover < TREMOR_AT:
		return Zone.SAFE
	if cover < DEEP_AT:
		return Zone.TREMOR
	return Zone.DEEP if cover < GREED_AT else Zone.GREED


## Height of the highest untouched ground under the open sky. Below any ground if there is none.
static func surface_y(x: float, z: float) -> float:
	if _blocks.is_empty():
		for site: String in Geo.SITES:
			_blocks.append_array(Geo.land(site))
		_carves = Geo.carves()
	var tops: Array[Dictionary] = []
	for block in _blocks:
		if _over(block, x, z):
			tops.append(block)
	var y := -INF
	for block in tops:
		y = maxf(y, block.at.y + block.half.y)
	# Fall through each natural shaft to whatever is at its foot.
	for i in 16:
		var through := false
		for carve in _carves:
			if _over(carve, x, z) and _spans(carve, y - 0.1):
				y = carve.at.y - carve.half.y
				through = true
		if not through:
			return y
		if not tops.any(func(block: Dictionary) -> bool: return _spans(block, y - 0.1)):
			var next := -INF
			for block in tops:
				var top: float = block.at.y + block.half.y
				if top < y:
					next = maxf(next, top)
			y = next
	return y


static func _over(block: Dictionary, x: float, z: float) -> bool:
	return absf(x - block.at.x) <= block.half.x and absf(z - block.at.z) <= block.half.z


static func _spans(block: Dictionary, y: float) -> bool:
	return absf(y - block.at.y) <= block.half.y
