class_name Lanterns
## Everything that goblins carry light in: candle lanterns on posts and hooks, the oil work-lamp,
## and torches. Iron, glass, and a flame that moves (lamp_light.gdshader). Each is two draws.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

## From the hook that a candle lantern hangs on down to its flame, in metres at full size.
const FLAME := Vector3(0, -0.285, 0)
## Where the light of each comes from.
const CAMP_HOOK := Vector3(0.36, 1.38, 0)
const POST_HOOK := Vector3(0.1, 0.535, 0)
const POST_SIZE := 0.9
const SET_HOOK := Vector3(0, 0.421, 0)
const SPIKE_HOOK := Vector3(0, 0.0, 0.3)
const WORK_FLAME := Vector3(0, -0.1, 0)
const TORCH_FLAME := Vector3(0, 0.25, 0)


## A candle in an iron frame with four panes of glass, under a tin roof with a vent. It hangs from `hook`.
static func candle(kit: Worn, hook: Vector3, size := 1.0, turn := 0.0) -> void:
	var before := kit.here
	kit.here = before * Transform3D(Basis(Y, turn) * Basis.from_scale(Vector3.ONE * size), hook)
	const FLOOR := -0.405
	const EAVE := -0.16
	const LOW := 0.072  # Half the width at the bottom and at the top.
	const HIGH := 0.092
	_wire(kit, [Vector3(-0.05, -0.085, 0), Vector3(-0.056, -0.05, 0), Vector3(-0.036, -0.014, 0), Vector3(0, 0.0, 0), Vector3(0.036, -0.014, 0), Vector3(0.056, -0.05, 0), Vector3(0.05, -0.085, 0)], 0.0045)
	_flame(kit, Vector3(0, FLAME.y - 0.03, 0), 0.066, 0.0115)
	# The floor, on four feet, with a brass pan and a candle that has run.
	kit.bar(Vector3(0, FLOOR, 0), Vector3(0, FLOOR + 0.014, 0), 0.172, 0.172, Z, "iron_plate", 0.0015)
	kit.bar(Vector3(0, FLOOR + 0.013, 0), Vector3(0, FLOOR + 0.024, 0), 0.15, 0.15, Z, "iron_bar", 0.0)
	for side in 4:
		kit.turned(Basis(Y, side * PI / 2) * Vector3(0.066, FLOOR - 0.014, 0.066), Y, [Vector2(0, 0), Vector2(0.002, 0.009), Vector2(0.016, 0.012)], "iron_bar", 8)
	kit.turned(Vector3(0, FLOOR + 0.024, 0), Y, [Vector2(0, 0.03), Vector2(0.004, 0.044), Vector2(0.012, 0.047), Vector2(0.012, 0.043), Vector2(0.006, 0.022), Vector2(0.006, 0)], "brass", 14)
	kit.turned(Vector3(0, FLOOR + 0.028, 0), Y, [Vector2(0, 0.03), Vector2(0.006, 0.027), Vector2(0.012, 0.0205), Vector2(0.044, 0.019), Vector2(0.054, 0.0165), Vector2(0.05, 0.006), Vector2(0.05, 0)], "canvas", 12, 0.0016)
	kit.pipe(Vector3(0, FLOOR + 0.076, 0), Vector3(0.001, FLAME.y - 0.024, 0), 0.0017, "charcoal", 5)
	for side in 4:
		var way := Basis(Y, side * PI / 2)
		var a := way * Vector3(-LOW, FLOOR + 0.024, LOW)
		var b := way * Vector3(LOW, FLOOR + 0.024, LOW)
		var c := way * Vector3(HIGH, EAVE, HIGH)
		var d := way * Vector3(-HIGH, EAVE, HIGH)
		var out := (b - a).cross(d - a).normalized()
		# The frame: a post on the corner, rails, and wires that guard the glass.
		kit.bar(a, d, 0.0135, 0.0135, out, "iron_bar", 0.001)
		kit.bar(a + Y * 0.005, b + Y * 0.005, 0.014, 0.011, out, "iron_bar", 0.0)
		kit.bar(d - Y * 0.005, c - Y * 0.005, 0.016, 0.012, out, "iron_bar", 0.0)
		kit.rivet(d - Y * 0.006 + out * 0.007, out, "iron_bar", 0.005)
		for f: float in [0.3, 0.72]:
			kit.pipe(a.lerp(d, f) + out * 0.006, b.lerp(c, f) + out * 0.006, 0.0024, "iron_bar", 5)
		_pane(kit, a, b, c, d, out)
		# The roof: a sheet on each side, its rim turned down, sooty towards the vent.
		const RIM := 0.116
		const NECK := 0.034
		var e := way * Vector3(-RIM, EAVE, RIM)
		var g := way * Vector3(RIM, EAVE, RIM)
		kit.soot = 0.35
		_sheet(kit, e, g, way * Vector3(NECK, EAVE + 0.062, NECK), way * Vector3(-NECK, EAVE + 0.062, NECK), "iron_plate")
		kit.soot = 0.0
		kit.bar(e - Y * 0.004, g - Y * 0.004, 0.005, 0.014, Y, "iron_bar", 0.001)
		kit.bar(e, way * Vector3(-NECK, EAVE + 0.063, NECK), 0.008, 0.006, Y, "iron_bar", 0.001)
	# The vent and its cap.
	kit.soot = 0.5
	kit.turned(Vector3(0, EAVE + 0.055, 0), Y, [Vector2(0, 0.037), Vector2(0.006, 0.039), Vector2(0.024, 0.031)], "iron_plate", 14)
	for i in 4:
		var side := Basis(Y, (i + 0.5) * PI / 2) * X
		kit.bar(side * 0.03 + Y * (EAVE + 0.07), side * 0.03 + Y * (EAVE + 0.1), 0.01, 0.003, side, "iron_bar", 0.0)
	kit.turned(Vector3(0, EAVE + 0.092, 0), Y, [Vector2(0.002, 0.0), Vector2(0, 0.05), Vector2(0.004, 0.051), Vector2(0.024, 0.024), Vector2(0.032, 0.0)], "iron_plate", 14)
	kit.soot = 0.0
	kit.here = before


