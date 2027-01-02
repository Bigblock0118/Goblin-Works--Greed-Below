class_name ValleyWater
extends RefCounted
## The water that lies and runs in the open valley: the marsh, the creek and the river in the
## gorge. It is only to look at. Where a waterwheel turns is up to the rules.

const Geo := preload("res://geo.gd")
## One step of a stream on a slope: how far along, how far down, and how white.
const STAIR := [Vector3(0.0, 0.0, 0.46), Vector3(0.14, 0.05, 0.34), Vector3(0.36, 0.12, 0.16), Vector3(0.58, 0.20, 0.14), Vector3(0.74, 0.45, 0.40), Vector3(0.88, 0.82, 0.56)]
const STEP_BEND := 2.0  # Metres that a step wanders up and down the stream from bank to bank.
const POOL := 0.55  # How far below its banks the pool under a fall lies.
const CELL := 2.0
## More cells than the marsh could ever need, in case its banks ever leak.
const MOST_CELLS := 6000


static func build(holder: Node3D, world: RefCounted) -> void:
	for stream: Dictionary in Geo.streams():
		var name_of: String = stream.get("name", "")
		var line := rows(stream.points, stream.width, world)
		holder.add_child(Water.node(Water.strip(line, maxi(4, roundi(stream.width / 1.6))), Water.of(name_of)))
		Water.wet_banks(holder, line)
		WaterMap.put_stream("valley %d" % holder.get_child_count(), line)
		River.dress(holder, line, world)
	holder.add_child(Water.node(_pond(world, Geo.MARSH_WATER), Water.still()))


## Running water along some points, as rows for Water.strip(). On a slope it runs down in small
## steps, smooth and then white. With a world, it pours over the real edge of a cliff and down its
## face.
static func rows(points: Array, width: float, world: RefCounted = null) -> Array:
	var out: Array = []
	var sunk := 0.0  # Below a fall the pool lies a little lower, inside its banks.
	var i := 0
	while i < points.size() - 1:
		var from: Vector3 = points[i] - Vector3.UP * sunk
		var run: Vector3 = points[i + 1] - points[i]
		var steep := absf(run.y) / maxf(run.length(), 0.01)
		if steep > 0.7:
			_pour(out, from, points[i + 1] - Vector3.UP * POOL, width, world)
			sunk = POOL
		elif steep < 0.05:
			var steps := maxi(1, roundi(run.length() / 4.0))
			for step in steps:
				out.append([from + run * step / steps, width, clampf(steep * 2.2 + 0.12, 0.0, 0.5)])
		else:
			var stairs := maxi(1, roundi(run.length() / clampf(0.75 / steep, 2.8, 11.0)))
			var strong := smoothstep(0.04, 0.2, steep)
			# No two steps are alike: long and short, sudden and hardly there.
			var luck := RandomNumberGenerator.new()
			luck.seed = hash(points[i])
			var ends: Array[float] = [0.0]
			for stair in stairs:
				ends.append(ends[-1] + luck.randf_range(0.45, 1.55))
			for stair in stairs:
				var a := ends[stair] / ends[-1]
				var b := ends[stair + 1] / ends[-1]
				var sudden := luck.randf_range(0.45, 1.0)
				for part: Vector3 in STAIR:
					var at := from + Vector3(run.x, 0, run.z) * lerpf(a, b, part.x)
					at.y += run.y * lerpf(a, b, lerpf(part.x, part.y, sudden))
					out.append([at, width, lerpf(0.14, lerpf(0.30, part.z, sudden), strong), STEP_BEND * strong])
		i += 1
	var last: Vector3 = points[-1] - Vector3.UP * sunk
	if sunk > 0.0 and out[-1][0].y < last.y:
		last.y = out[-1][0].y
	out.append([last, width, out[-1][2] if sunk == 0.0 else 0.2])
	if sunk > 0.0:
		# Run in under the bank, so that the land draws the end as well.
		var way: Vector3 = (last - out[-2][0]) * Vector3(1, 0, 1)
		out.append([last + way.normalized() * width * 0.6, width * 0.7, 0.14])
	return out


