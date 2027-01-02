class_name LeftBehind
## Where the scenes in art/leftovers.gd lie. Each place has the ones its people would have left: the
## watch's bottles at the lookout, a copied wheel beside every dwarf machine, hats by the hot bath.

## In Third Crew's village: building -> scenes as [name, spot inside it, yaw].
const INDOORS := {
	"bunkhouse": [["cards", Vector3(3.7, 0, 0.75), 20.0], ["flight", Vector3(-3.9, 0, 0.5), 10.0], ["cobbler", Vector3(2.6, -0.02, 3.3), -15.0], ["roll", Vector3(-1.0, 0, 1.9), 0.0]],
	"cookhouse": [["supper", Vector3(-1.3, 0.685, 4.4), 0.0], ["bagged", Vector3(0.6, 0, -2.0), 0.0]],
	"smithy": [["tools", Vector3(-2.1, 0, 1.0), 30.0], ["copyist", Vector3(2.0, 0, -0.1), -60.0]],
	"weigh_house": [["ledgers", Vector3(1.0, 0.71, -1.2), 0.0], ["watch", Vector3(-1.2, 0, 1.4), 150.0]],
	"store": [["flight", Vector3(-1.2, 0, 0.5), 80.0]],
}
## By each ruin.
const RUINS := {
	"wind_tower": ["cobbler", "tools"], "hall": ["copyist", "pry"], "lookout": ["watch"], "last_oak": ["cairn", "fire"],
	"piers": ["angler"], "cave_in": ["cairn", "tools", "flight"], "scrapyard": ["copyist", "breakdown"], "kilns": ["bagged", "fire"],
	"bathhouse": ["bathers", "copyist"], "vault": ["pry", "flight", "watch"], "aqueduct": ["fire", "tools"], "relay": ["copyist", "flight"],
}
## Out in the open, as [name, near where in x and z]: round the village, the old works and along the roads.
const OUTSIDE: Array[Array] = [
	["fire", Vector2(190, 57)], ["cairn", Vector2(183, 58)], ["wash", Vector2(190, 36)], ["bagged", Vector2(237, 43.5)], ["tools", Vector2(221, 66)],
	["fire", Vector2(115, 60)], ["wash", Vector2(109, 62)], ["cards", Vector2(60, -70)], ["fire", Vector2(66, -68)],
	["fire", Vector2(214, 131)], ["flight", Vector2(213, 125)], ["tools", Vector2(186, -202)], ["bagged", Vector2(178, -202)],
	["tools", Vector2(370, -117)], ["watch", Vector2(362, -115)], ["cobbler", Vector2(376, -98)], ["tools", Vector2(256, 62)],
	["breakdown", Vector2(132, 58)], ["breakdown", Vector2(325, 22)], ["fire", Vector2(294, 44)], ["watch", Vector2(280, 70)],
	["cairn", Vector2(276, -24)], ["fire", Vector2(330, -62)], ["flight", Vector2(455, -145)], ["breakdown", Vector2(134, -184)],
	["cairn", Vector2(74, -116)], ["angler", Vector2(181, 92)], ["breakdown", Vector2(190, 186)], ["cards", Vector2(232, 192)],
]
const ROOM := 4.0  # Trees keep this far off those in the open.

static var _drawn: Dictionary = {}  # Ruin kind -> the corners of its triangles.
static var laid: Array[Array] = []  # What spots() gave the newest valley, for crates to keep clear of.


static func build(parent: Node3D, height: Callable) -> void:
	for kind: String in INDOORS:
		var inside := Node3D.new()
		inside.transform = Crossing.stand(kind, height)
		parent.add_child(inside)
		Leftovers.dress(inside, INDOORS[kind], hash(kind) % 1000)
	laid = spots(height)
	for place in laid:
		var group := Node3D.new()
		group.name = "Left_%s" % place[0]
		group.position = place[1]
		parent.add_child(group)
		Leftovers.dress(group, [[place[0], Vector3.ZERO, place[2]]], int(absf(place[1].x + place[1].z * 7.0)))