## An oak post with an arm, for camps and paths, and a candle lantern on its hook. It stands on the origin.
static func camp_post(kit: Worn) -> void:
	kit.bar(Vector3(0, -0.12, 0), Vector3(0.008, 1.62, 0), 0.1, 0.1, Z, "oak_beam", 0.009, "oak_end")
	for i in 4:  # Stones wedged round its foot.
		var way := Basis(Y, i * PI / 2 + 0.5)
		kit.stone(way * Vector3(0.105, 0.015, 0), Vector3(0.062, 0.05, 0.07), "loose_rock", 0.5, 0.14, way, 3)
	_arm(kit, Vector3(0.005, 1.5, 0), 0.47, 0.075, CAMP_HOOK)
	candle(kit, CAMP_HOOK, 1.0, 0.2)


## The one that players build (fits 0.5 x 1.4 x 0.5, and its middle is the origin).
static func post(kit: Worn) -> void:
	for i in 3:
		var way := Basis(Y, i * TAU / 3 + 0.4)
		kit.stone(Vector3(-0.14, -0.655, 0) + way * Vector3(0.05, 0, 0), Vector3(0.055, 0.04, 0.06), "loose_rock", 0.5, 0.14, way, 3)
	kit.bar(Vector3(-0.14, -0.69, 0), Vector3(-0.14, 0.695, 0), 0.09, 0.09, Z, "oak_beam", 0.008, "oak_end")
	_arm(kit, Vector3(-0.14, 0.62, 0), 0.37, 0.06, POST_HOOK)
	candle(kit, POST_HOOK, POST_SIZE)


## A lantern on a short chain, for the beams of old works. It hangs from the origin.
static func hung(kit: Worn) -> void:
	_chain(kit, Vector3.ZERO, Vector3(0, -0.1, 0))
	candle(kit, Vector3(0, -0.1, 0), 1.15)


## A lantern set down on a crate, a barrel or the ground. Its feet stand on the origin.
static func set_down(kit: Worn) -> void:
	candle(kit, SET_HOOK, 1.0, 0.6)


## An iron spike driven into rock, with a lantern on its hooked end. The origin is the face of the rock, and +Z is out of it.
static func spike(kit: Worn) -> void:
	kit.forged([Vector3(0, -0.02, -0.12), Vector3(0.003, 0.0, 0.1), Vector3(0, 0.022, SPIKE_HOOK.z - 0.03), Vector3(0, 0.03, SPIKE_HOOK.z + 0.02)], [Vector2(0.012, 0.012), Vector2(0.016, 0.014), Vector2(0.013, 0.012), Vector2(0.009, 0.009)], Y, "iron_bar", 0.6)
	_wire(kit, [Vector3(0, 0.022, SPIKE_HOOK.z - 0.02), Vector3(0, 0.006, SPIKE_HOOK.z - 0.012), Vector3(0, -0.004, SPIKE_HOOK.z), Vector3(0, 0.008, SPIKE_HOOK.z + 0.014)], 0.0045)
	candle(kit, SPIKE_HOOK, 1.0, 0.3)


