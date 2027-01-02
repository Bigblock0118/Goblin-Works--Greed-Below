class_name Signs
## Everything in the world that carries writing: pointing boards where the roads part, notices, and the
## boards round the quarry. The letters are brushed on by hand in thin lime paint. They lie on the
## wood and take the same light as it does, so they go dark when it does.

const Y := Vector3.UP
const Z := Vector3.BACK
const LIME := Color(0.60, 0.55, 0.44)

## Each sign: where its post stands, its boards as [words, the spot they point to], and then a notice
## as lines, one to a board, with the way it faces.
const PLACES: Array[Dictionary] = [
	{"at": Vector3(46, 0, -10.5), "ways": [["Quarry", Vector2(70, 45)], ["Mountain", Vector2(52, -70)]]},
	{"at": Vector3(200.5, 0, 45.5), "ways": [["Quarry", Vector2(205, 20)], ["Marsh", Vector2(198, 120)]]},
	{"at": Vector3(209.5, 0, 54), "ways": [["Grove", Vector2(245, 46)], ["Camp", Vector2(160, 49)]]},
	{"at": Vector3(241, 0, 42.5), "ways": [["Workshop", Vector2(270, -20)], ["Grove", Vector2(292, 36)]]},
	{"at": Vector3(288, 0, 40.5), "ways": [["Roaring Sink", Vector2(284, 66)]], "note": ["Mind the hole"], "yaw": -90.0},
	{"at": Vector3(183.5, 0, 190), "ways": [["Sunken Drain", Vector2(212, 185)]], "note": ["Smells of deep"], "yaw": -60.0},
	{"at": Vector3(162.5, 0, -209), "ways": [["Mountain Seam", Vector2(169, -250)], ["Workshop", Vector2(270, -190)]]},
	{"at": Vector3(377.5, 0, -104.5), "ways": [["Ruined Workshop", Vector2(383, -138)]], "note": ["Bridge is out"], "yaw": -90.0},
	{"at": Vector3(393.5, 0, -148.8), "ways": [], "note": ["Bridge out", "Oak holds 6 m", "Strapped 14", "Steel 30"], "yaw": -90.0},
	{"at": Vector3(305.5, 0, -226.5), "ways": [["Gorge Bottom", Vector2(405, -230)], ["Mountain Road", Vector2(286, -209)]]},
	{"at": Vector3(74.5, 0, 50.5), "ways": [["Hot Springs", Vector2(34, 74)], ["Quarry", Vector2(205, 50)]]},
	{"at": Vector3(29, 0, 69), "ways": [["Burnt Wood", Vector2(46, 128)]], "note": ["Nobody did it"], "yaw": 60.0},
	{"at": Vector3(-192, 0, 34.5), "ways": [["Black Pinewood", Vector2(-262, -36)]], "note": ["Stay on the road"], "yaw": 90.0},
	{"at": Vector3(-334, 0, -124), "ways": [["Snowfields", Vector2(-340, -400)]], "note": ["Bring two socks"], "yaw": 45.0},
	{"at": Vector3(-14.5, 0, 262), "ways": [["Steamfields", Vector2(-200, 380)]], "note": ["Meant to smell"], "yaw": 0.0},
	{"at": Vector3(116.5, 0, 417), "ways": [["Charcoal Works", Vector2(352, 462)]], "note": ["Very closed"], "yaw": 0.0},
	{"at": Vector3(283, 0, -242), "ways": [["High Moor", Vector2(296, -390)]], "note": ["Hold your hat"], "yaw": 0.0},
	{"at": Vector3(614.5, 0, -218), "ways": [["Rust Canyons", Vector2(750, -230)]], "note": ["Mind the scrap"], "yaw": 90.0},
]

static var _paint: StandardMaterial3D
static var _glyphs: Dictionary = {}  # Letter -> [its mesh, how far on the next one starts], one metre tall.


static func build(parent: Node3D, height: Callable) -> void:
	for place in PLACES:
		var at := Vector3(place.at.x, height.call(place.at.x, place.at.z) - 0.05, place.at.z)
		parent.add_child(_post(place, at))