## Every scene outside the village's rooms, as [name, where, yaw], on level ground clear of walls and roads.
static func spots(height: Callable) -> Array[Array]:
	var out: Array[Array] = []
	for place in Ruins.PLACES:
		for i in RUINS[place.kind].size():
			var at := _beside(place, i, out, height)
			if at.is_finite():
				out.append([RUINS[place.kind][i], at, rad_to_deg(atan2(at.x - place.at.x, at.z - place.at.z))])
	var roads: Array = Ruins.Geo.trails()
	for scene in OUTSIDE:
		var at := _open(scene[1], roads, out, height)
		if at.is_finite():
			out.append([scene[0], at, fposmod(at.x * 37.0 + at.z * 11.0, 360.0)])
	return out


static func _beside(place: Dictionary, which: int, taken: Array[Array], height: Callable) -> Vector3:
	var turn := Basis(Vector3.UP, deg_to_rad(place.yaw))
	var floor_y: float = place.get("level", height.call(place.at.x, place.at.z))
	var solid: Array = Ruins.look(place.kind).solid
	for step in 9:
		for turned in 16:
			# Crates start from 0.5 and 2.9 round the circle, so these start between.
			var out := Vector3.BACK.rotated(Vector3.UP, 1.7 + which * 2.2 + turned * TAU / 16.0) * (3.0 + step)
			var at: Vector3 = place.at + turn * out
			at.y = height.call(at.x, at.z)
			var lift: Vector3 = Vector3.UP * (at.y - floor_y - place.at.y + 0.9)  # Its middle, as the ruin counts height.
			if absf(at.y - floor_y) < 1.0 and _level(at, height) and _apart(at, taken, 4.5) and _clear(solid, out) and _off_walls(place.kind, out + lift):
				return at
	return Vector3.INF


static func _open(near: Vector2, roads: Array, taken: Array[Array], height: Callable) -> Vector3:
	for step in 12:
		for turned in maxi(1, step * 5):
			var spot := near + Vector2.from_angle(TAU * turned / maxi(1, step * 5) + step) * step * 0.7
			var at := Vector3(spot.x, height.call(spot.x, spot.y), spot.y)
			if not _level(at, height) or not _apart(at, taken, 4.0):
				continue
			var off := true
			for road: Dictionary in roads:
				if Geometry2D.get_closest_point_to_segment(spot, Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z)).distance_to(spot) < road.width / 2.0 + 1.6:
					off = false
					break
			if off:
				return at
	return Vector3.INF


static func _level(at: Vector3, height: Callable) -> bool:
	for way: Vector2 in [Vector2(1.1, 0), Vector2(-1.1, 0), Vector2(0, 1.1), Vector2(0, -1.1)]:
		if absf(height.call(at.x + way.x, at.z + way.y) - at.y) > 0.16:
			return false
	return true


static func _apart(at: Vector3, taken: Array[Array], far: float) -> bool:
	return taken.all(func(other: Array) -> bool: return other[1].distance_to(at) > far)


static func _clear(solid: Array, at: Vector3) -> bool:
	for box: Array in solid:
		var inside: Vector3 = (box[2] as Basis).inverse() * (at + Vector3.UP * 0.4 - box[0])
		var reach: Vector3 = (box[1] as Vector3) / 2.0 + Vector3.ONE * 1.3
		if absf(inside.x) < reach.x and absf(inside.y) < reach.y and absf(inside.z) < reach.z:
			return false
	return true


## Whether nothing of the ruin as it is drawn comes this close: what is drawn is also solid.
static func _off_walls(kind: String, at: Vector3) -> bool:
	if not _drawn.has(kind):
		_drawn[kind] = (Ruins.look(kind).mesh as Mesh).get_faces()
	var faces: PackedVector3Array = _drawn[kind]
	var near := AABB(at, Vector3.ZERO).grow(0.6)
	for i in range(0, faces.size(), 3):
		if near.intersects(AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])):
			return false
	return true
