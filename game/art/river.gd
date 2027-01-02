class_name River
## What makes a stream belong to its valley: boulders at its banks and out in the current, the white
## wakes behind them, and the spray where it falls. There is nothing here to bump into.

const Geo := preload("res://geo.gd")
const WAKE := "res://art/wake.gdshader"
const STRETCH := 40.0  # Metres of river whose stones are drawn together.
const SEEN := 130.0
const KINDS := 7  # Four loose stones, then three boulders.

static var _wake: ShaderMaterial
static var _stone_look: ShaderMaterial


## Takes the rows that Water.strip() drew. Rivers are drawn wider than they run: see Wilds.
static func dress(holder: Node3D, rows: Array, world: RefCounted) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(rows[0][0])
	var stones: Array = _none()
	var wakes: Array[Transform3D] = []
	var gone := 0.0
	var next := 0.0
	var start: Vector3 = rows[0][0]
	for i in rows.size() - 1:
		var at: Vector3 = rows[i][0]
		var run: Vector3 = rows[i + 1][0] - at
		var wide: float = rows[i][1]
		var white: float = rows[i][2]
		gone += run.length()
		if absf(run.y) > run.length() * 0.7:
			if i > 0 and rows[i - 1][2] < 0.6:
				_frame(stones, at, run, wide, luck)
			continue
		if white == 0.64:
			_spray(holder, at, rows, i)
		while next < gone:
			var steep := clampf(absf(run.y) / maxf(run.length(), 0.01) * 4.0, 0.0, 1.0)
			next += luck.randf_range(0.5, 2.6) * lerpf(1.5, 0.55, steep)
			var spot := at + run * luck.randf()
			var way := run.normalized()
			var side := Vector3(-way.z, 0, way.x).normalized()
			var half := (wide - 3.0) / 2.4 + 1.1
			if luck.randf() < lerpf(0.12, 0.45, steep):
				# Out in the current.
				var size := luck.randf_range(0.5, 1.3) + pow(luck.randf(), 2.5) * 1.9
				spot += side * luck.randf_range(-0.8, 0.8) * half
				_stone(stones, spot - Vector3.UP * size * 0.34, size, luck)
				wakes.append(Transform3D(Basis(side * size * 2.3, side.cross(way).normalized() * signf(side.cross(way).y), way * size * 4.6), spot + Vector3.UP * 0.05 + way * size * 1.5))
			else:
				# At the bank, mostly small, in a ragged line.
				var size := luck.randf_range(0.3, 0.9) + pow(luck.randf(), 3.0) * 1.9
				spot += side * (half + luck.randf_range(-0.9, 0.8)) * (1.0 if luck.randf() < 0.5 else -1.0)
				var land: float = world.land_top(spot.x, spot.z)
				if land > spot.y + 1.2 or land < spot.y - 2.0:
					continue
				spot.y = maxf(land, spot.y - 0.25)
				_stone(stones, spot - Vector3.UP * size * 0.22, size, luck)
		if at.distance_to(start) > STRETCH or i == rows.size() - 2:
			_lay(holder, stones, wakes)
			stones = _none()
			wakes = []
			start = at


## Far land has too few points to show a narrow bed and would hide the water in it, so those points
## are pressed down below it.
static func open_beds(arrays: Array, step: float) -> void:
	var low: Dictionary = {}  # Vector2i -> as high as the land may be there
	for stream: Dictionary in Geo.streams():
		var reach: float = stream.width * 0.5 - 0.6
		for i in stream.points.size() - 1:
			var from: Vector3 = stream.points[i]
			var run: Vector3 = stream.points[i + 1] - from
			if absf(run.y) > run.length() * 0.7:
				continue
			var parts := ceili(run.length() / step * 2.0)
			for part in parts + 1:
				var at := from + run * part / parts
				for x in range(ceili((at.x - reach) / step), floori((at.x + reach) / step) + 1):
					for z in range(ceili((at.z - reach) / step), floori((at.z + reach) / step) + 1):
						var cell := Vector2i(x, z)
						low[cell] = minf(low.get(cell, INF), at.y - 0.6)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var cell := Vector2i(roundi(points[i].x / step), roundi(points[i].z / step))
		if low.has(cell):
			points[i].y = minf(points[i].y, low[cell])
	arrays[Mesh.ARRAY_VERTEX] = points