## A miner's oil lamp: a brass fount, a glass chimney in a wire cage, and a beaten copper hood that
## throws the light down (fits 0.4 x 0.7 x 0.4).
static func work_lamp(kit: Worn) -> void:
	_wire(kit, [Vector3(-0.045, 0.25, 0), Vector3(-0.05, 0.29, 0), Vector3(-0.03, 0.33, 0), Vector3(0, 0.342, 0), Vector3(0.03, 0.33, 0), Vector3(0.05, 0.29, 0), Vector3(0.045, 0.25, 0)], 0.006)
	_flame(kit, WORK_FLAME - Y * 0.045, 0.1, 0.02)
	# The fount, its filler cap, and the burner with the wheel that turns up the wick.
	kit.turned(Vector3(0, -0.345, 0), Y, [Vector2(0, 0), Vector2(0, 0.098), Vector2(0.01, 0.106), Vector2(0.018, 0.1), Vector2(0.028, 0.112), Vector2(0.075, 0.114), Vector2(0.1, 0.1), Vector2(0.118, 0.06), Vector2(0.126, 0.042)], "brass", 22, 0.0012)
	kit.turned(Vector3(0.07, -0.245, 0.03), Vector3(0.3, 1, 0.1), [Vector2(0, 0.017), Vector2(0.012, 0.017), Vector2(0.014, 0.012), Vector2(0.018, 0)], "brass", 10)
	kit.turned(Vector3(0, -0.225, 0), Y, [Vector2(0, 0.04), Vector2(0.01, 0.048), Vector2(0.028, 0.048), Vector2(0.034, 0.056), Vector2(0.04, 0.056), Vector2(0.044, 0.03), Vector2(0.066, 0.016), Vector2(0.066, 0)], "brass", 18)
	kit.pipe(Vector3(0, -0.208, 0), Vector3(0, -0.208, 0.085), 0.004, "iron_bar", 6)
	kit.turned(Vector3(0, -0.208, 0.083), Z, [Vector2(0, 0), Vector2(0, 0.013), Vector2(0.006, 0.013), Vector2(0.006, 0)], "brass", 10)
	# The chimney of glass.
	_globe(kit, WORK_FLAME.y, [Vector2(-0.184, 0.048), Vector2(-0.165, 0.064), Vector2(-0.135, 0.079), Vector2(-0.1, 0.084), Vector2(-0.06, 0.078), Vector2(-0.015, 0.06), Vector2(0.03, 0.047), Vector2(0.085, 0.043)])
	# The cage, bowed out round the glass.
	for i in 4:
		var way := Basis(Y, (i + 0.5) * PI / 2)
		_wire(kit, [way * Vector3(0.1, -0.262, 0), way * Vector3(0.113, -0.2, 0), way * Vector3(0.118, -0.1, 0), way * Vector3(0.11, 0.0, 0), way * Vector3(0.1, 0.11, 0)], 0.005)
	for y: float in [-0.17, -0.03]:
		kit.hoop(Vector3(0, y, 0), Y, 0.12 if y < -0.1 else 0.117, 0.009, 0.006, "iron_bar", 20)
	# The hood, hammered from one sheet, and the vent over it.
	kit.turned(Vector3(0, 0.045, 0), Y, [Vector2(0.006, 0.18), Vector2(0, 0.184), Vector2(-0.003, 0.19), Vector2(0.006, 0.193), Vector2(0.03, 0.166), Vector2(0.062, 0.128), Vector2(0.095, 0.083), Vector2(0.11, 0.058)], "copper_plate", 26, 0.0022)
	kit.soot = 0.5
	kit.turned(Vector3(0, 0.05, 0), Y, [Vector2(0.1, 0.04), Vector2(0.085, 0.08), Vector2(0.052, 0.125), Vector2(0.02, 0.163), Vector2(0.0, 0.183)], "copper_plate", 26)
	kit.soot = 0.3
	kit.turned(Vector3(0, 0.15, 0), Y, [Vector2(0, 0.062), Vector2(0.01, 0.065), Vector2(0.016, 0.05), Vector2(0.06, 0.047), Vector2(0.064, 0.066), Vector2(0.071, 0.068), Vector2(0.098, 0.042), Vector2(0.112, 0.0)], "iron_plate", 18)
	kit.soot = 0.0
	for i in 8:
		var out := Basis(Y, i * TAU / 8) * X
		kit.rivet(out * 0.068 + Y * 0.147, out + Y * 1.2, "iron_bar", 0.006)


