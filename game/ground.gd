class_name Ground
extends Node3D
## The valley's land: one body for each chunk near the player, remade as it is dug, with grass and
## loose stones at the sites. Farther off it is one coarse surface. Nodes are in world metres.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const SIDE := 8.0  # Metres across a chunk.
const PER_TICK := 4  # Chunks remade in one physics tick. A big dig takes a few.
const USEC := 1500  # Time a tick for making land farther off. At least one chunk is made, if any is ready.
const LOOK_AT := 16  # Of the chunks still to be made, those asked each tick whether they are ready.
const PATIENCE := 30  # Ticks without one that is ready before one is made anyway.
const REACH := 6  # Chunks made on every side of the player.
const AT_ONCE := 3  # Nearer than this many chunks nobody may see, or fall through, a gap.
const DEEP_AT_ONCE := 1  # The same up and down. Layers beyond it are made in time in the background.
const FREED_A_TICK := 2  # Chunks left behind that are freed each tick. Freeing a whole row holds up a frame.
const PLANTED_A_TICK := 3  # Chunks whose growth is put down each tick, once it is worked out in the background.
const FAR_STEP := 4.0  # Metres between the points of the coarse surface.
const FAR_DROP := 0.4  # How far the coarse surface lies under the real one.
const FAR_PIECE := 48  # Of those steps across each piece of it. Pieces out of view are not drawn.

static var _far_mesh: ArrayMesh  # The untouched valley never changes, so every game shares it.
static var _far_pieces: Array[ArrayMesh] = []

var world: World
var _chunks: Dictionary = {}  # Vector3i -> StaticBody3D, or null where there is no surface
var _waiting: Dictionary = {}  # Vector3i -> true
var _litter: Array[Dictionary] = []
var _littered: Dictionary = {}  # site -> true
var _here := Vector3i.MAX  # The chunk the player is in.
var _wanted: Array[Vector3i] = []  # Still to be made, nearest first.
var _waited := 0
var _left: Array[StaticBody3D] = []  # Chunks far behind, still to be freed.
var _growing: Dictionary = {}  # Vector3i -> what is being worked out to grow there
var _site := ""
var _site_chunks: Dictionary = {}  # These stay as long as it is the player's site.
var _far: ShaderMaterial


func _init(of_world: World) -> void:
	world = of_world
	if _far_mesh == null:
		_far_mesh = ArrayMesh.new()
		var valley := world.valley_far(FAR_STEP)
		River.open_beds(valley, FAR_STEP)
		_far_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, valley)
		var points: PackedVector3Array = valley[Mesh.ARRAY_VERTEX]
		var across := 1
		while points[across].z == points[0].z:
			across += 1
		_far_pieces = Slices.grid(valley, across, Vector2i(FAR_PIECE, FAR_PIECE))
	Undergrowth.prepare()
	_far = Land.far_material()
	for piece in _far_pieces:
		var distance := MeshInstance3D.new()
		distance.mesh = piece
		distance.material_override = _far
		distance.position.y = -FAR_DROP
		distance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(distance)
	add_child(Horizon.make(_far_mesh))


## Makes the land of a site that the player has come to, and keeps it while they are there.
func enter(site: String, at: Vector3) -> void:
	if site == _site:
		return
	_site = site
	_site_chunks.clear()
	for chunk: Vector3i in world.land_chunks(site):
		_site_chunks[chunk] = true
	if not _littered.has(site) and site in ["yard", "quarry", "grove"]:
		_littered[site] = true
		for entry in Land.litter(site):
			_strew(entry[0], entry[1], Geo.origin(site) + entry[2], entry[3])
	var inside := Vector3(at - Geo.origin(site)).abs()
	if maxf(inside.x, inside.z) < 36.0:
		# They were put down in the middle of it, so it has to be there now.
		for chunk: Vector3i in _site_chunks:
			_have(chunk)
	_here = Vector3i.MAX
	follow(at)
	if maxf(inside.x, inside.z) < 36.0:
		# The site is whole already, so the coarse land must not cover its walls while the rest is made.
		_open_site()
		_grow(true)


