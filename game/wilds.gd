class_name Wilds
## The lie of the wider valley: bends for its roads and gorge, and the rivers that cut across it.
## Geo.trails() puts these in with its own lines, and Rust draws the ground through all of them.
## Every computer has to get the same ground, so this uses only + - * / and floor.

const Geo := preload("res://geo.gd")

## Rivers, each from its spring to its end. A point is x, the height of the water, z, and how deep
## it is there. It is shallow where a road fords it.
const RIVERS := [
	# Coldrush: meltwater off the mountain, down in steps and over the edge of the gorge.
	{"name": "Coldrush", "width": 6.0, "points": [
		Vector4(204, 60, -326, 0.7), Vector4(198, 47, -292, 0.8), Vector4(222, 43, -258, 0.8), Vector4(252, 31, -230, 0.8), Vector4(271, 25.8, -222, 0.35),
		Vector4(290, 20.6, -210, 0.35), Vector4(338, 15, -196, 0.8), Vector4(380, 12, -184, 0.8), Vector4(401, 9, -192, 0.8), Vector4(411, -32.0, -197, 1.0), Vector4(420, -32.2, -199, 1.0)]},
	# Blackwater: broad and slow through the western pines, then down a step and over a riffle into
	# the marsh. Its bed there, and Sootwater's at the other end, is a lip that holds the marsh in.
	{"name": "Blackwater", "width": 14.0, "points": [
		Vector4(-340, 24, -690, 1.3), Vector4(-286, 19, -520, 1.3), Vector4(-318, 14, -400, 1.3), Vector4(-206, 10, -300, 1.3), Vector4(-176, 6, -190, 1.3),
		Vector4(-112, 3.4, -90, 1.3), Vector4(-134, 1.0, 22, 0.5), Vector4(-112, -0.5, 96, 1.3), Vector4(-78, -2, 138, 1.3), Vector4(-52, -10, 156, 1.3),
		Vector4(4, -12.4, 196, 0.6), Vector4(28, -13.4, 246, 1.3), Vector4(72, -13.6, 266, 0.5), Vector4(92, -13.7, 260, 0.15), Vector4(106, -13.9, 255, 0.05)]},
	# The Roar: off the eastern hills and straight down the sink.
	{"name": "The Roar", "width": 5.0, "points": [
		Vector4(600, 34, 190, 0.7), Vector4(556, 26, 148, 0.7), Vector4(506, 17, 150, 0.7), Vector4(462, 11.5, 116, 0.7), Vector4(430, 8.6, 112, 0.7), Vector4(412, 7.6, 99, 0.8), Vector4(382, 7.3, 98, 0.3), Vector4(371, -45, 98, 0.3)]},
	# Sootwater: out of the marsh and through the southern woods in rapids.
	{"name": "Sootwater", "width": 9.0, "points": [
		Vector4(150, -13.98, 280, 0.03), Vector4(151, -13.98, 302, 0.03), Vector4(154, -14.6, 322, 1.0), Vector4(206, -15, 352, 1.0), Vector4(216, -16, 400, 1.0), Vector4(262, -25, 432, 1.0),
		Vector4(330, -26, 446, 1.0), Vector4(352, -28, 520, 1.0), Vector4(430, -36, 560, 1.0), Vector4(452, -38, 690, 1.0)]},
	# Veil Beck: across the far crag and over the edge beside the workshop.
	{"name": "Veil Beck", "width": 6.0, "points": [
		Vector4(880, 44, -388, 0.7), Vector4(800, 35, -330, 0.7), Vector4(726, 31, -318, 0.7), Vector4(668, 26.6, -236, 0.35), Vector4(604, 24.5, -196, 0.7), Vector4(590, 23.5, -140, 0.7),
		Vector4(572, 22, -106, 0.7), Vector4(568, -33.1, -94, 1.0), Vector4(566, -33.3, -80, 1.0)]},
]


## Points along a soft curve through some places, about `step` metres apart. It bows out a little
## to one side and then the other between them, so that no long stretch is straight.
static func bend(places: Array, step := 22.0, sway := 0.07) -> Array[Vector4]:
	var at: Array[Vector4] = []
	for place: Variant in places:
		at.append(place if place is Vector4 else Vector4(place.x, place.y, place.z, 0.0))
	var out: Array[Vector4] = [at[0]]
	for i in at.size() - 1:
		var a := at[i]
		var b := at[i + 1]
		var run := Vector2(b.x - a.x, b.z - a.z)
		var long := run.length()
		var before := at[i - 1] if i > 0 else a * 2.0 - b
		var after := at[i + 2] if i + 2 < at.size() else b * 2.0 - a
		# Tangents no longer than the stretch itself, so that a short one never loops.
		var lead := _toward(before, b, long)
		var trail := _toward(a, after, long)
		var bow := minf(long * sway, 9.0) * (1.0 if i % 2 == 0 else -1.0)
		var side := Vector2(-run.y, run.x) / maxf(long, 0.001)
		var parts := maxi(1, int(floorf(long / step + 0.5)))
		for part in range(1, parts + 1):
			if part == parts:
				out.append(b)
				continue
			var t := float(part) / parts
			var u := 1.0 - t
			var on := Vector2(a.x, a.z) * (u * u * (1.0 + 2.0 * t)) + Vector2(b.x, b.z) * (t * t * (3.0 - 2.0 * t)) \
					+ lead * (u * u * t) - trail * (t * t * u) + side * (bow * 16.0 * t * t * u * u)
			out.append(Vector4(on.x, a.y + (b.y - a.y) * t, on.y, a.w + (b.w - a.w) * t))
	return out