## Broken rock on both sides of the edge that the water goes over.
static func _frame(stones: Array, at: Vector3, run: Vector3, wide: float, luck: RandomNumberGenerator) -> void:
	var way := (run * Vector3(1, 0, 1)).normalized()
	var side := Vector3(-way.z, 0, way.x)
	for hand: float in [-1.0, 1.0]:
		for i in 4:
			var size := luck.randf_range(1.2, 2.6)
			_stone(stones, at + side * hand * (wide * 0.30 + i * 0.9) - way * luck.randf_range(0.0, 2.5) - Vector3.UP * (size * 0.35 + 0.2), size, luck)
	_stone(stones, at + side * wide * 0.08 - way * 0.6 - Vector3.UP * 0.7, 1.6, luck)


static func _stone(stones: Array, at: Vector3, size: float, luck: RandomNumberGenerator) -> void:
	var on_way := size >= Solid.SMALL and Solid.on_a_way(at, size / 2.0)
	var turn := Basis.from_euler(Vector3(luck.randf_range(-0.35, 0.35), luck.randf() * TAU, luck.randf_range(-0.35, 0.35)))
	var kind := luck.randi() % Rocks.STONES
	if size > 1.25:
		kind = Rocks.STONES + (0 if size > 2.2 else (1 if size > 1.7 else 2))
		size /= float(Rocks.WIDE[kind - 1])
	var place := Transform3D(turn.scaled_local(Vector3(size, size * luck.randf_range(0.8, 1.15), size)), at)
	if not on_way:  # Left out only now, so that every other stone stays where it was.
		stones[kind].append(place)


static func _none() -> Array:
	var out: Array = []
	for kind in KINDS:
		out.append([])
	return out


## Where a fall lands: fallen boulders round the pool, spray that leaps, and mist that hangs.
static func _spray(holder: Node3D, at: Vector3, rows: Array, i: int) -> void:
	var top := at.y
	for k in range(i, -1, -1):
		if rows[k][2] < 0.6:
			break
		top = rows[k][0].y
	var tall := top - at.y
	var wide: float = rows[i][1]
	for high: Array in [[0.5, 0.30, 10], [minf(tall * 0.12, 5.0), 0.5, 8]]:
		var mist := SiteFx.mist(at + Vector3.UP * high[0], high[2])
		mist.emission_sphere_radius = wide * high[1]
		mist.scale_amount_min = 1.6 + tall * 0.04
		mist.scale_amount_max = 3.0 + tall * 0.08
		mist.lifetime = 4.5
		mist.visibility_range_end = 170.0
		holder.add_child(mist)
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(at)
	var stones: Array = _none()
	var wakes: Array[Transform3D] = []
	# Round the back and the sides of the pool. The way out stays open.
	var way: Vector3 = ((rows[i + 1][0] - at) * Vector3(1, 0, 1)).normalized()
	var side := Vector3(-way.z, 0, way.x)
	for k in 14:
		var turn := lerpf(-2.5, 2.5, k / 13.0) + luck.randf_range(-0.12, 0.12)
		var size := luck.randf_range(0.8, 2.2) if absf(turn) > 1.0 else luck.randf_range(0.8, 2.7)
		_stone(stones, at + way * 1.5 + (side * sin(turn) - way * cos(turn) * 0.8) * wide * luck.randf_range(0.52, 0.72) - Vector3.UP * size * 0.3, size, luck)
	_lay(holder, stones, wakes)


static func _lay(holder: Node3D, stones: Array, wakes: Array[Transform3D]) -> void:
	if _stone_look == null:
		# Washed clean: no earth on their feet.
		_stone_look = Rocks.material().duplicate()
		_stone_look.set_shader_parameter("soil", 0.2)
	var hard: StaticBody3D = null
	for kind in KINDS:
		if not stones[kind].is_empty():
			var drawn := Rocks.stone(kind) if kind < Rocks.STONES else Rocks.mesh(kind - 1)
			_many(holder, drawn, stones[kind]).material_override = _stone_look
			if hard == null:
				hard = Solid.body(holder)
			for place: Transform3D in stones[kind]:
				Solid.stone(hard, drawn, place)
	if not wakes.is_empty():
		var card := PlaneMesh.new()
		card.size = Vector2.ONE
		var foam := _many(holder, card, wakes)
		foam.material_override = wake()
		foam.layers = Water.LAYER
		foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		foam.visibility_range_end = 70.0


static func _many(holder: Node3D, mesh: Mesh, spots: Array) -> MultiMeshInstance3D:
	var middle: Vector3 = spots[0].origin
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, Transform3D(spots[i].basis, spots[i].origin - middle))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.position = middle
	node.visibility_range_end = SEEN
	node.visibility_range_end_margin = 10.0
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	holder.add_child(node)
	return node


static func wake() -> ShaderMaterial:
	if _wake == null:
		_wake = ShaderMaterial.new()
		_wake.shader = load(WAKE)
		_wake.render_priority = 1
		_wake.set_shader_parameter("waves", load("res://art/textures/water.png"))
	return _wake
