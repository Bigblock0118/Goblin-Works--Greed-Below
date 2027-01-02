class_name GoblinLook
## What one player's goblin looks like: colors, body shape and gear.
## A look is a small dictionary, so it can be saved and sent to friends. `dress` puts it on a goblin.

const SAVE := "user://goblin.json"

## Skin, hair and clothes colors. The first of each is the color the goblin was painted in.
const COLORS := {
	"skin": [["Goblin green", Color("6fae3a")], ["Moss", Color("56703a")], ["Lime", Color("a6c936")], ["Swamp teal", Color("2f8f7c")],
			["Cave blue", Color("4a7fb0")], ["Bruise purple", Color("8560a8")], ["Ember red", Color("b5482f")], ["Mustard", Color("c79a2e")],
			["Ash grey", Color("8b9088")]],
	"hair": [["Dirty brown", Color("4a4638")], ["Coal black", Color("1d1b1a")], ["Rust", Color("a04a1c")], ["Straw", Color("c9a350")],
			["Bone white", Color("d8d2c2")], ["Copper green", Color("3f9a80")], ["Beet", Color("962f58")]],
	"shirt": [["Old canvas", Color("9f9586")], ["Brick", Color("93392a")], ["Dusk blue", Color("3d5f86")], ["Mustard", Color("b98a2b")],
			["Forest", Color("40683f")], ["Plum", Color("6a3f68")], ["Soot", Color("3b3a39")]],
	"trousers": [["Mud", Color("5a5142")], ["Soot", Color("2d2c2c")], ["Navy", Color("2c405f")], ["Rust", Color("80432a")],
			["Forest", Color("37532f")], ["Sand", Color("a08c64")]],
	"leather": [["Brown", Color("4b3a2c")], ["Black", Color("242120")], ["Oxblood", Color("662520")], ["Tan", Color("93673a")],
			["Bottle green", Color("2c4a38")]],
}
## Each runs from -1 to 1, and 0 is the goblin as it was modelled.
const SHAPES: Array[String] = ["ears", "nose", "head", "belly", "height"]
const TALLER := 0.12
const HEAD_GROWS := 0.22
const NECK := Vector3(0, 1.0, 0.05)  # The head grows from here.

static var _mesh: ArrayMesh
static var _arms_mesh: ArrayMesh
static var _gear: Dictionary = {}


static func plain() -> Dictionary:
	var look := {}
	for part: String in COLORS:
		look[part] = 0
	for shape in SHAPES:
		look[shape] = 0.0
	for slot: String in GoblinGear.SLOTS:
		look[slot] = "none"
	return look


static func random() -> Dictionary:
	var look := plain()
	for part: String in COLORS:
		look[part] = randi() % COLORS[part].size()
	for shape in SHAPES:
		look[shape] = snappedf(randf_range(-1, 1), 0.05)
	for slot: String in GoblinGear.SLOTS:
		look[slot] = GoblinGear.SLOTS[slot].keys().pick_random()
	return look


## A safe copy of a look from a file or another player. Anything missing or wrong becomes plain.
static func checked(raw: Variant) -> Dictionary:
	var look := plain()
	if not raw is Dictionary:
		return look
	for part: String in COLORS:
		var pick: Variant = raw.get(part)
		if (pick is int or pick is float) and is_finite(pick) and pick >= 0 and pick < COLORS[part].size():
			look[part] = int(pick)
	for shape in SHAPES:
		var amount: Variant = raw.get(shape)
		if (amount is int or amount is float) and is_finite(amount):
			look[shape] = clampf(snappedf(amount, 0.05), -1.0, 1.0)  # Files round the last digit.
	for slot: String in GoblinGear.SLOTS:
		var item: Variant = raw.get(slot)
		if item is String and GoblinGear.SLOTS[slot].has(item):
			look[slot] = item
	return look


static func load_saved(path := SAVE) -> Dictionary:
	return checked(JSON.parse_string(FileAccess.get_file_as_string(path))) if FileAccess.file_exists(path) else plain()


static func save(look: Dictionary, path := SAVE) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_string(JSON.stringify(look, "", true, true))


