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
## it digs 12 a minute. `kind` is one of ORES.
## The lean seam lies past the scored area, in reach of a wheel in the creek. The deep ones start where
## the quarry stops being safe from what lives below.
## Copper and silver need no crushing. Coal and limestone go straight to a furnace.
const SEAMS: Array[Dictionary] = [
	{"name": "Lean Iron Seam", "kind": "iron", "site": "quarry", "from": Vector3(-14, -18, 27.5), "to": Vector3(2, 1.5, 35.5), "pace": 0.5},
	{"name": "Deep Iron Roots", "kind": "iron", "site": "quarry", "from": Vector3(-36, -60, -36), "to": Vector3(36, -18, 36), "pace": 1.5},
	{"name": "Iron Motherlode", "kind": "iron", "site": "quarry", "from": Vector3(-36, -88, -36), "to": Vector3(36, -60, 36), "pace": 2.0},
	{"name": "Marsh Copper Seam", "kind": "copper", "site": "marsh", "from": Vector3(8, -20, -24), "to": Vector3(60, 24, 24), "pace": 1.0},
	{"name": "Mountain Coal Seam", "kind": "coal", "site": "mountain", "from": Vector3(-40, -40, 26), "to": Vector3(-6, -10.5, 44), "pace": 1.0},
	{"name": "Mountain Limestone", "kind": "limestone", "site": "mountain", "from": Vector3(6, -30, 4), "to": Vector3(40, 1.5, 26), "pace": 1.0},
	{"name": "Cavern Silver Vein", "kind": "silver", "site": "cavern", "from": Vector3(-14, -24, -14), "to": Vector3(14, 3, 14), "pace": 0.75},
	# Out in the valley, in world metres (no site). Level ground to build on lies east of each: see fields().
	# The farther from camp, the faster they give.
	{"name": "Gorge Road Iron", "kind": "iron", "site": "", "from": Vector3(271, -12.2, -82), "to": Vector3(284, 12.3, -70), "pace": 1.25},
	{"name": "Pinewood Iron", "kind": "iron", "site": "", "from": Vector3(-359, -10.7, -116), "to": Vector3(-346, 13.8, -104), "pace": 1.5},
	{"name": "Canyon Copper", "kind": "copper", "site": "", "from": Vector3(791, 4.5, 379), "to": Vector3(804, 29, 391), "pace": 1.5},
	{"name": "Moor Copper", "kind": "copper", "site": "", "from": Vector3(301, 16.6, -516), "to": Vector3(314, 41.1, -504), "pace": 1.25},
	{"name": "Burnt Wood Coal", "kind": "coal", "site": "", "from": Vector3(296, -48, 459), "to": Vector3(309, -23.5, 471), "pace": 1.5},
	{"name": "West Bank Coal", "kind": "coal", "site": "", "from": Vector3(-204, -22.2, 4), "to": Vector3(-191, 2.3, 16), "pace": 0.75},
	{"name": "Snowfield Silver", "kind": "silver", "site": "", "from": Vector3(-284, -4.4, -461), "to": Vector3(-271, 20.1, -449), "pace": 1.25},
	{"name": "Steamfield Limestone", "kind": "limestone", "site": "", "from": Vector3(-189, -18.4, 424), "to": Vector3(-176, 6.1, 436), "pace": 1.5},
	{"name": "Far Canyon Iron", "kind": "iron", "site": "", "from": Vector3(826, -0.3, 24), "to": Vector3(839, 24.2, 36), "pace": 2},
]
## What can be in a seam: its cargo number, as in factory/rules/src/goods.rs, the model for a loose piece, and
## what the ground's ore color is multiplied by.
const ORES := {
	"iron": {"cargo": 0, "model": "iron_ore", "tint": Vector3.ONE},
	"copper": {"cargo": 3, "model": "copper_ore", "tint": Vector3(0.55, 1.5, 1.15)},
	"silver": {"cargo": 6, "model": "silver_ore", "tint": Vector3(0.95, 1.75, 2.1)},
	"coal": {"cargo": 9, "model": "coal_seam", "tint": Vector3(0.14, 0.22, 0.25)},
	"limestone": {"cargo": 10, "model": "limestone", "tint": Vector3(1.25, 2.1, 2.1)},
}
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
		var o := origin(seam.site)
		out.append({"name": seam.name, "from": o + seam.from, "to": o + seam.to, "pace": seam.pace, "cargo": ORES[seam.kind].cargo})
	return out


