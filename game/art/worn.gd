class_name Worn
extends Shapes
## Shapes for what goblins build and use. It makes the same pieces with more in them, such as chipped
## edges, straps, bolts and cogs, and draws all of a part's wood, metal and stone with one worn
## material (worn.gdshader), so a machine costs one draw call however much it is made of.

## Material name -> what it is: 0 wood, 1 iron, 2 copper or brass, 3 stone, 4 soft. Others, such as
## embers, keep their own material and cost one more draw call.
const LAYERS := {
	"oak_beam": 0, "oak_end": 0, "oak_board": 0, "oak_planks": 0, "goblin_red_wood": 0, "iron_plate": 1, "iron_bar": 1, "iron_ingot": 1, "steel_plate": 1,
	"copper_plate": 2, "brass": 2, "cut_stone": 3, "furnace_brick": 3, "loose_rock": 3, "charcoal": 3, "iron_ore": 3,
	"leather": 4, "rope": 4, "canvas": 4, "red_cloth": 4, "spider_silk": 4,
	"earth": 3, "oak_bark": 0,  # Add new ones at the end: baked parts hold these by number.
}
const FORMAT := Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
const RAYS := 8  # For what has not been baked. bake_models.gd sets more.
const QUICK := 4000  # Corners above which an unbaked part goes without, or the game would halt.
const FAR := 0.34  # Metres at which another piece no longer darkens this one.

const WEATHERED := {  # What goes dull out of doors, and how much.
	"oak_end": Color(0.68, 0.64, 0.58), "rope": Color(0.6, 0.57, 0.55), "brass": Color(0.72, 0.66, 0.6),
}

static var baking := 0  # How many rays bake_models.gd wants.
static var unshaded := false  # For the test, which only compares shapes.
static var _ready_made := false
static var _scales: PackedVector2Array = []

var soot := 0.0  # What the next pieces are covered with, 0 to 1.
var grease := 0.0
var reach := FAR  # For something as big as a house, set this to metres.
var here := Transform3D.IDENTITY  # Moves, turns or stretches the next pieces.
var _layers: Dictionary = {}  # SurfaceTool -> index in LAYERS
var _at: PackedVector3Array = []
var _normals: PackedVector3Array = []
var _uvs: PackedVector2Array = []
var _edges: PackedVector2Array = []
var _colors: PackedColorArray = []
var _pieces: PackedColorArray = []
var _tone := 0.5
var _rub := 0.0
var _edge := Vector2.ZERO


## The one material, filled from the materials that it stands for, so their tints stay in one place.
## "belt" is the same for the slats of a belt, which travel.
static func material(title := "worn") -> ShaderMaterial:
	var look: ShaderMaterial = Art.material(title)
	if _ready_made:
		return look
	_ready_made = true
	var pictures: Array[Texture2D] = []
	var maps: Array = [[], [], []]
	var tints: PackedColorArray = []
	var about: PackedVector4Array = []
	var add := func(albedo: Texture2D, normal: Texture2D, orm: Texture2D) -> int:
		if not albedo in pictures:
			pictures.append(albedo)
			for i in 3:
				maps[i].append([albedo, normal, orm][i].get_image())
		return pictures.find(albedo)
	for name: String in LAYERS:
		var from: ORMMaterial3D = Art.material(name)
		tints.append(from.albedo_color * (WEATHERED.get(name, Color.WHITE) as Color))
		about.append(Vector4(add.call(from.albedo_texture, from.normal_texture, from.orm_texture), LAYERS[name], 0.5 if name == "oak_end" else 0.0, 0))
	var rust: int = add.call(load("res://art/textures/rust_albedo.jpg"), load("res://art/textures/rust_normal.jpg"), load("res://art/textures/rust_orm.jpg"))
	var looks: Array[ShaderMaterial] = [Art.material("worn"), Art.material("belt")]
	for i in 3:
		var stack := Texture2DArray.new()
		var images: Array[Image] = []
		images.assign(maps[i])
		var problem := stack.create_from_images(images)
		if problem != OK:
			push_error("The worn material could not be put together: %s" % error_string(problem))
		for each in looks:
			each.set_shader_parameter(["albedo_maps", "normal_maps", "orm_maps"][i], stack)
	tints.resize(32)
	about.resize(32)
	for each in looks:
		each.set_shader_parameter("tint", tints)
		each.set_shader_parameter("about", about)
		each.set_shader_parameter("rust_picture", float(rust))
	return look