## A stake with an iron basket of burning pitch wood (fits 0.3 x 0.7 x 0.3).
static func torch(kit: Worn) -> void:
	_fire(kit, Vector3(0, 0.14, 0), 0.2, 0.034)
	kit.forged([Vector3(0.004, -0.345, 0), Vector3(-0.003, -0.15, 0.003), Vector3(0.002, 0.02, -0.002), Vector3(0, 0.13, 0)], [Vector2(0.021, 0.02), Vector2(0.024, 0.023), Vector2(0.027, 0.026), Vector2(0.028, 0.027)], Z, "oak_bark", 0.9)
	kit.coil(Vector3(0, -0.14, 0), Vector3(0, -0.06, 0), 0.026, 0.005, "rope", 12)
	kit.soot = 0.6
	kit.hoop(Vector3(0, 0.035, 0), Y, 0.036, 0.03, 0.007, "iron_bar", 14)
	for i in 6:
		var way := Basis(Y, i * TAU / 6)
		_wire(kit, [way * Vector3(0.033, 0.025, 0), way * Vector3(0.04, 0.07, 0), way * Vector3(0.068, 0.11, 0), way * Vector3(0.086, 0.16, 0), way * Vector3(0.094, 0.215, 0)], 0.006)
	for ring: Vector2 in [Vector2(0.115, 0.077), Vector2(0.195, 0.096)]:
		kit.hoop(Vector3(0, ring.x, 0), Y, ring.y, 0.014, 0.006, "iron_bar", 18)
	kit.soot = 1.0
	for i in 5:  # Split wood, burnt black.
		var way := Basis(Y, i * TAU / 5 + 0.3)
		kit.bar(way * Vector3(0.012, 0.08, 0.01), way * Vector3(0.05, 0.2 + (i % 2) * 0.03, 0), 0.03, 0.026, way * X, "charcoal", 0.004)
	kit.soot = 0.0


## The head of the torch that is carried: rag soaked in pitch, bound on with cord, and alight.
static func torch_head(kit: Worn) -> void:
	_fire(kit, Vector3(0, 0.27, 0), 0.19, 0.03)
	kit.soot = 0.75
	for turn: Array in [[0.205, 0.034, 0.013], [0.232, 0.039, 0.0145], [0.262, 0.041, 0.015], [0.292, 0.038, 0.0145], [0.316, 0.028, 0.013]]:
		kit.coil(Vector3(0, turn[0] - 0.008, 0), Vector3(0, turn[0] + 0.012, 0), turn[1] - 0.012, turn[2], "canvas", 12)
	kit.turned(Vector3(0, 0.315, 0), Y, [Vector2(0, 0.032), Vector2(0.014, 0.024), Vector2(0.02, 0)], "charcoal", 10, 0.002)
	kit.soot = 0.3
	kit.coil(Vector3(0, 0.182, 0), Vector3(0, 0.2, 0), 0.025, 0.004, "rope", 12)
	kit.pipe(Vector3(-0.03, 0.21, 0.034), Vector3(0.03, 0.3, 0.036), 0.0035, "rope", 6)
	kit.pipe(Vector3(0.03, 0.21, -0.034), Vector3(-0.03, 0.3, -0.036), 0.0035, "rope", 6)
	kit.soot = 0.0


# --- Pieces

## An arm let into the post, with a brace, an iron strap, and the hook a lantern hangs on.
static func _arm(kit: Worn, at: Vector3, long: float, thick: float, hook: Vector3) -> void:
	var end := at + X * (long - thick)
	kit.bar(at - X * thick * 1.1, end, thick, thick, Y, "oak_beam", 0.006, "oak_end")
	kit.bar(at + Vector3(0.02, -0.2, 0), at + Vector3(long * 0.42, -thick * 0.3, 0), thick * 0.62, thick * 0.62, Z, "oak_beam", 0.004, "oak_end")
	kit.band(at - Y * 0.0, X, Y, thick, thick, 0.03)
	for z: float in [-1.0, 1.0]:
		kit.nut(at + Vector3(0, -0.2, z * thick * 0.66), Z * z, 0.008)
	kit.band(Vector3(hook.x, at.y, at.z), X, Y, thick, thick, 0.022)
	var under := at.y - thick / 2
	_wire(kit, [Vector3(hook.x, under + 0.004, 0), Vector3(hook.x, lerpf(under, hook.y, 0.45), 0), Vector3(hook.x, hook.y + 0.004, 0.011), Vector3(hook.x, hook.y - 0.007, 0), Vector3(hook.x, hook.y + 0.004, -0.013), Vector3(hook.x, hook.y + 0.016, -0.015)], 0.0045)


