class_name SorterView
extends RefCounted
## The goblin at a sorting table, and the goods it throws. The rules let things through one at a time
## and say which side each went to. This shows somebody doing it: each thing is picked out of the tray,
## swung over and let go above a slide, and runs down the trough to where it was sent.

const World := preload("res://world.gd")
const Table := preload("res://art/sorting_table.gd")
const STAND := 0.64  # Metres from the middle of the table.
const PICK := 0.14  # Seconds to take hold of a thing, to swing it over, and for it to fall.
const SWING := 0.26
const FALL := 0.14
const SLIDE := 2.6  # Metres a second down the trough.
const MOST := 8  # Things in the air and on the troughs at once.

var _tables: Dictionary = {}  # Part id -> Table


class Station:
	extends RefCounted
	var made := -1  # How many things had come when it was last drawn, and what lay in the tray.
	var lay: Array = []
	var thrown: Array = []  # Of [cargo, side, seconds since].
	var look := 0.0  # Seconds until it looks again which side is free.
	var behind := -1.0  # The side of the table the goblin stands at.


## Moves the goblin on, and gives every good to draw, as [cargo, where it is in the table's own space].
## `troughs` has the far end of the trough on the left and on the right, or null.
func step(body: Node3D, world: World, id: int, troughs: Array, delta: float) -> Array:
	var station: Station = _tables.get(id)
	if station == null:
		station = Station.new()
		_tables[id] = station
	var spec := world.part(id)
	var state := world.state(id)
	var made := int(state.made)
	for each: Array in station.thrown:
		each[2] += delta
	var loads := world.loads(id)
	# What came in and does not lie there now has gone out. The first to come goes first.
	if station.made >= 0 and station.lay.size() + made - station.made > loads.size():
		var side := _side(world, id, spec.to if int(state.goal) == 0 else spec.alt)
		station.thrown.append([int(station.lay[0] if not station.lay.is_empty() else state.cargo), side, 0.0])
		if station.thrown.size() > MOST:
			station.thrown.pop_front()
	station.made = made
	station.lay = Array(loads)
	station.look -= delta
	if station.look <= 0.0:
		station.look = 1.0
		station.behind = _place(world, id, station.behind)

	var out: Array = []
	for i in mini(loads.size(), 3):
		out.append([loads[i], Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * 0.8), Table.TRAY + Vector3((i - 1) * 0.11, 0.06, (i % 2) * 0.12 - 0.05))])
	var left: Array = []
	for each: Array in station.thrown:
		var end: Variant = troughs[0 if each[1] < 0.0 else 1]
		var at: Variant = path(each[1], each[2], end)
		if at != null:
			left.append(each)
			out.append([each[0], Transform3D(Basis(Vector3.BACK, -each[1] * minf(each[2], 0.6) * 4.0).scaled(Vector3.ONE * 0.8), at)])
	station.thrown = left

	var hand: Goblin = body.get_node_or_null("Hand0")
	if hand != null and hand.visible:
		var stand := Vector3(0, -World.KINDS.flap_gate.size.y / 2.0, station.behind * STAND)
		if hand.get_meta("stand", Vector3.ZERO) != stand:
			hand.set_meta("stand", stand)
			hand.go(stand, PI if station.behind < 0.0 else 0.0)
			var boards := body.get_node_or_null("Stand0") as Node3D
			if boards != null:
				boards.transform = Transform3D(Basis(Vector3.UP, PI if station.behind < 0.0 else 0.0), stand)
		var busy: Array = [] if left.is_empty() else left[-1]
		if not busy.is_empty() and busy[2] < PICK + SWING + FALL * 2.0:
			hand.job = "sort"
			hand.set_meta("sorts", [path(busy[1], minf(busy[2], PICK + SWING), null) - stand, busy[2] < PICK + SWING])
		elif not loads.is_empty():
			hand.job = "wait"
	return out


## Where a thing is that was picked up `time` seconds ago, or null once it has gone.
static func path(side: float, time: float, end: Variant) -> Variant:
	var tray: Vector3 = Table.TRAY + Vector3.UP * 0.07
	var over := Vector3(side * 0.3, 0.42, 0)
	var mouth := Vector3(side * Table.MOUTH.x, Table.MOUTH.y + 0.07, 0)
	if time < PICK:
		return tray
	if time < PICK + SWING:
		var f := smoothstep(0.0, 1.0, (time - PICK) / SWING)
		return tray.lerp(over, f) + Vector3.UP * sin(f * PI) * 0.1
	time -= PICK + SWING
	if time < FALL:
		var f := time / FALL
		return Vector3(lerpf(over.x, mouth.x, f), lerpf(over.y, mouth.y, f * f), 0)
	if end == null:
		return null
	var gone := (time - FALL) * SLIDE
	var long := mouth.distance_to(end)
	return mouth.lerp(end, gone / long) if gone < long else null


## Which side of its table the goblin stands at: -1 or 1, along z.
func behind(id: int) -> float:
	return _tables[id].behind if _tables.has(id) else -1.0


func forget(id: int) -> void:
	_tables.erase(id)


static func _side(world: World, id: int, to: int) -> float:
	if to == 0 or world.part(to).is_empty():
		return 1.0
	return 1.0 if (world.pose(id).affine_inverse() * world.pose(to).origin).x >= 0.0 else -1.0


## The goblin keeps to the side of the table that nothing comes in over.
static func _place(world: World, id: int, before: float) -> float:
	var pose := world.pose(id)
	for source: int in world.ids():
		var spec := world.part(source)
		if spec.to == id or spec.alt == id:
			var z := (pose.affine_inverse() * world.pose(source).origin).z
			if absf(z) > 0.3:
				return -signf(z)
	return before
