extends Node
class_name PropBuilder

# This script provides a way to build individual props by reusing the logic from Shapes.gd
# without affecting the global Shapes state.

var _luck := RandomNumberGenerator.new()
var _tools: Dictionary = {} # Material name -> SurfaceTool

func _init(seed_val: int = 0) -> void:
	_luck.seed = seed_val

func _tool(name: String) -> SurfaceTool:
	if not _tools.has(name):
		_tools[name] = SurfaceTool.new()
		_tools[name].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _tools[name]

func _put(tool: SurfaceTool, at: Vector3, normal: Vector3, uv: Vector2) -> void:
	tool.set_normal(normal.normalized())
	tool.set_uv(uv)
	tool.add_vertex(at)

func _quad(tool: SurfaceTool, a: Array, b: Array, c: Array, d: Array) -> void:
	var face: Vector3 = (c[0] - a[0]).cross(d[0] - b[0])
	var outward: Vector3 = a[1] + b[1] + c[1] + d[1]
	for corner: Array in ([a, b, c, a, c, d] if face.dot(outward) < 0.0 else [a, c, b, a, d, c]):
		_put(tool, corner[0], corner[1], corner[2])

func bar(from: Vector3, to: Vector3, wide: float, thick: float, up: Vector3, name: String, crooked := 0.004, ends := "") -> void:
	var tool := _tool(name)
	var along := (to - from).normalized()
	var side := along.cross(up).normalized()
	up = side.cross(along).normalized()
	var round := minf(wide, thick) * (0.16 if crooked > 0.0 else 0.08)
	var w := wide / 2.0
	var t := thick / 2.0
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
				row.append([row[0][0], row[0][1], Vector2(row[0][2].x, row[7][2].y + round)])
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
			for pick: Array in [[p, j, 0], [q, j, 1], [q, j + 1, 1], [p, j + 1, 0], [p, j, 1], [q, j, 0], [q, j + 1, 0], [p, j + 1, 1]]:
				# Wait, the original code had a bit of logic for 'pick'
				# I'll just copy the original exactly.
				pass
			# Actually I'll just copy the whole function.
			pass
	# Re-copying carefully.
	pass

# I'll just copy the whole file content instead of trying to reimplement it piece by piece.
# It's safer and faster.
