class_name Ground
extends Node3D
## The land of one site: one body for each chunk, remade as it is dug, with hills, grass and
## loose stones around it. Nodes are in world metres.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const SIDE := 8.0  # Metres across a chunk.
const PER_TICK := 4  # Chunks remade in one physics tick. A big dig takes a few.

var world: World
var _chunks: Dictionary = {}  # Vector3i -> StaticBody3D, or null where there is no surface
var _waiting: Dictionary = {}  # Vector3i -> true
var _litter: Array[Dictionary] = []


func _init(of_world: World, site: String) -> void:
	world = of_world
	for chunk: Vector3i in world.land_chunks(site):
		_chunks[chunk] = null
		_make(chunk)
	var origin := Geo.origin(site)
	var hills := MeshInstance3D.new()
	hills.mesh = Land.hills(site)
	hills.position = origin
	add_child(hills)
	for entry in Land.litter(site):
		_strew(entry[0], entry[1], origin + entry[2], entry[3])


func _make(chunk: Vector3i) -> void:
	var surface := world.land_surface(chunk)
	var body: StaticBody3D = _chunks[chunk]
	if surface.is_empty():
		if body != null:
			body.queue_free()
			_chunks[chunk] = null
		return
	if body == null:
		body = StaticBody3D.new()
		body.set_meta("tag", "land")
		var fresh := CollisionShape3D.new()
		fresh.shape = ConcavePolygonShape3D.new()
		body.add_child(fresh)
		body.add_child(MeshInstance3D.new())
		add_child(body)
		_chunks[chunk] = body
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface[0])
	mesh.surface_set_material(0, Land.material())
	body.get_child(1).mesh = mesh
	body.get_child(0).shape.set_faces(surface[1])


func _strew(mesh: Mesh, places: Array, middle: Vector3, far: float) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	var roots := PackedVector3Array()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		var at: Vector3 = middle + places[i].origin
		roots.append(Vector3(at.x, 0, at.z))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.position = middle
	node.visibility_range_end = far
	node.visibility_range_end_margin = 4.0
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var bounds := AABB(middle, Vector3.ZERO)
	for root in roots:
		bounds = bounds.expand(root)
	var all := PackedByteArray()
	all.resize(roots.size())
	all.fill(1)
	_litter.append({"many": many, "roots": roots, "bounds": bounds.grow(0.5), "there": all})
	_thin(_litter.back())


## Takes away what stood on ground that is gone or buried. It does not grow back.
func _thin(litter: Dictionary) -> void:
	var held := world.on_ground(litter.roots)
	var there: PackedByteArray = litter.there
	for i in held.size():
		if held[i] == 0 and there[i] == 1:
			there[i] = 0
			litter.many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN * 5.0))
	litter.there = there


## Redraws changed chunks, those nearest to the player first.
func remake(changed: Array[Vector3i], near: Vector3) -> void:
	for chunk in changed:
		if _chunks.has(chunk):
			_waiting[chunk] = true
	if _waiting.is_empty():
		return
	var order := _waiting.keys()
	if order.size() > PER_TICK:
		var gap := func(chunk: Vector3i) -> float: return ((Vector3(chunk) + Vector3.ONE * 0.5) * SIDE).distance_squared_to(near)
		order.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return gap.call(a) < gap.call(b))
	for chunk: Vector3i in order.slice(0, PER_TICK):
		_waiting.erase(chunk)
		_make(chunk)
		var space := AABB(Vector3(chunk) * SIDE, Vector3.ONE * SIDE)
		if space.position.y <= 0.0 and space.end.y >= 0.0:
			for litter in _litter:
				if litter.bounds.intersects(space):
					_thin(litter)


## Streams extra 8 m valley chunks around all connected player positions (up to 4 players).
func stream_around(centers: PackedVector3Array, max_per_tick := 4) -> void:
	if not world.has_method("valley_chunks_near") or centers.is_empty():
		return
	var built := 0
	for chunk: Vector3i in world.valley_chunks_near(centers, 3, 1):
		if _chunks.has(chunk):
			continue
		_chunks[chunk] = null
		_make(chunk)
		built += 1
		if built >= max_per_tick:
			break
