class_name GoblinMouth
## A jaw for each goblin body, so that it can be seen to talk. The models come without one, so
## the bone is added here and the chin's points are handed over to it from the head.

## For each body: where the lips meet at the front, how far the jaw reaches to each side, and the bottom of the chin.
const ABOUT := {
	"goblin": [Vector3(0, 1.048, -0.09), 0.062, 0.99],
	"goblin_grumpy": [Vector3(0, 1.117, -0.10), 0.046, 1.065],
	"goblin_scout": [Vector3(0, 1.086, -0.075), 0.034, 1.048],
	"goblin_tinker": [Vector3(0, 1.04, -0.15), 0.052, 0.98],
}
const OPEN := 0.3  # How far the jaw drops for the loudest sound, in radians.
const RATE := 30.0  # Steps a second in mouths.json.
const ENVELOPES := "res://audio/voices/mouths.json"

static var _made: Dictionary = {}  # kind -> {mesh, skin}
static var _envelopes: Variant = null


## Gives a dressed goblin its jaw. Call it again after it changes body.
static func rig(goblin: Goblin, kind: String, mesh: ArrayMesh) -> void:
	var skeleton := goblin.skeleton
	var head := skeleton.find_bone("head")
	var jaw := skeleton.find_bone("jaw")
	if jaw < 0:
		jaw = skeleton.add_bone("jaw")
		skeleton.set_bone_parent(jaw, head)
	var mouth: Vector3 = ABOUT[kind][0]
	var hinge := Transform3D(Basis.IDENTITY, mouth + Vector3(0, 0.03, 0.08))
	skeleton.set_bone_rest(jaw, skeleton.get_bone_global_rest(head).affine_inverse() * hinge)
	skeleton.reset_bone_pose(jaw)
	if not _made.has(kind):
		_made[kind] = _skinned(kind, mesh, goblin.body.skin, hinge)
	goblin.body.mesh = _made[kind].mesh
	goblin.body.skin = _made[kind].skin

	open(goblin, 0.0)


static func _skinned(kind: String, source: ArrayMesh, skin: Skin, hinge: Transform3D) -> Dictionary:
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride: int = bones.size() / points.size()
	var head := -1
	for i in skin.get_bind_count():
		if str(skin.get_bind_name(i)) == "head":
			head = i
	var jaw := skin.get_bind_count()
	var mouth: Vector3 = ABOUT[kind][0]
	var wide: float = ABOUT[kind][1]
	var chin: float = ABOUT[kind][2]
	for v in points.size():
		var p := points[v]
		# Below the lips, above the neck, and not the nose, which hangs in front of some of them.
		var share := (1.0 - smoothstep(wide, wide * 1.6, absf(p.x))) * (1.0 - smoothstep(mouth.y - 0.004, mouth.y + 0.002, p.y)) \
				* smoothstep(chin - 0.03, chin, p.y) * (1.0 - smoothstep(mouth.z + 0.035, mouth.z + 0.075, p.z)) \
				* smoothstep(mouth.z - 0.045, mouth.z - 0.028, p.z)
		if share <= 0.001:
			continue
		var from := -1
		var into := -1
		for k in stride:
			var at := v * stride + k
			if bones[at] == head and weights[at] > 0.0:
				from = at
			elif weights[at] == 0.0:
				into = at
		if from < 0 or into < 0:
			continue
		bones[into] = jaw
		weights[into] = weights[from] * share
		weights[from] -= weights[into]
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var shapes := source.surface_get_blend_shape_arrays(0)
	_part_lips(arrays, shapes, jaw, mouth, wide)
	GoblinSkin.mark(arrays, skin)
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = source.blend_shape_mode
	for i in source.get_blend_shape_count():
		mesh.add_blend_shape(source.get_blend_shape_name(i))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, GoblinSkin.FORMAT)
	mesh.surface_set_material(0, source.surface_get_material(0))
	var with_jaw: Skin = skin.duplicate()
	with_jaw.add_named_bind("jaw", hinge.affine_inverse())
	return {"mesh": mesh, "skin": with_jaw}


## The triangles that bridge the lips are what stretches when the jaw drops. They get points of
## their own, marked in UV2, and the shader paints the inside of the mouth on them as it opens.
static func _part_lips(arrays: Array, shapes: Array[Array], jaw: int, mouth: Vector3, wide: float) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var stride: int = bones.size() / points.size()
	var share := PackedFloat32Array()
	share.resize(points.size())
	for v in points.size():
		for k in stride:
			if bones[v * stride + k] == jaw:
				share[v] += weights[v * stride + k]
	var copies := PackedInt32Array()  # Which old point each new one is a copy of.
	for t in range(0, indices.size(), 3):
		var least := 1.0
		var most := 0.0
		var middle := Vector3.ZERO
		for k in 3:
			var v := indices[t + k]
			least = minf(least, share[v])
			most = maxf(most, share[v])
			middle += points[v] / 3.0
		if most - least < 0.4 or absf(middle.y - mouth.y) > 0.012 or absf(middle.x) > wide or middle.z > mouth.z + 0.035:
			continue
		for k in 3:
			copies.append(indices[t + k])
			indices[t + k] = points.size() + copies.size() - 1
	var count := points.size()
	var marks := PackedVector2Array()
	marks.resize(count + copies.size())
	for i in copies.size():
		# How far down the gap it is, and how far across from the middle. One is added to the
		# first, so that nothing else on the body reads as part of a mouth.
		marks[count + i] = Vector2(1.0 + share[copies[i]], points[copies[i]].x / wide)
	for set_of: Array in [arrays] + Array(shapes):
		for slot in set_of.size():
			if set_of[slot] == null or slot == Mesh.ARRAY_INDEX or slot == Mesh.ARRAY_TEX_UV2:
				continue
			var data: Variant = set_of[slot]
			var each: int = data.size() / count
			if each == 0:
				continue
			for v in copies:
				for k in each:
					data.append(data[v * each + k])
			set_of[slot] = data
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_TEX_UV2] = marks


## Opens the mouth: 0 is shut and 1 is as wide as it goes.
static func open(goblin: Goblin, amount: float) -> void:
	var jaw := goblin.skeleton.find_bone("jaw")
	if jaw < 0:
		return
	goblin.skeleton.set_bone_pose_rotation(jaw, Quaternion(Vector3.RIGHT, -OPEN * amount))
	var material := goblin.body.material_override as ShaderMaterial
	if material != null:
		material.set_shader_parameter("mouth_open", amount)


## How open the mouth is, `seconds` into a recording. One with nothing measured flaps along.
static func loudness(line_id: String, seconds: float) -> float:
	if _envelopes == null:
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENVELOPES)) if FileAccess.file_exists(ENVELOPES) else null
		_envelopes = read if read is Dictionary else {}
	var steps: String = _envelopes.get(line_id, "")
	if steps == "":
		return absf(sin(seconds * 11.0)) * (0.5 + 0.5 * absf(sin(seconds * 3.1)))
	var at := int(seconds * RATE)
	return steps.unicode_at(at) / 9.0 - 48.0 / 9.0 if at >= 0 and at < steps.length() else 0.0
