class_name GoblinBody
## The bodies a goblin can have. Each is a model in art/models with the bones that goblin.gd turns.
## Everything that depends on where a body's head, belly or boots are is here. Distances are in metres.
## To add one, name it in KINDS, describe it in ABOUT and `stretch`, and give it recoloring masks.

const PLAIN := "goblin"
const KINDS := {"goblin": "Cheerful", "goblin_grumpy": "Grumpy"}

## `neck` is where the head grows from. `toe` and `heel` are the ends of the sole, from the foot bone.
## `paint` is the average painted color of each part, printed by make_masks.py and make_grumpy.py.
const ABOUT := {
	"goblin": {
		"neck": Vector3(0, 1.0, 0.05), "toe": Vector3(0, -0.13, -0.25), "heel": Vector3(0, -0.13, 0.1),
		"masks": "res://art/textures/goblin_mask_%s.png",
		"paint": {"skin": Vector3(0.206, 0.226, 0.073), "hair": Vector3(0.062, 0.055, 0.033), "leather": Vector3(0.071, 0.045, 0.027),
				"shirt": Vector3(0.342, 0.291, 0.234), "trousers": Vector3(0.102, 0.081, 0.053)},
	},
	"goblin_grumpy": {
		"neck": Vector3(0, 1.03, 0.03), "toe": Vector3(0, -0.13, -0.185), "heel": Vector3(0, -0.13, 0.08),
		"masks": "res://art/textures/goblin_grumpy_mask_%s.png",
		"paint": {"skin": Vector3(0.206, 0.224, 0.074), "hair": Vector3(0.11, 0.098, 0.05), "leather": Vector3(0.061, 0.037, 0.023),
				"shirt": Vector3(0.307, 0.251, 0.188), "trousers": Vector3(0.094, 0.073, 0.047)},
	},
}
## Gear is modelled on the plain head. For other heads: the point it hangs from there, the same point here, and its size here.
const GEAR := {
	"goblin_grumpy": {
		"hat": [Vector3(0, 1.235, 0.055), Vector3(0, 1.235, -0.005), Vector3(0.68, 0.74, 0.76)],
		"eyewear": [Vector3(0, 1.172, -0.07), Vector3(0, 1.198, -0.088), Vector3(0.66, 0.66, 0.72)],
		"beard": [Vector3(0, 1.0, -0.075), Vector3(0, 1.072, -0.085), Vector3(0.68, 0.68, 0.68)],
		"moustache": [Vector3(0, 1.088, -0.128), Vector3(0, 1.122, -0.112), Vector3(0.65, 0.65, 0.65)],
	},
}


## Where a piece of gear goes on this body. `slot` is from GoblinGear.SLOTS and `item` is what is worn there.
static func fit(kind: String, slot: String, item: String) -> Transform3D:
	var places: Dictionary = GEAR.get(kind, {})
	var place: Array = places.get(item, places.get(slot, []))
	if place.is_empty():
		return Transform3D.IDENTITY
	var size := Basis.from_scale(place[2])
	return Transform3D(size, place[1] - size * place[0])


## How far a point on the body moves when a slider is at 1.
static func stretch(kind: String, shape: String, p: Vector3) -> Vector3:
	return _stretch_grumpy(shape, p) if kind == "goblin_grumpy" else _stretch_plain(shape, p)


static func _stretch_plain(shape: String, p: Vector3) -> Vector3:
	match shape:
		"ears":
			var root := Vector3(0.13 * signf(p.x), 1.13, 0.08)
			return (p - root) * 0.55 * smoothstep(0.125, 0.19, absf(p.x)) * smoothstep(1.02, 1.035, p.y)
		"nose":
			var out := smoothstep(0.1, 0.15, -p.z) if p.y > 1.1 else smoothstep(0.14, 0.165, -p.z)
			return (p - Vector3(-0.01, 1.15, -0.1)) * 0.5 * out * smoothstep(0.9, 0.92, p.y)
		"head":
			var chin := smoothstep(0.02, 0.07, -p.z) * smoothstep(0.9, 0.93, p.y)
			return (p - ABOUT.goblin.neck) * GoblinLook.HEAD_GROWS * maxf(smoothstep(0.97, 1.06, p.y), chin)
		"belly":
			var high := (p.y - 0.68) / (0.15 if p.y > 0.68 else 0.12)
			var near := exp(-high * high) * (1.0 - smoothstep(0.2, 0.28, absf(p.x)))
			return Vector3(p.x * 0.3, 0, (p.z - 0.06) * (0.55 if p.z < 0.06 else 0.15)) * near
	return Vector3.ZERO


static func _stretch_grumpy(shape: String, p: Vector3) -> Vector3:
	match shape:
		"ears":
			var root := Vector3(0.09 * signf(p.x), 1.165, 0.03)
			return (p - root) * 0.55 * smoothstep(0.085, 0.13, absf(p.x)) * smoothstep(1.08, 1.1, p.y)
		"nose":
			var out := smoothstep(0.1, 0.15, -p.z) * (1.0 - smoothstep(0.03, 0.05, absf(p.x)))
			return (p - Vector3(0, 1.195, -0.1)) * 0.8 * out * smoothstep(1.105, 1.125, p.y) * (1.0 - smoothstep(1.18, 1.21, p.y))
		"head":
			var chin := smoothstep(0.05, 0.09, -p.z) * smoothstep(1.045, 1.065, p.y)
			return (p - ABOUT.goblin_grumpy.neck) * GoblinLook.HEAD_GROWS * maxf(smoothstep(1.03, 1.09, p.y), chin)
		"belly":
			var high := (p.y - 0.72) / 0.15
			var near := exp(-high * high) * (1.0 - smoothstep(0.18, 0.24, absf(p.x)))
			return Vector3(p.x * 0.3, 0, (p.z - 0.02) * (0.7 if p.z < 0.02 else 0.15)) * near
	return Vector3.ZERO
