class_name WaterMap
extends RefCounted
## Where the water is, how high it stands and which way it runs, for whoever steps in it. The
## builders of streams and pools hand their shapes in here, so what is felt is what is drawn.

const CELL := 8.0
const MARGIN := 0.9  # Beds are cut a little wider than the water is drawn, and run in under the banks.
const FALLING := 0.6  # Water whiter than this falls. Nobody wades in it.

static var _sets: Dictionary = {}  # name -> pieces
static var _grid: Dictionary = {}  # Vector2i -> pieces that touch the cell
static var _stale := false


## A stream, as the rows of Water.strip(). The same name again takes the place of the old one.
static func put_stream(key: String, rows: Array) -> void:
	var pieces: Array[Dictionary] = []
	for i in rows.size() - 1:
		var a: Vector3 = rows[i][0]
		var b: Vector3 = rows[i + 1][0]
		pieces.append({"a": a, "b": b, "wa": float(rows[i][1]) * 0.5 + MARGIN, "wb": float(rows[i + 1][1]) * 0.5 + MARGIN,
			"white": maxf(rows[i][2], rows[i + 1][2])})
	_sets[key] = pieces
	_stale = true


## Still water in an oval bowl.
static func put_pool(key: String, middle: Vector3, wide: float, deep: float) -> void:
	_sets[key] = [{"a": middle, "b": middle, "wa": wide, "wb": deep, "white": 0.0, "pool": true}] as Array[Dictionary]
	_stale = true


## Still water over square cells of `size` metres, all at one height.
static func put_cells(key: String, cells: Array, size: float, top: float) -> void:
	var pieces: Array[Dictionary] = []
	for cell: Vector2i in cells:
		var at := Vector3(cell.x * size, top, cell.y * size)
		pieces.append({"a": at, "b": at, "wa": size * 0.75, "wb": size * 0.75, "white": 0.0, "pool": true})
	_sets[key] = pieces
	_stale = true


## The water at a place: "top" is how high it stands and "flow" which way it runs, at most 1 long.
## Empty on dry land. Whether the place is under the top is up to the caller.
static func at(spot: Vector3) -> Dictionary:
	_sort()
	var best: Dictionary = {}
	for piece: Dictionary in _grid.get(Vector2i(floori(spot.x / CELL), floori(spot.z / CELL)), []):
		if piece.white > FALLING:
			continue
		var top: float = piece.a.y
		var flow := Vector3.ZERO
		if piece.has("pool"):
			var off := Vector2((spot.x - piece.a.x) / piece.wa, (spot.z - piece.a.z) / piece.wb)
			if off.length_squared() > 1.0:
				continue
		else:
			var run := Vector2(piece.b.x - piece.a.x, piece.b.z - piece.a.z)
			var from := Vector2(spot.x - piece.a.x, spot.z - piece.a.z)
			var part := clampf(from.dot(run) / maxf(run.length_squared(), 0.0001), 0.0, 1.0)
			if (from - run * part).length() > lerpf(piece.wa, piece.wb, part):
				continue
			top = lerpf(piece.a.y, piece.b.y, part)
			flow = Vector3(run.x, 0, run.y).normalized() * clampf(0.4 + piece.white, 0.0, 1.0)
		# Where one stream runs over another, the one nearest to the feet counts.
		if best.is_empty() or absf(top - spot.y) < absf(best.top - spot.y):
			best = {"top": top, "flow": flow, "white": piece.white}
	return best


## The nearest water to an ear, and how loud it is: {"at", "white", "far"}, or empty if it is all further
## than `reach`, which can be no more than a cell.
static func near(ear: Vector3, reach := CELL) -> Dictionary:
	_sort()
	var best: Dictionary = {}
	var middle := Vector2i(floori(ear.x / CELL), floori(ear.z / CELL))
	for x in range(-1, 2):
		for z in range(-1, 2):
			for piece: Dictionary in _grid.get(middle + Vector2i(x, z), []):
				if piece.has("pool"):
					continue  # It makes no sound.
				var spot := Geometry3D.get_closest_point_to_segment(ear, piece.a, piece.b)
				var far := spot.distance_to(ear)
				if far <= reach and (best.is_empty() or far - piece.white * 4.0 < best.far - best.white * 4.0):
					best = {"at": spot, "white": piece.white, "far": far}
	return best


static func _sort() -> void:
	if not _stale:
		return
	_stale = false
	_grid.clear()
	for pieces: Array in _sets.values():
		for piece: Dictionary in pieces:
			var half := Vector3.ONE * maxf(piece.wa, piece.wb)
			var low: Vector3 = piece.a.min(piece.b) - half
			var high: Vector3 = piece.a.max(piece.b) + half
			for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
				for z in range(floori(low.z / CELL), floori(high.z / CELL) + 1):
					_grid.get_or_add(Vector2i(x, z), []).append(piece)