## Makes the land around the player and lets go of what is far behind.
func follow(at: Vector3) -> void:
	for i in mini(_left.size(), maxi(FREED_A_TICK, _left.size() / 30)):
		_left.pop_back().free()
	_grow()
	var here := Vector3i((at / SIDE).floor())
	if here != _here:
		var put_down := Vector3(here - _here).length() > 2.0
		if put_down:
			_far.set_shader_parameter("near_player", Vector4.ZERO)
			_far.set_shader_parameter("near_site", Vector4.ZERO)
		_here = here
		Land.show_roads(at)
		_wanted.clear()
		var keep: Dictionary = {}
		for chunk: Vector3i in world.valley_chunks_around(at, REACH):
			keep[chunk] = true
			if _chunks.has(chunk):
				continue
			var off := (chunk - here).abs()
			if maxi(off.x, off.z) < AT_ONCE and off.y <= DEEP_AT_ONCE:
				_have(chunk)
			else:
				_wanted.append(chunk)
		if put_down:  # Nobody sees growth appear at their feet.
			_grow(true)
		for chunk: Vector3i in _site_chunks:
			if not keep.has(chunk) and not _chunks.has(chunk):
				_wanted.append(chunk)
		for chunk: Vector3i in _chunks.keys():
			var off := (chunk - here).abs()
			if maxi(off.x, off.z) > REACH + 1 and not keep.has(chunk) and not _site_chunks.has(chunk):
				if _chunks[chunk] != null:
					_left.append(_chunks[chunk])
				_chunks.erase(chunk)
				_waiting.erase(chunk)
		_waited = 0
		world.make_land_ahead(_wanted)
	if _wanted.is_empty():
		_open_far()
		return
	# Working out new land is slow, so that is done in the background, and only what is ready is made.
	var made := 0
	var i := 0
	var from := Time.get_ticks_usec()
	while i < mini(_wanted.size(), LOOK_AT) and made < PER_TICK and (made == 0 or Time.get_ticks_usec() - from < USEC):
		if world.land_is_ready(_wanted[i]):
			_have(_wanted.pop_at(i))
			made += 1
		else:
			i += 1
	_waited = 0 if made > 0 else _waited + 1
	if _waited > PATIENCE:
		_waited = 0
		_have(_wanted.pop_front())


## Leaves the coarse surface out exactly where the land has been made in full.
func _open_far() -> void:
	var middle := (Vector3(_here) + Vector3.ONE * 0.5) * SIDE
	var half := (REACH + 0.5) * SIDE
	_far.set_shader_parameter("near_player", Vector4(middle.x, middle.z, half, half))
	_open_site()


func _open_site() -> void:
	var site := Geo.origin(_site)
	_far.set_shader_parameter("near_site", Vector4(site.x, site.z, 32.0, 32.0))


func _have(chunk: Vector3i) -> void:
	if not _chunks.has(chunk):
		_chunks[chunk] = null
		_make(chunk)


func _make(chunk: Vector3i) -> void:
	var surface := world.land_surface(chunk)
	var body: StaticBody3D = _chunks[chunk]
	if surface.is_empty():
		_forget(chunk)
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
	var covered := Cave.shelter(world, surface[0], chunk)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface[0])
	mesh.surface_set_material(0, Land.material())
	body.get_child(1).mesh = mesh
	body.get_child(0).shape.set_faces(surface[1])
	Cave.strew(body, surface[0], chunk, covered)
	_forget(chunk)
	var work := {"body": body}
	work.task = WorkerThreadPool.add_task(func() -> void: work.spots = Undergrowth.places(surface[0], chunk, covered))
	_growing[chunk] = work


## Puts down the growth that is ready. Everything there is comes at once with `all`.
func _grow(all := false) -> void:
	var left := PLANTED_A_TICK
	for chunk: Vector3i in _growing.keys():
		var work: Dictionary = _growing[chunk]
		if not all and (left == 0 or not WorkerThreadPool.is_task_completed(work.task)):
			continue
		_forget(chunk)
		if is_instance_valid(work.body):
			Undergrowth.plant(work.body, work.spots, chunk)
		left -= 1


## Lets go of a chunk's work. What was being worked out is out of date.
func _forget(chunk: Vector3i) -> void:
	if _growing.has(chunk):
		WorkerThreadPool.wait_for_task_completion(_growing[chunk].task)
		_growing.erase(chunk)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for chunk: Vector3i in _growing.keys():
			_forget(chunk)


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
	var look := Undergrowth.growing(mesh.surface_get_material(0), far + 4.0)
	if look != null:
		node.material_override = look
		node.visibility_range_end = far + 11.0  # From the middle of a square 10 m wide.
	else:
		Undergrowth.softly(node, far, 10.0)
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
