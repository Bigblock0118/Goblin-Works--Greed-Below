class_name TutorialLand
## The ground a campaign opens on, east of the yard: a cave in the hill, a glade under open sky, a gorge
## with two cuts across it, and the camp under its cliffs. None of it has a ruled edge. Hills and hollows
## are chains of round masses of uneven size along a winding line, so they run into one another.
## Positions are from the yard's middle. Between x = -10.5 and 11.5 the yard stays flat, for building.

const Geo := preload("res://geo.gd")
const START := Vector3(22.6, 0.1, 27.2)  # Where a campaign wakes up.
const CAMP := Vector3(18.5, 0.1, -8.6)
const CAVE := AABB(Vector3(13.0, -1.0, 20.4), Vector3(20.0, 7.0, 11.5))
const SHAPE := 2  # Count this up when the gorge changes so much that old saves no longer fit it.
const OLD_GORGE := AABB(Vector3(11.5, -40, -6.0), Vector3(24.5, 80, 42))
const CHUNK := 8.0  # Metres.

## Lines of hilltops: each place is [x, z, how wide, how high]. More are put in between.
const RIDGES := [
	# The hill over the cave, and its shoulders down to the glade.
	[[13.5, 21.0, 2.4, 9.0], [17.5, 21.5, 3.6, 10.2], [23.0, 22.5, 4.6, 12.0], [29.5, 22.0, 5.0, 11.0], [35.0, 20.0, 4.6, 12.5]],
	[[14.5, 27.0, 3.4, 10.5], [20.0, 28.5, 5.5, 13.5], [27.0, 27.5, 5.5, 12.4], [34.0, 27.0, 5.0, 13.5]],
	[[14.0, 33.0, 4.0, 11.5], [21.0, 34.0, 4.5, 13.0], [28.0, 33.5, 4.5, 11.8], [34.0, 33.0, 4.0, 13.0]],
	# East of the glade, then in to the gorge, where it leaves little room.
	[[31.5, 18.0, 4.4, 10.5], [32.5, 12.5, 4.0, 12.5], [29.2, 7.4, 4.0, 9.0], [24.4, 6.4, 2.7, 6.4], [25.6, 3.6, 3.0, 7.0], [24.6, 0.2, 2.9, 6.0], [25.2, -3.0, 2.8, 7.4], [24.5, -5.3, 1.8, 5.2]],
	[[34.5, 14.0, 4.5, 13.0], [33.5, 5.0, 5.0, 11.5], [30.0, -0.6, 4.4, 9.4], [33.0, -2.8, 3.0, 8.0]],
	# The camp's cliffs, north of the east gate and round to the yard's.
	[[32.8, -11.8, 3.2, 8.0], [31.0, -14.6, 3.4, 9.6], [29.2, -18.6, 3.6, 8.2], [26.0, -21.0, 3.2, 9.4], [21.6, -21.4, 3.1, 7.2], [17.0, -21.8, 3.0, 8.8], [12.0, -21.4, 3.2, 6.4]],
	[[35.0, -14.0, 4.0, 11.5], [33.0, -22.0, 5.0, 12.5], [26.0, -28.0, 5.5, 11.5], [18.0, -28.0, 5.0, 12.5], [11.0, -28.0, 5.0, 10.5]],
	# Between the yard and the gorge. It rises and falls, and gives way at the camp.
	[[14.4, 20.0, 2.6, 9.2], [14.6, 16.5, 3.0, 7.0], [14.3, 13.0, 1.7, 8.2], [14.0, 9.8, 2.5, 6.0], [14.8, 5.6, 1.9, 7.4], [14.5, 2.2, 2.9, 5.6], [14.5, -1.0, 1.8, 6.6], [13.2, -3.8, 1.8, 5.0], [13.0, -5.5, 1.35, 3.2]],
	# The yard's own cliffs, worn back in bays.
	[[8.0, -21.6, 3.4, 7.0], [1.0, -22.6, 3.6, 5.6], [-6.0, -21.4, 3.8, 8.0], [-13.0, -22.0, 3.6, 6.2], [-20.0, -20.0, 4.0, 7.4]],
	[[10.0, 23.2, 3.4, 8.0], [5.0, 21.2, 3.6, 5.4], [-1.0, 23.4, 4.0, 9.0], [-7.0, 20.9, 3.8, 6.0], [-14.0, 22.6, 4.4, 8.4], [-20.0, 18.0, 4.2, 6.0]],
	[[-21.5, 14.0, 3.6, 6.4], [-22.0, 7.0, 3.8, 5.2], [-21.4, 0.0, 3.6, 6.8], [-22.0, -7.0, 3.8, 5.4], [-21.5, -14.0, 3.8, 7.2]],
]
## Low heaps of what has come down from the walls.
const HEAPS := [
	[27.0, -4.8, 1.9, 2.4], [29.6, -10.6, 1.8, 1.9], [28.0, -14.6, 1.9, 1.6], [24.6, -18.2, 1.6, 1.3], [14.9, -18.6, 1.6, 1.2], [9.0, -18.8, 2.0, 1.2],
	[-17.6, 15.0, 2.2, 1.6], [-18.5, -9.0, 2.0, 1.2], [3.0, 19.8, 2.2, 1.4], [-10.0, 20.2, 2.4, 1.3],
]
## Hollows worn into the rock: places are [x, z, how wide], then the floor, the roof and how round.
const HOLLOWS := [
	{"floor": 0.0, "roof": 5.4, "round": 2.4, "at": [[19.0, 26.4, 3.8], [23.0, 25.8, 4.6], [26.6, 26.6, 3.8]]},  # The cave's vault.
	{"floor": 0.0, "roof": 3.7, "round": 1.6, "at": [[23.0, 27.0, 3.0], [18.0, 28.6, 2.4], [15.9, 26.6, 2.3]]},
	{"floor": 0.0, "roof": 3.3, "round": 1.5, "at": [[27.0, 27.0, 2.6], [30.2, 26.0, 2.2]]},
	{"floor": 0.0, "roof": 4.2, "round": 1.6, "at": [[22.4, 24.2, 2.6], [22.0, 22.9, 2.0]]},  # Toward the way out.
	{"floor": 0.0, "roof": 30.0, "round": 1.3, "at": [[21.6, 15.4, 2.5], [22.4, 12.6, 4.7], [18.6, 11.4, 3.6], [17.3, 8.6, 2.8]]},  # The glade.
	{"floor": 0.0, "roof": 30.0, "round": 1.3, "at": [[24.2, 13.6, 3.5], [27.0, 11.4, 2.9]]},
	{"floor": 3.6, "roof": 30.0, "round": 2.4, "at": [[19.6, 13.4, 5.0], [23.6, 12.2, 6.4], [27.6, 12.8, 3.9]]},  # Where its walls lean back.
]
## Ground underfoot: x, z, how wide, kind, how strongly. It only colors the hollows' floors, which are cut from rock.
const FLOORS := [
	[22.0, 11.5, 7.5, Geo.Soil.GRASS, 3], [21.4, 17.5, 3.4, Geo.Soil.EARTH, 3], [22.5, 26.5, 9.0, Geo.Soil.EARTH, 2], [22.6, 24.6, 3.5, Geo.Soil.GRAVEL, 2],
]


