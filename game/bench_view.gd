extends RefCounted
## What lies on a joining bench: the goods in its two trays, the piece being put together, and what is
## finished and waits to go. They are the real goods, so a look at the bench says what it is short of.

const Cargo := preload("res://cargo.gd")
const SEEN := 32.0  # Metres.
## Where each tray's floor is, in the bench's own space.
const TRAYS := [Vector3(-0.62, 0.125, 0.33), Vector3(0.62, 0.125, 0.33)]
const MIDDLE := Vector3(0.0, 0.105, 0.3)
const LIP := Vector3(0.0, 0.0, 0.64)


## Every good to draw, as [cargo, where it is]. `bench` is from World.bench and `state` from World.state.
static func goods(bench: Dictionary, state: Dictionary, working: bool) -> Array:
	var out: Array = []
	for side in 2:
		var tray: Array = bench.trays[side]
		for i: int in int(tray[1]):
			# Two rows deep, and as high as it takes. No two lie quite alike.
			var at: Vector3 = TRAYS[side] + Vector3(0.02 * sin(i * 2.3), (i / 2) * 0.062, (i % 2) * 0.27 - 0.135)
			out.append([int(tray[0]), Transform3D(Basis(Vector3.UP, sin(i * 3.7) * 0.16).scaled(Vector3.ONE * 0.84), at)])
	if working:
		out.append([int(bench.makes), Transform3D(Basis.IDENTITY, MIDDLE)])
	for i: int in mini(int(state.get("out", 0)), 4):
		out.append([int(bench.makes), Transform3D(Basis(Vector3.RIGHT, 0.42) * Basis(Vector3.UP, sin(i * 2.9) * 0.1), LIP + Vector3.UP * i * 0.07)])
	return out