## Puts a look on a goblin. Call it again with another look to change it.
static func dress(goblin: Goblin, look: Dictionary) -> void:
	var body := goblin.body
	if body.mesh != _shaped():
		body.mesh = _shaped()
		body.material_override = _material()
	var material: ShaderMaterial = body.material_override
	for part: String in COLORS:
		var color: Color = COLORS[part][look[part]][1]
		color.a = 0.0 if look[part] == 0 else 1.0
		material.set_shader_parameter(part, color)
	for i in 4:
		body.set_blend_shape_value(i, look[SHAPES[i]])
	goblin.scale = Vector3.ONE * (1.0 + TALLER * look.height)
	_wear(goblin.skeleton, look)


## Puts a look on a first-person arm-only goblin mesh (no head, torso or legs).
static func dress_arms(goblin: Goblin, look: Dictionary) -> void:
	var checked_look: Dictionary = checked(look)
	var body := goblin.body
	var arms := _shaped_arms(goblin)
	if body.mesh != arms:
		body.mesh = arms
		body.material_override = _material()
	var material: ShaderMaterial = body.material_override
	for part: String in COLORS:
		var color: Color = COLORS[part][checked_look[part]][1]
		color.a = 0.0 if checked_look[part] == 0 else 1.0
		material.set_shader_parameter(part, color)
	for i in 4:
		body.set_blend_shape_value(i, checked_look[SHAPES[i]])


## Isolates triangles skinned predominantly to the goblin's arms and hands.
static func _shaped_arms(goblin: Goblin) -> ArrayMesh:
	if _arms_mesh != null:
		return _arms_mesh
	var arm_bones: Dictionary = {}
	var wanted_names := ["left_arm", "left_forearm", "left_hand", "right_arm", "right_forearm", "right_hand"]
	var skin: Skin = goblin.body.skin
	if skin != null:
		for bi in skin.get_bind_count():
			if str(skin.get_bind_name(bi)) in wanted_names:
				arm_bones[bi] = true
	else:
		for bname: String in wanted_names:
			var sbi: int = goblin.skeleton.find_bone(bname)
			if sbi >= 0:
				arm_bones[sbi] = true
	var source := Models.goblin()
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var stride: int = bones.size() / maxi(1, points.size())
	var arm_weight := PackedFloat32Array()
	arm_weight.resize(points.size())
	for v in points.size():
		var wsum: float = 0.0
		var base: int = v * stride
		for k in stride:
			if arm_bones.has(bones[base + k]):
				wsum += weights[base + k]
		arm_weight[v] = wsum
	var arm_indices := PackedInt32Array()
	if indices.size() > 0:
		for t in range(0, indices.size(), 3):
			var i0: int = indices[t]
			var i1: int = indices[t + 1]
			var i2: int = indices[t + 2]
			if arm_weight[i0] >= 0.45 and arm_weight[i1] >= 0.45 and arm_weight[i2] >= 0.45:
				arm_indices.append(i0)
				arm_indices.append(i1)
				arm_indices.append(i2)
	else:
		for t in range(0, points.size(), 3):
			if arm_weight[t] >= 0.45 and arm_weight[t + 1] >= 0.45 and arm_weight[t + 2] >= 0.45:
				arm_indices.append(t)
				arm_indices.append(t + 1)
				arm_indices.append(t + 2)
	arrays[Mesh.ARRAY_INDEX] = arm_indices
	var shapes: Array[Array] = []
	_arms_mesh = ArrayMesh.new()
	_arms_mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in 4:
		_arms_mesh.add_blend_shape(SHAPES[i])
		var moved := points.duplicate()
		for j in moved.size():
			moved[j] += _stretch(SHAPES[i], points[j])
		var shape: Array = []
		shape.resize(Mesh.ARRAY_TANGENT + 1)
		shape[Mesh.ARRAY_VERTEX] = moved
		shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		shapes.append(shape)
	_arms_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	_arms_mesh.surface_set_material(0, source.surface_get_material(0))
	return _arms_mesh