static func _scale_of(layer: int) -> Vector2:
	if _scales.is_empty():
		for name: String in LAYERS:
			var size: Vector3 = (Art.material(name) as BaseMaterial3D).uv1_scale
			_scales.append(Vector2(size.x, size.y))
	return _scales[layer]


func _tool(name: String) -> SurfaceTool:
	if not _tools.has(name) and LAYERS.has(name):
		_tools[name] = SurfaceTool.new()
		_layers[_tools[name]] = LAYERS.keys().find(name)
	return super(name)


func _put(tool: SurfaceTool, at: Vector3, normal: Vector3, uv: Vector2) -> void:
	if not _layers.has(tool):
		super(tool, here * at, here.basis * normal, uv)
		return
	var layer: int = _layers[tool]
	_at.append(here * at)
	_normals.append((here.basis.inverse().transposed() * normal).normalized())
	_uvs.append(uv * _scale_of(layer))
	_edges.append(_edge)
	_colors.append(Color(1.0, _rub, soot, layer / 255.0))
	_pieces.append(Color(_tone, 0.0, grease, 0.0))


## Each piece of wood or stone has a tone of its own.
func _next_piece() -> void:
	_tone = clampf(_luck.randfn(0.5, 0.2), 0.0, 1.0)
	_rub = 0.0
	_edge = Vector2.ZERO


## `floor_at` is the height it stands at, for mud on its feet and shade beneath. `shade` is how
## carefully to work out the shade in its corners: 0 leaves that out.
func build(floor_at := -INF, shade := RAYS) -> ArrayMesh:
	if baking > 0:
		shade = baking
	elif unshaded or _at.size() > QUICK:
		shade = 0
	var others := _tools
	_tools = {}
	for name: String in others:
		if not _layers.has(others[name]):
			_tools[name] = others[name]
	var mesh := super.build()
	if _at.is_empty():
		return mesh
	if mesh.shadow_mesh != null:
		mesh.shadow_mesh = null  # It lacks the surface that comes next.
	if floor_at > -INF:
		for i in _at.size():
			_pieces[i].g = clampf(1.0 - (_at[i].y - floor_at) / 0.16, 0.0, 1.0) * 0.9
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)
	for i in _at.size():
		tool.set_normal(_normals[i])
		tool.set_uv(_uvs[i])
		tool.set_uv2(_edges[i])
		tool.set_color(_colors[i])
		tool.set_custom(0, _pieces[i])
		tool.add_vertex(_at[i])
	tool.index()
	tool.generate_tangents()
	var arrays := tool.commit_to_arrays()
	if shade > 0:
		_shade(arrays, floor_at, shade)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, FORMAT)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material())
	mesh.shadow_mesh = shadow_of(mesh)
	return mesh


## Darkens corners and gaps, by looking out from every corner in many directions.
func _shade(arrays: Array, floor_at: float, rays: int) -> void:
	var solid := TriangleMesh.new()
	solid.create_from_faces(_at)
	var ways: PackedVector3Array = []
	for i in rays:  # More of them straight out than aside, as light counts.
		var high := sqrt(1.0 - (i + 0.5) / rays)
		var aside := sqrt(1.0 - high * high)
		ways.append(Vector3(cos(i * 2.399963) * aside, sin(i * 2.399963) * aside, high))
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var known: Dictionary = {}
	for i in at.size():
		var key := [at[i].snappedf(0.002), normals[i].snappedf(0.2)]
		if not known.has(key):
			var turn := Basis.looking_at(-normals[i], Vector3.UP if absf(normals[i].y) < 0.9 else Vector3.RIGHT)
			var from := at[i] + normals[i] * 0.006
			var lost := 0.0
			for way in ways:
				var out := turn * way
				var near := reach
				var hit := solid.intersect_ray(from, out)
				if not hit.is_empty():
					near = from.distance_to(hit.position)
				if out.y < 0.0 and floor_at > -INF:
					near = minf(near, maxf(0.0, from.y - floor_at) / -out.y)
				if near < reach:
					lost += 1.0 - near / reach * 0.8
			known[key] = 1.0 - lost / rays
		colors[i].r = known[key]
	arrays[Mesh.ARRAY_COLOR] = colors


