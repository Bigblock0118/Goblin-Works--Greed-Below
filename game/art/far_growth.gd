class_name FarGrowth
extends Node3D
## What grows on the open land out to where haze takes over, so that the hills are not bare past the
## near undergrowth: bushes that can be walked up to, and tufts of grass that the near grass takes
## over from. It is made a tile at a time, from the coarse far land, and drawn a tile at a time.
## Only for looks, with nothing to bump into.

const World := preload("res://world.gd")
enum Sort { BUSH, TUFT }

const TILE := 48.0
const BUSHES_TO := 300.0  # Metres from the eye at which the last of each is gone.
const TUFTS_TO := 150.0
const TUFTS_FROM := 43.0  # Nearer than this the undergrowth has real grass.
const SHADE_TO := 40.0  # Bushes farther off throw no shadow.
const PLAIN_FROM := 65.0  # Farther off a bush is drawn with flat leaves, which is half the triangles.
const LOOK_AT := 60.0  # Nearer than this a bush is asked whether its ground is still there.
const BUSH_CELL := 3.6  # Metres between the places where one may stand.
const TUFT_CELL := 2.1
const ROOM := 3.0  # Metres that bushes keep off what players build.

## How much of the land has bushes, and its bushes' color, in the order of Biomes.NAMES. Alpha is frost.
const BUSHY := [0.50, 0.70, 0.62, 0.42, 0.0, 0.42, 0.60, 0.55, 0.34, 0.22, 0.20, 0.26]
const LEAVES := [Color(0.48, 0.50, 0.34, 0), Color(0.42, 0.47, 0.30, 0), Color(0.42, 0.44, 0.27, 0), Color(0.40, 0.43, 0.32, 0), Color(0, 0, 0, 0),
	Color(0.38, 0.43, 0.36, 0), Color(0.33, 0.40, 0.28, 0), Color(0.46, 0.40, 0.33, 0), Color(0.62, 0.48, 0.30, 0), Color(0.22, 0.20, 0.18, 0),
	Color(0.58, 0.53, 0.36, 0), Color(0.34, 0.38, 0.34, 0.85)]
## How much grass stands on it, and that grass's color as light.
const GRASSY := [1.0, 0.85, 1.0, 0.7, 0.0, 0.7, 0.5, 1.0, 0.30, 0.16, 0.25, 0.14]
const BLADES := [Color(1, 1, 1), Color(0.88, 0.95, 0.80), Color(0.86, 0.92, 0.74), Color(0.95, 0.95, 0.92), Color(1, 1, 1),
	Color(0.86, 0.94, 1.0), Color(0.80, 0.80, 0.68), Color(1.05, 0.86, 0.86), Color(1.45, 1.05, 0.68), Color(0.62, 0.58, 0.55),
	Color(1.35, 1.22, 0.90), Color(1.25, 1.35, 1.55)]

static var on := true
static var thick := 1.0  # Share of the tufts that are drawn. The graphics setting changes this.
static var _meshes: Array[Mesh] = []
static var _plain: Mesh
static var _points: PackedVector3Array  # The far land, row by row.
static var _soils: PackedColorArray
static var _across := 0
static var _step := 4.0
static var _free: Dictionary = {}  # The cells of Forest's grid that are kept open.

var world: World
var _tiles: Dictionary = {}  # Vector2i -> {bushes, tufts, roots, gone, checked}, or empty while it is being made
var _jobs: Dictionary = {}  # Vector2i -> the task that makes it
var _done: Dictionary = {}  # Vector2i -> what the task found
var _lock := Mutex.new()
var _here := Vector2i.MAX
var _wanted: Array[Vector2i] = []
var _built: Dictionary = {}  # id -> where a part stands
var _made_thick := 1.0
var _wait := 0.0


