class_name Shapes
## A small kit for modelling parts from real pieces: hewn timbers, turned metal and rough stones.
## Every piece is a little crooked, always the same way for the same part.

var _tools: Dictionary = {}  # Material name -> SurfaceTool
var _luck := RandomNumberGenerator.new()


func _init(luck := 1) -> void:
	_luck.seed = luck


func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for name: String in _tools:
		var tool: SurfaceTool = _tools[name]
		tool.generate_tangents()
		tool.index()  # Corners that are exactly alike are worked out once, not once for each triangle.
		tool.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Art.material(name))
	if mesh.get_surface_count() > 0:  # Worn puts its own in afterwards.
		mesh.shadow_mesh = shadow_of(mesh)
	return mesh


## The same triangles with nothing but their places, which is all a shadow needs. The sun draws every
## part up to four times for its shadows, so this is most of what the graphics card does with a part.
## Solid materials use it by themselves, and cut-out ones such as leaves keep the full mesh.
static func shadow_of(mesh: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var full := mesh.surface_get_arrays(i)
		var bare := []
		bare.resize(Mesh.ARRAY_MAX)
		bare[Mesh.ARRAY_VERTEX] = full[Mesh.ARRAY_VERTEX]
		bare[Mesh.ARRAY_INDEX] = full[Mesh.ARRAY_INDEX]
		var tool := SurfaceTool.new()
		tool.create_from_arrays(bare)
		tool.deindex()
		tool.index()
		tool.commit(out)
	return out


## The same mesh with simpler shapes to draw far away, as art/bake_models.gd gives the baked ones. The
## engine picks one when nobody could tell them apart, to a pixel. For shapes that are made during play.
static func simpler(mesh: ArrayMesh) -> ArrayMesh:
	var made := ImporterMesh.new()
	for i in mesh.get_surface_count():
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
	made.generate_lods(25.0, 60.0, [])
	var out := ArrayMesh.new()
	var bare := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var lods := {}
		for k in made.get_surface_lod_count(i):
			lods[made.get_surface_lod_size(i, k)] = made.get_surface_lod_indices(i, k)
		var custom: int = mesh.surface_get_format(i) & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, custom)
		out.surface_set_material(i, mesh.surface_get_material(i))
		# The engine picks one shape for both, so the shadow's copy needs the same ones.
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var shadow := mesh.shadow_mesh.surface_get_arrays(i)
		var shadow_corners: PackedInt32Array = shadow[Mesh.ARRAY_INDEX]
		var moved := PackedInt32Array()
		moved.resize(arrays[Mesh.ARRAY_VERTEX].size())
		for k in corners.size():
			moved[corners[k]] = shadow_corners[k]
		var shadow_lods := {}
		for far: float in lods:
			var few: PackedInt32Array = lods[far].duplicate()
			for k in few.size():
				few[k] = moved[few[k]]
			shadow_lods[far] = few
		bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shadow, [], shadow_lods)
	out.shadow_mesh = bare
	return out


func _tool(name: String) -> SurfaceTool:
	if not _tools.has(name):
		_tools[name] = SurfaceTool.new()
		_tools[name].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _tools[name]


func _put(tool: SurfaceTool, at: Vector3, normal: Vector3, uv: Vector2) -> void:
	tool.set_normal(normal.normalized())
	tool.set_uv(uv)
	tool.add_vertex(at)


## Two triangles between four [position, normal, uv] corners, facing along their normals.
func _quad(tool: SurfaceTool, a: Array, b: Array, c: Array, d: Array) -> void:
	var face: Vector3 = (c[0] - a[0]).cross(d[0] - b[0])
	var outward: Vector3 = a[1] + b[1] + c[1] + d[1]
	for corner: Array in ([a, b, c, a, c, d] if face.dot(outward) < 0.0 else [a, c, b, a, d, c]):
		_put(tool, corner[0], corner[1], corner[2])


