class_name Footing
## How things stand on uneven ground. Small things lean with the slope, and heavy ones settle to the
## lowest ground under them, so that nothing floats at one side. See "Placing things" in docs/art-style.md.


## The turn that lays something flat on the ground at `at`, when it reaches `reach` metres from its middle.
static func lean(at: Vector3, reach: float, height: Callable) -> Basis:
	var run_x: float = height.call(at.x + reach, at.z) - height.call(at.x - reach, at.z)
	var run_z: float = height.call(at.x, at.z + reach) - height.call(at.x, at.z - reach)
	var up := Vector3(-run_x, 2.0 * reach, -run_z).normalized()
	return Basis(Quaternion(Vector3.UP, up))


## Where to set something of that reach so that it lies with the slope and no corner hangs in the air.
static func rest(at: Vector3, reach: float, yaw: float, height: Callable) -> Transform3D:
	var turn := lean(at, reach, height)
	var spot := Vector3(at.x, height.call(at.x, at.z), at.z)
	var gap := 0.0
	for i in 8:
		var edge := spot + turn * Vector3(reach, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)
		gap = maxf(gap, edge.y - float(height.call(edge.x, edge.z)))
	return Transform3D(turn * Basis(Vector3.UP, deg_to_rad(yaw)), spot - Vector3.UP * minf(gap, 0.12))


## The lowest ground under something round, for what is too heavy to lie on top of a bump.
static func low(at: Vector3, reach: float, height: Callable) -> float:
	var out: float = height.call(at.x, at.z)
	for i in 8:
		var edge := Vector2(at.x, at.z) + Vector2.from_angle(i * TAU / 8.0) * reach
		out = minf(out, height.call(edge.x, edge.y))
	return out