static func _toward(a: Vector4, b: Vector4, long: float) -> Vector2:
	var way := Vector2(b.x - a.x, b.z - a.z)
	return way * (long * 0.8 / maxf(way.length(), 0.001))


## A river's own ground: banks that hold it, and the bed it runs in.
static func river_lines(river: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := bend(river.points, 20.0, 0.1)
	for i in at.size() - 1:
		var a := at[i]
		var b := at[i + 1]
		if a.y - b.y < 15.0:  # A fall needs no banks.
			out.append({"from": Vector3(a.x, a.y + 0.7, a.z), "to": Vector3(b.x, b.y + 0.7, b.z), "width": river.width + 9.0, "tall": 0.0, "way": Geo.Way.GUIDE})
		# Wider here and narrower there, as the banks gave way.
		var wide: float = river.width * (0.8 + 0.4 * chance(i, int(river.width)))
		out.append({"from": Vector3(a.x, a.y - a.w, a.z), "to": Vector3(b.x, b.y - b.w, b.z), "width": wide, "tall": 0.7, "way": Geo.Way.CUT})
	return out


## What ValleyWater draws: the same bends, at the height of the water.
static func river_surfaces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for river: Dictionary in RIVERS:
		var points: Array[Vector3] = []
		for at in bend(river.points, 20.0, 0.1):
			points.append(Vector3(at.x, at.y, at.z))
		# Wide enough to run in under both banks, so that the land draws the shore.
		out.append({"width": river.width * 1.2 + 3.0, "points": points, "name": river.name})
	return out


## Where water lands after a long drop.
static func plunges() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for river: Dictionary in RIVERS:
		for i in river.points.size() - 1:
			if river.points[i].y - river.points[i + 1].y > 15.0:
				var foot: Vector4 = river.points[i + 1]
				out.append(Vector3(foot.x, foot.y, foot.z))
	return out + [Vector3(371, -44, 98)]  # The Roar, at the bottom of the sink.


## Buttresses of rock along a flat face, from one end to the other, standing out as far as `out`.
## They rise from `foot` to `drop` below the line, or to random heights under it.
static func crags(from: Vector3, to: Vector3, way: Vector3, tall: float, deep: float, salt: int, foot := -20.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var long := from.distance_to(to)
	var run := (to - from) / long
	var at := 0.0
	while at < long:
		var wide := 5.0 + chance(salt, 1) * 8.0
		var reach := deep * (0.2 + 0.8 * chance(salt, 2))
		var high := tall * (0.45 + 0.55 * chance(salt, 3)) if tall > 0.0 else -absf(foot) * 0.55 * chance(salt, 3) * chance(salt, 5)
		var low := from + run * at - way * 4.0
		var top := from + run * (at + wide) + way * reach
		out.append(Geo._block(Vector3(minf(low.x, top.x), foot, minf(low.z, top.z)), Vector3(maxf(low.x, top.x), from.y + high, maxf(low.z, top.z)), Geo.Soil.ROCK, 1.0, 1.4, 2.0, 2.0, 0.18))
		at += wide * (0.55 + 0.5 * chance(salt, 4))
		salt += 7
	return out


## A broken cliff from one end of a line to the other, in place of a straight wall: overlapping masses
## of rock, each as high and as far back as it likes, with leaning sides and a worn rim. None comes
## farther out than the line, apart from its foot, and they reach `deep` metres back from it.
static func bluffs(from: Vector3, to: Vector3, way: Vector3, deep: float, tall: float, salt: int, kind := Geo.Soil.ROCK, back := 3.5) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var long := from.distance_to(to)
	var run := (to - from) / long
	var at := 0.0
	while at < long:
		var wide := minf(8.0 + chance(salt, 1) * 9.0, long - at + 2.0)
		var near := from + run * at - way * (back * chance(salt, 2))
		var far := from + run * (at + wide) - way * deep
		var high := tall * (0.62 + 0.38 * chance(salt, 3))
		out.append(Geo._block(Vector3(minf(near.x, far.x), from.y - 6.0, minf(near.z, far.z)), Vector3(maxf(near.x, far.x), from.y + high, maxf(near.z, far.z)),
				kind, 1.0, 1.0 + chance(salt, 5), 2.6, 1.2 + 2.2 * chance(salt, 6), 0.12 + 0.3 * chance(salt, 7)))
		at += wide * (0.5 + 0.3 * chance(salt, 4))
		salt += 11
	return out


## Low rounded mounds strung along a line.
static func hummocks(from: Vector3, to: Vector3, wide: float, salt: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var long := from.distance_to(to)
	var at := 0.0
	while at < long:
		var half := Vector3(wide * (0.35 + 0.5 * chance(salt, 1)), 0, wide * (0.35 + 0.5 * chance(salt, 2)))
		var middle := from + (to - from) * (at / long)
		out.append(Geo._block(middle - half - Vector3.UP * 4.0, middle + half + Vector3.UP * (chance(salt, 3) * 0.7), Geo.Soil.GRASS, 0.8, 2.0))
		at += wide * (0.7 + 1.3 * chance(salt, 4))
		salt += 5
	return out


## The same number from 0 to 1 for the same two numbers, on every computer.
static func chance(a: int, b: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65536.0
