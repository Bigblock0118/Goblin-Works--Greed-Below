class_name Solid
## Makes drawn scenery something to bump into. These bodies are on their own layer: the player walks
## into them, but aiming, digging and building go straight through, as they did before.

const Geo := preload("res://geo.gd")
const LAYER := 4
const AIM := 0xFFFFFFFF & ~LAYER  # What a ray that looks for things to work on should hit.
const SMALL := 0.6  # Stones narrower than this are walked over.

static var _hulls: Dictionary = {}  # Mesh -> the points around it
static var _ways: Array[Dictionary] = []
## The way out of the first camp to the east road. No trail is drawn there.
const CAMP_WAY := {"from": Vector3(18, 0, -7), "to": Vector3(50, 0, -7), "width": 3.0}


## Exactly the shape that is drawn, openings and all. For buildings and other hollow things.
static func mesh(parent: Node3D, drawn: Mesh, place := Transform3D.IDENTITY) -> void:
	if drawn == null:
		return
	var faces := drawn.get_faces()
	for i in faces.size():
		faces[i] = place * faces[i]
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	add(body(parent), shape)


## A rounded block about a stone, if it is big enough to be in the way.
static func stone(into: StaticBody3D, drawn: Mesh, place: Transform3D) -> void:
	var box := place * drawn.get_aabb()
	if maxf(box.size.x, box.size.z) < SMALL:
		return
	if not _hulls.has(drawn):
		_hulls[drawn] = drawn.create_convex_shape(true, true).points
	var points: PackedVector3Array = _hulls[drawn].duplicate()
	for i in points.size():
		points[i] = place * points[i]
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	add(into, shape)


## Whether a stone here would stand on somewhere people walk or drive: a road, a climb, a cart track
## in the quarry or a worn way through the woods.
static func on_a_way(at: Vector3, room: float) -> bool:
	var here := Vector2(at.x, at.z)
	if _ways.is_empty():
		_ways.assign(Geo.trails().filter(func(t: Dictionary) -> bool: return t.way != Geo.Way.GUIDE) + Land.CART_TRACKS + [CAMP_WAY])
	for road in _ways:
		var from := Vector2(road.from.x, road.from.z)
		var to := Vector2(road.to.x, road.to.z)
		var near := Geometry2D.get_closest_point_to_segment(here, from, to)
		if near.distance_to(here) < road.width / 2.0 + room:
			# A road on a bridge passes well over the stones below it.
			if absf(lerpf(road.from.y, road.to.y, near.distance_to(from) / maxf(from.distance_to(to), 0.01)) - at.y) < 3.0:
				return true
	for way: Array in Forest.WAYS:
		if Geometry2D.get_closest_point_to_segment(here, Vector2(way[0], way[1]), Vector2(way[2], way[3])).distance_to(here) < 2.5 + room:  # As wide as the trees keep off it.
			return true
	return false


static func body(parent: Node3D) -> StaticBody3D:
	var made := StaticBody3D.new()
	made.collision_layer = LAYER
	made.collision_mask = 0
	parent.add_child(made)
	return made


## Without a node for each shape, as there are hundreds of stones.
static func add(into: StaticBody3D, shape: Shape3D) -> void:
	var owner := into.create_shape_owner(into)
	into.shape_owner_add_shape(owner, shape)
