class_name ValleyWater
extends RefCounted
## The water that lies and runs in the open valley: the marsh, the creek and the river in the
## gorge. It is only to look at. Where a waterwheel turns is up to the rules.

const Geo := preload("res://geo.gd")
const CELL := 2.0
## More cells than the marsh could ever need, in case its banks ever leak.
const MOST_CELLS := 6000


static func build(holder: Node3D, world: RefCounted, flowing: ShaderMaterial) -> void:
	# Out in the wilds the water runs deep and brown under the trees.
	var dark: ShaderMaterial = flowing.duplicate()
	dark.set_shader_parameter("deep_color", Color(0.10, 0.13, 0.11))
	dark.set_shader_parameter("shallow_color", Color(0.19, 0.23, 0.19))
	for stream: Dictionary in Geo.streams():
		_add(holder, _ribbon(stream.points, stream.width), dark if stream.get("dark", false) else flowing)
	var still: ShaderMaterial = flowing.duplicate()
	still.set_shader_parameter("flow_speed", 0.03)
	still.set_shader_parameter("deep_color", Color(0.05, 0.11, 0.08))
	still.set_shader_parameter("shallow_color", Color(0.12, 0.19, 0.11))
	still.set_shader_parameter("foam_color", Color(0.20, 0.27, 0.15))
	_add(holder, _pond(world, Geo.MARSH_WATER), still)


static func _add(holder: Node3D, mesh: Mesh, material: Material) -> void:
	var water := MeshInstance3D.new()
	water.mesh = mesh
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(water)


## A strip of running water along some points. It foams where it is steep, and where it drops over
## an edge it shoots out, falls and frays.
static func _ribbon(points: Array, width: float) -> Mesh:
	var at: Array[Vector3] = []
	var foam: Array[float] = []
	var wide: Array[float] = []
	for i in points.size() - 1:
		var run: Vector3 = points[i + 1] - points[i]
		var steep := absf(run.y) / maxf(run.length(), 0.01)
		var falls := steep > 0.7
		var steps := maxi(1, roundi(run.length() / (1.6 if falls else 4.0)))
		for step in steps:
			var f := float(step) / steps
			at.append(points[i] + Vector3(run.x * f, run.y * (f * f if falls else f), run.z * f))
			foam.append(lerpf(0.72, 1.0, minf(f * 4.0, 1.0)) if falls else clampf(steep * 0.9 + 0.04, 0.0, 0.5))
			wide.append(width * (0.42 + 0.16 * f + 0.05 * sin(step * 1.7)) if falls else width)
	at.append(points[-1])
	foam.append(foam[-1])
	wide.append(width)
	var across := maxi(4, roundi(width / 4.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in at.size():
		var way := at[mini(i + 1, at.size() - 1)] - at[maxi(i - 1, 0)]
		var side := Vector3(-way.z, 0, way.x).normalized()
		if i > 0:
			along += at[i].distance_to(at[i - 1])
		for k in across + 1:
			var part := float(k) / across
			tool.set_color(Color(foam[i], 0, 0))
			tool.set_uv(Vector2(part, along * 0.22))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(at[i] + side * (part - 0.5) * wide[i])
	for i in at.size() - 1:
		for k in across:
			var a := i * (across + 1) + k
			var b := a + across + 1
			for corner: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(corner)
	return tool.commit()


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
			# Across stays clear of 0 and 1, where running water foams against its banks.
			tool.set_uv(Vector2(0.5 + 0.22 * [0, 1, 0, -1][posmod(tile.x + off.x, 4)], at.y * 0.11))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(at.x, seed.y, at.y))
	tool.index()
	return tool.commit()