# --- Pieces

## As in Shapes, but rougher: edges are chipped and bowed. `taper` is how wide the far end is, as a share.
func bar(from: Vector3, to: Vector3, wide: float, thick: float, up: Vector3, name: String, crooked := 0.004, ends := "", taper := 1.0) -> void:
	_next_piece()
	var tool := _tool(name)
	var cap := _tool(ends if ends != "" else name)
	var along := (to - from).normalized()
	var side := along.cross(up).normalized()
	up = side.cross(along).normalized()
	var wood: bool = LAYERS.get(name, 0) == 0
	var small := minf(wide, thick)
	var round := clampf(small * (0.13 if wood else 0.1), 0.0012, 0.012)
	var length := from.distance_to(to)
	var step := 0.13 if wood else 0.2
	var count := clampi(ceili(length / step), 1, 30) if crooked > 0.0 else 1
	var shift := Vector2(_luck.randf(), _luck.randf()) * 2.0
	var bow := Vector2(_luck.randf_range(-1, 1), _luck.randf_range(-1, 1)) * crooked * 0.6
	var faces: Array[Vector3] = [up, side, -up, -side]
	var rows: Array = []  # Each: eight points, with the corners between faces cut off.
	for i in count + 1:
		var f := float(i) / count
		var w := wide / 2.0 * lerpf(1.0, taper, f)
		var t := thick / 2.0
		var middle := from + along * length * f + (side * bow.x + up * bow.y) * sin(f * PI)
		var row: PackedVector3Array = []
		for corner in 4:
			var cut := round
			if crooked > 0.0:
				cut *= _luck.randf_range(0.7, 1.7)
				if wood and _luck.randf() < (0.35 if i in [0, count] else 0.13):
					cut += small * _luck.randf_range(0.04, 0.13)  # A chip.
			var sx := -1.0 if corner in [0, 3] else 1.0
			var sy := 1.0 if corner < 2 else -1.0
			var x := sx * (w - _luck.randf_range(0.0, crooked))
			var y := sy * (t - _luck.randf_range(0.0, crooked))
			var wide_cut := middle + side * (x - sx * cut) + up * y
			var tall_cut := middle + side * x + up * (y - sy * cut)
			row.append_array([tall_cut, wide_cut] if corner in [0, 2] else [wide_cut, tall_cut])
		rows.append(row)
	var spots: PackedFloat32Array = [0.0, 0.0, wide, wide, wide + thick, wide + thick, wide * 2 + thick, wide * 2 + thick, (wide + thick) * 2]
	for i in count:
		var u := shift.x + length * i / count
		var v := shift.x + length * (i + 1) / count
		for j in 8:
			var k := (j + 1) % 8
			var flat := j % 2 == 1
			var a := faces[(j / 2) % 4]
			var b := faces[((j + 1) / 2) % 4]
			if j % 2 == 0:
				a = faces[(j / 2 + 3) % 4]
				b = faces[j / 2]
			else:
				a = faces[j / 2]
				b = a
			var half: float = (wide if (j / 2) % 2 == 0 else thick) / 2.0
			_rub = 0.0 if flat else 0.85
			var near := Vector2(-half, half) if flat else Vector2.ZERO
			var far := Vector2(half, half) if flat else Vector2.ZERO
			var y0 := shift.y + spots[j]
			var y1 := shift.y + spots[j + 1] + (0.0 if flat else round)
			_face(tool, [[rows[i][j], a, Vector2(u, y0), near], [rows[i + 1][j], a, Vector2(v, y0), near],
					[rows[i + 1][k], b, Vector2(v, y1), far], [rows[i][k], b, Vector2(u, y1), far]])
	for last: int in [0, count]:
		var out := along if last > 0 else -along
		var row: PackedVector3Array = rows[last]
		var middle := Vector3.ZERO
		for p in row:
			middle += p / 8.0
		middle -= out * minf(small * 0.04, 0.004) * (1.0 if wood and crooked > 0.0 else 0.0)
		for j in 8:
			var corners: Array = []
			for p: Vector3 in [middle, row[j], row[(j + 1) % 8]]:
				var flat := Vector2((p - from).dot(side), (p - from).dot(up))
				corners.append([p, out, flat / maxf(wide, thick) + Vector2(0.5, 0.5) if ends != "" else flat, Vector2.ZERO])
			_rub = 0.0
			_tri(cap, corners[0], corners[1], corners[2], 0.55)
	_edge = Vector2.ZERO
	_rub = 0.0


