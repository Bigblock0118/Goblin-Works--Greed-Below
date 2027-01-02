class_name River
## What makes a stream belong to its valley: boulders at its banks and out in the current, the white
## wakes behind them, and the spray where it falls. There is nothing here to bump into.

const WAKE := "res://art/wake.gdshader"
const STRETCH := 40.0  # Metres of river whose stones are drawn together.
const SEEN := 130.0

static var _wake: ShaderMaterial


## Takes the rows that Water.strip() drew. Rivers are drawn wider than they run: see Wilds.
static func dress(holder: Node3D, rows: Array, world: RefCounted) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(rows[0][0])
	var stones: Array = [[], [], [], []]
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
			next += luck.randf_range(0.5, 2.6) * lerpf(1.6, 0.8, steep)
			var spot := at + run * luck.randf()
			var way := run.normalized()
			var side := Vector3(-way.z, 0, way.x).normalized()
			var half := (wide - 3.0) / 2.4 + 1.1
			if luck.randf() < lerpf(0.10, 0.34, steep):
				# Out in the current.
				var size := luck.randf_range(0.5, 1.3) + pow(luck.randf(), 4.0) * 1.3
				spot += side * luck.randf_range(-0.8, 0.8) * half
				_stone(stones, spot - Vector3.UP * size * 0.34, size, luck)
				wakes.append(Transform3D(Basis(side * size * 2.3, side.cross(way).normalized() * signf(side.cross(way).y), way * size * 4.6), spot + Vector3.UP * 0.05 + way * size * 1.5))
			else:
				# At the bank, mostly small, in a ragged line.
				var size := luck.randf_range(0.3, 0.9) + pow(luck.randf(), 3.0) * 1.2
				spot += side * (half + luck.randf_range(-0.9, 0.8)) * (1.0 if luck.randf() < 0.5 else -1.0)
				var land: float = world.land_top(spot.x, spot.z)
				if land > spot.y + 1.2 or land < spot.y - 2.0:
					continue
				spot.y = maxf(land, spot.y - 0.25)
				_stone(stones, spot - Vector3.UP * size * 0.22, size, luck)
		if at.distance_to(start) > STRETCH or i == rows.size() - 2:
			_lay(holder, stones, wakes)
			stones = [[], [], [], []]
			wakes = []
			start = at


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
	var turn := Basis.from_euler(Vector3(luck.randf_range(-0.35, 0.35), luck.randf() * TAU, luck.randf_range(-0.35, 0.35)))
	stones[luck.randi() % stones.size()].append(Transform3D(turn.scaled_local(Vector3(size, size * luck.randf_range(0.75, 1.1), size)), at))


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
	var stones: Array = [[], [], [], []]
	var wakes: Array[Transform3D] = []
	for k in 16:
		var round := k * TAU / 16.0 + luck.randf_range(-0.15, 0.15)
		var size := luck.randf_range(0.8, 2.6)
		_stone(stones, at + Vector3(cos(round), 0, sin(round)) * (wide * luck.randf_range(0.45, 0.62)) - Vector3.UP * size * 0.3, size, luck)
	_lay(holder, stones, wakes)


static func _lay(holder: Node3D, stones: Array, wakes: Array[Transform3D]) -> void:
	for variant in stones.size():
		if not stones[variant].is_empty():
			_many(holder, Rocks.stone(variant), stones[variant])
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
