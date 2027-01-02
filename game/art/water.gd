class_name Water
## Shapes for running and still water, and the wet bank beside it. water.gdshader draws them all.
##
## UV is metres across and along. UV2 is how far across (0 to 1) and how wide the water is there.
## Red is white water: about 0.2 runs quietly, and above 0.7 it falls. Green tells two sheets of a
## fall apart.

const SHADER := "res://art/water.gdshader"
## Water is drawn on this layer only, so that the wet bank isn't laid on the water itself.
const LAYER := 1 << 1
const WET_ABOVE := 0.35  # How far up from the water the bank stays wet.
const WET_EACH := 9.0  # Metres of bank to one mark.

const KINDS := {
	"Coldrush": {"murk": 0.55, "deep_color": Color(0.060, 0.100, 0.100), "shallow_color": Color(0.130, 0.175, 0.165)},
	"Blackwater": {"murk": 1.5, "chop": 0.5, "deep_color": Color(0.048, 0.054, 0.036), "shallow_color": Color(0.120, 0.108, 0.060)},
	"The Roar": {"murk": 0.8, "glow": 0.10},
	"Sootwater": {"murk": 2.1, "chop": 0.7, "deep_color": Color(0.044, 0.048, 0.046), "shallow_color": Color(0.100, 0.096, 0.082), "foam_color": Color(0.40, 0.41, 0.38)},
	"Hot pools": {"murk": 1.6, "speed": 0.05, "deep_color": Color(0.15, 0.28, 0.27), "shallow_color": Color(0.33, 0.41, 0.34), "foam_color": Color(0.45, 0.46, 0.38)},
	"Veil Beck": {"murk": 0.6, "deep_color": Color(0.050, 0.082, 0.078), "shallow_color": Color(0.130, 0.160, 0.140)},
}

static var _look: ShaderMaterial
static var _kinds: Dictionary = {}  # name -> its material
static var _wet: ImageTexture
static var _wet_shine: ImageTexture


static func look() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = load(SHADER)
		_look.set_shader_parameter("waves", load("res://art/textures/water.png"))
	return _look


## The water of one river, by name: clear off the mountain, brown in the pines, black with soot.
static func of(river: String) -> ShaderMaterial:
	if not KINDS.has(river):
		return look()
	if not _kinds.has(river):
		var out: ShaderMaterial = look().duplicate()
		for what: String in KINDS[river]:
			out.set_shader_parameter(what, KINDS[river][what])
		_kinds[river] = out
	return _kinds[river]


## Dark water that hardly moves, for a marsh.
static func still() -> ShaderMaterial:
	if _kinds.has("still"):
		return _kinds["still"]
	var out: ShaderMaterial = look().duplicate()
	_kinds["still"] = out
	out.set_shader_parameter("speed", 0.04)
	out.set_shader_parameter("murk", 1.9)
	out.set_shader_parameter("deep_color", Color(0.030, 0.042, 0.030))
	out.set_shader_parameter("shallow_color", Color(0.085, 0.095, 0.055))
	out.set_shader_parameter("foam_color", Color(0.16, 0.19, 0.11))
	return out


## Rings around those who stand in the water: x, z, seconds old and how strong.
static func show_rings(rings: Array[Vector4], arms_reach := 0.0) -> void:
	var all := PackedVector4Array(rings)
	all.resize(10)
	for one: ShaderMaterial in [look()] + _kinds.values():
		one.set_shader_parameter("rings", all)
		one.set_shader_parameter("ring_count", rings.size())
		one.set_shader_parameter("arms_reach", arms_reach)


## How far a quality setting looks for what the water mirrors. On low it mirrors only the sky.
static func set_quality(quality: String) -> void:
	for one: ShaderMaterial in [look()] + _kinds.values():
		one.set_shader_parameter("mirror_steps", {"low": 0, "medium": 16}.get(quality, 22))


static func node(mesh: Mesh, material: Material) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = material
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = LAYER
	return out