## Four [position, normal, uv, edge] corners, in order round the face.
func _face(tool: SurfaceTool, c: Array) -> void:
	var turned_over: bool = (c[2][0] - c[0][0]).cross(c[3][0] - c[1][0]).dot(c[0][1] + c[1][1] + c[2][1] + c[3][1]) > 0.0
	for k: int in ([0, 2, 1, 0, 3, 2] if turned_over else [0, 1, 2, 0, 2, 3]):
		_edge = c[k][3]
		_put(tool, c[k][0], c[k][1], c[k][2])


## One triangle. `rim` is how rubbed its second and third corner are.
func _tri(tool: SurfaceTool, a: Array, b: Array, c: Array, rim := 0.0) -> void:
	var turned_over: bool = (b[0] - a[0]).cross(c[0] - a[0]).dot(a[1] + b[1] + c[1]) > 0.0
	var before := _rub
	for corner: Array in ([a, c, b] if turned_over else [a, b, c]):
		_edge = corner[3]
		_rub = before if corner == a else maxf(before, rim)
		_put(tool, corner[0], corner[1], corner[2])
	_rub = before


func turned(from: Vector3, axis: Vector3, profile: Array[Vector2], name: String, sides := 24, crooked := 0.0, arc := TAU, start := 0.0) -> void:
	_next_piece()
	var tool := _tool(name)
	axis = axis.normalized()
	var x := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var z := axis.cross(x)
	var bumps: PackedFloat32Array = []
	for j in sides + 1:
		bumps.append(_luck.randf_range(-crooked, crooked))
	if arc >= TAU:
		bumps[sides] = bumps[0]
	var travelled := 0.0
	for i in profile.size() - 1:
		var p := profile[i]
		var q := profile[i + 1]
		var long := p.distance_to(q)
		if long < 0.0001:
			continue
		var leans: Array[Vector2] = [_lean(profile, i, i), _lean(profile, i, i + 1)]
		# The edge wear runs along whichever of its two rims stick out.
		var first := _sticks_out(profile, i)
		var second := _sticks_out(profile, i + 1)
		var marks: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
		if first and second:
			marks = [Vector2(-long / 2, long / 2), Vector2(long / 2, long / 2)]
		elif first:
			marks = [Vector2(-long, long), Vector2(0, long)]
		elif second:
			marks = [Vector2(0, long), Vector2(long, long)]
		for j in sides:
			var corners: Array = []
			for pick: Array in [[p, j, 0], [q, j, 1], [q, j + 1, 1], [p, j + 1, 0]]:
				var angle: float = start + arc * pick[1] / sides
				var out := x * cos(angle) + z * sin(angle)
				var radius: float = maxf(0.0, pick[0].y + (bumps[pick[1]] if pick[0].y > 0.001 else 0.0))
				var lean: Vector2 = leans[pick[2]]
				corners.append([from + axis * pick[0].x + out * radius, axis * lean.x + out * lean.y,
						Vector2(arc * maxf(p.y, q.y) * pick[1] / sides, travelled + long * pick[2]), marks[pick[2]]])
			_face(tool, corners)
		travelled += long
	_edge = Vector2.ZERO


