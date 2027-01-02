class_name GoblinBody
## The bodies a goblin can have. Each is a model in art/models with the bones that goblin.gd turns.
## Everything that depends on where a body's head, belly or boots are is here. Distances are in metres.
## To add one, make its model and masks with art/goblin/make_body.py, then name it in KINDS and describe it in ABOUT.

const PLAIN := "goblin"
const CHEST := 0.9  # Only the belly slider moves anything below this.
const NECK := 1.05  # The belly slider moves nothing above this.
const KINDS := {"goblin": "Cheerful", "goblin_grumpy": "Grumpy", "goblin_scout": "Lanky", "goblin_tinker": "Stout"}

## `neck` is where the head grows from. `toe` and `heel` are the ends of the sole, from the foot bone.
## `paint` is the average painted color of each part, printed by make_masks.py and make_body.py.
## `gear`: gear is modelled on the plain head, so for the others each line has where it hangs here and its size here.
## `sits` is how high the hips are above what it sits on, how thick its lap is above the knee joint, and its calf behind it.
## The sliders, for all but the plain goblin. Each pair is where the change starts and where it is full:
## `ears` is their root, how far out, and how high. `nose` is its root, how far forward, how far out it still counts,
## the lowest and highest points, and how much it grows. `head` is how high, then how far forward and how high for the chin.
## `belly` is its height, how tall it is, how far out it fades, its middle from front to back, and how much it grows sideways and forward.
const ABOUT := {
	"goblin": {
		"neck": Vector3(0, 1.0, 0.05), "toe": Vector3(0, -0.13, -0.25), "heel": Vector3(0, -0.13, 0.1), "sits": Vector3(0.145, 0.11, 0.06),
		"masks": "res://art/textures/goblin_mask_%s.png",
		"paint": {"skin": Vector3(0.206, 0.226, 0.073), "hair": Vector3(0.062, 0.055, 0.033), "leather": Vector3(0.071, 0.045, 0.027),
				"shirt": Vector3(0.342, 0.291, 0.234), "trousers": Vector3(0.102, 0.081, 0.053)},
		"gear": {},
	},
	"goblin_grumpy": {
		"neck": Vector3(0, 1.03, 0.03), "toe": Vector3(0, -0.13, -0.185), "heel": Vector3(0, -0.13, 0.08), "sits": Vector3(0.15, 0.1, 0.055),
		"masks": "res://art/textures/goblin_grumpy_mask_%s.png",
		"paint": {"skin": Vector3(0.206, 0.224, 0.074), "hair": Vector3(0.11, 0.098, 0.05), "leather": Vector3(0.061, 0.037, 0.023),
				"shirt": Vector3(0.307, 0.251, 0.188), "trousers": Vector3(0.094, 0.073, 0.047)},
		"gear": {
			"hat": [Vector3(0, 1.235, -0.005), Vector3(0.68, 0.74, 0.76)], "eyewear": [Vector3(0, 1.198, -0.088), Vector3(0.66, 0.66, 0.72)],
			"beard": [Vector3(0, 1.072, -0.085), Vector3(0.68, 0.68, 0.68)], "moustache": [Vector3(0, 1.122, -0.112), Vector3(0.65, 0.65, 0.65)],
		},
		"ears": [Vector3(0.09, 1.165, 0.03), Vector2(0.085, 0.13), Vector2(1.08, 1.1)],
		"nose": [Vector3(0, 1.195, -0.1), Vector2(0.1, 0.15), Vector2(0.03, 0.05), Vector2(1.105, 1.125), Vector2(1.18, 1.21), 0.8],
		"head": [Vector2(1.03, 1.09), Vector2(0.05, 0.09), Vector2(1.045, 1.065)],
		"belly": [0.72, 0.15, Vector2(0.18, 0.24), 0.02, 0.3, 0.7],
	},
	"goblin_scout": {
		"neck": Vector3(0, 1.05, 0.035), "toe": Vector3(0, -0.12, -0.18), "heel": Vector3(0, -0.12, 0.05), "sits": Vector3(0.105, 0.07, 0.02),
		"masks": "res://art/textures/goblin_scout_mask_%s.png",
		"paint": {"skin": Vector3(0.207, 0.224, 0.072), "hair": Vector3(0.052, 0.047, 0.042), "leather": Vector3(0.037, 0.031, 0.024),
				"shirt": Vector3(0.19, 0.174, 0.14), "trousers": Vector3(0.068, 0.061, 0.042)},
		"gear": {
			"hat": [Vector3(0, 1.225, 0.02), Vector3(0.7, 0.78, 0.74)], "eyewear": [Vector3(0, 1.173, -0.052), Vector3(0.62, 0.6, 0.64)],
			"beard": [Vector3(0, 1.046, -0.05), Vector3(0.62, 0.62, 0.62)], "moustache": [Vector3(0, 1.098, -0.082), Vector3(0.6, 0.6, 0.6)],
		},
		"ears": [Vector3(0.085, 1.135, 0.025), Vector2(0.085, 0.125), Vector2(1.05, 1.07)],
		"nose": [Vector3(0, 1.14, -0.07), Vector2(0.08, 0.115), Vector2(0.032, 0.05), Vector2(1.01, 1.025), Vector2(1.15, 1.18), 0.5],
		"head": [Vector2(1.05, 1.1), Vector2(0.03, 0.06), Vector2(1.03, 1.045)],
		"belly": [0.77, 0.12, Vector2(0.08, 0.112), 0.03, 0.3, 1.0],
	},
	"goblin_tinker": {
		"neck": Vector3(0, 1.03, 0.03), "toe": Vector3(0, -0.13, -0.245), "heel": Vector3(0, -0.13, 0.095), "sits": Vector3(0.225, 0.19, 0.04),
		"masks": "res://art/textures/goblin_tinker_mask_%s.png",
		"paint": {"skin": Vector3(0.209, 0.227, 0.073), "hair": Vector3(0.092, 0.09, 0.077), "leather": Vector3(0.019, 0.013, 0.01),
				"shirt": Vector3(0.46, 0.444, 0.395), "trousers": Vector3(0.066, 0.068, 0.057)},
		"gear": {
			"hat": [Vector3(0, 1.235, -0.01), Vector3(1.0, 0.95, 0.88)], "eyewear": [Vector3(0, 1.155, -0.12), Vector3(0.96, 0.9, 0.9)],
			"beard": [Vector3(0, 0.955, -0.13), Vector3(0.95, 0.95, 0.95)], "moustache": [Vector3(0, 1.062, -0.18), Vector3(0.95, 0.95, 0.95)],
		},
		"ears": [Vector3(0.155, 1.13, 0.0), Vector2(0.155, 0.195), Vector2(1.04, 1.06)],
		"nose": [Vector3(0, 1.1, -0.17), Vector2(0.18, 0.215), Vector2(0.05, 0.07), Vector2(0.955, 0.97), Vector2(1.12, 1.16), 0.4],
		"head": [Vector2(1.03, 1.09), Vector2(0.11, 0.135), Vector2(0.93, 0.945)],
		"belly": [0.62, 0.17, Vector2(0.25, 0.31), 0.04, 0.1, 0.35],
	},
}
## The point on the plain goblin that each piece of gear hangs from.
const HANGS := {"hat": Vector3(0, 1.235, 0.055), "eyewear": Vector3(0, 1.172, -0.07), "beard": Vector3(0, 1.0, -0.075), "moustache": Vector3(0, 1.088, -0.128)}