static func _material() -> ShaderMaterial:
	var painted: BaseMaterial3D = Models.goblin().surface_get_material(0)
	var material := ShaderMaterial.new()
	material.shader = load("res://art/goblin.gdshader")
	material.set_shader_parameter("albedo_map", painted.albedo_texture)
	material.set_shader_parameter("normal_map", painted.normal_texture)
	material.set_shader_parameter("orm_map", painted.roughness_texture)
	material.set_shader_parameter("mask_a", load("res://art/textures/goblin_mask_a.png"))
	material.set_shader_parameter("mask_b", load("res://art/textures/goblin_mask_b.png"))
	return material


static func _wear(skeleton: Skeleton3D, look: Dictionary) -> void:
	var rack := skeleton.get_node_or_null("Gear/Rack") as Node3D
	if rack == null:
		var head := BoneAttachment3D.new()
		head.name = "Gear"
		skeleton.add_child(head)
		head.bone_name = "head"
		rack = Node3D.new()
		rack.name = "Rack"
		head.add_child(rack)
		for slot: String in GoblinGear.SLOTS:
			var item := MeshInstance3D.new()
			item.name = slot
			rack.add_child(item)
	# Gear is modelled in place on the plain goblin, so undo where the head is and grow with it.
	var grown := Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + HEAD_GROWS * look.head)), NECK * -HEAD_GROWS * look.head)
	rack.transform = skeleton.get_bone_global_rest(skeleton.find_bone("head")).affine_inverse() * grown
	for slot: String in GoblinGear.SLOTS:
		var item: MeshInstance3D = rack.get_node(slot)
		var kind: String = look[slot]
		if kind != "none" and not _gear.has(kind):
			_gear[kind] = GoblinGear.model(kind)
		item.mesh = _gear.get(kind)
		item.material_override = _hair_material(look.hair) if kind in GoblinGear.HAIRY else null


static func _hair_material(pick: int) -> Material:
	var material: StandardMaterial3D = Art.material("goblin_hair").duplicate()
	material.albedo_color = COLORS.hair[pick][1]
	return material


## The goblin with a blend shape for each part of the body that can change size.
## Blend shapes are applied before any skeleton, so they keep working when the goblin walks.
static func _shaped() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var source := Models.goblin()
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var shapes: Array[Array] = []
	_mesh = ArrayMesh.new()
	_mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in 4:
		_mesh.add_blend_shape(SHAPES[i])
		var moved := points.duplicate()
		for j in moved.size():
			moved[j] += _stretch(SHAPES[i], points[j])
		var shape: Array = []
		shape.resize(Mesh.ARRAY_TANGENT + 1)
		shape[Mesh.ARRAY_VERTEX] = moved
		shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		shapes.append(shape)
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	_mesh.surface_set_material(0, source.surface_get_material(0))
	return _mesh


## How far a point on the plain goblin moves when a slider is at 1. Distances are in metres.
static func _stretch(shape: String, p: Vector3) -> Vector3:
	match shape:
		"ears":
			var root := Vector3(0.13 * signf(p.x), 1.13, 0.08)
			return (p - root) * 0.55 * smoothstep(0.125, 0.19, absf(p.x)) * smoothstep(1.02, 1.035, p.y)
		"nose":
			var out := smoothstep(0.1, 0.15, -p.z) if p.y > 1.1 else smoothstep(0.14, 0.165, -p.z)
			return (p - Vector3(-0.01, 1.15, -0.1)) * 0.5 * out * smoothstep(0.9, 0.92, p.y)
		"head":
			var chin := smoothstep(0.02, 0.07, -p.z) * smoothstep(0.9, 0.93, p.y)
			return (p - NECK) * HEAD_GROWS * maxf(smoothstep(0.97, 1.06, p.y), chin)
		"belly":
			var high := (p.y - 0.68) / (0.15 if p.y > 0.68 else 0.12)
			var near := exp(-high * high) * (1.0 - smoothstep(0.2, 0.28, absf(p.x)))
			return Vector3(p.x * 0.3, 0, (p.z - 0.06) * (0.55 if p.z < 0.06 else 0.15)) * near
	return Vector3.ZERO
