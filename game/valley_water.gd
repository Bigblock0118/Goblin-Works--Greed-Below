class_name ValleyWater
extends RefCounted
## The water that lies and runs in the open valley: the marsh, the creek and the river in the
## gorge. It is only to look at. Where a waterwheel turns is up to the rules.

const Geo := preload("res://geo.gd")
const CELL := 2.0
## More cells than the marsh could ever need, in case its banks ever leak.
const MOST_CELLS := 6000


static func build(holder: Node3D, world: RefCounted) -> void:
	for stream: Dictionary in Geo.streams():
		var line := rows(stream.points, stream.width)
		holder.add_child(Water.node(Water.strip(line, maxi(4, roundi(stream.width / 2.0))), Water.brown() if stream.get("dark", false) else Water.look()))
		Water.wet_banks(holder, line)
	holder.add_child(Water.node(_pond(world, Geo.MARSH_WATER), Water.still()))


## Running water along some points, as rows for Water.strip(). It foams where it is steep, and where
## it drops over an edge it shoots out, falls and frays.
static func rows(points: Array, width: float) -> Array:
	var out: Array = []
	for i in points.size() - 1:
		var run: Vector3 = points[i + 1] - points[i]
		var steep := absf(run.y) / maxf(run.length(), 0.01)
		var falls := steep > 0.7
		var steps := maxi(1, roundi(run.length() / (1.6 if falls else 4.0)))
		for step in steps:
			var f := float(step) / steps
			if falls:
				var wide := width * (0.42 + 0.16 * f + 0.05 * sin(step * 1.7))
				out.append([points[i] + Vector3(run.x * f, run.y * f * f, run.z * f), wide, lerpf(0.72, 1.0, minf(f * 4.0, 1.0))])
			else:
				out.append([points[i] + run * f, width, clampf(steep * 2.2 + 0.12, 0.0, 0.5)])
	out.append([points[-1], width, out[-1][2]])
	return out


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