## Where a piece of gear goes on this body. `slot` is from GoblinGear.SLOTS and `item` is what is worn there.
static func fit(kind: String, slot: String, item: String) -> Transform3D:
	var places: Dictionary = ABOUT[kind].gear
	var name := item if places.has(item) else slot
	if not places.has(name):
		return Transform3D.IDENTITY
	var size := Basis.from_scale(places[name][1])
	return Transform3D(size, places[name][0] - size * HANGS[name])


## How far a point on the body moves when a slider is at 1.
static func stretch(kind: String, shape: String, p: Vector3) -> Vector3:
	if kind == PLAIN:
		return _stretch_plain(shape, p)
	var about: Dictionary = ABOUT[kind]
	var at: Array = about[shape]
	match shape:
		"ears":
			var root := Vector3(at[0].x * signf(p.x), at[0].y, at[0].z)
			return (p - root) * 0.55 * _rise(at[1], absf(p.x)) * _rise(at[2], p.y)
		"nose":
			return (p - at[0]) * at[5] * _rise(at[1], -p.z) * (1.0 - _rise(at[2], absf(p.x))) * _rise(at[3], p.y) * (1.0 - _rise(at[4], p.y))
		"head":
			return (p - about.neck) * GoblinLook.HEAD_GROWS * maxf(_rise(at[0], p.y), _rise(at[1], -p.z) * _rise(at[2], p.y))
		"belly":
			var high: float = (p.y - at[0]) / at[1]
			var near := exp(-high * high) * (1.0 - _rise(at[2], absf(p.x)))
			return Vector3(p.x * at[4], 0, (p.z - at[3]) * (at[5] if p.z < at[3] else 0.15)) * near
	return Vector3.ZERO


static func _rise(span: Vector2, value: float) -> float:
	return smoothstep(span.x, span.y, value)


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
