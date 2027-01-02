extends RefCounted
## Timber, planks, forged goods and fuel as they lie on a belt, about 0.3 m across.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


## Adds a model to the kit. False if this file has none of that name.
static func build(kit: Shapes, kind: String) -> bool:
	match kind:
		"timber":
			# A short split log with its bark on.
			kit.turned(Vector3(-0.2, 0.07, 0), X, [Vector2(0, 0), Vector2(0, 0.066), Vector2(0.4, 0.072), Vector2(0.4, 0)], "oak_bark", 12, 0.006)
			for side: float in [-1.0, 1.0]:
				kit.turned(Vector3(0.2 * side, 0.07, 0), X * side, [Vector2(0, 0.06), Vector2(0.004, 0.056), Vector2(0.004, 0)], "oak_end", 12)
		"planks":
			kit.bar(Vector3(-0.2, 0.02, -0.045), Vector3(0.2, 0.02, -0.045), 0.085, 0.03, Y, "oak_board", 0.004, "oak_end")
			kit.bar(Vector3(-0.19, 0.02, 0.05), Vector3(0.21, 0.02, 0.05), 0.085, 0.03, Y, "oak_board", 0.004, "oak_end")
			kit.bar(Vector3(-0.2, 0.052, 0.0), Vector3(0.19, 0.052, 0.02), 0.09, 0.03, Y, "oak_board", 0.004, "oak_end")
		"fittings":
			# A strap, a bolt and a ring.
			kit.bar(Vector3(-0.15, 0.012, -0.05), Vector3(0.13, 0.012, -0.07), 0.05, 0.016, Y, "iron_bar", 0.003)
			for x: float in [-0.11, 0.09]:
				kit.rivet(Vector3(x, 0.02, -0.06), Y, "iron_plate", 0.012)
			kit.pipe(Vector3(-0.1, 0.022, 0.05), Vector3(0.05, 0.022, 0.09), 0.014, "iron_bar", 8)
			kit.turned(Vector3(0.05, 0.022, 0.09), Vector3(0.966, 0, 0.258), [Vector2(0, 0), Vector2(0, 0.026), Vector2(0.02, 0.026), Vector2(0.02, 0)], "iron_plate", 6)
			kit.hoop(Vector3(0.1, 0.014, 0.01), Y, 0.045, 0.02, 0.014, "iron_bar", 14)
		"mechanisms":
			# A small toothed wheel on its axle.
			kit.turned(Vector3(0, 0.03, 0), Y, [Vector2(0, 0), Vector2(0, 0.1), Vector2(0.03, 0.1), Vector2(0.03, 0)], "iron_plate", 20)
			for i in 10:
				var out := Basis(Y, i * TAU / 10) * X
				kit.bar(out * 0.09 + Y * 0.045, out * 0.13 + Y * 0.045, 0.03, 0.028, Y, "iron_bar", 0.0)
			kit.pipe(Vector3(0, 0, 0), Vector3(0, 0.11, 0), 0.018, "brass", 10)
		"copper_ingot", "silver_ingot":
			# Cast like the iron ones, in their own metal.
			var metal := "copper_plate" if kind == "copper_ingot" else "steel_plate"
			kit.bar(Vector3(-0.15, 0.05, 0), Vector3(0.15, 0.05, 0), 0.12, 0.08, Y, metal, 0.006)
			kit.bar(Vector3(-0.16, 0.02, 0), Vector3(0.16, 0.02, 0), 0.15, 0.04, Y, metal, 0.006)
		"silver_ore":
			# Grey rock with bright metal showing through.
			kit.stone(Vector3(0, 0.1, 0), Vector3(0.16, 0.12, 0.14), "quarry_rock", 0.3, 0.16)
			for fleck: Array in [[Vector3(0.1, 0.16, 0.07), 0.05], [Vector3(-0.08, 0.17, 0.05), 0.045], [Vector3(0.02, 0.11, 0.12), 0.05], [Vector3(-0.12, 0.09, -0.05), 0.045], [Vector3(0.04, 0.19, -0.05), 0.05]]:
				kit.stone(fleck[0], Vector3(fleck[1], fleck[1] * 0.7, fleck[1]), "steel_plate", 0.7, 0.2, Basis(Y, fleck[1] * 60.0), 2)
		"charcoal":
			# Burnt sticks, which keep the shape of the wood.
			for stick: Array in [[-0.08, 0.1, 0.038, 0.0], [0.02, -0.15, 0.042, 0.0], [0.1, 0.2, 0.034, 0.0], [-0.03, 0.9, 0.036, 0.075]]:
				var along := Basis(Y, stick[1]) * Z
				var middle := Vector3(stick[0], stick[2] + stick[3], 0)
				kit.turned(middle - along * 0.12, along, [Vector2(0, 0), Vector2(0, stick[2] * 0.9), Vector2(0.12, stick[2]), Vector2(0.24, stick[2] * 0.85), Vector2(0.24, 0)], kind, 7, 0.01)
		"coal_seam":
			# Loose lumps with flat broken faces.
			for lump: Array in [[Vector3(-0.07, 0.05, 0.02), 0.075], [Vector3(0.06, 0.055, -0.04), 0.08], [Vector3(0.05, 0.04, 0.09), 0.055], [Vector3(-0.02, 0.12, 0.0), 0.055]]:
				kit.stone(lump[0], Vector3(lump[1] * 1.15, lump[1] * 0.8, lump[1]), kind, 0.6, 0.14, Basis(Y, lump[1] * 40.0), 3)
		_: return false
	return true