## Whether a turned shape has a sharp rim at this point, rather than a dent or a smooth curve.
func _sticks_out(profile: Array[Vector2], point: int) -> bool:
	if point == 0 or point == profile.size() - 1:
		return false
	var a := (profile[point] - profile[point - 1]).normalized()
	var b := (profile[point + 1] - profile[point]).normalized()
	return a.dot(b) < 0.8 and a.cross(b) < 0.0


func stone(at: Vector3, half: Vector3, name: String, boxy := 0.8, bumpy := 0.06, turn := Basis.IDENTITY, detail := 4) -> void:
	_next_piece()
	super(at, half, name, boxy, bumpy, turn, detail)


## A hammered rivet head.
func rivet(at: Vector3, out: Vector3, name := "iron_bar", radius := 0.014) -> void:
	radius *= _luck.randf_range(0.85, 1.15)
	turned(at - out.normalized() * radius * 0.1, out, [Vector2(0, radius * 1.08), Vector2(radius * 0.22, radius), Vector2(radius * 0.5, radius * 0.72), Vector2(radius * 0.66, 0)], name, 8)


## A square nut on its washer, a little askew.
func nut(at: Vector3, out: Vector3, radius := 0.016, name := "iron_bar") -> void:
	out = out.normalized()
	turned(at - out * 0.002, out, [Vector2(0, radius * 1.5), Vector2(radius * 0.3, radius * 1.45), Vector2(radius * 0.32, 0)], name, 10)
	var up := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized().rotated(out, _luck.randf() * TAU)
	bar(at, at + out * radius * 1.05, radius * 1.7, radius * 1.7, up, name, 0.0)
	rivet(at + out * radius, out, name, radius * 0.5)


## A flat iron strap from one point to another, its face turned to `up`, with nuts or rivets at the ends.
func strap(from: Vector3, to: Vector3, wide: float, up: Vector3, studs := 2, name := "iron_bar", thick := 0.01) -> void:
	bar(from, to, wide, thick, up, name, 0.0015)
	var along := (to - from).normalized()
	var length := from.distance_to(to)
	for i in studs:
		var f := 0.5 if studs == 1 else lerpf(wide * 0.45 / length, 1.0 - wide * 0.45 / length, i / (studs - 1.0))
		var at := from + along * length * f + up.normalized() * thick / 2
		rivet(at, up, name, wide * 0.17)


## An iron band right round a timber, `wide` by `thick` as its bar was.
func band(at: Vector3, along: Vector3, up: Vector3, wide: float, thick: float, broad := 0.045, name := "iron_bar") -> void:
	along = along.normalized()
	var side := along.cross(up).normalized()
	up = side.cross(along).normalized()
	var skin := 0.008
	for way: float in [-1.0, 1.0]:
		strap(at + up * way * (thick / 2 + skin / 2) - side * (wide / 2 + skin), at + up * way * (thick / 2 + skin / 2) + side * (wide / 2 + skin), broad, up * way, 2 if wide > 0.07 else 1, name, skin)
		strap(at + side * way * (wide / 2 + skin / 2) - up * thick / 2, at + side * way * (wide / 2 + skin / 2) + up * thick / 2, broad, side * way, 1, name, skin)