## `land` is the coarse surface that the far valley is drawn from.
func _init(of_world: World, land: ArrayMesh) -> void:
	world = of_world
	if _points.is_empty():
		var arrays := land.surface_get_arrays(0)
		_points = arrays[Mesh.ARRAY_VERTEX]
		_soils = arrays[Mesh.ARRAY_COLOR]
		_across = 1
		while _points[_across].z == _points[0].z:
			_across += 1
		_step = _points[1].x - _points[0].x
		_free = Forest._kept_free()
	Land.cart_roads()
	Biomes.quick(0.0, 0.0, 0)
	_made_thick = thick


func _exit_tree() -> void:
	for task: int in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(task)
	_jobs.clear()


## Makes the tiles around the player, a few at a time, and lets go of those behind.
func follow(at: Vector3, delta: float) -> void:
	if not on:
		return
	if _made_thick != thick:
		_made_thick = thick
		_drop_all()
	var here := Vector2i((Vector2(at.x, at.z) / TILE).floor())
	if here != _here:
		_here = here
		_wanted.clear()
		var reach := ceili(BUSHES_TO / TILE)
		for x in range(-reach, reach + 1):
			for z in range(-reach, reach + 1):
				var tile := here + Vector2i(x, z)
				if _gap(tile, at) < BUSHES_TO and not _tiles.has(tile) and not _jobs.has(tile):
					_wanted.append(tile)
		_wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - here).length_squared() > (b - here).length_squared())
		for tile: Vector2i in _tiles.keys():
			if _gap(tile, at) > BUSHES_TO + TILE:
				_let_go(tile)
	while _jobs.size() < 3 and not _wanted.is_empty():
		var next: Vector2i = _wanted.pop_back()
		_jobs[next] = WorkerThreadPool.add_task(_work.bind(next, thick), false, "far growth")
	for tile: Vector2i in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[tile]):
			WorkerThreadPool.wait_for_task_completion(_jobs[tile])
			_jobs.erase(tile)
			_lock.lock()
			var found: Array = _done[tile]
			_done.erase(tile)
			_lock.unlock()
			_plant(tile, found)
			break  # One a tick.
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.5
		_near_by(at)


## Takes away the bushes whose ground was dug or buried in these chunks of land.
func remake(chunks: Array[Vector3i]) -> void:
	for chunk in chunks:
		var held: Dictionary = _tiles.get(Vector2i((Vector2(chunk.x, chunk.z) * Ground.SIDE / TILE).floor()), {})
		if not held.is_empty():
			held.checked = false


func _gap(tile: Vector2i, at: Vector3) -> float:
	var off := (Vector2(at.x, at.z) - (Vector2(tile) + Vector2.ONE * 0.5) * TILE).abs() - Vector2.ONE * TILE * 0.5
	return off.max(Vector2.ZERO).length()


func _let_go(tile: Vector2i) -> void:
	for node: Node in [_tiles[tile].bushes, _tiles[tile].tufts]:
		if node != null:
			node.queue_free()
	_tiles.erase(tile)


func _drop_all() -> void:
	for tile: Vector2i in _tiles.keys():
		_let_go(tile)
	_here = Vector2i.MAX


## Shadows, and bushes that have to go, for the tiles close by.
func _near_by(at: Vector3) -> void:
	_watch_built()
	for tile: Vector2i in _tiles:
		var held: Dictionary = _tiles[tile]
		if held.bushes == null:
			continue
		var gap := _gap(tile, at)
		held.bushes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if gap < SHADE_TO else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := mesh(Sort.BUSH) if gap < PLAIN_FROM else plain()
		if held.bushes.multimesh.mesh != look:
			held.bushes.multimesh.mesh = look
		if gap < LOOK_AT and not held.checked:
			held.checked = true
			_clear(held)


func _watch_built() -> void:
	var now: Dictionary = {}
	for id: int in world.ids():
		now[id] = true
		if not _built.has(id):
			var at: Vector3 = world.pose(id).origin
			_built[id] = at
			_ask_again(at)
	if now.size() != _built.size():
		for id: int in _built.keys():
			if not now.has(id):
				_ask_again(_built[id])
				_built.erase(id)


func _ask_again(at: Vector3) -> void:
	for x: float in [-ROOM, ROOM]:
		for z: float in [-ROOM, ROOM]:
			var held: Dictionary = _tiles.get(Vector2i((Vector2(at.x + x, at.z + z) / TILE).floor()), {})
			if not held.is_empty():
				held.checked = false


