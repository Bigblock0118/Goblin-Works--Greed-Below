class_name Forest
extends Node3D
## The woods of the wider valley. Every tree has its own place in a grid and its own number, so the
## rules can remember which were cut. Near the player a tree is a real one to bump into and fell.
## Farther off it is a few flat pictures, drawn a block of trees at a time.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const CELL := 5.5  # Metres between the places where a tree may stand.
const FIRST := 1000  # The number of the first tree. Smaller ones are the oaks at the sites.
const ACROSS := 256  # Places in a row.
const LOW := Vector2(-444, -636)  # The corner where the numbers start.
const HIGH := Vector2(900, 636)
const BLOCK := 96.0
const REACH := 42.0  # Trees nearer than this are real.
const SHOWN := 38.0  # Nearer than this they look it, too. Less than REACH by the 4 m that the player may walk unnoticed.
const SEEN := 620.0
## How much thicker or thinner the woods are in each biome, in the order of Biomes.NAMES.
const WOODED := [-0.16, 0.20, 0.03, -0.05, 0.0, 0.03, 0.19, -0.30, -0.33, 0.12, -0.13, -0.05]

## Worn ways through the woods that are no road, as x and z of both ends.
const WAYS := [[380, -110, 270, -190], [270, -20, 380, -110], [198, 120, 178, 194]]
## Level ground kept open for the first factories: x, z and how far it reaches.
const OPEN := [[104, 14, 34], [139, 85, 34], [247, 95, 38]]

static var _places: PackedVector3Array  # Where every tree stands. Its size is in _sizes.
static var _ids: PackedInt32Array
static var _sizes: PackedFloat32Array
static var _kinds: PackedByteArray  # See BiomeTrees.

var world: World
var _near: Dictionary = {}  # id -> the tree's body
var _blocks: Dictionary = {}  # Vector2i -> {many: {kind: MultiMesh}, slots: {id: [kind, slot, index]}, trees: indices}
var _gone: Dictionary = {}  # id -> true, for trees that were cut or had the ground dug from under them
var _here := Vector3.INF


func _init(of_world: World) -> void:
	world = of_world
	if _ids.is_empty():
		_grow(world)
		ForestFloor.cover(_places, _sizes, _kinds)
	var groups: Dictionary = {}
	for i in _ids.size():
		var block := Vector2i((Vector2(_places[i].x, _places[i].z) / BLOCK).floor())
		if not groups.has(block):
			groups[block] = PackedInt32Array()
		groups[block].append(i)
	for block: Vector2i in groups:
		_plant(block, groups[block])


## Which trees there are. The same on every computer, so it is plain arithmetic.
static func _grow(of_world: World) -> void:
	var taken := _kept_free()
	var rows := int((HIGH.y - LOW.y) / CELL)
	var columns := int((HIGH.x - LOW.x) / CELL)
	for row in rows:
		for column in columns:
			var salt := row * ACROSS + column
			var x := LOW.x + (column + 0.15 + 0.7 * Wilds.chance(salt, 1)) * CELL
			var z := LOW.y + (row + 0.15 + 0.7 * Wilds.chance(salt, 2)) * CELL
			if taken.has(Vector2i(column, row)):
				continue
			var biome := Biomes.quick(x, z, salt)
			var wood := _wood(x, z, WOODED[biome])
			# Great oaks need room around them.
			var oak := biome == Biomes.OAKWOOD and Wilds.chance(salt, 8) < 0.8 or biome == Biomes.MEADOW and Wilds.chance(salt, 8) < 0.5
			if Wilds.chance(salt, 3) > wood * (0.40 if oak else 1.0):
				continue
			var y: float = of_world.land_top(x, z)
			if absf(of_world.land_top(x + 1.0, z) - y) > 0.75 or absf(of_world.land_top(x, z + 1.0) - y) > 0.75:
				continue
			_ids.append(FIRST + salt)
			_places.append(Vector3(x, y - 0.15, z))
			# Old trees stand in the middle of a wood, and young ones along its edges.
			_sizes.append((0.50 + 0.80 * Wilds.chance(salt, 4)) * (0.72 + 0.36 * minf(wood / 0.6, 1.0)) * (0.85 if oak else 1.0))
			_kinds.append(_kind(biome, oak, salt))