## A cast iron cog: real teeth, a rim, spokes and a hub with its key.
func cog(at: Vector3, axis: Vector3, radius: float, thick: float, teeth: int, name := "iron_bar", turn := 0.0, spokes := 5) -> void:
	_next_piece()
	var tool := _tool(name)
	axis = axis.normalized()
	var x := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var z := axis.cross(x)
	var deep := PI * radius / teeth * 1.15
	var inner := radius - deep - maxf(radius * 0.17, 0.014)
	var ring: Array = []  # [angle, radius, how rubbed]
	for i in teeth:
		for mark: Array in [[-0.31, radius - deep, 0.0], [-0.16, radius, 1.0], [0.16, radius, 1.0], [0.31, radius - deep, 0.0]]:
			ring.append([turn + (i + mark[0]) * TAU / teeth, mark[1], mark[2]])
	var place := func(angle: float, far: float, high: float) -> Vector3:
		return at + (x * cos(angle) + z * sin(angle)) * far + axis * high * thick / 2
	for i in ring.size():
		var a: Array = ring[i]
		var b: Array = ring[(i + 1) % ring.size()]
		var end: float = b[0] if i < ring.size() - 1 else b[0] + TAU
		for way: float in [-1.0, 1.0]:
			var corners: Array = []
			for mark: Array in [[a[0], a[1], a[2]], [end, b[1], b[2]], [end, inner, 0.15], [a[0], inner, 0.15]]:
				var p: Vector3 = place.call(mark[0], mark[1], way)
				corners.append([p, axis * way, Vector2((p - at).dot(x), (p - at).dot(z)), Vector2.ZERO, mark[2] * 0.75])
			_ring_face(tool, corners)
		var out: Vector3 = (place.call(end, b[1], 0) - place.call(a[0], a[1], 0)).cross(axis)
		if out.dot(place.call(a[0], 1.0, 0) - at) < 0.0:
			out = -out
		_ring_face(tool, [[place.call(a[0], a[1], -1), out, Vector2(i * 0.02, 0), Vector2.ZERO, 0.7], [place.call(end, b[1], -1), out, Vector2(i * 0.02 + 0.02, 0), Vector2.ZERO, 0.7],
				[place.call(end, b[1], 1), out, Vector2(i * 0.02 + 0.02, thick), Vector2.ZERO, 0.7], [place.call(a[0], a[1], 1), out, Vector2(i * 0.02, thick), Vector2.ZERO, 0.7]])
		var in_a: Vector3 = at - place.call(a[0], 1.0, 0)
		var in_b: Vector3 = at - place.call(end, 1.0, 0)
		_ring_face(tool, [[place.call(a[0], inner, -1), in_a, Vector2(i * 0.02, 0), Vector2.ZERO, 0.0], [place.call(end, inner, -1), in_b, Vector2(i * 0.02 + 0.02, 0), Vector2.ZERO, 0.0],
				[place.call(end, inner, 1), in_b, Vector2(i * 0.02 + 0.02, thick), Vector2.ZERO, 0.0], [place.call(a[0], inner, 1), in_a, Vector2(i * 0.02, thick), Vector2.ZERO, 0.0]])
	_rub = 0.0
	_edge = Vector2.ZERO
	var hub := maxf(radius * 0.24, 0.02)
	for i in spokes:
		var angle := turn + i * TAU / spokes
		bar(place.call(angle, hub * 0.7, 0), place.call(angle, inner + 0.004, 0), radius * 0.2, thick * 0.55, axis, name, 0.0, "", 0.75)
	turned(at - axis * thick * 0.75, axis, [Vector2(0, 0), Vector2(0, hub * 0.9), Vector2(thick * 0.15, hub), Vector2(thick * 1.35, hub), Vector2(thick * 1.5, hub * 0.9), Vector2(thick * 1.5, 0)], name, 14)


func _ring_face(tool: SurfaceTool, c: Array) -> void:
	var turned_over: bool = (c[2][0] - c[0][0]).cross(c[3][0] - c[1][0]).dot(c[0][1] + c[1][1] + c[2][1] + c[3][1]) > 0.0
	for k: int in ([0, 2, 1, 0, 3, 2] if turned_over else [0, 1, 2, 0, 2, 3]):
		_rub = c[k][4]
		_edge = Vector2.ZERO
		_put(tool, c[k][0], c[k][1], c[k][2])
	_rub = 0.0


