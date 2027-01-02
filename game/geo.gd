extends RefCounted
## Fixed site layout and box maths. No scene nodes, so the simulation can use it alone.

const SITE_SPACING := 200.0
const SITES := ["yard", "quarry", "grove", "marsh", "mountain", "cavern", "workshop"]
const SITE_ORIGINS := {
	"yard": Vector3(0, 0, 0),
	"quarry": Vector3(200, 0, 0),
	"grove": Vector3(400, 0, 0),
	"marsh": Vector3(160, -14, 240),
	"mountain": Vector3(120, 48, -264),
	"cavern": Vector3(360, -42, 88),
	"workshop": Vector3(512, 24, -152),
}
const SPAWNS := [
	Vector3(0, 0.1, 2),
	Vector3(200, 0.1, 12),
	Vector3(400, 0.1, 10),
	Vector3(160, -13.3, 248),
	Vector3(120, 48.2, -256),
	Vector3(360, -45.7, 88),
	Vector3(512, 24.2, -144),
]
## Quarry floor area where a miner finds ore (local x/z).
const ORE_ZONE := Rect2(-8.0, -9.6, 16.0, 17.6)
## Ore outside the scored pit, which never runs out. This list is all there is to change to move or add a
## seam: the rules, the ground's colour and the loose rocks on top all follow it. `from` and `to` are
## corners measured from the site's origin. `pace` is how fast a miner works there next to the pit, where
## it digs 12 a minute. Only kind "iron" counts until miners can dig the rest.
## The lean seam lies past the scored area, in reach of a wheel in the creek. The deep ones start where
## the quarry stops being safe from what lives below.
const SEAMS: Array[Dictionary] = [
	{"name": "Lean Iron Seam", "kind": "iron", "site": "quarry", "from": Vector3(-14, -18, 27.5), "to": Vector3(2, 1.5, 35.5), "pace": 0.5},
	{"name": "Deep Iron Roots", "kind": "iron", "site": "quarry", "from": Vector3(-36, -60, -36), "to": Vector3(36, -18, 36), "pace": 1.5},
	{"name": "Iron Motherlode", "kind": "iron", "site": "quarry", "from": Vector3(-36, -88, -36), "to": Vector3(36, -60, 36), "pace": 2.0},
]
## What the land is made of, for the vertex colors that land.gdshader reads.
enum Soil { GRASS, ROCK, GRAVEL, EARTH }
## The camp benches that stand in the map, by site. They work like a field workbench.
const BENCHES := {"yard": Vector3(19.6, 0.5, -12.8), "quarry": Vector3(-13.2, 0.8, 15.5)}
const WEBS := 12
## What a line of trails() does. Path is a road, Guide only shapes the ground, Tunnel is dug out.
enum Way { PATH, GUIDE, TUNNEL, CUT }
## Nothing can be dug below this, so nobody can be below it either.
const BEDROCK := -88.0


static func origin(site: String) -> Vector3:
	return SITE_ORIGINS.get(site, Vector3.ZERO)


## The seams that never run out, in world metres, as the rules want them.
static func seams() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for seam in SEAMS:
		if seam.kind == "iron":
			var o := origin(seam.site)
			out.append({"name": seam.name, "from": o + seam.from, "to": o + seam.to, "pace": seam.pace})
	return out


static func site_at(at: Vector3) -> String:
	var best: String = "yard"
	var best_d2: float = INF
	for s: String in SITES:
		var o: Vector3 = SITE_ORIGINS[s]
		var dx: float = at.x - o.x
		var dz: float = at.z - o.z
		var d2: float = dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best = s
	return best


static func _box(at: Vector3, size: Vector3, tag := "", basis := Basis.IDENTITY) -> Dictionary:
	return {"xf": Transform3D(basis, at), "half": size / 2.0, "tag": tag}


