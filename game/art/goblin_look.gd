class_name GoblinLook
## What one player's goblin looks like: colors, body shape and gear.
## A look is a small dictionary, so it can be saved and sent to friends. `dress` puts it on a goblin.

const SAVE := "user://goblin.json"

## Skin, hair and clothes colors. The first of each is the color the goblin was painted in.
## Keep them natural: skin like moss, clay, bark and stone, and cloth like plant dyes that have faded.
## Saved goblins store a color by its place in the list, so add new ones at the end.
const COLORS := {
	"skin": [["Goblin green", Color("6fae3a")], ["Moss", Color("58643c")], ["Fern", Color("7a824a")], ["Lichen", Color("787b5a")],
			["Slate", Color("65614f")], ["Peat", Color("5f5340")], ["Clay", Color("8a6449")], ["Ochre", Color("8a7348")],
			["Ash grey", Color("8d8670")]],
	"hair": [["Dirty brown", Color("4a4638")], ["Coal black", Color("1d1b1a")], ["Rust", Color("7a4526")], ["Straw", Color("a68c58")],
			["Bone white", Color("c9c3b4")], ["Iron grey", Color("6d6b66")], ["Chestnut", Color("4f2f20")]],
	"shirt": [["Old canvas", Color("9f9586")], ["Brick", Color("7a4438")], ["Dusk blue", Color("4f5f6e")], ["Mustard", Color("94783f")],
			["Forest", Color("4b5b42")], ["Heather", Color("665460")], ["Soot", Color("3b3a39")]],
	"trousers": [["Mud", Color("5a5142")], ["Soot", Color("2d2c2c")], ["Navy", Color("353f4c")], ["Rust", Color("674534")],
			["Forest", Color("3d4a36")], ["Sand", Color("8f8163")]],
	"leather": [["Brown", Color("4b3a2c")], ["Black", Color("242120")], ["Oxblood", Color("4d2a25")], ["Tan", Color("7f6142")],
			["Bottle green", Color("343f36")]],
}
## Each runs from -1 to 1, and 0 is the goblin as it was modelled.
const SHAPES: Array[String] = ["ears", "nose", "head", "belly", "height"]
const TALLER := 0.12
const HEAD_GROWS := 0.22

static var _meshes: Dictionary = {}  # One for each body.
## For each side, once the arms are made: how the curled hand lies (along the palm, out of the palm and
## across the knuckles) and where a handle sits in it, from the wrist.
static var grips := {}
static var _arms_mesh: ArrayMesh
const HAND_SIZE := 0.74  # Of the model's, in the first-person view.
const FINGER_CURL := 3.5  # How far the finger tips turn in, in radians.
static var _gear: Dictionary = {}


static func plain() -> Dictionary:
	var look := {"body": GoblinBody.PLAIN}
	for part: String in COLORS:
		look[part] = 0
	for shape in SHAPES:
		look[shape] = 0.0
	for slot: String in GoblinGear.SLOTS:
		look[slot] = "none"
	return look


static func random() -> Dictionary:
	var look := plain()
	look.body = GoblinBody.KINDS.keys().pick_random()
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
	var kind: Variant = raw.get("body")
	if kind is String and GoblinBody.KINDS.has(kind):
		look.body = kind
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
	if goblin.kind != look.body:
		goblin.become(look.body)
	if goblin.get_meta("body", "") != look.body:
		goblin.set_meta("body", look.body)
		GoblinMouth.rig(goblin, look.body, _shaped(look.body))
		body.material_override = _material(look.body)
		GoblinEyes.set_up(body.material_override, look.body)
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
## Every body shares the plain goblin's arms here, because the tools are fitted to them.
static func dress_arms(goblin: Goblin, look: Dictionary) -> void:
	var checked_look: Dictionary = checked(look)
	var body := goblin.body
	var arms := _shaped_arms(goblin)
	if body.mesh != arms:
		body.mesh = arms
		body.material_override = _material(GoblinBody.PLAIN)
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
	GoblinSkin.mark(arrays, skin)
	var model_points := points.duplicate()  # Blend shapes are worked out from where the model has them.
	for side: String in ["left", "right"]:
		_shape_hand(goblin, side, arrays)
	points = arrays[Mesh.ARRAY_VERTEX]
	var shapes: Array[Array] = []
	_arms_mesh = ArrayMesh.new()
	_arms_mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in 4:
		_arms_mesh.add_blend_shape(SHAPES[i])
		var moved := points.duplicate()
		for j in moved.size():
			moved[j] += GoblinBody.stretch(GoblinBody.PLAIN, SHAPES[i], model_points[j])
		var shape: Array = []
		shape.resize(Mesh.ARRAY_TANGENT + 1)
		shape[Mesh.ARRAY_VERTEX] = moved
		shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		shapes.append(shape)
	_arms_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, GoblinSkin.FORMAT)
	_arms_mesh.surface_set_material(0, source.surface_get_material(0))
	return _arms_mesh