static func _kind(biome: int, oak: bool, salt: int) -> int:
	var any := int(Wilds.chance(salt, 9) * 3.999)
	if oak:
		return BiomeTrees.OAK + any % Trees.OAKS
	match biome:
		Biomes.SNOW:
			return BiomeTrees.SNOWY + any
		Biomes.BURNT:
			return BiomeTrees.CHARRED + any
		Biomes.STEAM, Biomes.CANYON:
			return BiomeTrees.DEAD + any if Wilds.chance(salt, 10) < 0.7 else any
		Biomes.MARSH, Biomes.PINEWOOD, Biomes.CRAG:
			return BiomeTrees.DEAD + any if Wilds.chance(salt, 10) < 0.09 else any
	return any


## How likely a tree is at a place, from 0 to 1.
static func _wood(x: float, z: float, more: float) -> float:
	var much := _lumps(x, z, 95.0, 5) * 0.62 + _lumps(x, z, 34.0, 6) * 0.38 + more
	# A few stand alone. Inside a wood they stand close, around clearings.
	var clearing := clampf((_lumps(x, z, 27.0, 11) - 0.68) / 0.08, 0.0, 1.0)
	return 0.012 + 0.74 * clampf((much - 0.50) / 0.12, 0.0, 1.0) * (1.0 - 0.94 * clearing)


## Soft lumps from 0 to 1, each about so wide.
static func _lumps(x: float, z: float, wide: float, salt: int) -> float:
	var u := (x + 2000.0) / wide
	var v := (z + 2000.0) / wide
	var i := int(u)
	var j := int(v)
	var a := u - i
	var b := v - j
	a = a * a * (3.0 - 2.0 * a)
	b = b * b * (3.0 - 2.0 * b)
	var at := func(p: int, q: int) -> float: return Wilds.chance(p * 4096 + q, salt)
	return lerpf(lerpf(at.call(i, j), at.call(i + 1, j), a), lerpf(at.call(i, j + 1), at.call(i + 1, j + 1), a), b)


## The places of the grid that roads, rivers, sites, ruins and open ground need.
static func _kept_free() -> Dictionary:
	var taken: Dictionary = {}
	for trail in Geo.trails():
		if trail.way == Geo.Way.TUNNEL or trail.way == Geo.Way.GUIDE:
			continue
		_keep(taken, Vector2(trail.from.x, trail.from.z), Vector2(trail.to.x, trail.to.z), trail.width / 2.0 + (3.5 if trail.way == Geo.Way.PATH else 2.0))
	for site in Geo.footprints():
		var middle: Vector2 = site.area.get_center()
		var half: Vector2 = site.area.size / 2.0
		for row in range(int((middle.y - half.y - 3.0 - LOW.y) / CELL), int((middle.y + half.y + 3.0 - LOW.y) / CELL) + 1):
			for column in range(int((middle.x - half.x - 3.0 - LOW.x) / CELL), int((middle.x + half.x + 3.0 - LOW.x) / CELL) + 1):
				taken[Vector2i(column, row)] = true
	for way: Array in WAYS:
		_keep(taken, Vector2(way[0], way[1]), Vector2(way[2], way[3]), 2.5)
	for pool: Vector4 in HotPools.POOLS:
		_keep(taken, Vector2(pool.x, pool.z), Vector2(pool.x, pool.z), pool.w + 2.0)
	for field in Geo.fields():
		_keep(taken, Vector2(field.x - 7, field.z), Vector2(field.x + 7, field.z), 10.0)
	for ruin in Ruins.PLACES:
		_keep(taken, Vector2(ruin.at.x, ruin.at.z), Vector2(ruin.at.x, ruin.at.z), ruin.clear)
	for line in Crossing.kept_open():
		_keep(taken, line[0], line[1], line[2])
	for scene in LeftBehind.OUTSIDE:
		_keep(taken, scene[1], scene[1], LeftBehind.ROOM)
	for spot: Array in OPEN:
		_keep(taken, Vector2(spot[0], spot[1]), Vector2(spot[0], spot[1]), spot[2])
	return taken