## Hides the bushes of a tile that stand on dug ground or where something is built.
func _clear(held: Dictionary) -> void:
	var roots: PackedVector3Array = held.roots
	var there := world.on_ground(roots)
	var close: Array[Vector3] = []
	for at: Vector3 in _built.values():
		if held.bounds.has_point(Vector2(at.x, at.z)):
			close.append(at)
	for i in roots.size():
		var stays := there[i] == 1
		for at in close:
			if Vector2(at.x - roots[i].x, at.z - roots[i].z).length_squared() < ROOM * ROOM and absf(at.y - roots[i].y) < 6.0:
				stays = false
		if stays == held.gone.has(i):
			if stays:
				held.gone.erase(i)
			else:
				held.gone[i] = true
			var place: Transform3D = held.places[i]
			held.bushes.multimesh.set_instance_transform(i, place if stays else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), place.origin + Vector3.DOWN * 9.0))


# ------------------------------------------------------------ On another thread

## Finds out what grows on a tile. It only reads what never changes.
func _work(tile: Vector2i, much: float) -> void:
	var found := [_bushes(tile), _tufts(tile, much)]
	_lock.lock()
	_done[tile] = found
	_lock.unlock()


## Each as x, z, size, turn, height and its biome.
static func _bushes(tile: Vector2i) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	var from := Vector2i((Vector2(tile) * TILE / BUSH_CELL).ceil())
	var to := Vector2i((Vector2(tile + Vector2i.ONE) * TILE / BUSH_CELL).ceil())
	for row in range(from.y, to.y):
		for column in range(from.x, to.x):
			var salt := row * 1024 + column + 700000
			var x := (column + Wilds.chance(salt, 41)) * BUSH_CELL
			var z := (row + Wilds.chance(salt, 42)) * BUSH_CELL
			var biome := Biomes.quick(x, z, salt)
			# They stand in thickets, with open land between, and a few alone.
			var thicket := Forest._lumps(x, z, 46.0, 43) * 0.6 + Forest._lumps(x, z, 15.0, 44) * 0.4
			var share := 0.09 + 0.76 * smoothstep(0.45, 0.58, thicket + (BUSHY[biome] - 0.5) * 0.35)
			if Wilds.chance(salt, 45) > share * minf(BUSHY[biome] * 1.6, 1.0) or _kept_open(x, z):
				continue
			var ground := _ground(x, z)
			if ground[1] < 0.80 or ground[2] < 0.22 or _on_road(x, z):
				continue
			var big := 0.65 + 1.0 * Wilds.chance(salt, 46) * (0.5 + 0.5 * smoothstep(0.50, 0.70, thicket)) + 0.55 * pow(Wilds.chance(salt, 47), 5.0)
			out.append(PackedFloat32Array([x, z, big, Wilds.chance(salt, 48) * TAU, 0.75 + 0.5 * Wilds.chance(salt, 49), biome]))
	return out


