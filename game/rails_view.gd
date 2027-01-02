extends Node3D
## Draws what a track needs beyond its rails' own footings: sleepers, iron rails and trestle legs
## along the line the carts follow, and a cart's wheels as it rolls. The rules are in
## ../factory/rules/src/rails.rs.

const World := preload("res://world.gd")

const GAUGE := 0.33  # From the middle of the track to each rail.
const WHEEL := 0.17
const AXLES := [-0.5, 0.5]
const TIE_EVERY := 0.55
const PAST_END := 0.85  # So that a cart standing at the end is on rails from buffer to buffer.
const STRETCH := 16.0  # Metres of track drawn together. Stretches out of sight, or out of the shadows' reach, cost nothing.
const SEEN_FROM := 260.0

var world: World
var _built := -1


## Lays every track again when something was built.
func refresh() -> void:
	if _built == world.revision:
		return
	_built = world.revision
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for line: PackedVector3Array in world.tracks():
		_lay_track(line)


func _lay_track(line: PackedVector3Array) -> void:
	var last := line.size() - 1
	line[0] += (line[0] - line[1]).normalized() * PAST_END
	line[last] += (line[last] - line[last - 1]).normalized() * PAST_END
	var ties: Array[Transform3D] = []
	var irons: Array[Transform3D] = []
	var legs: Array[Transform3D] = []
	var left := TIE_EVERY * 0.5
	for i in last:
		var run := line[i + 1] - line[i]
		var length := run.length()
		if length < 0.01:
			continue
		var z := run / length
		var x := Vector3.UP.cross(z).normalized()
		var facing := Basis(x, z.cross(x), z)
		var count := maxi(1, roundi(length))
		for side: float in [-GAUGE, GAUGE]:
			for j in count:
				var long := Basis(x, facing.y, z * (length / count))
				irons.append(Transform3D(long, line[i] + x * side + run * (float(j) / count)))
		while left < length:
			var at := line[i] + z * left
			ties.append(Transform3D(facing, at))
			left += TIE_EVERY
			# Where the track leaves the ground, it stands on legs.
			if ties.size() % 4 == 1:
				var drop := at.y - 0.18 - world.land_top(at.x, at.z)
				if drop > 0.2 and drop < 12.0:
					for side: float in [-GAUGE, GAUGE]:
						legs.append(Transform3D(Basis(x, Vector3.UP * (drop + 0.25), x.cross(Vector3.UP)), at + x * side - Vector3.UP * 0.18))
		left -= length
	_many(Models.fitting("rail_tie"), ties)
	_many(Models.run("rail_iron"), irons)
	_many(Models.fitting("rail_leg"), legs)


func _many(mesh: Mesh, places: Array[Transform3D]) -> void:
	var stretches: Dictionary = {}  # Vector3i -> Array[Transform3D]
	for place in places:
		var key := Vector3i((place.origin / STRETCH).floor())
		if not stretches.has(key):
			stretches[key] = [] as Array[Transform3D]
		stretches[key].append(place)
	for key: Vector3i in stretches:
		var here: Array[Transform3D] = stretches[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = here.size()
		for i in here.size():
			many.set_instance_transform(i, here[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		add_child(node)


## The wheels and frame under a cart. They tilt with the track while the bed stays level.
static func add_wheels(body: Node3D) -> void:
	var truck := Node3D.new()
	truck.name = "Truck"
	truck.position.y = -0.3
	var frame := MeshInstance3D.new()
	frame.mesh = Models.fitting("cart_truck")
	truck.add_child(frame)
	for x: float in AXLES:
		var axle := MeshInstance3D.new()
		axle.mesh = Models.fitting("cart_axle")
		axle.position = Vector3(x, WHEEL, 0)
		truck.add_child(axle)
	body.add_child(truck)


static func roll(id: int, body: Node3D, from: World) -> void:
	var truck := body.get_node_or_null("Truck") as Node3D
	if truck == null:
		return
	var ride: Vector2 = from.cart_ride(id)
	truck.rotation.z = ride.y
	for axle in truck.get_children().slice(1):
		axle.rotation.z = -fmod(ride.x / WHEEL, TAU)