## A strip of water through `rows`, each [middle, width, white water] and perhaps how many metres
## the row bends up and down the stream, so that no step lies straight across. Where it falls, it bulges
## and a second, thinner sheet hangs in front.
static func strip(rows: Array, across := 6) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var made := 0
	for sheet in 2:
		var far := 0.0
		var open := false
		for i in rows.size():
			var at: Vector3 = rows[i][0]
			var white: float = rows[i][2]
			if i > 0:
				far += at.distance_to(rows[i - 1][0])
			if sheet == 1 and white < 0.7:
				open = false
				continue
			var way: Vector3 = (rows[mini(i + 1, rows.size() - 1)][0] - rows[maxi(i - 1, 0)][0]).normalized()
			var side := Vector3(-way.z, 0, way.x).normalized()
			var out := side.cross(way).normalized()
			if out.y < 0.0:
				out = -out
			var wide: float = rows[i][1]
			for k in across + 1:
				var part := float(k) / across
				var bulge := 0.0
				if white > 0.7:
					bulge = (0.10 + 0.14 * sheet) * (1.0 + sin(part * 17.0 + sheet * 2.0) * 0.6 + sin(far * 1.3 + part * 9.0) * 0.4)
				var bend := Vector3.ZERO
				var foam := white
				if rows[i].size() > 3:
					bend = Vector3(way.x, 0, way.z) * (sin(part * 4.7 + far * 0.23) + 0.5 * sin(part * 10.0 - far * 0.31)) * 0.6 * rows[i][3]
					# A step is not white all the way across.
					foam = minf(white * (1.15 + 0.5 * sin(part * 6.1 - far * 0.47) * sin(part * 2.3 + far * 0.19)), 0.6)
				tool.set_color(Color(foam, sheet, 0))
				tool.set_uv(Vector2(part * wide, far))
				tool.set_uv2(Vector2(part, wide))
				tool.set_normal(out)
				tool.add_vertex(at + side * (part - 0.5) * wide + out * bulge + bend)
			if open:
				for k in across:
					var a := made - across - 1 + k
					var b := made + k
					for corner: int in [a, b, a + 1, a + 1, b, b + 1]:
						tool.add_index(corner)
			open = true
			made += across + 1
	tool.generate_tangents()
	return tool.commit()


## Darkens and wets whatever stands at the edge of a stream: ground, rocks and posts alike.
static func wet_banks(holder: Node3D, rows: Array) -> void:
	for i in rows.size() - 1:
		var from: Vector3 = rows[i][0]
		var run: Vector3 = rows[i + 1][0] - from
		if absf(run.y) > run.length() * 0.5:
			continue
		var wide: float = maxf(rows[i][1], rows[i + 1][1])
		for step in maxi(1, roundi(run.length() / WET_EACH)):
			var count := maxi(1, roundi(run.length() / WET_EACH))
			_mark(holder, from + run * (step + 0.5) / count, run / count, wide)


static func _mark(holder: Node3D, at: Vector3, run: Vector3, wide: float) -> void:
	if _wet == null:
		_draw_wet()
	var mark := Decal.new()
	mark.texture_albedo = _wet
	mark.texture_orm = _wet_shine
	mark.size = Vector3(wide + 2.4, 1.6 + WET_ABOVE, run.length())
	mark.upper_fade = 0.6
	mark.lower_fade = 0.1
	mark.normal_fade = 0.0
	mark.cull_mask = 0xFFFFF & ~LAYER
	mark.distance_fade_enabled = true
	mark.distance_fade_begin = 45.0
	mark.distance_fade_length = 15.0
	var ahead := run.normalized()
	var side := Vector3.UP.cross(ahead).normalized()
	mark.transform = Transform3D(Basis(side, ahead.cross(side), ahead), at + Vector3.UP * (WET_ABOVE - mark.size.y * 0.5))
	holder.add_child(mark)


## Wet stone is about half as bright as dry, and shiny. The edge wanders, and both ends match.
static func _draw_wet() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 1.0
	var dark := Image.create_empty(64, 128, true, Image.FORMAT_RGBA8)
	var shine := Image.create_empty(64, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		var turn := TAU * y / 128.0
		for x in 64:
			var edge := minf(x, 63 - x) / 63.0
			edge += noise.get_noise_3d(cos(turn) * 2.2, sin(turn) * 2.2, x * 0.09) * 0.07
			var strong := smoothstep(0.015, 0.10, edge)
			dark.set_pixel(x, y, Color(0.045, 0.040, 0.034, strong * 0.42))
			shine.set_pixel(x, y, Color(1.0, 0.22, 0.0, 1.0))
	dark.generate_mipmaps()
	shine.generate_mipmaps()
	_wet = ImageTexture.create_from_image(dark)
	_wet_shine = ImageTexture.create_from_image(shine)