## What people built into the site. The land itself comes from land().
static func static_boxes(site: String) -> Array[Dictionary]:
	var o := origin(site)
	var out: Array[Dictionary] = []
	if site == "yard":
		out.append(_box(o + Vector3(-7, 1, -8), Vector3(6, 2, 4), "ledge"))
		out.append(_box(o + Vector3(3, 1, -8), Vector3(6, 2, 4), "ledge"))
		# Steps up to the left ledge.
		var slope := atan(2.0 / 4.0)
		out.append(_box(o + Vector3(-7, 0.91, -4.05), Vector3(2, 0.2, 4.5), "steps", Basis(Vector3.RIGHT, slope)))
	elif site == "quarry":
		var slope := atan(12.0 / 18.0)
		out.append(_box(o + Vector3(13.5, 5.91, -1.05), Vector3(3, 0.2, 21.65), "ramp", Basis(Vector3.RIGHT, slope)))
	elif site == "grove":
		out.append(_box(o + Vector3(0, 0.5, 0), Vector3(2, 1, 1), "bench"))
		for i in WEBS:
			var at := Vector3(-11 + (i % 6) * 4.4, 0.6, -6 - (i / 6) * 5.0)
			out.append(_box(o + at, Vector3(0.8, 1.2, 0.8), "web:%d" % i))
	return out


static func _block(from: Vector3, to: Vector3, kind: Soil, rough: float, round_by: float) -> Dictionary:
	return {"at": (from + to) / 2.0, "half": (to - from) / 2.0, "kind": kind, "rough": rough, "round": round_by}


