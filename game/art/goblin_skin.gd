class_name GoblinSkin
## What goblin.gdshader needs to know about each point to draw on the skin: where it is on the body at rest,
## for eyelids and dirt, and how far along a hand it is, for knuckles and nails.

const FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT


## Adds it to a mesh's arrays, from the model as it came.
static func mark(arrays: Array, skin: Skin) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride: int = bones.size() / points.size()
	var along := PackedFloat32Array()  # From the wrist, 0 for all but the hands.
	along.resize(points.size())
	for i in skin.get_bind_count():
		if not str(skin.get_bind_name(i)).ends_with("_hand"):
			continue
		var wrist := skin.get_bind_pose(i).affine_inverse().origin
		var mine := PackedInt32Array()
		var longest := 0.001
		for v in points.size():
			for k in stride:
				if bones[v * stride + k] == i and weights[v * stride + k] > 0.5:
					mine.append(v)
					longest = maxf(longest, points[v].distance_to(wrist))
		for v in mine:
			along[v] = points[v].distance_to(wrist) / longest
	var out := PackedFloat32Array()
	out.resize(points.size() * 4)
	for v in points.size():
		for k in 3:
			out[v * 4 + k] = points[v][k]
		out[v * 4 + 3] = along[v]
	arrays[Mesh.ARRAY_CUSTOM0] = out