static func _keep(taken: Dictionary, from: Vector2, to: Vector2, reach: float) -> void:
	var pad := Vector2.ONE * (reach + CELL)
	var first := Vector2i(((from.min(to) - pad - LOW) / CELL).floor())
	var last := Vector2i(((from.max(to) + pad - LOW) / CELL).floor())
	for row in range(first.y, last.y + 1):
		for column in range(first.x, last.x + 1):
			var middle := LOW + (Vector2(column, row) + Vector2.ONE * 0.5) * CELL
			if Geometry2D.get_closest_point_to_segment(middle, from, to).distance_to(middle) < reach + CELL * 0.35:
				taken[Vector2i(column, row)] = true


## The valley's own trees that stand this near to a place, and have not been cut.
static func standing_near(of_world: World, at: Vector3, reach: float) -> PackedVector3Array:
	var found: PackedVector3Array = []
	for i in _places.size():
		var tree := _places[i]
		if absf(tree.x - at.x) < reach and absf(tree.z - at.z) < reach and not of_world.tree_felled(_ids[i]):
			found.append(tree)
	return found


static func _yaw(id: int) -> float:
	return Wilds.chance(id, 7) * TAU


## One block of far-off trees, in a mesh for each kind.
func _plant(block: Vector2i, trees: PackedInt32Array) -> void:
	var middle := Vector3((block.x + 0.5) * BLOCK, _places[trees[0]].y, (block.y + 0.5) * BLOCK)
	var held: Dictionary = {"many": {}, "slots": {}, "trees": trees, "middle": middle}
	var groups: Dictionary = {}
	for i in trees:
		if not groups.has(_kinds[i]):
			groups[_kinds[i]] = []
		groups[_kinds[i]].append(i)
	for kind: int in groups:
		var mine: Array = groups[kind]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = BiomeTrees.far(kind)
		many.instance_count = mine.size()
		held.many[kind] = many
		for slot in mine.size():
			var id := _ids[mine[slot]]
			held.slots[id] = [kind, slot, mine[slot]]
			if world.tree_felled(id):
				_gone[id] = true
			_show_far(held, id, not _gone.has(id))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.position = middle
		if _swaps(kind):
			Trees.swapped(node, SHOWN, true)
		node.visibility_range_end = SEEN
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_blocks[block] = held


## Bare trees look the same near and far, so they have no grain to change places by.
static func _swaps(kind: int) -> bool:
	return kind < BiomeTrees.CHARRED or kind >= BiomeTrees.OAK


func _show_far(held: Dictionary, id: int, there: bool) -> void:
	var slot: Array = held.slots[id]
	var at: Vector3 = _places[slot[2]] - held.middle
	var size := _sizes[slot[2]] * BiomeTrees.scale_of(slot[0]) if there else 0.0001
	held.many[slot[0]].set_instance_transform(slot[1], Transform3D(Basis(Vector3.UP, _yaw(id)).scaled(Vector3.ONE * size), at if there else at + Vector3.DOWN * 30.0))


## Turns the trees around the player into real ones, and those left behind back into pictures.
func follow(at: Vector3) -> void:
	_watch_cut()
	if at.distance_to(_here) < 4.0:
		return
	_here = at
	var first := Vector2i(((Vector2(at.x, at.z) - Vector2.ONE * (REACH + 6.0)) / BLOCK).floor())
	var last := Vector2i(((Vector2(at.x, at.z) + Vector2.ONE * (REACH + 6.0)) / BLOCK).floor())
	for id: int in _near.keys():
		var tree: Node3D = _near[id]
		if Vector2(tree.position.x - at.x, tree.position.z - at.z).length() > REACH + 6.0:
			tree.queue_free()
			_near.erase(id)
			_show_far(_block_of(tree.position), id, not _gone.has(id))
	for bx in range(first.x, last.x + 1):
		for bz in range(first.y, last.y + 1):
			var held: Dictionary = _blocks.get(Vector2i(bx, bz), {})
			for id: int in held.get("slots", {}):
				var i: int = held.slots[id][2]
				if not _near.has(id) and Vector2(_places[i].x - at.x, _places[i].z - at.z).length() < REACH:
					_come_near(held, id, i)