## Over the edge and down. `out` ends with the water that runs up to it.
static func _pour(out: Array, from: Vector3, to: Vector3, width: float, world: RefCounted) -> void:
	var lip := from
	if world != null:
		# The strip may already hang in the air: go back to where there is land under it.
		while out.size() > 1 and world.land_top(lip.x, lip.z) < lip.y - 2.5:
			lip = out.pop_back()[0]
	var flat := (to - lip) * Vector3(1, 0, 1)
	var way := flat.normalized()
	out.append([lip, width * 0.8, 0.35])
	var far := 0.0
	var bump := 0.0  # White where it has just struck the rock.
	var y := lip.y
	var tall := maxf(lip.y - to.y, 0.1)
	while y > to.y + 0.6:
		var gone := lip.y - y
		y -= 0.45 if gone < 2.0 else 1.5
		var leap := 0.9 * sqrt(lip.y - y)  # It leaves the edge at about two metres a second.
		far = maxf(far, minf(leap, flat.length()))
		bump = maxf(bump - 0.25, 0.0)
		if world != null:
			while far < flat.length() and world.land_top(lip.x + way.x * far, lip.z + way.z * far) > y - 0.5:
				far += 0.35
				bump = 1.0
		var part := clampf((lip.y - y) / tall, 0.0, 1.0)
		var wide := width * (0.62 + 0.20 * part + 0.08 * bump + 0.05 * sin(y * 0.9))
		out.append([Vector3(lip.x + way.x * far, maxf(y, to.y), lip.z + way.z * far), wide, lerpf(0.66, 1.0, minf((lip.y - y) / 2.5, 1.0))])
	# It churns where it lands, and quietens on its way out.
	var foot: Vector3 = out[-1][0]
	foot.y = to.y
	if world != null:
		var bank := Vector3(-way.z, 0, way.x) * width * 0.45
		var gap: float = minf(world.land_distance(foot + bank), world.land_distance(foot - bank))
		if gap > 0.0:
			# No banks hold it, as on a cave's floor: a thin puddle that the bumps in the floor break up.
			foot.y -= gap - 0.02
			to.y = foot.y
	out.append([foot + way * 0.5, width * 0.72, 0.64])
	out.append([foot + way * 2.5, width * 0.95, 0.60])
	var rest := (to - foot).dot(way)
	var at := 5.5
	while at < rest:
		out.append([foot + way * at, width, lerpf(0.5, 0.2, minf(at / 16.0, 1.0))])
		at += 3.5


## The cells that still water reaches from a place, over land as it was before anyone dug.
static func pond_cells(world: RefCounted, seed: Vector3) -> Dictionary:
	var wet: Dictionary = {}
	var next: Array[Vector2i] = [Vector2i(roundi(seed.x / CELL), roundi(seed.z / CELL))]
	while not next.is_empty() and wet.size() < MOST_CELLS:
		var cell: Vector2i = next.pop_back()
		if wet.has(cell) or world.land_distance(Vector3(cell.x * CELL, seed.y, cell.y * CELL)) < 0.0:
			continue
		wet[cell] = true
		for off: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			next.append(cell + off)
	return wet


static func _pond(world: RefCounted, seed: Vector3) -> Mesh:
	var wet := pond_cells(world, seed)
	WaterMap.put_cells("marsh", wet.keys(), CELL, seed.y)
	# One more cell all round, so that the water runs in under its banks.
	var tiles: Dictionary = {}
	for cell: Vector2i in wet:
		for dx in range(-1, 1):
			for dz in range(-1, 1):
				tiles[cell + Vector2i(dx, dz)] = true
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tile: Vector2i in tiles:
		for off: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
			var at := Vector2(tile + off) * CELL
			tool.set_color(Color.BLACK)
			tool.set_uv(at)
			tool.set_uv2(Vector2(0.5, 100.0))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(at.x, seed.y, at.y))
	tool.index()
	tool.generate_tangents()
	return tool.commit()