## Round iron bent through some points.
static func _wire(kit: Worn, points: Array[Vector3], radius: float) -> void:
	for i in points.size() - 1:
		var along := (points[i + 1] - points[i]).normalized() * radius * 0.35
		kit.turned(points[i] - along, points[i + 1] - points[i], [Vector2(0, radius), Vector2(points[i].distance_to(points[i + 1]) + radius * 0.7, radius)], "iron_bar", 7)
	for last: int in [0, points.size() - 1]:
		kit.rivet(points[last], points[last] - points[1 if last == 0 else last - 1], "iron_bar", radius)


static func _chain(kit: Worn, top: Vector3, foot: Vector3) -> void:
	var count := maxi(1, roundi(top.distance_to(foot) / 0.026))
	for i in count:
		var middle := top.lerp(foot, (i + 0.5) / count)
		var side := X if i % 2 == 0 else Z
		var ring: Array[Vector3] = []
		for j in 7:
			ring.append(middle + Y * cos(j * TAU / 6) * 0.018 + side * sin(j * TAU / 6) * 0.01)
		_wire(kit, ring, 0.003)


## A flat sheet with two sides.
static func _sheet(kit: Worn, a: Vector3, b: Vector3, c: Vector3, d: Vector3, name: String) -> void:
	kit._next_piece()
	var out := (b - a).cross(d - a).normalized()
	for side: float in [1.0, -1.0]:
		var corners: Array = []
		for p: Vector3 in [a, b, c, d]:
			corners.append([p + out * side * 0.001, out * side, Vector2((p - a).dot((b - a).normalized()), p.distance_to(a) * 0.7), Vector2.ZERO])
		kit._face(kit._tool(name), corners)


static func _pane(kit: Worn, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var across := (b - a).normalized()
	var corners: Array = []
	for p: Vector3 in [a, b, c, d]:
		corners.append([p, out, Vector2(p.dot(across), p.y - FLAME.y), Vector2.ZERO])
	kit._face(kit._tool("lamp_light"), corners)


## Round glass, from [height, radius].
static func _globe(kit: Worn, flame: float, profile: Array[Vector2]) -> void:
	_round(kit, Vector3.ZERO, profile, 18, func(p: Vector2, _share: float) -> Vector2: return Vector2(0.0, p.x - flame))


## One tongue of flame, standing on `foot`.
static func _flame(kit: Worn, foot: Vector3, tall: float, radius: float) -> void:
	var profile: Array[Vector2] = []
	for mark: Array in [[0.0, 0.3], [0.07, 0.72], [0.18, 0.97], [0.3, 1.0], [0.45, 0.82], [0.6, 0.57], [0.75, 0.33], [0.88, 0.15], [1.0, 0.0]]:
		profile.append(Vector2(mark[0] * tall, mark[1] * radius))
	_round(kit, foot, profile, 10, func(_p: Vector2, share: float) -> Vector2: return Vector2(10.0 + tall, share))


## Several tongues, for what burns without glass.
static func _fire(kit: Worn, foot: Vector3, tall: float, radius: float) -> void:
	_flame(kit, foot, tall, radius * 1.25)
	for i in 4:
		var way := Basis(Y, i * TAU / 4 + 0.4)
		_flame(kit, foot + way * Vector3(radius * 1.05, tall * 0.02, 0), tall * [0.72, 0.5, 0.64, 0.44][i], radius * 0.8)


static func _round(kit: Worn, foot: Vector3, profile: Array[Vector2], sides: int, uv: Callable) -> void:
	var tool := kit._tool("lamp_light")
	var long := profile[-1].x - profile[0].x
	var rings: Array = []
	for i in profile.size():
		var p := profile[i]
		var slope := profile[mini(i + 1, profile.size() - 1)] - profile[maxi(i - 1, 0)]
		var ring: Array = []
		for j in sides + 1:
			var out := Basis(Y, (j % sides) * TAU / sides) * X
			ring.append([foot + Y * p.x + out * p.y, (out * slope.x - Y * slope.y).normalized(), uv.call(p, (p.x - profile[0].x) / long), Vector2.ZERO])
		rings.append(ring)
	for i in profile.size() - 1:
		for j in sides:
			kit._face(tool, [rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j]])
