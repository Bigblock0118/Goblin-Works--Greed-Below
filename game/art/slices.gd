class_name Slices
## Cuts a big surface made on a grid into pieces, so that those out of view are not drawn. The pieces
## keep the same points, so they meet without a seam and look exactly like the whole.


## `arrays` holds points row by row, `across` of them in a row, and six corners for each square in the
## same order. Gives pieces of `size` squares each way, made of the same triangles.
static func grid(arrays: Array, across: int, size: Vector2i, material: Material = null) -> Array[ArrayMesh]:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var rows := points.size() / across
	var out: Array[ArrayMesh] = []
	var shapes: Dictionary = {}  # Vector2i -> the corners of a piece of that size
	for z in range(0, rows - 1, size.y):
		for x in range(0, across - 1, size.x):
			var piece := Vector2i(mini(size.x, across - 1 - x), mini(size.y, rows - 1 - z))
			if not shapes.has(piece):
				shapes[piece] = _corners(corners.slice(0, 6), across, piece)
			var part: Array = []
			part.resize(Mesh.ARRAY_MAX)
			for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
				if arrays[kind] == null:
					continue
				var mine: Variant = arrays[kind].slice(0, 0)
				for row in piece.y + 1:
					var from := (z + row) * across + x
					mine.append_array(arrays[kind].slice(from, from + piece.x + 1))
				part[kind] = mine
			part[Mesh.ARRAY_INDEX] = shapes[piece]
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
			mesh.surface_set_material(0, material)
			out.append(mesh)
	return out


static func _corners(square: PackedInt32Array, across: int, piece: Vector2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	for z in piece.y:
		for x in piece.x:
			for corner in square:
				out.append((z + corner / across) * (piece.x + 1) + x + corner % across)
	return out


## One MultiMesh for each square of `side` metres that has something in it.
static func scatter(mesh: Mesh, places: Array[Transform3D], side: float) -> Array[MultiMesh]:
	var squares: Dictionary = {}  # Vector3i -> Array[Transform3D]
	for place in places:
		var key := Vector3i((place.origin / side).floor())
		if not squares.has(key):
			squares[key] = [] as Array[Transform3D]
		squares[key].append(place)
	var out: Array[MultiMesh] = []
	for key: Vector3i in squares:
		var here: Array[Transform3D] = squares[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = here.size()
		for i in here.size():
			many.set_instance_transform(i, here[i])
		out.append(many)
	return out