func _block_of(at: Vector3) -> Dictionary:
	return _blocks[Vector2i((Vector2(at.x, at.z) / BLOCK).floor())]


func _come_near(held: Dictionary, id: int, i: int) -> void:
	var cut: bool = world.tree_felled(id)
	# Gone with the ground it stood on.
	if not cut and world.on_ground(PackedVector3Array([_places[i] + Vector3.UP * 0.15]))[0] == 0 and world.land_distance(_places[i] - Vector3.UP * 0.5) > 0.0:
		_gone[id] = true
	if cut:
		_gone[id] = true
	var kind := _kinds[i]
	_show_far(held, id, _swaps(kind) and not _gone.has(id))
	if not cut and _gone.has(id):
		return
	var size := _sizes[i] * BiomeTrees.scale_of(kind)
	var body := StaticBody3D.new()
	body.set_meta("tag", "stump" if cut else "tree:%d" % id)
	body.position = _places[i]
	body.rotation.y = _yaw(id)
	var shape := CollisionShape3D.new()
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.34 * size
	trunk.height = 0.5 if cut else 5.0 * size
	shape.shape = trunk
	shape.position.y = trunk.height / 2.0
	body.add_child(shape)
	_near[id] = body
	add_child(body)
	if cut:
		_stump(body, size)
		return
	var pine := MeshInstance3D.new()
	pine.name = "Pine"
	pine.mesh = BiomeTrees.near(kind)
	pine.scale = Vector3.ONE * size
	if _swaps(kind):
		Trees.swapped(pine, SHOWN, false)
	body.add_child(pine)
	if kind >= BiomeTrees.OAK:  # Its foot is a mesh of its own.
		_stump(body, size / 0.7)


func _stump(body: Node3D, size: float) -> void:
	var stump := MeshInstance3D.new()
	stump.mesh = Trees.stump(0)
	stump.scale = Vector3.ONE * size * 0.7
	body.add_child(stump)


## Lets a tree fall once the rules say that it is cut, whoever in the game cut it.
func _watch_cut() -> void:
	for id: int in _near.keys():
		var cut: bool = world.tree_felled(id)
		if _gone.has(id) and not cut:  # The cut was undone.
			_gone.erase(id)
			var back: Node3D = _near[id]
			var held := _block_of(back.position)
			back.queue_free()
			_come_near(held, id, held.slots[id][2])
		if _gone.has(id) or not cut:
			continue
		_gone[id] = true
		var body: Node3D = _near[id]
		_show_far(_block_of(body.position), id, false)
		body.set_meta("tag", "stump")
		var shape: CollisionShape3D = body.get_child(0)
		shape.shape.height = 0.5
		shape.position.y = 0.25
		var slot: Array = _block_of(body.position).slots[id]
		if slot[0] < BiomeTrees.OAK:
			_stump(body, _sizes[slot[2]])
		var pine: Node3D = body.get_node("Pine")
		pine.position.y += 0.35
		var fall := create_tween()
		fall.tween_property(pine, "rotation:x", PI / 2.0 - 0.08, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_interval(1.2)
		fall.tween_property(pine, "position:y", -1.6, 1.4)
		fall.tween_callback(pine.queue_free)


## A blow with the axe makes a tree shiver.
func shake(id: int) -> void:
	if _near.has(id) and not _gone.has(id):
		var pine: Node3D = _near[id].get_node("Pine")
		var shiver := create_tween()
		for lean: float in [0.016, -0.011, 0.006, 0.0]:
			shiver.tween_property(pine, "rotation:z", lean, 0.07)