## Rope wound round an axis, from one end to the other.
func coil(from: Vector3, to: Vector3, radius: float, thick: float, name := "rope", round_way := 14) -> void:
	_next_piece()
	var tool := _tool(name)
	var axis := (to - from).normalized()
	var x := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var z := axis.cross(x)
	var length := from.distance_to(to)
	var steps := maxi(round_way, roundi(length / (thick * 1.9) * round_way))
	var rings: Array = []
	for i in steps + 1:
		var angle := i * TAU / round_way
		var out := x * cos(angle) + z * sin(angle)
		var sag := sin(i * 0.37) * thick * 0.06
		var middle := from + axis * length * i / steps + out * (radius + sag)
		var ring: Array = []
		for j in 7:
			var way := out * cos(j * TAU / 6) + axis * sin(j * TAU / 6)
			ring.append([middle + way * thick, way, Vector2(i * TAU * radius / round_way, j * thick), Vector2.ZERO])
		rings.append(ring)
	for i in steps:
		for j in 6:
			_face(tool, [rings[i][j], rings[i + 1][j], rings[i + 1][j + 1], rings[i][j + 1]])


## Hammered metal or carved wood, swept through some points. `sizes` is half the width and half the
## thickness at each, with the thickness along `up`. `square` is 1 for round and near 0 for square.
## `curl` draws the corners of the far end back, as on an axe's edge, and `dish` bends it like a shovel.
func forged(points: Array[Vector3], sizes: Array[Vector2], up: Vector3, name: String, square := 0.45, curl := 0.0, dish := 0.0, bright := 0.0) -> void:
	_next_piece()
	var tool := _tool(name)
	const SIDES := 16
	var rings: Array = []
	var travelled := 0.0
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := along.cross(up).normalized()
		var high := side.cross(along).normalized()
		if i > 0:
			travelled += points[i].distance_to(points[i - 1])
		var far := float(i) / (points.size() - 1)
		var ring: Array = []
		for j in SIDES + 1:
			var angle := (j + 0.5) * TAU / SIDES
			var across := signf(cos(angle)) * pow(absf(cos(angle)), square)
			var tall := signf(sin(angle)) * pow(absf(sin(angle)), square)
			var size := sizes[i]
			var at := points[i] + side * across * size.x + high * tall * size.y - along * curl * far * far * across * across + high * dish * across * across * minf(1.0, far * 2.0)
			at += side * _luck.randf_range(-1, 1) * minf(size.x, 0.02) * 0.03 if j < SIDES else Vector3.ZERO
			var facing := side * signf(across) * pow(absf(across), 2.0 / square - 1.0) / maxf(size.x, 0.001) + high * signf(tall) * pow(absf(tall), 2.0 / square - 1.0) / maxf(size.y, 0.001)
			ring.append([at, (facing - high * 0.0).normalized(), Vector2(travelled, across * size.x + (0.37 if tall < 0.0 else 0.0)), Vector2.ZERO])
		ring[SIDES][0] = ring[0][0]
		rings.append(ring)
	for i in points.size() - 1:
		var rim := [bright if i >= points.size() - 2 else 0.0, bright if i + 1 >= points.size() - 2 else 0.0]
		for j in SIDES:
			var c: Array = [rings[i][j], rings[i + 1][j], rings[i + 1][j + 1], rings[i][j + 1]]
			var turned_over: bool = (c[2][0] - c[0][0]).cross(c[3][0] - c[1][0]).dot(c[0][1] + c[1][1] + c[2][1] + c[3][1]) > 0.0
			for k: int in ([0, 2, 1, 0, 3, 2] if turned_over else [0, 1, 2, 0, 2, 3]):
				_rub = maxf(rim[1 if k in [1, 2] else 0], 0.55 if absf(c[k][1].dot(up)) < 0.8 and absf(c[k][1].dot(up)) > 0.2 else 0.0)
				_edge = Vector2.ZERO
				_put(tool, c[k][0], c[k][1], c[k][2])
	_rub = 0.0
	for last: int in [0, points.size() - 1]:
		var out := (points[last] - points[1 if last == 0 else last - 1]).normalized()
		for j in SIDES:
			_tri(tool, [points[last], out, Vector2.ZERO, Vector2.ZERO], [rings[last][j][0], out, Vector2(0.02, 0), Vector2.ZERO], [rings[last][j + 1][0], out, Vector2(0.02, 0.02), Vector2.ZERO], 0.6)