## A timber or metal bar from one point to another. `up` is the way its `thick` side faces.
## `crooked` is how far its edges wander, in metres.
func bar(from: Vector3, to: Vector3, wide: float, thick: float, up: Vector3, name: String, crooked := 0.004, ends := "") -> void:
	var tool := _tool(name)
	var along := (to - from).normalized()
	var side := along.cross(up).normalized()
	up = side.cross(along).normalized()
	var round := minf(wide, thick) * (0.16 if crooked > 0.0 else 0.08)
	var w := wide / 2.0
	var t := thick / 2.0
	# Two points on each long side, joined by worn corners.
	var ring: Array = [[-w, t - round, 3], [-w + round, t, 0], [w - round, t, 0], [w, t - round, 1], [w, -t + round, 1],
			[w - round, -t, 2], [-w + round, -t, 2], [-w, -t + round, 3]]
	var faces := [up, side, -up, -side]
	var length := from.distance_to(to)
	var count := clampi(ceili(length / 0.3), 1, 24) if crooked > 0.0 else 1
	var shift := Vector2(_luck.randf(), _luck.randf()) * 2.0
	var rows: Array = []
	for i in count + 1:
		var row: Array = []
		var round_way := 0.0
		for j in 9:
			var corner: Array = ring[j % 8]
			var wander := Vector2(_luck.randf_range(-1, 0), _luck.randf_range(-1, 0)) * crooked if j < 8 else Vector2.ZERO
			var x: float = corner[0] + wander.x * signf(corner[0])
			var y: float = corner[1] + wander.y * signf(corner[1])
			if j == 8:
				row.append([row[0][0], row[0][1], Vector2(row[0][2].x, row[7][2].y + thick - round * 2.0)])
				break
			if j > 0:
				round_way += Vector2(corner[0], corner[1]).distance_to(Vector2(ring[j - 1][0], ring[j - 1][1]))
			row.append([from + along * length * i / count + side * x + up * y, faces[corner[2]], shift + Vector2(length * i / count, round_way)])
		rows.append(row)
	for i in count:
		for j in 8:
			_quad(tool, rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1])
	var cap := _tool(ends if ends != "" else name)
	for last: int in [0, count]:
		var out := along if last > 0 else -along
		for j in range(1, 7):
			var fan: Array = []
			for k: int in [0, j, j + 1]:
				var at: Vector3 = rows[last][k][0]
				var flat := Vector2((at - from).dot(side), (at - from).dot(up))
				fan.append([at, out, flat / maxf(wide, thick) + Vector2(0.5, 0.5) if ends != "" else flat])
			var turn: Vector3 = (fan[1][0] - fan[0][0]).cross(fan[2][0] - fan[0][0])
			for k: int in ([0, 1, 2] if turn.dot(out) < 0.0 else [0, 2, 1]):
				_put(cap, fan[k][0], fan[k][1], fan[k][2])


## A turned shape: drums, pipes, rims, domes. `profile` lists (distance along, radius) from `from`.
## `arc` turns it only part of the way round.
func turned(from: Vector3, axis: Vector3, profile: Array[Vector2], name: String, sides := 24, crooked := 0.0, arc := TAU, start := 0.0) -> void:
	var tool := _tool(name)
	axis = axis.normalized()
	var x := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var z := axis.cross(x)
	var bumps: Array = []
	for j in sides + 1:
		bumps.append(_luck.randf_range(-crooked, crooked))
	if arc >= TAU:
		bumps[sides] = bumps[0]
	var travelled := 0.0
	for i in profile.size() - 1:
		var p := profile[i]
		var q := profile[i + 1]
		var slope := q - p
		if slope.length() < 0.0001:
			continue
		var ends: Array[Vector2] = [_lean(profile, i, i), _lean(profile, i, i + 1)]
		for j in sides:
			var corners: Array = []
			for pick: Array in [[p, j, 0], [q, j, 1], [q, j + 1, 1], [p, j + 1, 0]]:
				var angle: float = start + arc * pick[1] / sides
				var out := x * cos(angle) + z * sin(angle)
				var radius: float = maxf(0.0, pick[0].y + (bumps[pick[1]] if pick[0].y > 0.001 else 0.0))
				var lean: Vector2 = ends[pick[2]]
				corners.append([from + axis * pick[0].x + out * radius, axis * lean.x + out * lean.y,
						Vector2(arc * maxf(p.y, q.y) * pick[1] / sides, travelled + slope.length() * pick[2])])
			_quad(tool, corners[0], corners[1], corners[2], corners[3])
		travelled += slope.length()