## The land before anyone digs, as solid blocks that Rust melts into one worn surface.
## Let blocks overlap, and carry on well underground, or a crack opens between them.
static func land(site: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if site == "quarry":
		# Main floor slab with a carved western river gorge channel (X = -24.0 .. -16.8).
		out.append(_block(Vector3(-17.4, -20, -36), Vector3(36, 0, 36), Soil.GRASS, 0.9, 0.25))
		out.append(_block(Vector3(-24.5, -20, -36), Vector3(-16.8, -1.35, 36), Soil.GRAVEL, 0.7, 0.3))
		# Western gorge bank & stepped sheer limestone cliffs.
		out.append(_block(Vector3(-36, -20, -36), Vector3(-23.2, 0.6, 36), Soil.ROCK, 0.9, 0.45))
		out.append(_block(Vector3(-36, -20, -36), Vector3(-25.5, 5.5, 36), Soil.ROCK, 1.0, 0.6))
		out.append(_block(Vector3(-36, -20, -36), Vector3(-28.5, 13.0, 36), Soil.ROCK, 1.0, 0.8))
	elif site == "yard":
		# Open flat yard for tests & free building (X in [-36.0, 13.6] completely flat at Y = 0).
		out.append(_block(Vector3(-36.0, -20.0, -36.0), Vector3(13.6, 0.0, 36.0), Soil.GRASS, 0.9, 0.2))
		# Eastern Tutorial Canyon corridor floor (X = 13.5..24.5) split by two physical chasms.
		# South floor: Collapsed Chamber + Fallen Oak Pass (Z = 3.6..36.0).
		out.append(_block(Vector3(13.5, -20.0, 3.6), Vector3(36.0, 0.0, 36.0), Soil.GRASS, 0.7, 0.2))
		# Soft earth mound on the EAST side of the pass beside Splinter (leaves X=14.2..16.2 flat for Shovel crate).
		out.append(_block(Vector3(16.4, -1.5, 4.0), Vector3(18.8, 1.35, 6.0), Soil.EARTH, 0.6, 0.75))
		# Step 3 Washed-Out Ditch (Z = 0.6..3.6, floor at Y = -2.8 m).
		out.append(_block(Vector3(13.5, -20.0, 0.4), Vector3(19.5, -2.8, 3.8), Soil.EARTH, 0.6, 0.2))
		# Middle Wrench Pier (Z = -3.6..0.6, Y = 0.0).
		out.append(_block(Vector3(13.5, -20.0, -3.6), Vector3(19.5, 0.0, 0.6), Soil.GRAVEL, 0.5, 0.2))
		# Step 4 Broken Walkway Chasm (Z = -5.8..-3.6, 2.2 m chasm, floor at Y = -2.8 m).
		out.append(_block(Vector3(13.5, -20.0, -6.0), Vector3(19.5, -2.8, -3.4), Soil.ROCK, 0.7, 0.2))
		# North Ruined Camp Smelting & Workbench Terrace (Z = -36.0..-5.8, open eastward to X=23.2 and west into Yard).
		out.append(_block(Vector3(13.5, -20.0, -36.0), Vector3(36.0, 0.0, -5.8), Soil.GRASS, 0.8, 0.2))
	elif site == "grove":
		out.append(_block(Vector3(-36, -20, -36), Vector3(36, 0, 36), Soil.GRASS, 0.9, 0.2))
	elif site == "marsh":
		# Flooded Marsh basin & eastern copper cliff.
		out.append(_block(Vector3(-60, -24, -48), Vector3(60, -0.5, 48), Soil.EARTH, 0.8, 0.4))
		out.append(_block(Vector3(-22, -4, -12), Vector3(22, 0.6, 12), Soil.GRASS, 0.7, 0.6))
		out.append(_block(Vector3(34, -20, -48), Vector3(68, 22, 48), Soil.ROCK, 0.95, 0.6))
	elif site == "mountain":
		# Mountain Seam stepped coal & limestone mining benches (Y = -12, 0, +16 local -> +36, +48, +64 world).
		out.append(_block(Vector3(-56, -56, -44), Vector3(56, -12, 44), Soil.ROCK, 0.9, 0.5))
		out.append(_block(Vector3(-46, -12, -44), Vector3(46, 0, 26), Soil.ROCK, 0.85, 0.4))
		out.append(_block(Vector3(-38, 0, -44), Vector3(38, 16, 4), Soil.ROCK, 0.9, 0.4))
	elif site == "cavern":
		# Eastern plateau roof (+8 world = +50 local) over the deep Fungal Cavern.
		out.append(_block(Vector3(-48, -54, -48), Vector3(48, 50, 48), Soil.ROCK, 0.9, 0.6))
	elif site == "workshop":
		# Ruined Workshop crag (+24 world = 0 local) above the deep Crystal & Silver Rift.
		out.append(_block(Vector3(-36, -112, -36), Vector3(36, 0, 36), Soil.ROCK, 0.85, 0.5))
		# What is left of the old bridge over the Split Gorge: a stone landing on each rim and one
		# pier between them, a plank lower than the road. The gaps are 13 m, which takes iron-strapped oak, and 29 m, which takes steel.
		var bridge := Vector3(-512, -24, 152)
		for stone: Array in [[384.0, 397.0], [410.0, 415.0], [444.0, 458.0]]:
			out.append(_block(bridge + Vector3(stone[0], -44, -156), bridge + Vector3(stone[1], 17.85, -148), Soil.ROCK, 0.25, 0.15))
	else:
		out.append(_block(Vector3(-36, -20, -36), Vector3(36, 0, 36), Soil.GRASS, 0.9, 0.2))
	if site == "yard":
		out.append(_block(Vector3(-15.6, -1.5, 0.6), Vector3(-8.6, 1, 7.2), Soil.EARTH, 0.6, 1.2))
		out.append(_block(Vector3(-14.5, -1.5, 1.5), Vector3(-9.5, 2, 6.5), Soil.EARTH, 0.6, 1.4))
		# Staggered, rounded natural ravine walls (West wall stays >= X=11.95; East opens to X=23.2 at Camp Z < -5.8).
		out.append(_block(Vector3(11.95, -4.0, 12.0), Vector3(14.1, 8.8, 24.0), Soil.ROCK, 0.95, 0.7))
		out.append(_block(Vector3(11.95, -4.0, 4.5), Vector3(14.0, 6.6, 13.0), Soil.ROCK, 0.95, 0.9))
		out.append(_block(Vector3(11.95, -4.0, -2.0), Vector3(13.9, 5.4, 5.8), Soil.EARTH, 0.85, 1.0))
		out.append(_block(Vector3(11.95, -4.0, -6.8), Vector3(13.8, 4.8, -0.8), Soil.ROCK, 0.9, 0.9))
		# East ravine crag spurs (south of camp terrace).
		out.append(_block(Vector3(18.7, -4.0, 11.5), Vector3(25.0, 9.5, 24.0), Soil.ROCK, 0.95, 0.75))
		out.append(_block(Vector3(18.8, -4.0, 4.2), Vector3(24.5, 7.6, 13.0), Soil.ROCK, 0.95, 0.9))
		out.append(_block(Vector3(18.9, -4.0, -1.8), Vector3(24.2, 6.2, 5.5), Soil.ROCK, 0.9, 1.0))
		out.append(_block(Vector3(19.0, -4.0, -5.8), Vector3(24.0, 5.5, -0.5), Soil.EARTH, 0.85, 1.1))
		# East Camp amphitheatre cliff pushed back to X=23.2 so camp_ore (19.6,-9.5) and camp_bench (19.6,-12.8) are open!
		out.append(_block(Vector3(23.2, -4.0, -22.0), Vector3(32.0, 9.0, -4.5), Soil.ROCK, 0.95, 1.2))
		# Collapsed Chamber south back wall, roof, and Step 1 cave-in rock seal.
		out.append(_block(Vector3(11.95, -4.0, 19.5), Vector3(25.0, 9.0, 24.5), Soil.ROCK, 0.9, 0.35))
		out.append(_block(Vector3(11.95, 2.9, 10.2), Vector3(25.0, 9.0, 24.5), Soil.ROCK, 0.9, 0.4))
		out.append(_block(Vector3(11.95, -2.0, 10.4), Vector3(20.5, 4.4, 13.8), Soil.ROCK, 0.8, 0.25))
		# Outer decorative hills framing the Yard hollow (clear of X in [-10.5, 11.5], Z in [-11.5, 14.5]).
		out.append(_block(Vector3(24.0, -2.0, -28.0), Vector3(36.0, 8.5, 36.0), Soil.ROCK, 0.95, 1.4))
		out.append(_block(Vector3(27.5, -2.0, -28.0), Vector3(36.0, 12.5, 36.0), Soil.ROCK, 1.0, 1.6))
		out.append(_block(Vector3(-36.0, -2.0, 20.5), Vector3(36.0, 6.5, 36.0), Soil.ROCK, 0.9, 1.5))
		out.append(_block(Vector3(-36.0, -2.0, 24.5), Vector3(36.0, 11.5, 36.0), Soil.ROCK, 1.0, 1.8))
		out.append(_block(Vector3(-36.0, -2.0, -36.0), Vector3(-18.5, 4.8, 36.0), Soil.EARTH, 0.85, 1.6))
		out.append(_block(Vector3(-36.0, -2.0, -36.0), Vector3(-25.0, 9.5, 36.0), Soil.ROCK, 1.0, 1.8))
		out.append(_block(Vector3(-36.0, -2.0, -36.0), Vector3(36.0, 5.2, -18.5), Soil.EARTH, 0.85, 1.8))
		out.append(_block(Vector3(-36.0, -2.0, -36.0), Vector3(36.0, 10.5, -24.5), Soil.ROCK, 1.0, 2.0))
	elif site == "quarry":
		out.append(_block(Vector3(-16, -10, -31.5), Vector3(16, 12, -10.7), Soil.ROCK, 1.0, 0.25))
		# Shoulders on either side of the face, split around the upper river notch (X = -22.2 .. -18.2).
		out.append(_block(Vector3(13, -10, -31.5), Vector3(31.5, 9, -14), Soil.ROCK, 1.0, 0.25))
		out.append(_block(Vector3(20, -10, -17), Vector3(30, 4, -7), Soil.ROCK, 1.0, 0.25))
		out.append(_block(Vector3(-18.2, -10, -31.5), Vector3(-13, 12, -12), Soil.ROCK, 1.0, 0.25))
		out.append(_block(Vector3(-22.2, -10, -36.0), Vector3(-18.2, 10.9, -11.5), Soil.ROCK, 0.85, 0.25))
		out.append(_block(Vector3(-36.0, -10, -36.0), Vector3(-22.2, 13.5, -11.8), Soil.ROCK, 1.0, 0.45))
		out.append(_block(Vector3(-30, -10, -15), Vector3(-23.0, 5.5, -5), Soil.ROCK, 1.0, 0.35))
		# The face is uneven columns of rock that run into one another. Players build lifts
		# against it and on its rim, so nothing stands out past z = -10 or above y = 12.
		for column: Array in [
				[-16.0, -13.6, 9.5, -10.1], [-14.4, -12.5, 12.0, -10.4], [-11.6, -9.4, 12.0, -10.0], [-10.2, -6.6, 8.6, -10.05],
				[-7.4, -5.9, 12.0, -10.35], [-5.0, -2.8, 6.4, -10.0], [-3.6, -1.9, 12.0, -10.25], [-0.7, 0.9, 9.8, -10.0],
				[0.2, 3.4, 5.2, -10.2], [2.6, 4.1, 12.0, -10.35], [4.8, 7.7, 10.2, -10.05], [7.0, 8.4, 5.6, -10.0],
				[9.3, 11.0, 12.0, -10.15], [10.4, 13.9, 7.4, -10.0], [13.2, 16.0, 11.2, -10.3]]:
			out.append(_block(Vector3(column[0], -2, -13), Vector3(column[1], column[2], column[3]), Soil.ROCK, 1.0, 1.1))
		# The top bed, which overhangs by a different amount along its length.
		for cap: Array in [[-16.0, -11.0, 10.2, -10.2], [-12.0, -6.0, 11.0, -10.0], [-7.0, -1.0, 10.5, -10.15], [-2.0, 4.0, 11.2, -10.0], [3.0, 9.0, 10.4, -10.25], [8.0, 16.0, 11.0, -10.05]]:
			out.append(_block(Vector3(cap[0], cap[2], -13), Vector3(cap[1], 12, cap[3]), Soil.ROCK, 1.0, 0.6))
		# Rock steps under the falls, in the river notch.
		out.append(_block(Vector3(-21.6, -10, -14), Vector3(-19.0, 5.6, -11.1), Soil.ROCK, 1.0, 0.5))
		out.append(_block(Vector3(-21.2, -10, -14), Vector3(-19.4, 2.6, -10.6), Soil.ROCK, 1.0, 0.6))
		out.append(_block(Vector3(-16.6, -1.5, -3.6), Vector3(-9, 1.5, 3.6), Soil.EARTH, 0.6, 1.4))
		out.append(_block(Vector3(-15.5, -1.5, -2.5), Vector3(-9.5, 3, 2.5), Soil.EARTH, 0.6, 1.6))
		# Ruined camp terrace (Foreman's Apron) and stepped eastern valley rim (clear of X=18, Z=14 test).
		out.append(_block(Vector3(-16.8, -10, 6), Vector3(-11, 0.3, 22), Soil.GRAVEL, 0.5, 0.6))
		out.append(_block(Vector3(20.5, -10, -10), Vector3(36, 4.5, 16), Soil.ROCK, 0.9, 0.8))
		out.append(_block(Vector3(26.0, -10, -14), Vector3(36, 10.5, 22), Soil.ROCK, 1.0, 1.2))
	elif site == "grove":
		# Rocky karst walls framing the silk hollow.
		out.append(_block(Vector3(-24, -10, -28), Vector3(24, 9, -15), Soil.ROCK, 1.0, 0.4))
		out.append(_block(Vector3(-28, -10, -22), Vector3(-16, 7, 12), Soil.ROCK, 1.0, 0.5))
		out.append(_block(Vector3(16, -10, -22), Vector3(28, 6, 10), Soil.ROCK, 1.0, 0.5))
	for block in out:
		block.at += origin(site)
	return out


## Subtractive cave, shaft & gallery carve volumes for the seamless valley map.
static func carves() -> Array[Dictionary]:
	return [
		# 1. Flooded Marsh eastern copper gallery arches.
		_block(Vector3(190, -14.4, 240), Vector3(220, -6, 256), Soil.ROCK, 0.6, 0.9),
		# 2. Sunken Drain & Overlook Balcony leading toward Fungal Cavern.
		_block(Vector3(226, -13.7, 178), Vector3(294, -7.7, 192), Soil.ROCK, 0.5, 0.8),
		# 3. The Roaring Sink vertical daylight shaft.
		_block(Vector3(346, -40, 74), Vector3(374, 14, 102), Soil.ROCK, 0.7, 1.4),
		# 4. Fungal Cavern main vaulted chamber.
		_block(Vector3(324, -46, 52), Vector3(396, -28, 124), Soil.ROCK, 0.65, 1.6),
		# 5. Under-Crag Crystal & Silver Vault shaft & deep rift.
		_block(Vector3(521, -56, -171), Vector3(532, 28, -160), Soil.ROCK, 0.5, 0.8),
		_block(Vector3(492, -62, -172), Vector3(532, -44, -132), Soil.ROCK, 0.7, 1.4),
	]


static func _trail(way: Way, width: float, points: Array[Vector3], tall := 0.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in points.size() - 1:
		out.append({"from": points[i], "to": points[i + 1], "width": width, "tall": tall, "way": way})
	return out


## The roads between the sites, the tunnels below, and lines that raise or lower the ground around
## them. Rust draws the whole valley through these, so a new road needs only its points.
static func trails() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# Out of the camp through a cleft in its east wall, then along the valley to the quarry.
	out += _trail(Way.TUNNEL, 3.2, [Vector3(20.5, 0, -7), Vector3(40, 0, -7)], 4.5)
	out += _trail(Way.PATH, 5.0, [Vector3(35, 0, -7), Vector3(50, 0, -7), Vector3(70, 0, 45), Vector3(205, 0, 50), Vector3(205, 0, 33)])
	# East to the grove, with a turning up to the lip of the Roaring Sink.
	out += _trail(Way.PATH, 5.0, [Vector3(205, 0, 50), Vector3(245, 0, 46), Vector3(292, 0, 36), Vector3(367, 0, 24)])
	out += _trail(Way.PATH, 4.0, [Vector3(292, 0, 36), Vector3(284, 3, 66), Vector3(298, 8, 88), Vector3(316, 8, 88)])
	# South to the marsh, beside the creek that runs out of the quarry.
	out += _trail(Way.PATH, 5.0, [Vector3(205, 0, 50), Vector3(198, -7, 120), Vector3(178, -13.7, 194)])
	# A dirt causeway keeps the way to the island dry.
	out += _trail(Way.PATH, 4.0, [Vector3(178, -13.7, 194), Vector3(172, -13.7, 218), Vector3(168, -13.4, 230)])
	# The creek's bed. It is shallow where the road from the camp fords it.
	out += _trail(Way.CUT, 5.0, [Vector3(179.8, -1.3, 35), Vector3(178.6, -0.75, 45), Vector3(177.4, -0.85, 55), Vector3(172, -9.4, 112), Vector3(162, -14.5, 184), Vector3(160, -14.6, 196)], 0.7)
	# Banks that keep its water in where the hills around it dip.
	out += _trail(Way.GUIDE, 4.0, [Vector3(179.5, -7.4, 113), Vector3(169.5, -12.4, 185)])
	out += _trail(Way.GUIDE, 4.0, [Vector3(164.5, -7.4, 111), Vector3(154.5, -12.4, 183)])
	# North to the mountain, up its east ledge to the middle bench, and from there to the top one.
	out += _trail(Way.PATH, 5.0, [Vector3(50, 0, -7), Vector3(52, 8, -70), Vector3(100, 24, -150), Vector3(169, 36, -212)])
	out += _trail(Way.PATH, 8.0, [Vector3(169, 36, -212), Vector3(169, 36, -224), Vector3(169, 48, -290)])
	# A road's end is as wide as the road, so a level stretch starts that far past the top of a slope.
	out += _trail(Way.PATH, 8.0, [Vector3(169, 48, -294), Vector3(160, 48, -294)])
	out += _trail(Way.PATH, 5.0, [Vector3(78, 48, -254), Vector3(78, 64, -298)])
	out += _trail(Way.PATH, 5.0, [Vector3(78, 64, -301), Vector3(86, 64, -301)])
	# The high roads from the quarry and the mountain meet, and end at the broken bridge.
	out += _trail(Way.PATH, 5.0, [Vector3(245, 0, 46), Vector3(270, 4, -20), Vector3(380, 16, -110), Vector3(383, 18, -138), Vector3(386, 18, -152), Vector3(394, 18, -152)])
	out += _trail(Way.PATH, 5.0, [Vector3(169, 36, -212), Vector3(270, 30, -190), Vector3(380, 16, -110)])
	out += _trail(Way.PATH, 5.0, [Vector3(447, 18, -152), Vector3(456, 18, -152), Vector3(472, 24, -150), Vector3(478, 24, -150)])
	# The Split Gorge, from the north wall of the valley round to the east one.
	out += _trail(Way.CUT, 30.0, [Vector3(420.5, -31, -428), Vector3(420.5, -32, -96), Vector3(442, -32, -77), Vector3(632, -34, -76)], 4.5)
	# The bed of the river at the bottom of it.
	out += _trail(Way.CUT, 6.0, [Vector3(422, -32.2, -440), Vector3(422, -33.2, -96), Vector3(443, -33.2, -76), Vector3(644, -35.0, -75)], 0.7)
	# Whoever falls in can walk out again, through an old mine slope up to the mountain road.
	out += _trail(Way.TUNNEL, 5.0, [Vector3(405.5, -32, -230), Vector3(312, 12, -230)], 4.5)
	out += _trail(Way.PATH, 5.0, [Vector3(310, 12, -230), Vector3(304, 12, -230), Vector3(270, 30, -190)])
	# A level meadow at the west end of the valley, with room to build.
	out += _trail(Way.GUIDE, 20.0, [Vector3(-206, -0.4, 14), Vector3(-180, -0.4, 14)])
	# A hill behind the quarry for the castle to stand on.
	out += _trail(Way.GUIDE, 24.0, [Vector3(236, 24.5, -76), Vector3(248, 24.5, -72)])
	# The Sunken Drain: from the marsh under the plateau and down into the cavern.
	out += _trail(Way.PATH, 5.0, [Vector3(178, -13.7, 194), Vector3(212, -13.7, 185), Vector3(232, -13.7, 185)])
	out += _trail(Way.GUIDE, 14.0, [Vector3(262, 4, 130), Vector3(254, 7, 160), Vector3(252, 6, 185), Vector3(252, 8, 215), Vector3(246, 4, 250)])
	out += _trail(Way.GUIDE, 20.0, [Vector3(256, 7, 185), Vector3(300, 9, 180), Vector3(335, 9, 146)])
	out += _trail(Way.TUNNEL, 6.0, [Vector3(286, -13.7, 185), Vector3(336, -45.9, 118)], 5.0)
	# The Under-Gorge Tunnel: from the cavern to the vault below the workshop.
	out += _trail(Way.TUNNEL, 5.0, [Vector3(388, -45.9, 62), Vector3(498, -61.9, -140)], 4.5)
	return out


## Water that runs in the open, as points on its surface and how wide it is there. The beds are
## the cuts in trails().
static func streams() -> Array[Dictionary]:
	return [
		{"width": 6.4, "points": [Vector3(179.8, -0.32, 34), Vector3(178.6, -0.34, 45), Vector3(177.4, -0.42, 55), Vector3(172, -8.95, 112), Vector3(162, -14.05, 184), Vector3(160, -14.06, 196)]},
		{"width": 7.8, "points": [Vector3(422, -31.55, -440), Vector3(422, -32.55, -96), Vector3(443, -32.55, -76), Vector3(646, -34.35, -75)]},
	]


## How high the still water of the marsh stands, and a place in it.
const MARSH_WATER := Vector3(124, -14.05, 250)


## Where each site makes its own land, how high the valley meets its north, east, south and west
## edges, and the height below which it is solid rock.
static func footprints() -> Array[Dictionary]:
	return [
		{"area": Rect2(-36, -36, 72, 72), "edges": Vector4(9, 7, 10, 8), "under": -17.0},
		{"area": Rect2(164, -36, 72, 72), "edges": Vector4(12, 9, 0, 12), "under": -17.0},
		{"area": Rect2(364, -36, 72, 72), "edges": Vector4(0, 0, 0, 0), "under": -17.0},
		{"area": Rect2(100, 192, 128, 96), "edges": Vector4(-12.6, 7, -12.6, -12.6), "under": -34.0},
		{"area": Rect2(64, -308, 112, 88), "edges": Vector4(64, 36, 36, 36), "under": -4.0},
		{"area": Rect2(312, 40, 96, 96), "edges": Vector4(8, 8, 8, 8), "under": -90.0},
		{"area": Rect2(476, -188, 72, 72), "edges": Vector4(24, 24, 24, 24), "under": -82.0},
	]


## Separating-axis test for two oriented boxes. Touching does not count.
static func overlap(a: Transform3D, ah: Vector3, b: Transform3D, bh: Vector3, slack := 0.02) -> bool:
	var ha := ah - Vector3.ONE * slack
	var hb := bh - Vector3.ONE * slack
	var between := b.origin - a.origin
	var axes: Array[Vector3] = [a.basis.x, a.basis.y, a.basis.z, b.basis.x, b.basis.y, b.basis.z]
	for i in 3:
		for j in 3:
			var cross := a.basis[i].cross(b.basis[j])
			if cross.length_squared() > 0.000001:
				axes.append(cross.normalized())
	for axis in axes:
		var ra := absf(axis.dot(a.basis.x)) * ha.x + absf(axis.dot(a.basis.y)) * ha.y + absf(axis.dot(a.basis.z)) * ha.z
		var rb := absf(axis.dot(b.basis.x)) * hb.x + absf(axis.dot(b.basis.y)) * hb.y + absf(axis.dot(b.basis.z)) * hb.z
		if absf(between.dot(axis)) >= ra + rb:
			return false
	return true