## Ready for a MultiMesh: a place and a color for each.
static func _tufts(tile: Vector2i, much: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if much <= 0.0:
		return out
	var middle := (Vector2(tile) + Vector2.ONE * 0.5) * TILE
	var from := Vector2i((Vector2(tile) * TILE / TUFT_CELL).ceil())
	var to := Vector2i((Vector2(tile + Vector2i.ONE) * TILE / TUFT_CELL).ceil())
	for row in range(from.y, to.y):
		for column in range(from.x, to.x):
			var salt := row * 2048 + column + 900000
			var luck := Wilds.chance(salt, 51)
			if luck > much * 0.8:
				continue
			var x := (column + Wilds.chance(salt, 52)) * TUFT_CELL
			var z := (row + Wilds.chance(salt, 53)) * TUFT_CELL
			var ground := _ground(x, z)
			if ground[1] < 0.74 or ground[2] < 0.35:
				continue
			# In the same drifts as the grass nearby.
			var lush: float = smoothstep(-0.25, 0.25, Land.noise_at(Vector3(x, ground[0], z) * 0.9 + Vector3(40, 0, 17)))
			var biome := Biomes.quick(x, z, salt)
			if Wilds.chance(salt, 54) > GRASSY[biome] * (0.35 + 0.65 * lush) or _on_road(x, z):
				continue
			var turn := luck * 97.0
			var wide := 0.75 + 0.55 * Wilds.chance(salt, 55)
			var high := (0.55 + 0.75 * lush) * (0.8 + 0.4 * Wilds.chance(salt, 56))
			var c := cos(turn) * wide
			var s := sin(turn) * wide
			var tint: Color = BLADES[biome]
			out.append_array([c, 0.0, s, x - middle.x, 0.0, high, 0.0, ground[0] - Ground.FAR_DROP - 0.06, -s, 0.0, c, z - middle.y, tint.r, tint.g, tint.b, 0.0])
	return out


## The far land at a place: its height, how level it is and how much grass is on it.
static func _ground(x: float, z: float) -> PackedFloat32Array:
	var u := (x - _points[0].x) / _step
	var v := (z - _points[0].z) / _step
	var column := int(u)
	var row := int(v)
	if u < 1.0 or v < 1.0 or column >= _across - 2 or row >= _points.size() / _across - 2:
		return PackedFloat32Array([0.0, 0.0, 0.0])
	var i := row * _across + column
	var a := u - column
	var b := v - row
	var p := _points[i].y
	var q := _points[i + 1].y
	var r := _points[i + _across].y
	var s := _points[i + _across + 1].y
	var level := 1.0 / sqrt(1.0 + pow((q - p + s - r) * 0.5 / _step, 2.0) + pow((r - p + s - q) * 0.5 / _step, 2.0))
	# The same two triangles that the land is drawn with would differ by a few centimetres.
	var soil := lerpf(lerpf(_soils[i].r, _soils[i + 1].r, a), lerpf(_soils[i + _across].r, _soils[i + _across + 1].r, a), b)
	return PackedFloat32Array([lerpf(lerpf(p, q, a), lerpf(r, s, a), b), level, soil])


static func _kept_open(x: float, z: float) -> bool:
	return _free.has(Vector2i(((Vector2(x, z) - Forest.LOW) / Forest.CELL).floor()))


static func _on_road(x: float, z: float) -> bool:
	var at := Vector2(x, z)
	for road in Land.cart_roads():
		var a := Vector2(road.from.x, road.from.z)
		var b := Vector2(road.to.x, road.to.z)
		if at.x < minf(a.x, b.x) - 4.0 or at.x > maxf(a.x, b.x) + 4.0 or at.y < minf(a.y, b.y) - 4.0 or at.y > maxf(a.y, b.y) + 4.0:
			continue
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < road.width * 0.5 + 0.4:
			return true
	for site: Rect2 in Land.trodden():
		if site.grow(1.0).has_point(at):
			return true
	return false


# ------------------------------------------------------------ Drawing

func _plant(tile: Vector2i, found: Array) -> void:
	var middle := Vector3((tile.x + 0.5) * TILE, 0.0, (tile.y + 0.5) * TILE)
	var held := {"bushes": null, "tufts": null, "roots": PackedVector3Array(), "places": [], "gone": {}, "checked": false,
		"bounds": Rect2(Vector2(tile) * TILE, Vector2.ONE * TILE).grow(ROOM)}
	_tiles[tile] = held
	var bushes: Array[PackedFloat32Array] = found[0]
	if not bushes.is_empty():
		var many := _many(Sort.BUSH, bushes.size())
		for i in bushes.size():
			var it := bushes[i]
			var root := Vector3(it[0], world.land_top(it[0], it[1]), it[1])
			var place := Transform3D(Basis(Vector3.UP, it[3]).scaled(Vector3(it[2], it[2] * it[4], it[2])), root - middle - Vector3.UP * 0.05)
			many.set_instance_transform(i, place)
			many.set_instance_custom_data(i, (LEAVES[int(it[5])] as Color).srgb_to_linear())
			held.roots.append(root)
			held.places.append(place)
		held.bushes = _show(many, middle, BUSHES_TO)
	var tufts: PackedFloat32Array = found[1]
	if not tufts.is_empty():
		var many := _many(Sort.TUFT, tufts.size() / 16)
		many.buffer = tufts
		held.tufts = _show(many, middle, TUFTS_TO)


static func _many(sort: Sort, count: int) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh(sort)
	many.instance_count = count
	return many


func _show(many: MultiMesh, middle: Vector3, far: float) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.position = middle
	node.visibility_range_end = far + TILE  # From the middle of the tile. The shader shrinks them away sooner.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
	return node


static func mesh(sort: Sort) -> Mesh:
	if _meshes.is_empty():
		_meshes = [_bush(), _tuft()]
	return _meshes[sort]


## About 1.5 m across: sprays of leaves over a dark heart.
static func _bush() -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 71
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 17:
		var turn := i * 2.4
		var up := maxf(0.0, (i - 2.0) / 15.0)
		var out := Vector3(cos(turn) * sqrt(1.0 - up * up), up, sin(turn) * sqrt(1.0 - up * up))
		Trees._leaf_card(tool, out * Vector3(0.62, 0.50, 0.62) * luck.randf_range(0.75, 1.1) + Vector3.UP * 0.14, Vector3.ZERO, 0.44, 0.9, luck)
	tool.index()
	var made := tool.commit()
	var look := ShaderMaterial.new()
	look.shader = load("res://art/far_growth.gdshader")
	look.set_shader_parameter("spray", load("res://art/textures/oak_spray_color.png"))
	look.set_shader_parameter("seen_to", BUSHES_TO)
	look.set_shader_parameter("lower", Ground.FAR_DROP)
	made.surface_set_material(0, look)
	return made


## The same bush, each of its sprays one flat card.
static func plain() -> Mesh:
	if _plain == null:
		var bush := mesh(Sort.BUSH)
		var from := MeshDataTool.new()
		from.create_from_surface(bush, 0)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Trees._leaf_card makes four triangles. The outer corners are in the first and the last two.
		for face in range(0, from.get_face_count(), 4):
			var a := from.get_face_vertex(face, 0)
			var b := from.get_face_vertex(face, 1)
			var c := from.get_face_vertex(face + 2, 2)
			var d := from.get_face_vertex(face + 3, 2)
			for corner: int in [a, b, c, a, c, d]:
				tool.set_normal(from.get_vertex_normal(corner))
				tool.set_color(from.get_vertex_color(corner))
				tool.set_uv(from.get_vertex_uv(corner))
				tool.add_vertex(from.get_vertex(corner))
		tool.index()
		_plain = tool.commit()
		_plain.surface_set_material(0, bush.surface_get_material(0))
	return _plain


## A metre or two of grass in a few broad blades, to be seen from 40 m and more.
static func _tuft() -> Mesh:
	var luck := RandomNumberGenerator.new()
	luck.seed = 72
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var out := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU)
		var foot := out * sqrt(luck.randf()) * 0.95
		var tall := luck.randf_range(0.26, 0.60)
		var lean := out.rotated(Vector3.UP, luck.randf_range(-1, 1)) * tall * luck.randf_range(0.1, 0.5)
		var side := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU) * luck.randf_range(0.035, 0.07)
		var shade := luck.randf()
		for corner: Array in [[foot - side, 0.0], [foot + side, 0.0], [foot + lean + Vector3.UP * tall, 1.0]]:
			tool.set_normal((Vector3.UP * 1.5 + lean).normalized())
			tool.set_color(Color(corner[1], shade, 0.0))
			tool.add_vertex(corner[0])
	var made := tool.commit()
	var look := ShaderMaterial.new()
	look.shader = load("res://art/far_grass.gdshader")
	look.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
	look.set_shader_parameter("seen_from", TUFTS_FROM)
	look.set_shader_parameter("seen_to", TUFTS_TO)
	made.surface_set_material(0, look)
	return made