## The way a turned shape faces at one of its points, rounded off where two slopes nearly agree.
func _lean(profile: Array[Vector2], segment: int, point: int) -> Vector2:
	var own := (profile[segment + 1] - profile[segment]).normalized()
	var other := segment - 1 if point == segment else segment + 1
	if other >= 0 and other < profile.size() - 1:
		var next := (profile[other + 1] - profile[other]).normalized()
		if own.dot(next) > 0.7:
			own = (own + next).normalized()
	return Vector2(-own.y, own.x)


func pipe(from: Vector3, to: Vector3, radius: float, name: String, sides := 14) -> void:
	var length := from.distance_to(to)
	turned(from, to - from, [Vector2(0, 0), Vector2(0, radius * 0.9), Vector2(radius * 0.1, radius), Vector2(length - radius * 0.1, radius),
			Vector2(length, radius * 0.9), Vector2(length, 0)], name, sides)


## A band around a turned shape, such as a barrel hoop.
func hoop(middle: Vector3, axis: Vector3, radius: float, wide: float, thick: float, name: String, sides := 24) -> void:
	turned(middle, axis, [Vector2(-wide / 2, radius - thick), Vector2(-wide / 2, radius), Vector2(wide / 2, radius), Vector2(wide / 2, radius - thick), Vector2(-wide / 2, radius - thick)], name, sides)


func rivet(at: Vector3, out: Vector3, name := "iron_bar", radius := 0.014) -> void:
	radius *= _luck.randf_range(0.8, 1.2)
	turned(at, out, [Vector2(0, radius), Vector2(radius * 0.5, radius * 0.8), Vector2(radius * 0.75, 0)], name, 7)


## A rough stone or lump that fills most of a box. `boxy` near 1 is squared off, near 0 is round.
func stone(at: Vector3, half: Vector3, name: String, boxy := 0.8, bumpy := 0.06, turn := Basis.IDENTITY, detail := 4) -> void:
	var tool := _tool(name)
	var noise := FastNoiseLite.new()
	noise.seed = _luck.randi() % 10000
	noise.frequency = 1.1
	var small := half[half.min_axis_index()]
	var power := 2.0 + boxy * 10.0
	for axis in 3:
		for sign: float in [-1.0, 1.0]:
			var grid: Array = []
			for i in detail + 1:
				for j in detail + 1:
					var d := Vector3.ZERO
					d[axis] = sign
					d[(axis + 1) % 3] = i * 2.0 / detail - 1.0
					d[(axis + 2) % 3] = j * 2.0 / detail - 1.0
					var long := pow(pow(absf(d.x), power) + pow(absf(d.y), power) + pow(absf(d.z), power), 1.0 / power)
					var p := d / long
					var normal := Vector3(pow(absf(p.x), power - 1.0) * signf(p.x), pow(absf(p.y), power - 1.0) * signf(p.y), pow(absf(p.z), power - 1.0) * signf(p.z)).normalized()
					var bump := noise.get_noise_3dv(p * 1.0)
					var tilt := Vector3(noise.get_noise_3dv(p + Vector3(0.2, 0, 0)) - bump, noise.get_noise_3dv(p + Vector3(0, 0.2, 0)) - bump, noise.get_noise_3dv(p + Vector3(0, 0, 0.2)) - bump)
					normal = (normal - tilt * bumpy * 14.0).normalized()
					var point := p * half * (1.0 - bumpy * 0.5) + p.normalized() * bump * bumpy * small * 2.0  # Straight out, or a rough stone folds into itself.
					var uv := Vector2(point.z, -point.y) if axis == 0 else (Vector2(point.x, point.z) if axis == 1 else Vector2(point.x, -point.y))
					grid.append([at + turn * point, turn * (normal / half).normalized(), uv + Vector2(at.x + at.z, at.y)])
			for i in detail:
				for j in detail:
					var k := i * (detail + 1) + j
					_quad(tool, grid[k], grid[k + 1], grid[k + detail + 2], grid[k + detail + 1])
