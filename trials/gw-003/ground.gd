extends Node3D
## Draws the land and gives it collision, one body for each chunk.

const A_TICK := 4

var land: TrialLand
var bodies: Dictionary = {}  # chunk -> StaticBody3D
var look: Material
var spoil := 0  # Litres of rock dug so far.
var crumbs := 0
var waiting: Array[Vector3i] = []  # Changed chunks that are still to be made.
var _rest := false


## Makes every chunk between two corners, the last one not included.
func build(from: Vector3i, to: Vector3i) -> void:
	for x in range(from.x, to.x):
		for y in range(from.y, to.y):
			for z in range(from.z, to.z):
				land.load(Vector3i(x, y, z))
	for x in range(from.x, to.x):
		for y in range(from.y, to.y):
			for z in range(from.z, to.z):
				remake(Vector3i(x, y, z))


func remake(chunk: Vector3i) -> void:
	var made := land.chunk(chunk)
	var arrays: Array = made[0]
	var body: StaticBody3D = bodies.get(chunk)
	if arrays.is_empty():
		if body != null:
			body.queue_free()
			bodies.erase(chunk)
		return
	if body == null:
		body = StaticBody3D.new()
		body.add_child(MeshInstance3D.new())
		body.add_child(CollisionShape3D.new())
		bodies[chunk] = body
		add_child(body)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, look)
	body.get_child(0).mesh = mesh
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(made[1])
	body.get_child(1).shape = shape


## Uses a tool and remakes what it changed. Returns what it did. Some digs change too much
## for one frame, so `spread` makes only a few chunks each tick.
func apply(tool: PackedByteArray, spread := false) -> Dictionary:
	var done := land.apply(tool)
	_rest = spread and done.get("chunks", []).size() > 8
	if not done.is_empty():
		spoil += done.spoil
		crumbs += done.crumbs
		for chunk: Vector3i in done.chunks:
			if not spread:
				remake(chunk)
			elif not waiting.has(chunk):
				waiting.append(chunk)
	return done


func _physics_process(_delta: float) -> void:
	if _rest:  # The dig itself was enough for one tick.
		_rest = false
		return
	for i in mini(A_TICK, waiting.size()):
		remake(waiting.pop_front())

