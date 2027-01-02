class_name Notch
## The bite an axe takes out of a standing trunk. It grows with every blow until the tree goes, and
## shrinks again if a blow is undone. It is painted on with a Decal, so it wraps over any bark, and it
## is drawn from the blows the rules remember, so a friend's chopping and a loaded game show it too.

const HIGH := 0.92  # Metres above the foot of the tree.
const FIRST := Vector2(0.30, 0.10)  # Across and down after a blow that has barely started.
const LAST := Vector2(0.52, 0.30)  # And just before the tree goes.
const DEPTH := 0.6  # From the middle of the trunk outwards: past the bark of the thickest one.
const SEEN := 34.0
const NAME := "Notch"

static var _maps: Array = []


## How many blows fell a tree with what the crew has, as the rules count them.
static func needed(stock: Dictionary) -> int:
	return 6 if bool(stock.get("gated", false)) and int(stock.get("axe_tier", 0)) == 1 else 4


## Gives the trunk on `body` the notch for `hits` blows, or takes it off when there are none. A new
## notch is cut on the side towards `from`, which is where whoever is chopping stands, and stays there.
static func show_on(body: Node3D, hits: int, wanted: int, from: Vector3) -> void:
	var notch := body.get_node_or_null(NAME) as Decal
	if hits <= 0:
		if notch != null:
			body.remove_child(notch)
			notch.queue_free()
		return
	if notch == null:
		notch = _cut(body, from)
		body.add_child(notch)
	var wide := FIRST.lerp(LAST, clampf(float(hits - 1) / maxf(1.0, wanted - 2.0), 0.0, 1.0))
	notch.size = Vector3(wide.x, DEPTH, wide.y)


static func _cut(body: Node3D, from: Vector3) -> Decal:
	if _maps.is_empty():
		_maps = _draw()
	# In the tree's own terms, as a tree stands turned.
	var out := body.transform.basis.inverse() * (from - body.position)
	out.y = 0.0
	out = Vector3.BACK if out.length_squared() < 0.0001 else out.normalized()
	var notch := Decal.new()
	notch.name = NAME
	notch.texture_albedo = _maps[0]
	notch.texture_normal = _maps[1]
	# A Decal looks down its own Y with the top of its picture towards -Z.
	notch.transform = Transform3D(Basis(out.cross(Vector3.DOWN), out, Vector3.DOWN), Vector3(0.0, HIGH, 0.0) + out * DEPTH * 0.5)
	notch.upper_fade = 0.001
	notch.lower_fade = 0.001
	notch.normal_fade = 0.25
	notch.cull_mask = 0xFFFFF & ~Water.LAYER
	notch.distance_fade_enabled = true
	notch.distance_fade_begin = SEEN - 10.0
	notch.distance_fade_length = 10.0
	return notch


## Pale split wood in a ragged mouth of torn bark. The top face slopes in to a deep line and the
## bottom one lies flatter, which the normal map says to the light.
static func _draw() -> Array:
	const W := 128
	const H := 80
	var noise := FastNoiseLite.new()
	noise.seed = 63
	noise.frequency = 0.09
	var color := Image.create_empty(W, H, true, Image.FORMAT_RGBA8)
	var bump := Image.create_empty(W, H, true, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var u := (x + 0.5) / W * 2.0 - 1.0
			var v := (y + 0.5) / H * 2.0 - 1.0
			var rag := noise.get_noise_2d(x, y)
			var chip := noise.get_noise_2d(x * 3.0, 7.0 if v < 0.0 else 91.0)  # Splinters along the lips.
			# A high slope above, a nearly flat floor below, and corners where the blade went in.
			var top := (1.0 - pow(absf(u), 1.25)) * (0.94 + rag * 0.2) + chip * 0.2
			var floor_at := minf(0.62, (1.0 - absf(u)) * 2.2) * (0.94 + rag * 0.16) + chip * 0.12
			var deep := minf(0.24, floor_at - 0.2)  # The deep line sits below the middle.
			var inside := minf(v + top, floor_at - v)
			var face := v - deep
			# Grain that runs down the top face and along the bottom one.
			var grain := noise.get_noise_2d(x * 4.0, y * 0.5) if face < 0.0 else noise.get_noise_2d(x * 0.5, y * 4.0)
			var wood := Color(0.50, 0.35, 0.19) if face < 0.0 else Color(0.63, 0.47, 0.27)
			wood = wood.darkened(clampf(0.16 - grain * 0.5, 0.0, 0.4))
			wood = wood.darkened(0.6 * smoothstep(0.24, 0.0, absf(face)))  # Shadow in the deep of it.
			var torn := Color(0.075, 0.048, 0.030)  # The bark's inner edge.
			var at := torn.lerp(wood, smoothstep(0.02, 0.16, inside))
			at.a = smoothstep(-0.07, 0.03, inside) * smoothstep(1.0, 0.9, absf(u))
			color.set_pixel(x, y, at)
			var tilt := 0.0 if inside < 0.0 else (-0.62 if face < 0.0 else 0.72)
			var normal := Vector3(rag * 0.22, tilt + grain * 0.15, 0.75).normalized()
			bump.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5))
	color.generate_mipmaps()
	bump.generate_mipmaps()
	return [ImageTexture.create_from_image(color), ImageTexture.create_from_image(bump)]