## The model's hands are flat and spread, which fills the screen seen from their owner's eyes.
## For that view they are made smaller and the fingers curled into a loose grip.
static func _shape_hand(goblin: Goblin, side: String, arrays: Array) -> void:
	var skin: Skin = goblin.body.skin
	var bind := goblin.skeleton.find_bone(side + "_hand")
	if skin != null:
		for i in skin.get_bind_count():
			if str(skin.get_bind_name(i)) == side + "_hand":
				bind = i
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride: int = bones.size() / maxi(1, points.size())
	var in_hand := PackedFloat32Array()
	in_hand.resize(points.size())
	var wrist := goblin.skeleton.get_bone_global_rest(goblin.skeleton.find_bone(side + "_hand")).origin
	var middle := Vector3.ZERO
	var total := 0.0
	for v in points.size():
		for k in stride:
			if bones[v * stride + k] == bind:
				in_hand[v] += weights[v * stride + k]
		middle += points[v] * in_hand[v]
		total += in_hand[v]
	if total <= 0.0:
		return
	var along := (middle / total - wrist).normalized()  # Toward the finger tips.
	var inward := Vector3(-signf(wrist.x) * 0.83, -0.34, 0.44)  # The palm, as this model holds it at rest.
	inward = (inward - along * inward.dot(along)).normalized()
	var hinge := along.cross(inward).normalized()
	var length := 0.0
	for v in points.size():
		if in_hand[v] > 0.5:
			length = maxf(length, (points[v] - wrist).dot(along))
	var knuckle := length * 0.3
	var radius := (length - knuckle) / FINGER_CURL
	grips[side] = {"frame": Basis(along, inward, hinge), "centre": (along * knuckle + inward * radius * 1.3) * HAND_SIZE,
			"thumb": signf(wrist.x)}
	for v in points.size():
		if in_hand[v] <= 0.0:
			continue
		var from := points[v] - wrist
		var d := from.dot(along)
		var shaped := from
		var turn := 0.0
		if d > knuckle:
			var depth := from.dot(inward)
			turn = (d - knuckle) / radius
			shaped = along * knuckle + inward * radius + (inward * cos(turn) * -1.0 + along * sin(turn)) * (radius - depth) + hinge * from.dot(hinge)
		points[v] = points[v].lerp(wrist + shaped * HAND_SIZE, in_hand[v])
		normals[v] = normals[v].rotated(hinge, turn * in_hand[v])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals


static func _material(kind: String) -> ShaderMaterial:
	var about: Dictionary = GoblinBody.ABOUT[kind]
	var painted: BaseMaterial3D = Models.goblin(kind).surface_get_material(0)
	var material := ShaderMaterial.new()
	material.shader = load("res://art/goblin.gdshader")
	material.set_shader_parameter("albedo_map", painted.albedo_texture)
	material.set_shader_parameter("normal_map", painted.normal_texture)
	material.set_shader_parameter("orm_map", painted.roughness_texture)
	material.set_shader_parameter("mask_a", load(about.masks % "a"))
	material.set_shader_parameter("mask_b", load(about.masks % "b"))
	for part: String in about.paint:
		material.set_shader_parameter(part + "_paint", about.paint[part])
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
	var grown := Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + HEAD_GROWS * look.head)), GoblinBody.ABOUT[look.body].neck * -HEAD_GROWS * look.head)
	rack.transform = skeleton.get_bone_global_rest(skeleton.find_bone("head")).affine_inverse() * grown
	for slot: String in GoblinGear.SLOTS:
		var item: MeshInstance3D = rack.get_node(slot)
		var kind: String = look[slot]
		if kind != "none" and not _gear.has(kind):
			_gear[kind] = GoblinGear.model(kind)
		item.mesh = _gear.get(kind)
		item.transform = GoblinBody.fit(look.body, slot, kind)
		item.material_override = _hair_material(look.hair) if kind in GoblinGear.HAIRY else null


static func _hair_material(pick: int) -> Material:
	var material: StandardMaterial3D = Art.material("goblin_hair").duplicate()
	material.albedo_color = COLORS.hair[pick][1]
	return material


## The goblin with a blend shape for each part of the body that can change size.
## Blend shapes are applied before any skeleton, so they keep working when the goblin walks.
static func _shaped(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var source := Models.goblin(kind)
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var shapes: Array[Array] = []
	var mesh := ArrayMesh.new()
	_meshes[kind] = mesh
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in 4:
		mesh.add_blend_shape(SHAPES[i])
		var moved := points.duplicate()
		for j in moved.size():
			if (points[j].y < GoblinBody.NECK) if SHAPES[i] == "belly" else (points[j].y > GoblinBody.CHEST):  # The rest don't move, and asking takes time.
				moved[j] += GoblinBody.stretch(kind, SHAPES[i], points[j])
		var shape: Array = []
		shape.resize(Mesh.ARRAY_TANGENT + 1)
		shape[Mesh.ARRAY_VERTEX] = moved
		shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	mesh.surface_set_material(0, source.surface_get_material(0))
	return mesh
