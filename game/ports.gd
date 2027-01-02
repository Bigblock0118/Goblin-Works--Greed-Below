class_name Ports
extends RefCounted
## Where things go in and out of a machine. They go in from above, through an open funnel, and what a
## machine makes slides down a chute with a red mouth and drops onto the start of its belt.
## The chutes are drawn by art/outlets.gd and turned by outlet_view.gd.

## kind -> its chute, as it is when it points along -z:
##   hub    what it turns about, from the middle of the machine
##   back   where it starts, as (metres out from the hub, height over the hub)
##   lip    where it ends, likewise
##   wide   metres
##   faces  the ways it can point, each with how much further out it stands there. Without them, any way.
##   hid    metres that a load goes before it is out from under the machine
const OUT := {
	"miner": {"hub": Vector3(0, 0.34, 0), "back": Vector2(0.0, -0.02), "lip": Vector2(0.475, -0.19), "wide": 0.28, "hid": 0.2},
	"crusher": {"hub": Vector3.ZERO, "back": Vector2(-0.24, -0.13), "lip": Vector2(0.5, -0.25), "wide": 0.46, "hid": 0.1,
			"faces": {Vector3.BACK: 0.0, Vector3.FORWARD: 0.0, Vector3.RIGHT: 0.0, Vector3.LEFT: 0.0}},
	"crushing_rollers": {"hub": Vector3.ZERO, "back": Vector2(-0.3, -0.25), "lip": Vector2(0.61, -0.37), "wide": 0.6, "hid": 0.15,
			"faces": {Vector3.BACK: 0.0, Vector3.FORWARD: 0.0, Vector3.RIGHT: 0.05, Vector3.LEFT: 0.05}},
	"cam_hammer": {"hub": Vector3.ZERO, "back": Vector2(0.18, -0.38), "lip": Vector2(0.61, -0.45), "wide": 0.44, "hid": 0.05, "hatch": 0.25,
			"faces": {Vector3.BACK: 0.0, Vector3.FORWARD: 0.0}},
	"smelter": {"hub": Vector3.ZERO, "back": Vector2(0.24, 0.07), "lip": Vector2(0.51, -0.02), "wide": 0.22, "hid": 0.05, "hatch": 0.32},
	"kiln": {"hub": Vector3.ZERO, "back": Vector2(0.38, 0.02), "lip": Vector2(0.62, -0.07), "wide": 0.26, "hid": 0.05, "hatch": 0.47},
	"blast_furnace": {"hub": Vector3.ZERO, "back": Vector2(0.44, 0.1), "lip": Vector2(0.76, -0.01), "wide": 0.28, "hid": 0.05, "hatch": 0.56,
			"faces": {Vector3.BACK: 0.0, Vector3.FORWARD: 0.0, Vector3.RIGHT: 0.0, Vector3.LEFT: 0.0}},
	"sawmill": {"hub": Vector3.ZERO, "back": Vector2(0.1, -0.15), "lip": Vector2(0.62, -0.28), "wide": 0.36, "hid": 0.1,
			"faces": {Vector3.BACK: 0.0, Vector3.FORWARD: 0.0, Vector3.RIGHT: 0.19, Vector3.LEFT: 0.19}},
	"trip_hammer": {"hub": Vector3(-0.42, 0, 0), "back": Vector2(-0.1, -0.12), "lip": Vector2(0.33, -0.22), "wide": 0.22, "hid": 0.05,
			"faces": {Vector3.BACK: 0.21, Vector3.FORWARD: 0.21, Vector3.LEFT: 0.0}},
	"hopper": {"hub": Vector3.ZERO, "back": Vector2(-0.08, -0.22), "lip": Vector2(0.46, -0.29), "wide": 0.2, "hid": 0.1,
			"faces": {Vector3.BACK: 0.0, Vector3.FORWARD: 0.0, Vector3.RIGHT: 0.0, Vector3.LEFT: 0.0}},
}

## kind -> the middle of its funnel's rim. Belts end over it. Others take things in over their middle.
const IN := {
	"smelter": Vector3(0, 0.52, 0),
	"kiln": Vector3(0, 0.68, 0),
	"blast_furnace": Vector3(0, 0.97, 0),
	"trip_hammer": Vector3(0.1, 0.64, 0.1),
	"cam_hammer": Vector3(0, 0.84, -0.45),
	"steam_engine": Vector3(-0.28, 0.5, -0.47),
	"chest": Vector3(0, 0.64, 0),
}
const RIM := 0.24  # How far short of the middle of a funnel a belt ends.


## The way a chute points to reach `at`, in the machine's own directions.
static func facing(kind: String, pose: Transform3D, at: Vector3) -> Vector3:
	var chute: Dictionary = OUT[kind]
	var there: Vector3 = (pose.affine_inverse() * at - chute.hub) * Vector3(1, 0, 1)
	if there.length() < 0.05:
		return first_face(kind)
	if not chute.has("faces"):
		return there.normalized()
	var best := first_face(kind)
	for face: Vector3 in chute.faces:
		if there.dot(face) > there.dot(best) + 0.01:
			best = face
	return best


## Where a chute points that leads nowhere yet.
static func first_face(kind: String) -> Vector3:
	return OUT[kind].faces.keys()[0] if OUT[kind].has("faces") else Vector3.FORWARD if kind == "miner" else Vector3.BACK


## Where the chute stands when it points that way.
static func stand(kind: String, face: Vector3) -> Transform3D:
	var chute: Dictionary = OUT[kind]
	return Transform3D(Basis(Vector3.UP, atan2(-face.x, -face.z)), chute.hub + face * float(chute.get("faces", {}).get(face, 0.0)))


## The way a load goes from inside a machine to the start of the belt that leads to `to`. Empty if the
## machine has no chute.
static func way_out(kind: String, pose: Transform3D, to: Vector3) -> PackedVector3Array:
	if not OUT.has(kind):
		return []
	var chute: Dictionary = OUT[kind]
	var at := pose * stand(kind, facing(kind, pose, to))
	var out := -at.basis.z
	var lip := at * Vector3(0, chute.lip.y + 0.07, -chute.lip.x - 0.025)
	return [at * Vector3(0, chute.back.y + 0.06, minf(0.0, -chute.back.x)), lip, lip + out * 0.07 - Vector3.UP * 0.12]


## Where things go into a machine.
static func way_in(kind: String, pose: Transform3D) -> Vector3:
	return pose * (IN[kind] as Vector3) if IN.has(kind) else pose.origin + Vector3.UP * 0.5