## The open seams' building grounds: a level place that takes in the seam and as much again beside it.
static func fields() -> PackedVector3Array:
	var out: PackedVector3Array = []
	for seam in SEAMS:
		if seam.site == "":
			out.append(Vector3(seam.to.x + 1.0, seam.to.y - 2.5, (seam.from.z + seam.to.z) / 2.0))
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


## `wander` is how far its sides sway in and out, `brow` how far its rim is worn down in places, and
## `lean` how far its sides spread with each metre down: 0.3 is a cliff, 1 a slope of rubble.
static func _block(from: Vector3, to: Vector3, kind: Soil, rough: float, round_by: float, wander := 0.0, brow := 0.0, lean := 0.0) -> Dictionary:
	return {"at": (from + to) / 2.0, "half": (to - from) / 2.0, "kind": kind, "rough": rough, "round": round_by, "wander": wander, "brow": brow, "lean": lean}


## The land before anyone digs, as solid blocks that Rust melts into one worn surface.
## Let blocks overlap, and carry on well underground, or a crack opens between them.
static func land(site: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if site == "quarry":
		# Main floor slab with a carved western river gorge channel (X = -24.0 .. -16.8).
		out.append(_block(Vector3(-17.4, -20, -36), Vector3(36, 0, 36), Soil.GRASS, 0.9, 0.25, 0.8))
		out.append(_block(Vector3(-24.5, -20, -36), Vector3(-16.8, -1.35, 36), Soil.GRAVEL, 0.7, 0.3))
		# Western gorge bank & stepped sheer limestone cliffs.
		out.append(_block(Vector3(-36, -20, -36), Vector3(-23.6, 0.6, 36), Soil.ROCK, 0.9, 0.7, 0.9, 0.5))
		# The ledge that the old walkway and the mine mouths stand on, and the broken wall behind it.
		out.append(_block(Vector3(-36, -20, -9), Vector3(-25.9, 5.5, 17.5), Soil.ROCK, 1.0, 1.0, 1.4, 0.4, 0.14))
		out += Wilds.bluffs(Vector3(-25.0, 0, 15), Vector3(-25.0, 0, 27), Vector3(1, 0, 0), 11.0, 4.6, 41)
		out += Wilds.bluffs(Vector3(-28.8, 0, -18), Vector3(-28.8, 0, 11), Vector3(1, 0, 0), 9.0, 14.0, 43, Soil.ROCK, 1.2)
		out += Wilds.bluffs(Vector3(-28.8, 0, 10), Vector3(-28.8, 0, 21), Vector3(1, 0, 0), 8.0, 10.5, 47, Soil.ROCK, 1.2)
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
		out.append(_block(Vector3(-60, -24, -48), Vector3(60, -0.5, 48), Soil.EARTH, 0.8, 0.4, 0.0))
		out.append(_block(Vector3(-22, -4, -12), Vector3(22, 0.6, 12), Soil.GRASS, 0.7, 0.9, 3.0, 0.5, 0.5))
		out += Wilds.hummocks(Vector3(-21, 0.2, 12.5), Vector3(17, 0.2, 12.5), 7.0, 137)
		out += Wilds.hummocks(Vector3(-19, 0.2, -12.5), Vector3(19, 0.2, -12.5), 7.0, 139)
		out.append(_block(Vector3(34, -20, -48), Vector3(68, 22, 48), Soil.ROCK, 0.95, 1.2, 3.5, 5.0, 0.2))
		out += Wilds.crags(Vector3(34, -4, -42), Vector3(34, -4, 42), Vector3(-1, 0, 0), 26.0, 5.0, 5)
		out += Wilds.bluffs(Vector3(31, -4, -44), Vector3(31, -4, 46), Vector3(-1, 0, 0), 12.0, 14.0, 149)
		# Spits and hummocks, so that the shore wanders.
		out += Wilds.hummocks(Vector3(-56, 0.2, -44), Vector3(20, 0.2, -44), 11.0, 12)
		out += Wilds.hummocks(Vector3(-56, 0.2, -30), Vector3(-56, 0.2, 6), 11.0, 17)
		out += Wilds.hummocks(Vector3(-50, 0.2, 45), Vector3(-26, 0.2, 45), 11.0, 23)
	elif site == "mountain":
		# Mountain Seam stepped coal & limestone mining benches (Y = -12, 0, +16 local -> +36, +48, +64 world).
		out.append(_block(Vector3(-56, -56, -44), Vector3(56, -12, 44), Soil.ROCK, 0.9, 0.5))
		out.append(_block(Vector3(-46, -12, -44), Vector3(46, 0, 26), Soil.ROCK, 0.85, 0.8, 2.0, 1.6))
		out.append(_block(Vector3(-38, 0, -44), Vector3(38, 16, 4), Soil.ROCK, 0.9, 0.8, 2.0, 2.4))
		out += Wilds.bluffs(Vector3(-46, -12, -40), Vector3(-46, -12, 30), Vector3(1, 0, 0), 14.0, 11.0, 109)
		out += Wilds.crags(Vector3(-28, 0, 26), Vector3(30, 0, 26), Vector3(0, 0, 1), 0.0, 6.0, 31, -12.0)
		out += Wilds.crags(Vector3(-24, 16, 4), Vector3(26, 16, 4), Vector3(0, 0, 1), 0.0, 4.4, 37, -16.0)
	elif site == "cavern":
		# The rock that holds the deep Fungal Cavern. The valley's own ground lies over it: see footprints().
		out.append(_block(Vector3(-48, -54, -48), Vector3(48, 46, 48), Soil.ROCK, 0.9, 0.6))
	elif site == "workshop":
		# Ruined Workshop crag (+24 world = 0 local) above the deep Crystal & Silver Rift.
		out.append(_block(Vector3(-36, -112, -36), Vector3(36, 0, 36), Soil.ROCK, 0.85, 1.0, 2.0, 2.5, 0.05))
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
		out.append(_block(Vector3(24.0, -2.0, -28.0), Vector3(36.0, 8.5, 36.0), Soil.ROCK, 0.95, 1.4, 2.5))
		out.append(_block(Vector3(27.5, -2.0, -28.0), Vector3(36.0, 12.5, 36.0), Soil.ROCK, 1.0, 1.6, 2.5))
		out += Wilds.bluffs(Vector3(-28, 0, 20.5), Vector3(13, 0, 20.5), Vector3(0, 0, -1), 13.0, 6.5, 53)
		out += Wilds.bluffs(Vector3(-34, 0, 25.5), Vector3(36, 0, 25.5), Vector3(0, 0, -1), 10.0, 11.5, 59)
		out += Wilds.bluffs(Vector3(-18.5, 0, -24), Vector3(-18.5, 0, 24), Vector3(1, 0, 0), 14.0, 4.8, 61, Soil.EARTH)
		out += Wilds.bluffs(Vector3(-25.5, 0, -34), Vector3(-25.5, 0, 34), Vector3(1, 0, 0), 10.0, 9.5, 67)
		out += Wilds.bluffs(Vector3(-26, 0, -18.5), Vector3(36, 0, -18.5), Vector3(0, 0, 1), 15.0, 5.2, 71, Soil.EARTH)
		out += Wilds.bluffs(Vector3(-34, 0, -25), Vector3(36, 0, -25), Vector3(0, 0, 1), 10.0, 10.5, 73)
	elif site == "quarry":
		out.append(_block(Vector3(-11.6, -10, -31.5), Vector3(8.8, 12, -11.5), Soil.ROCK, 1.0, 0.4, 0.7))
		out.append(_block(Vector3(11.9, -10, -31.5), Vector3(16, 12, -11.5), Soil.ROCK, 1.0, 0.4, 0.3))
		out.append(_block(Vector3(-16, -10, -31.5), Vector3(-10, 12, -14.2), Soil.ROCK, 1.0, 1.0, 1.2, 1.0, 0.05))
		out.append(_block(Vector3(7, -10, -31.5), Vector3(14, 12, -14.5), Soil.ROCK, 1.0, 1.0, 1.2, 1.0, 0.05))
		# Shoulders on either side of the face, split around the upper river notch (X = -22.2 .. -18.2).
		out.append(_block(Vector3(12, -10, -34), Vector3(26, 10.6, -14.5), Soil.ROCK, 1.0, 1.2, 1.5, 2.2, 0.16))
		out.append(_block(Vector3(21, -10, -34), Vector3(36, 8.2, -12), Soil.ROCK, 1.0, 1.6, 2.4, 2.4, 0.3))
		out.append(_block(Vector3(19, -10, -18), Vector3(29, 4.4, -9.5), Soil.ROCK, 1.0, 1.4, 1.8, 1.8, 0.45))
		out.append(_block(Vector3(-18.2, -10, -31.5), Vector3(-14.5, 12, -12.3), Soil.ROCK, 1.0, 0.8, 0.0, 1.2))
		out.append(_block(Vector3(-22.2, -10, -36.0), Vector3(-18.2, 10.9, -11.5), Soil.ROCK, 0.85, 0.25))
		out.append(_block(Vector3(-36.0, -10, -36.0), Vector3(-22.6, 13.5, -12.6), Soil.ROCK, 1.0, 1.0, 0.9, 2.6, 0.04))
		out.append(_block(Vector3(-31, -10, -17), Vector3(-24.2, 7.5, -8), Soil.ROCK, 1.0, 1.2, 1.4, 2.0, 0.12))
		# A second step of the old workings behind the rim, so that the skyline is broken rock.
		out += Wilds.bluffs(Vector3(-14, 12, -23.4), Vector3(10, 12, -23.4), Vector3(0, 0, 1), 14.0, 13.5, 113, Soil.ROCK, 2.5)
		out += Wilds.bluffs(Vector3(8, 12, -21.5), Vector3(24, 12, -21.5), Vector3(0, 0, 1), 15.0, 7.5, 127)
		out += Wilds.bluffs(Vector3(-36, 12, -20), Vector3(-25.5, 12, -20), Vector3(0, 0, 1), 16.0, 8.0, 131)
		# The face is uneven columns of rock that run into one another. Players build lifts
		# against it and on its rim, so nothing stands out past z = -10 or above y = 12. Only where
		# they seldom build, by the brook and by the ramp, has it come down in steps and rubble.
		for column: Array in [
				[-16.0, -13.9, 7.5, -10.3], [-14.6, -12.5, 9.4, -11.0], [-11.6, -9.4, 11.5, -10.0], [-10.2, -6.6, 8.6, -10.05],
				[-7.4, -5.9, 12.0, -10.35], [-5.0, -2.8, 6.4, -10.0], [-3.6, -1.9, 12.0, -10.25], [-0.7, 0.9, 9.8, -10.0],
				[0.2, 3.4, 6.8, -10.2], [2.6, 4.1, 12.0, -10.35], [4.8, 7.7, 10.2, -10.05], [7.0, 8.4, 5.6, -10.0],
				[8.9, 10.3, 7.6, -10.6], [10.0, 12.0, 4.4, -10.0], [11.6, 13.9, 9.4, -10.3], [13.2, 16.0, 11.2, -10.3]]:
			out.append(_block(Vector3(column[0], -2, -13), Vector3(column[1], column[2], column[3]), Soil.ROCK, 1.0, 1.1))
		# The top bed, which overhangs by a different amount along its length.
		for cap: Array in [[-11.6, -9.6, 11.0, -10.0], [-7.6, -1.0, 10.5, -10.15], [-2.0, 4.0, 11.2, -10.0], [3.0, 9.0, 10.4, -10.25], [7.5, 9.0, 11.0, -10.05], [12.0, 16.0, 11.0, -10.05]]:
			out.append(_block(Vector3(cap[0], cap[2], -13), Vector3(cap[1], 12, cap[3]), Soil.ROCK, 1.0, 0.6))
		out.append(_block(Vector3(-16.5, -3, -12), Vector3(-13.2, 1.9, -9.6), Soil.ROCK, 1.0, 1.0, 0.8, 1.2, 0.8))
		out.append(_block(Vector3(9.4, -3, -12), Vector3(11.4, 2.6, -10.2), Soil.ROCK, 1.0, 0.8, 0.6, 1.2, 0.7))
		# Rock steps under the falls, in the river notch.
		out.append(_block(Vector3(-21.6, -10, -14), Vector3(-19.0, 5.6, -11.1), Soil.ROCK, 1.0, 0.5))
		out.append(_block(Vector3(-21.2, -10, -14), Vector3(-19.4, 2.6, -10.6), Soil.ROCK, 1.0, 0.6))
		out.append(_block(Vector3(-16.6, -1.5, -3.6), Vector3(-9, 1.5, 3.6), Soil.EARTH, 0.6, 1.4))
		out.append(_block(Vector3(-15.5, -1.5, -2.5), Vector3(-9.5, 3, 2.5), Soil.EARTH, 0.6, 1.6))
		# Ruined camp terrace (Foreman's Apron) and stepped eastern valley rim (clear of X=18, Z=14 test).
		out.append(_block(Vector3(-16.8, -10, 6), Vector3(-11, 0.3, 22), Soil.GRAVEL, 0.5, 0.6))
		out.append(_block(Vector3(24.8, -10, -3), Vector3(36, 10.3, 7), Soil.ROCK, 1.0, 1.2, 1.2, 0.4, 0.2))
		out += Wilds.bluffs(Vector3(22.0, 0, -11), Vector3(22.0, 0, 8), Vector3(-1, 0, 0), 14.0, 5.0, 83)
		out += Wilds.bluffs(Vector3(25.5, 0, 5), Vector3(25.5, 0, 20), Vector3(-1, 0, 0), 11.0, 3.6, 89)
		out += Wilds.bluffs(Vector3(27.0, 0, -14), Vector3(27.0, 0, 16), Vector3(-1, 0, 0), 9.0, 10.5, 97)
	elif site == "grove":
		# Rocky karst walls framing the silk hollow.
		out += Wilds.bluffs(Vector3(-28, 0, -17), Vector3(28, 0, -17), Vector3(0, 0, 1), 18.0, 9.0, 101)
		out += Wilds.bluffs(Vector3(-18, 0, -22), Vector3(-18, 0, 12), Vector3(1, 0, 0), 15.0, 7.0, 103)
		out += Wilds.bluffs(Vector3(18, 0, -22), Vector3(18, 0, 10), Vector3(-1, 0, 0), 15.0, 6.0, 107)
	for block in out:
		block.at += origin(site)
	return out


## Subtractive cave, shaft & gallery carve volumes for the seamless valley map.
static func carves() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		# 1. Flooded Marsh eastern copper gallery arches.
		_block(Vector3(190, -14.4, 240), Vector3(220, -6, 256), Soil.ROCK, 0.6, 0.9),
		# 2. Sunken Drain & Overlook Balcony leading toward Fungal Cavern.
		_block(Vector3(226, -13.7, 178), Vector3(294, -7.7, 192), Soil.ROCK, 0.5, 0.8),
		# 3. The Roaring Sink vertical daylight shaft.
		_block(Vector3(346, -40, 74), Vector3(374, 14, 102), Soil.ROCK, 0.7, 1.4),
		# Bites out of its sides, so that it is a hole in the ground and not a box.
		_block(Vector3(340, -30, 80), Vector3(352, 14, 93), Soil.ROCK, 0.9, 3.0),
		_block(Vector3(352, -26, 68), Vector3(366, 14, 80), Soil.ROCK, 0.9, 3.5),
		_block(Vector3(364, -20, 71), Vector3(378, 14, 84), Soil.ROCK, 0.9, 3.0),
		_block(Vector3(366, -30, 86), Vector3(380, 14, 105), Soil.ROCK, 0.9, 3.5),
		_block(Vector3(349, -24, 96), Vector3(362, 14, 108), Soil.ROCK, 0.9, 3.0),
		# The channel that brings the Roar to its edge.
		_block(Vector3(370, 6.7, 95), Vector3(414, 11, 101), Soil.ROCK, 0.6, 0.8),
		# 4. Fungal Cavern main vaulted chamber.
		_block(Vector3(324, -46, 52), Vector3(396, -28, 124), Soil.ROCK, 0.65, 1.6),
		# 5. Under-Crag Crystal & Silver Vault shaft & deep rift.
		_block(Vector3(521, -56, -171), Vector3(532, 28, -160), Soil.ROCK, 0.5, 0.8),
		_block(Vector3(492, -62, -172), Vector3(532, -44, -132), Soil.ROCK, 0.7, 1.4),
	]
	return out + HotPools.bowls()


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
	out += _road(5.0, [Vector3(35, 0, -7), Vector3(50, 0, -7), Vector3(70, 0, 45), Vector3(205, 0, 50), Vector3(205, 0, 33)])
	# East to the grove, with a turning up to the lip of the Roaring Sink.
	out += _road(5.0, [Vector3(205, 0, 50), Vector3(245, 0, 46), Vector3(292, 0, 36), Vector3(367, 0, 24)])
	out += _road(4.0, [Vector3(292, 0, 36), Vector3(284, 3, 66), Vector3(298, 8, 88), Vector3(316, 8, 88)])
	# South to the marsh, beside the creek that runs out of the quarry.
	out += _road(5.0, [Vector3(205, 0, 50), Vector3(198, -7, 120), Vector3(178, -13.7, 194)])
	# A dirt causeway keeps the way to the island dry.
	out += _road(4.0, [Vector3(178, -13.7, 194), Vector3(172, -13.7, 218), Vector3(168, -13.4, 230)])
	# The brook's bed above the quarry, where the hill comes down over the rim.
	out += _trail(Way.CUT, 3.6, [Vector3(180, 12.2, -48), Vector3(179.8, 10.9, -36), Vector3(179.8, 10.9, -12)], 0.9)
	out += _trail(Way.CUT, 7.0, [Vector3(179.6, -1.4, -9), Vector3(179.8, -1.4, 34)], 1.0)
	# The creek's bed. It is shallow where the road from the camp fords it.
	out += _trail(Way.CUT, 5.0, creek(0.5), 0.7)
	# Banks that keep its water in where the hills around it dip.
	var run := creek(-1.4).slice(3)
	for off: float in [-7.5, 7.5]:
		var bank: Array[Vector3] = []
		for at in run:
			bank.append(at + Vector3(off, 0, 0))
		out += _trail(Way.GUIDE, 4.0, bank)
	# North to the mountain, up its east ledge to the middle bench, and from there to the top one.
	out += _road(5.0, [Vector3(50, 0, -7), Vector3(52, 8, -70), Vector3(100, 24, -150), Vector3(169, 36, -212)])
	out += _trail(Way.PATH, 8.0, [Vector3(169, 36, -212), Vector3(169, 36, -224), Vector3(169, 48, -290)])
	# A road's end is as wide as the road, so a level stretch starts that far past the top of a slope.
	out += _trail(Way.PATH, 8.0, [Vector3(169, 48, -294), Vector3(160, 48, -294)])
	out += _trail(Way.PATH, 5.0, [Vector3(78, 48, -254), Vector3(78, 64, -298)])
	out += _trail(Way.PATH, 5.0, [Vector3(78, 64, -301), Vector3(86, 64, -301)])
	# The high roads from the quarry and the mountain meet, and end at the broken bridge.
	out += _road(5.0, [Vector3(245, 0, 46), Vector3(270, 4, -20), Vector3(380, 16, -110), Vector3(383, 18, -138), Vector3(386, 18, -152), Vector3(394, 18, -152)])
	out += _road(5.0, [Vector3(169, 36, -212), Vector3(270, 30, -190), Vector3(380, 16, -110)])
	out += _road(5.0, [Vector3(447, 18, -152), Vector3(456, 18, -152), Vector3(472, 24, -150), Vector3(478, 24, -150)])
	# The Split Gorge, from the north wall of the valley round to the east one. It is straight only
	# where the broken bridge crosses it.
	out += _bent(Way.CUT, 30.0, [Vector3(438, -30, -760), Vector3(412, -30.4, -600), Vector3(446, -30.8, -480), Vector3(408, -31.2, -360), Vector3(420.5, -31.7, -235)], 4.5)
	out += _trail(Way.CUT, 30.0, [Vector3(420.5, -31.7, -235), Vector3(420.5, -32, -96), Vector3(442, -32, -77)], 4.5)
	out += _bent(Way.CUT, 30.0, [Vector3(442, -32, -77), Vector3(540, -33, -70), Vector3(640, -34, -94), Vector3(740, -34.6, -56), Vector3(850, -35.2, -86), Vector3(1000, -36, -60)], 4.5)
	# The bed of the river at the bottom of it.
	out += _trail(Way.CUT, 6.0, gorge_river(0.65), 0.7)
	# Whoever falls in can walk out again, through an old mine slope up to the mountain road.
	out += _trail(Way.TUNNEL, 5.0, [Vector3(405.5, -32, -230), Vector3(312, 12, -230)], 4.5)
	out += _trail(Way.PATH, 5.0, [Vector3(310, 12, -230), Vector3(304, 12, -230), Vector3(290, 20.6, -213.5), Vector3(286.5, 20.9, -209.4), Vector3(272.2, 29.9, -192.6), Vector3(270, 30, -190)])
	# Level ground round the last oak, just outside the grove.
	out += _trail(Way.GUIDE, 13.0, [Vector3(438, 0, 42), Vector3(446, 0, 43)])
	# A level meadow at the west end of the valley, with room to build.
	out += _trail(Way.GUIDE, 20.0, [Vector3(-206, -0.4, 14), Vector3(-180, -0.4, 14)])
	# A hill behind the quarry for the castle to stand on.
	out += _trail(Way.GUIDE, 24.0, [Vector3(236, 24.5, -76), Vector3(248, 24.5, -72)])
	# The Sunken Drain: from the marsh under the plateau and down into the cavern.
	out += _road(5.0, [Vector3(178, -13.7, 194), Vector3(212, -13.7, 185), Vector3(232, -13.7, 185)])
	out += _trail(Way.GUIDE, 14.0, [Vector3(262, 4, 130), Vector3(254, 7, 160), Vector3(252, 6, 185), Vector3(252, 8, 215), Vector3(246, 4, 250)])
	out += _trail(Way.GUIDE, 20.0, [Vector3(256, 7, 185), Vector3(300, 9, 180), Vector3(335, 9, 146)])
	out += _trail(Way.TUNNEL, 6.0, [Vector3(286, -13.7, 185), Vector3(336, -45.9, 118)], 5.0)
	# The Under-Gorge Tunnel: from the cavern to the vault below the workshop.
	out += _trail(Way.TUNNEL, 5.0, [Vector3(388, -45.9, 62), Vector3(498, -61.9, -140)], 4.5)
	# Open, nearly level ground to build on, beside the first roads. Farther out it has to be cleared.
	out += _trail(Way.GUIDE, 34.0, [Vector3(96, 1, 12), Vector3(112, 1, 17)])
	out += _trail(Way.GUIDE, 34.0, [Vector3(130, 0, 88), Vector3(148, 0, 82)])
	out += _trail(Way.GUIDE, 38.0, [Vector3(238, 1.5, 90), Vector3(256, 1.5, 99)])
	# An ore road straight from the quarry to the mountain, and roads out into the wilds.
	out += _road(5.0, [Vector3(150, 0, 49), Vector3(140, 3, -10), Vector3(156, 12, -70), Vector3(138, 22, -130), Vector3(169, 36, -212)])
	out += _road(4.0, [Vector3(70, 0, 45), Vector3(34, 1, 74), Vector3(-40, 3, 70), Vector3(-96, 2, 34), Vector3(-134, 1.3, 22), Vector3(-196, 2, 30), Vector3(-262, 8, -36), Vector3(-330, 12, -120)])
	out += _road(4.0, [Vector3(34, 1, 74), Vector3(46, -4, 128), Vector3(4, -12.1, 196), Vector3(-10, -9, 262), Vector3(40, -4, 340), Vector3(112, -2, 420), Vector3(150, 2, 510)])
	out += _road(4.0, [Vector3(240, 31.8, -196.5), Vector3(271, 26.2, -222), Vector3(294, 29, -262), Vector3(320, 30, -290), Vector3(296, 34, -390), Vector3(330, 38, -500)])
	out += _road(4.0, [Vector3(546, 24, -152), Vector3(610, 26, -222), Vector3(668, 26.9, -236), Vector3(750, 30, -230), Vector3(820, 34, -170)])
	for river: Dictionary in Wilds.RIVERS:
		out += Wilds.river_lines(river)
	out += HotPools.ledges()
	out += Ruins.pads()
	for field in fields():
		out += _trail(Way.GUIDE, 20.0, [field - Vector3(7, 0, 0), field + Vector3(7, 0, 0)])
	return out


