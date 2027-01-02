class_name Grime
## What work leaves on the ground: trodden mud, soot, oil and ash, laid on as marks that fade out
## before they are far enough away to cost anything. Marks wrap over stones, ruts and floors alike.

enum Kind { MUD, SOOT, OIL, DUST }
## For each kind: its color, how strong it is, how rough it leaves the ground, and how ragged it is.
const LOOKS := [
	[Color(0.034, 0.023, 0.014), 0.94, 0.38, 0.55],
	[Color(0.005, 0.0045, 0.004), 0.97, 0.95, 0.60],
	[Color(0.012, 0.010, 0.008), 0.88, 0.16, 1.10],
	[Color(0.120, 0.108, 0.094), 0.50, 1.00, 0.70],
]
const SIDE := 128
const SEEN := 38.0
## What each machine leaves under it: kind, how wide, and how far it is pushed to the front.
const UNDER := {
	"smelter": [[Kind.SOOT, 4.4, 0.7]], "blast_furnace": [[Kind.SOOT, 6.0, 1.0]], "kiln": [[Kind.SOOT, 4.4, 0.6]],
	"steam_engine": [[Kind.SOOT, 3.0, 0.0], [Kind.OIL, 2.2, 0.7]], "crusher": [[Kind.DUST, 3.2, 0.5], [Kind.OIL, 2.4, 0.9]],
	"cam_hammer": [[Kind.OIL, 2.0, 0.2]], "crushing_rollers": [[Kind.DUST, 3.2, 0.4], [Kind.OIL, 1.6, 0.0]],
	"winch": [[Kind.OIL, 1.5, 0.2]], "miner": [[Kind.DUST, 2.8, 0.4], [Kind.OIL, 1.2, 0.0]], "chest": [[Kind.MUD, 3.4, 1.0]],
	"hopper": [[Kind.MUD, 2.4, 0.3]], "brazier": [[Kind.SOOT, 1.8, 0.0]], "workbench": [[Kind.MUD, 3.0, 0.8]], "joining_bench": [[Kind.MUD, 2.8, 0.0]],
}

static var _maps: Array = []


## One mark, `wide` and `long` metres across, on ground near `at`. Two of a kind look different if
## their turns do.
static func mark(kind: int, at: Vector3, wide: float, long := 0.0, turn := 0.0) -> Decal:
	if _maps.is_empty():
		for each in Kind.size():
			_maps.append(_draw(each))
	var out := Decal.new()
	out.name = "Grime"
	out.texture_albedo = _maps[kind][0]
	out.texture_orm = _maps[kind][1]
	out.size = Vector3(wide, 1.1, long if long > 0.0 else wide)
	out.position = at
	out.rotation.y = turn
	out.upper_fade = 1.5
	out.lower_fade = 0.4
	out.normal_fade = 0.35  # The ground, and not the sides of what stands on it.
	out.cull_mask = 0xFFFFF & ~Water.LAYER
	out.distance_fade_enabled = true
	out.distance_fade_begin = SEEN - 12.0
	out.distance_fade_length = 12.0
	return out


## The marks under a machine that stands on the ground. They belong to its node, and go with it.
static func under(body: Node3D, kind: String, tall: float) -> void:
	for item: Array in UNDER.get(kind, []):
		var turn := fposmod(body.position.x * 1.7 + body.position.z * 2.9, TAU)
		body.add_child(mark(item[0], Vector3(0.0, -tall * 0.5, item[2]), item[1], item[1] * 0.9, turn))


## Ground that many feet have crossed: a big patch and smaller ones that break its edge.
static func trodden(parent: Node3D, at: Vector3, wide: float, height: Callable, kind := Kind.MUD) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(at)
	for i in 4:
		var size := wide if i == 0 else wide * luck.randf_range(0.35, 0.6)
		var off := Vector3.ZERO if i == 0 else Vector3.FORWARD.rotated(Vector3.UP, i * 2.1 + luck.randf()) * wide * 0.45
		var spot := at + off
		spot.y = height.call(spot.x, spot.z)
		var made := mark(kind, spot, size, size * luck.randf_range(0.7, 1.0), luck.randf() * TAU)
		made.size.y = 2.4
		parent.add_child(made)


static func _draw(kind: int) -> Array:
	var look: Array = LOOKS[kind]
	var noise := FastNoiseLite.new()
	noise.seed = 11 + kind
	noise.frequency = 0.022
	noise.fractal_octaves = 4
	var spots := FastNoiseLite.new()
	spots.seed = 31 + kind
	spots.frequency = 0.07
	var color := Image.create_empty(SIDE, SIDE, true, Image.FORMAT_RGBA8)
	var shine := Image.create_empty(SIDE, SIDE, true, Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			var from := Vector2(x + 0.5, y + 0.5) / SIDE * 2.0 - Vector2.ONE
			var far := from.length()
			var rag: float = noise.get_noise_2d(x, y) * look[3]
			var fine := spots.get_noise_2d(x, y)
			var strong := smoothstep(0.92, 0.25, far + rag * 0.9) * smoothstep(1.0, 0.86, far)
			if kind == Kind.OIL:
				# Separate drips and puddles.
				strong *= smoothstep(-0.02, 0.10, fine + 0.18 - far * 0.35)
			else:
				strong *= 1.15 + fine * 0.9
			var shade := 1.0 + fine * 0.35
			color.set_pixel(x, y, Color(look[0].r * shade, look[0].g * shade, look[0].b * shade, clampf(strong, 0.0, 1.0) * look[1]).linear_to_srgb())
			# Mud is wet in its hollows.
			var rough: float = look[2] + (fine * 0.5 if kind == Kind.MUD else 0.0)
			shine.set_pixel(x, y, Color(1.0, clampf(rough, 0.08, 1.0), 0.0, 1.0))
	color.generate_mipmaps()
	shine.generate_mipmaps()
	return [ImageTexture.create_from_image(color), ImageTexture.create_from_image(shine)]
