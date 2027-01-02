class_name Ports
extends RefCounted
## Where things leave a machine. What it makes slides down a chute with a red mouth and drops onto the
## start of its belt, and goes into the next machine from above.

## kind -> heights over its middle: where things come into the chute, and its lip.
const OUT := {"miner": [0.34, 0.16]}


## The way a load goes from the middle of a machine to the start of its belt. `way` points at whatever it
## feeds, and `half` is how far the machine reaches that way. Empty if the machine has no chute.
static func way_out(kind: String, at: Vector3, way: Vector3, half: float) -> PackedVector3Array:
	if not OUT.has(kind) or way == Vector3.ZERO:
		return []
	var lip := at + way * minf(half, 0.5) + Vector3.UP * (float(OUT[kind][1]) + 0.06)
	return [at + Vector3.UP * (float(OUT[kind][0]) + 0.04), lip, lip + way * 0.07 - Vector3.UP * 0.12]