## A road, with a bend in every long stretch.
static func _road(width: float, points: Array[Vector3]) -> Array[Dictionary]:
	return _bent(Way.PATH, width, points)


static func _bent(way: Way, width: float, points: Array[Vector3], tall := 0.0) -> Array[Dictionary]:
	var soft: Array[Vector3] = []
	for at in Wilds.bend(points):
		soft.append(Vector3(at.x, at.y, at.z))
	return _trail(way, width, soft, tall)


## The creek from the quarry to the marsh, so far under the surface of its water. It is shallow
## where the road from the camp fords it, and wanders on its way down.
static func creek(under := 0.0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for at: Vector4 in [Vector4(179.8, -0.32, 34, 1.9), Vector4(178.6, -0.34, 45, 0.8), Vector4(177.4, -0.42, 55, 0.9), Vector4(171, -3.4, 74, 1.0),
			Vector4(168, -6.2, 92, 1.0), Vector4(174, -8.95, 112, 1.0), Vector4(177, -10.6, 130, 1.0), Vector4(170, -12.2, 148, 1.0), Vector4(160, -13.4, 164, 1.0),
			Vector4(159, -14.05, 184, 1.0), Vector4(160, -14.06, 196, 1.0)]:
		out.append(Vector3(at.x, at.y - under * (at.w if under > 0.0 else 1.0), at.z))
	return out


## The river at the bottom of the gorge, so far under the surface of its water.
static func gorge_river(under := 0.0) -> Array[Vector3]:
	var soft := Wilds.bend([Vector3(438, -30.55, -760), Vector3(412, -30.95, -600), Vector3(446, -31.35, -480), Vector3(408, -31.75, -360), Vector3(421.5, -32.2, -235)])
	soft += Wilds.bend([Vector3(422, -32.55, -96), Vector3(443, -32.55, -76), Vector3(540, -33.3, -69), Vector3(640, -34.2, -94), Vector3(740, -35.0, -56), Vector3(850, -35.7, -86), Vector3(1000, -36.5, -60)])
	var out: Array[Vector3] = []
	for at in soft:
		out.append(Vector3(at.x, at.y - under, at.z))
	return out


## Water that runs in the open, as points on its surface and how wide it is there. The beds are
## the cuts in trails().
static func streams() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"width": 6.4, "points": creek()},
		{"width": 7.8, "points": gorge_river()},
	]
	return out + Wilds.river_surfaces()