static func _post(place: Dictionary, at: Vector3) -> Node3D:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(place.at)
	var kit := Shapes.new(hash(place.at) % 1000)
	var ink := SurfaceTool.new()
	ink.begin(Mesh.PRIMITIVE_TRIANGLES)
	var note: Array = place.get("note", [])
	var top := 1.42 + 0.25 * maxi(place.ways.size() + note.size() - 2, 0)
	var turn := Basis(Y, deg_to_rad(place.get("yaw", 0.0)))
	kit.bar(Vector3(0, -0.4, 0), Vector3(luck.randf_range(-0.04, 0.04), top + 0.14, luck.randf_range(-0.04, 0.04)), 0.11, 0.11, turn * Z, "oak_beam", 0.012, "oak_end")
	var high := top - 0.06
	for way: Array in place.ways:
		var to: Vector2 = way[1] - Vector2(at.x, at.z)
		_finger(kit, ink, way[0], Vector3(to.x, 0, to.y).normalized(), high, luck)
		high -= 0.27
	for line: String in note:
		# One board on the front of the post and one on the back, so that the post crosses neither.
		var half := _width(line, 0.22) / 2.0 + 0.12
		var lean := luck.randf_range(-0.03, 0.03)
		for side: float in [1.0, -1.0]:
			var face := turn * Basis(Y, 0.0 if side > 0 else PI) * Basis(Z, lean * side)
			var middle := Vector3(0, high, 0) + face * Vector3(0, 0, 0.078)
			kit.bar(middle - face.x * (half + luck.randf() * 0.05), middle + face.x * (half + luck.randf() * 0.05), 0.235, 0.04, face.z, "oak_planks", 0.01, "oak_end")
			for nail: float in [-0.055, 0.055]:
				kit.rivet(middle + face * Vector3(0, nail, 0.02), face.z, "iron_bar", 0.011)
			write(ink, line, Transform3D(face, middle + face.z * 0.0235), 0.22, half * 2.0 - 0.1, luck)
		high -= 0.25
	var body := StaticBody3D.new()
	body.name = "Sign"
	body.set_meta("tag", "scenery")
	body.position = at
	var wood := MeshInstance3D.new()
	wood.mesh = kit.build()
	wood.visibility_range_end = 140.0
	body.add_child(wood)
	body.add_child(_lettering(ink))
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.16, top, 0.16)
	shape.position.y = top / 2.0
	body.add_child(shape)
	return body


## A board nailed to the side of the post by one end, cut to a point at the other.
static func _finger(kit: Shapes, ink: SurfaceTool, words: String, way: Vector3, high: float, luck: RandomNumberGenerator) -> void:
	way = (way + Y * luck.randf_range(-0.05, 0.05)).normalized()
	var face := way.cross(Y).normalized()
	var up := face.cross(way)
	var long := _width(words, 0.23) + 0.2
	var root := Vector3(0, high, 0) + face * 0.078
	var end := root + way * (long + 0.08)
	kit.bar(root - way * 0.16, end, 0.24, 0.04, face, "oak_planks", 0.01, "oak_end")
	var tip := end + way * 0.15 + up * luck.randf_range(-0.02, 0.02)
	var wood := kit._tool("oak_planks")
	for side: float in [1.0, -1.0]:
		var off := face * 0.0185 * side
		kit._quad(wood, [end + up * 0.118 + off, face * side, Vector2(0, 0)], [end - up * 0.118 + off, face * side, Vector2(0, 0.236)], [tip + off, face * side, Vector2(0.15, 0.118)], [tip + off, face * side, Vector2(0.15, 0.118)])
		var cut := (up * side + way).normalized()
		kit._quad(kit._tool("oak_end"), [end + up * 0.118 * side + face * 0.0185, cut, Vector2(0, 0)], [end + up * 0.118 * side - face * 0.0185, cut, Vector2(0.037, 0)], [tip - face * 0.0185, cut, Vector2(0.037, 0.2)], [tip + face * 0.0185, cut, Vector2(0, 0.2)])
		for nail: float in [-0.05, 0.05]:
			kit.rivet(root + up * nail + face * side * 0.02, face * side, "iron_bar", 0.011)
		# Read from both sides, clear of the post.
		var across := way * side
		write(ink, words, Transform3D(Basis(across, up, across.cross(up)), root + way * (0.14 + long / 2.0) + face * side * 0.0235), 0.23, long, luck)