static func land() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in RIDGES.size():
		for top: Vector4 in _chain(RIDGES[r], r * 101, 0.62, 0.14):
			out.append(_mass(top.x, top.y, top.z, top.w, minf(top.z * 0.96, 3.4), Geo.Soil.ROCK, 1.0))
	out.append(_mass(18.7, 5.2, 1.6, 1.3, 1.28, Geo.Soil.EARTH, 0.6, -1.5))  # The mound that fills the ditch.
	for heap: Array in HEAPS:
		out.append(_mass(heap[0], heap[1], heap[2], heap[3], heap[2] * 0.95, Geo.Soil.ROCK, 0.9))
	for patch: Array in FLOORS:
		for i: int in patch[4]:
			out.append(_mass(patch[0], patch[1], patch[2], 0.0, 0.3, patch[3], 0.6, -1.0))
	return out


static func hollows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h in HOLLOWS.size():
		var hollow: Dictionary = HOLLOWS[h]
		for at: Vector4 in _chain(hollow.at, 900 + h * 37, 0.55, 0.1):
			out.append(_mass(at.x, at.y, at.z, hollow.roof, hollow.round, Geo.Soil.ROCK, 0.7, hollow.floor))
	return out


static func _mass(x: float, z: float, wide: float, top: float, round_by: float, kind: Geo.Soil, rough: float, foot := -20.0) -> Dictionary:
	return Geo._block(Vector3(x - wide, foot, z - wide), Vector3(x + wide, top, z + wide), kind, rough, round_by, wide * 0.32)


## Places along a line, as x, z, width and height, close enough to overlap and never quite in step.
static func _chain(at: Array, salt: int, apart: float, loose: float) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for i in at.size() - 1:
		var a := Vector4(at[i][0], at[i][1], at[i][2], at[i][3] if at[i].size() > 3 else 0.0)
		var b := Vector4(at[i + 1][0], at[i + 1][1], at[i + 1][2], at[i + 1][3] if at[i + 1].size() > 3 else 0.0)
		var steps := maxi(1, ceili(Vector2(b.x - a.x, b.y - a.y).length() / ((a.z + b.z) * apart)))
		for s in steps + (1 if i == at.size() - 2 else 0):
			var on := a.lerp(b, float(s) / steps)
			salt += 3
			on.z *= 1.0 + loose * (Wilds.chance(salt, 1) * 2.0 - 1.0)
			on.w *= 1.0 + loose * (Wilds.chance(salt, 2) * 2.0 - 1.0)
			out.append(on)
	return out


## True for a save from before the gorge had this shape.
static func is_old(session: Dictionary) -> bool:
	return not session.is_empty() and int(session.get("tutorial_land", 1)) < SHAPE


## What was dug, less what was dug in the old gorge: those pieces of its walls would stand in the new one.
static func without_old(dug: PackedByteArray) -> PackedByteArray:
	const ENTRY := 12 + 4096  # Where a chunk is, then its samples.
	var out := PackedByteArray()
	for from in range(0, dug.size(), ENTRY):
		var middle := (Vector3(dug.decode_s32(from), dug.decode_s32(from + 4), dug.decode_s32(from + 8)) + Vector3.ONE * 0.5) * CHUNK
		if not OLD_GORGE.has_point(middle - Geo.origin("yard")):
			out.append_array(dug.slice(from, from + ENTRY))
	return out