## How high the still water of the marsh stands, and a place in it.
const MARSH_WATER := Vector3(124, -14.05, 250)


## Where each site makes its own land, how high the valley meets its north, east, south and west
## edges, and the height below which it is solid rock. So that no site stands in the valley as a
## square, the land outside also swells by `rise` along each edge, runs `lap` metres in over the
## site's own land going down by `sink` a metre, and keeps its height for up to `apron` metres out.
static func footprints() -> Array[Dictionary]:
	return [
		{"area": Rect2(-36, -36, 72, 72), "edges": Vector4(11, 8, 12, 10), "under": -17.0, "rise": Vector4(3, 1.5, 3, 3), "lap": 11.0, "sink": 1.0, "apron": 32.0},
		{"area": Rect2(164, -36, 72, 72), "edges": Vector4(22, 11, 0, 15), "under": -17.0, "rise": Vector4(4, 3, 0, 3), "lap": 17.0, "sink": 1.0, "apron": 36.0},
		{"area": Rect2(364, -36, 72, 72), "edges": Vector4(10, 4, 0, 6), "under": -17.0, "rise": Vector4(3, 1.5, 0, 2.5), "lap": 15.0, "sink": 0.9, "apron": 28.0},
		{"area": Rect2(100, 192, 128, 96), "edges": Vector4(-12.6, 7, -12.6, -12.6), "under": -34.0, "rise": Vector4(0.7, 2, 0.7, 0.7), "lap": 14.0, "sink": 0.4, "apron": 14.0},
		{"area": Rect2(64, -308, 112, 88), "edges": Vector4(64, 36, 36, 36), "under": -4.0, "rise": Vector4(4, 1.5, 0.9, 2), "lap": 14.0, "sink": 1.6, "apron": 30.0},
		{"area": Rect2(312, 40, 96, 96), "edges": Vector4(8, 8, 8, 8), "under": -90.0, "rise": Vector4(2.2, 2.2, 2.2, 2.2), "lap": 60.0, "apron": 16.0},
		{"area": Rect2(476, -188, 72, 72), "edges": Vector4(24, 24, 24, 24), "under": -82.0, "rise": Vector4(2.5, 1.5, 2.5, 1.5), "lap": 14.0, "sink": 0.4, "apron": 20.0},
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