## Brushes words on a board, in the middle of `at`, which looks along +Z.
static func write(ink: SurfaceTool, words: String, at: Transform3D, tall: float, room: float, luck: RandomNumberGenerator) -> void:
	tall *= minf(1.0, room / _width(words, tall))
	var x := -_width(words, tall) / 2.0
	for letter in words:
		var glyph := _glyph(letter)
		if glyph[0] != null:
			var size := tall * luck.randf_range(0.94, 1.06)
			var turn := Basis(Z, luck.randf_range(-0.05, 0.05)).scaled(Vector3(size, size, size))
			ink.append_from(glyph[0], 0, at * Transform3D(turn, Vector3(x, (-_cap() + luck.randf_range(-0.03, 0.03)) * tall, 0)))
		x += glyph[1] * tall


static func _width(words: String, tall: float) -> float:
	var wide := 0.0
	for letter in words:
		wide += _glyph(letter)[1]
	return wide * tall


## How far above the middle of its line a capital's middle lies.
static func _cap() -> float:
	return (_glyph("H")[0] as Mesh).get_aabb().get_center().y


static func _glyph(letter: String) -> Array:
	if not _glyphs.has(letter):
		# Vollkorn's strokes cross each other, and then some letters come out empty.
		var font: Font = load("res://art/ui/almendra_bold.ttf")
		var text := TextMesh.new()
		text.font = font
		text.font_size = 64
		text.pixel_size = 1.0 / 64.0
		text.depth = 0.0
		text.curve_step = 4.0
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.text = letter
		var flat: ArrayMesh = null
		if letter != " ":
			flat = ArrayMesh.new()
			flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, text.get_mesh_arrays())
		_glyphs[letter] = [flat, font.get_char_size(letter.unicode_at(0), 64).x / 64.0 + 0.02]
	return _glyphs[letter]


static func _lettering(ink: SurfaceTool) -> MeshInstance3D:
	var words := MeshInstance3D.new()
	words.mesh = ink.commit()
	words.material_override = paint()
	words.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	words.visibility_range_end = 45.0
	return words


## Words for a board made elsewhere: [words, the middle of its board, how tall, how wide the board is].
static func lettering(lines: Array) -> MeshInstance3D:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(lines)
	var ink := SurfaceTool.new()
	ink.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line: Array in lines:
		write(ink, line[0], Transform3D(Basis.IDENTITY, line[1]), line[2], line[3], luck)
	return _lettering(ink)


## Lime paint that has flaked off in places.
static func paint() -> StandardMaterial3D:
	if _paint == null:
		var noise := FastNoiseLite.new()
		noise.seed = 11
		noise.frequency = 0.06
		noise.fractal_octaves = 4
		var flakes := noise.get_seamless_image(128, 128)
		var picture := Image.create(128, 128, true, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var thick := flakes.get_pixel(x, y).r
				var shade := 0.72 + 0.28 * smoothstep(0.3, 0.7, thick)
				picture.set_pixel(x, y, Color(shade, shade, shade, smoothstep(0.06, 0.24, thick)))
		picture.generate_mipmaps()
		_paint = StandardMaterial3D.new()
		_paint.albedo_texture = ImageTexture.create_from_image(picture)
		_paint.albedo_color = LIME
		_paint.roughness = 1.0
		_paint.metallic_specular = 0.2
		_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_paint.alpha_scissor_threshold = 0.5
		_paint.uv1_triplanar = true
		_paint.uv1_scale = Vector3.ONE * 2.6
	return _paint
