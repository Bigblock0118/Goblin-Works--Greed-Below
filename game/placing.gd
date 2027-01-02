extends RefCounted
## Where a part in hand goes when the player points at something: which way it faces, and how it
## lines up with what is there. The rules still have the last word, in World.place_problem().

const World := preload("res://world.gd")

## These run away from the player, along their own x. The rest turn their front (+z) to the player.
const LONG := ["beam", "deck", "hinge", "shaft", "chute", "slat_belt", "water_pipe", "hauler"]
## Two of a kind meet end to end, and decks along any edge.
const MEETS := ["beam", "deck", "chute", "slat_belt", "guardrail", "water_pipe"]
const NEAR_END := 0.45  # Metres from an end or edge within which the next part carries on from it.
const PULL := 0.16  # Metres from flush or centred within which a part slides into line.
const STEEP := 0.5
const HOPS := 6  # Decks to look across for a free edge.


## The way a part faces until the player turns it: square with what it goes on, or else with the
## valley, and the quarter turn nearest to where the player looks. `now` stays unless it is clearly wrong.
static func facing(world: World, kind: String, onto: int, hit: Vector3, normal: Vector3, look: Vector3, now: int) -> int:
	var along := Vector2(look.x, look.z)
	if kind == "ladder" and absf(normal.y) < STEEP:
		along = -Vector2(normal.x, normal.z)  # Its back to the wall.
		if onto == 0:
			return posmod(roundi(rad_to_deg(atan2(normal.x, normal.z)) / 15.0) * 15, 360)
	if along.length() < 0.05:
		return now
	var spec := world.part(onto)
	var square: int = spec.get("yaw", 0)
	if kind == "guardrail" and spec.get("k") == "deck" and not spec.up:
		var half := World.size_of(spec) / 2.0
		var at := world.pose(onto).affine_inverse() * hit
		return posmod(square + (90 if half.x - absf(at.x) < half.z - absf(at.z) else 0), 360)
	var wanted := rad_to_deg(atan2(-along.y, along.x) if kind in LONG else atan2(-along.x, -along.y))
	if posmod(now - square, 90) == 0 and absf(angle_difference(deg_to_rad(now), deg_to_rad(wanted))) < deg_to_rad(55.0):
		return now
	return posmod(square + roundi((wanted - square) / 90.0) * 90, 360)


## Carries on from the end or edge of another of its kind: {p, yaw}, or {} if that is not what is
## pointed at. `turned` means that the player chose the way it faces.
static func carry_on(world: World, spec: Dictionary, onto: int, hit: Vector3, turned: bool) -> Dictionary:
	var old := world.part(onto)
	if not spec.k in MEETS or old.get("k") != spec.k or bool(old.up) != bool(spec.up):
		return {}
	var yaw: int = spec.yaw if turned or spec.k == "deck" else int(old.yaw)
	var quarters := posmod(yaw - int(old.yaw), 360)
	if quarters % (90 if spec.k == "deck" else 180) != 0:
		return {}
	var frame := world.pose(onto).orthonormalized()
	var half := World.size_of(old) / 2.0
	var at := frame.affine_inverse() * hit
	var axis := 0
	if spec.k == "deck" and half.z - absf(at.z) < half.x - absf(at.x):
		axis = 2
	if half[axis] - absf(at[axis]) > minf(NEAR_END, half[axis] * 0.6):
		return {}
	var mine := spec.duplicate()
	mine.yaw = yaw
	var out := Vector3.ZERO
	out[axis] = (1.0 if at[axis] >= 0.0 else -1.0) * (half[axis] + _reach(mine, frame.basis)[axis])
	return {"p": frame * out, "yaw": yaw}


## Resting against the side pointed at, and in line with the part's own edges and middle however it
## is turned. A `grid` of 0 leaves it exactly where it was pointed.
static func against(world: World, spec: Dictionary, onto: int, hit: Vector3, normal: Vector3, grid: float, fine: bool) -> Vector3:
	var frame := world.pose(onto).orthonormalized()
	var half := World.size_of(world.part(onto)) / 2.0
	var mine := _reach(spec, frame.basis)
	var way := frame.basis.transposed() * normal
	var at := frame.affine_inverse() * (hit + normal * _reach(spec, Basis(normal, normal, normal)).x)
	if grid > 0.0:
		for axis in 3:
			if absf(way[axis]) >= STEEP:
				continue
			var to := snappedf(at[axis], grid)
			if not fine:
				var closest := PULL
				for line: float in [0.0, half[axis] - mine[axis], mine[axis] - half[axis]]:
					if absf(at[axis] - line) < closest:
						closest = absf(at[axis] - line)
						to = line
			at[axis] = to
	return frame * at


## The next deck past the edge of the one the player stands on, for looking out over a drop.
## {p, on}, or {} if the player looks at the deck itself or too far out.
static func past_edge(world: World, space: PhysicsDirectSpaceState3D, spec: Dictionary, floor_id: int, eye: Vector3, look: Vector3, reach: float) -> Dictionary:
	var old := world.part(floor_id)
	if spec.k != "deck" or spec.up or old.get("k") != "deck" or old.up or posmod(int(spec.yaw) - int(old.yaw), 90) != 0:
		return {}
	var frame := world.pose(floor_id).orthonormalized()
	var seen: Variant = Plane(frame.basis.y, frame.origin).intersects_ray(eye, look)
	if seen == null or eye.distance_to(seen) > reach:
		return {}
	var on := floor_id
	for hop in HOPS:
		var half := World.size_of(world.part(on)) / 2.0
		frame = world.pose(on).orthonormalized()
		var at := frame.affine_inverse() * (seen as Vector3)
		var mine := _reach(spec, frame.basis)
		var over := Vector2(absf(at.x) - half.x, absf(at.z) - half.z)
		if over.x <= 0.0 and over.y <= 0.0:
			return {}
		var axis := 0 if over.x >= over.y else 2
		var out := Vector3.ZERO
		out[axis] = signf(at[axis]) * (half[axis] + mine[axis])
		var there := frame * out
		var query := PhysicsPointQueryParameters3D.new()
		query.position = there
		var next := 0
		for found: Dictionary in space.intersect_point(query, 8):
			var id: int = found.collider.get_meta("part_id", 0)
			if world.part(id).get("k") == "deck" and not world.part(id).up:
				next = id
		if next == 0:
			# Any further out and it is not clear that this is the edge that is meant.
			return {"p": there, "on": on} if absf(at[axis]) - half[axis] < mine[axis] * 2.0 + 1.0 else {}
		on = next
	return {}


## Half the size of a part, measured along each side of `frame`.
static func _reach(spec: Dictionary, frame: Basis) -> Vector3:
	var half := World.size_of(spec) / 2.0
	var turned := World.base_of({"k": spec.k, "len": spec.len, "wid": spec.wid, "p": [0, 0, 0], "yaw": spec.yaw, "up": spec.up}).basis
	var out := Vector3.ZERO
	for axis in 3:
		for side in 3:
			out[axis] += absf(frame[axis].dot(turned[side])) * half[side]
	return out
