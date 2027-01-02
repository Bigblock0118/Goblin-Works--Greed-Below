extends RefCounted
## What a player is told about a miner: what is in the ground, and the next thing to do when it stands still.

const World := preload("res://world.gd")
const Hud := preload("res://hud.gd")
const Geo := preload("res://geo.gd")
## Where each ore goes, by cargo number. Keep to World::miner_feeds in factory/rules/src/links.rs.
const TAKERS := {0: "crusher", 3: "smelter", 6: "smelter", 9: "smelter", 10: "blast furnace"}
const FARTHEST := 400.0


## Under the crosshair, best first. `name_of` gives the name of a part.
static func lines(world: World, id: int, name_of: Callable, turn: float) -> Array[String]:
	var out: Array[String] = []
	var to: int = world.part(id).to
	var at: Vector3 = world.pose(id).origin
	var seam: Dictionary = world.seam_at(at)
	var next := "Put a %s within 25 m, then press L on this and on that." % TAKERS.get(int(seam.get("cargo", 0)), "chest")
	match str(world.state(id).status):
		"no ore here":
			out.append("It stands on bare ground, so there is nothing to dig. " + nearest(world, at, turn))
			return out
		"seam empty":
			out.append("The ore here has run out. " + nearest(world, at, turn))
			return out
		"no belt":
			out.append("Nothing turns its drill. Press L on a waterwheel or pulley within 15 m, then on this, to run a belt.")
		"output full":
			out.append("Its spout is full, and nothing takes the ore. " + next if to == 0 else "The %s can't take any more. Look there for what is wrong." % name_of.call(to))
		_:
			if to == 0:
				out.append("Nothing takes its ore yet. " + next)
	out.append(Hud.seam_line(seam))
	return out


## Where else there is ore: "Nearest ore: Lean Iron Seam, 24 m behind you." `turn` is the way the player faces.
static func nearest(world: World, at: Vector3, turn: float) -> String:
	var best := FARTHEST
	var text := ""
	var pit := Geo.origin("quarry")
	var from := Vector2(Geo.ORE_ZONE.position)
	var spots: Array = [{"name": "Iron Seam", "from": pit + Vector3(from.x, 0, from.y), "to": pit + Vector3(Geo.ORE_ZONE.end.x, 0, Geo.ORE_ZONE.end.y)}]
	spots.append_array(Geo.seams())
	for seam: Dictionary in spots:
		var spot := Vector3(clampf(at.x, seam.from.x + 1.0, seam.to.x - 1.0), 0, clampf(at.z, seam.from.z + 1.0, seam.to.z - 1.0))
		var far := Vector2(spot.x - at.x, spot.z - at.z).length()
		if far >= best:
			continue
		spot.y = world.land_top(spot.x, spot.z) + 0.5
		if OreGround.can_dig(world, spot):  # Not one that lies deep below.
			best = far
			text = "Nearest ore: %s, %d m %s." % [seam.name, maxi(1, roundi(far)), way(spot - at, turn)]
	return text


static func way(to: Vector3, turn: float) -> String:
	var ahead := to.rotated(Vector3.UP, -turn)
	if absf(ahead.z) >= absf(ahead.x):
		return "ahead" if ahead.z < 0.0 else "behind you"
	return "to your right" if ahead.x > 0.0 else "to your left"
