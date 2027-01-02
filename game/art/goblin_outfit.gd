class_name GoblinOutfit
## What sets the crew apart below the neck: belts, ropes and straps. Each piece follows the shape of the
## body it is put on, measured from its model, and rides on one bone.

const KINDS: Array[String] = ["grizzle", "splinter", "clank"]
const ROUND := 28  # Pieces in a loop round the body.

static var _made: Dictionary = {}  # Outfit and body and belly -> {bone: mesh}


## Puts an outfit on a goblin that GoblinLook has already dressed.
static func dress(goblin: Goblin, outfit: String, belly := 0.0) -> void:
	var key := "%s %s %.2f" % [outfit, goblin.kind, belly]
	if not _made.has(key):
		_made[key] = _build(goblin, outfit, belly)
	var bones := goblin.skeleton
	for bone: String in _made[key]:
		var hold := BoneAttachment3D.new()
		hold.name = "Outfit_" + bone
		bones.add_child(hold)
		hold.bone_name = bone
		var piece := MeshInstance3D.new()
		piece.mesh = _made[key][bone]
		piece.transform = bones.get_bone_global_rest(bones.find_bone(bone)).affine_inverse()
		hold.add_child(piece)


static func _build(goblin: Goblin, outfit: String, belly: float) -> Dictionary:
	var trunk := _trunk(goblin, belly)
	var height := func(bone: String) -> float: return goblin.skeleton.get_bone_global_rest(goblin.skeleton.find_bone(bone)).origin.y
	var hips: float = height.call("hips")
	var chest: float = height.call("chest")
	var neck: float = GoblinBody.ABOUT[goblin.kind].neck.y
	var low := Shapes.new(7)
	var high := Shapes.new(11)
	match outfit:
		"grizzle":  # A miner's heavy belt, with a pouch, a lamp flint and a coil of fuse.
			var belt := _loop(trunk, hips + 0.07, 0.0, 0.002)
			_band(low, belt, 0.055, 0.014, "leather")
			_plate(low, belt[0], Vector3(0.07, 0.06, 0.016), "brass")
			_pouch(low, belt[4], 1.0)
			_pouch(low, belt[ROUND - 5], 0.75)
		"splinter":  # Rope over one shoulder, and a woodworker's tools at the hip.
			for turn in 3:
				_band(high, _loop(trunk, chest - 0.04 + turn * 0.017, 0.12, 0.012 + turn * 0.004), 0.016, 0.016, "rope")
			var belt := _loop(trunk, hips + 0.07, 0.0, 0.008)
			_band(low, belt, 0.028, 0.01, "rope")
			_chisel(low, belt[4], 0.15)
			_chisel(low, belt[6], 0.12)
			_mallet(low, belt[ROUND - 5])
		"clank":  # A riveted harness with gears on it, and brass round the middle.
			var belt := _loop(trunk, hips + 0.09, 0.0, 0.014)
			_band(low, belt, 0.05, 0.014, "leather")
			var band := _loop(trunk, chest, 0.0, 0.014)
			_band(high, band, 0.04, 0.012, "leather")
			for at: int in [2, ROUND - 2, ROUND / 2 - 3, ROUND / 2 + 3]:
				var top := _loop(trunk, neck - 0.07, 0.0, 0.014)[at]
				high.bar(band[at], top, 0.032, 0.012, _out(band[at]), "leather", 0.001)
				high.rivet(band[at] + _out(band[at]) * 0.012, _out(band[at]), "brass", 0.012)
			_gear(high, band[0] + _out(band[0]) * 0.016, 0.045)
			_gear(low, belt[3] + _out(belt[3]) * 0.018, 0.034)
			_gear(low, belt[ROUND - 4] + _out(belt[ROUND - 4]) * 0.018, 0.026)
			_pouch(low, belt[6], 0.8)
	var out := {"hips": low.build()}
	if outfit != "grizzle":
		out["chest"] = high.build()
	return out


## The points of the body that a belt could lie on: all of it but the arms.
static func _trunk(goblin: Goblin, belly: float) -> PackedVector3Array:
	var arrays := goblin.body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride: int = bones.size() / points.size()
	var arms := {}
	for i in goblin.body.skin.get_bind_count():
		var name := str(goblin.body.skin.get_bind_name(i))
		if name.ends_with("arm") or name.ends_with("hand"):
			arms[i] = true
	var out := PackedVector3Array()
	for v in points.size():
		var arm := 0.0
		for k in stride:
			if arms.has(bones[v * stride + k]):
				arm += weights[v * stride + k]
		if arm < 0.25:
			out.append(points[v] + GoblinBody.stretch(goblin.kind, "belly", points[v]) * belly)
	return out


## A loop round the body at `height`, starting at the front. `slant` lifts its left side and drops its right.
static func _loop(trunk: PackedVector3Array, height: float, slant: float, clear: float) -> PackedVector3Array:
	var middle := 0.0
	var count := 0
	for p in trunk:
		if absf(p.y - height) < 0.04:
			middle += p.z
			count += 1
	middle /= maxi(count, 1)
	var far := PackedFloat32Array()
	far.resize(ROUND)
	for p in trunk:
		var angle := atan2(p.x, -(p.z - middle))
		var at := posmod(roundi(angle / TAU * ROUND), ROUND)
		if absf(p.y - (height - slant * sin(angle))) < 0.035:
			far[at] = maxf(far[at], Vector2(p.x, p.z - middle).length())
	# Where the model has no point near, go by the neighbours, and take the corners off.
	for i in ROUND:
		var step := 1
		while far[i] == 0.0 and step < ROUND / 2:
			far[i] = maxf(far[posmod(i - step, ROUND)], far[(i + step) % ROUND])
			step += 1
	var out := PackedVector3Array()
	for i in ROUND:
		var angle := TAU * i / ROUND
		var wide := maxf(far[i], (far[posmod(i - 1, ROUND)] + far[(i + 1) % ROUND]) * 0.5) + clear
		out.append(Vector3(sin(angle) * wide, height - slant * sin(angle), middle - cos(angle) * wide))
	return out


static func _out(at: Vector3) -> Vector3:
	return Vector3(at.x, 0, at.z - 0.03).normalized()


static func _band(kit: Shapes, loop: PackedVector3Array, wide: float, thick: float, name: String) -> void:
	for i in loop.size():
		var next := loop[(i + 1) % loop.size()]
		var along := (next - loop[i]).normalized()
		kit.bar(loop[i] - along * 0.004, next + along * 0.004, wide, thick, _out((loop[i] + next) * 0.5), name, 0.001)


static func _plate(kit: Shapes, at: Vector3, size: Vector3, name: String) -> void:
	var out := _out(at)
	kit.bar(at - Vector3.UP * size.y * 0.5 + out * 0.01, at + Vector3.UP * size.y * 0.5 + out * 0.01, size.x, size.z, out, name, 0.0)


static func _pouch(kit: Shapes, at: Vector3, size: float) -> void:
	var out := _out(at)
	var top := at + out * 0.03 * size
	kit.bar(top + Vector3.DOWN * 0.085 * size, top + Vector3.UP * 0.005, 0.07 * size, 0.045 * size, out, "leather", 0.006)
	kit.bar(top + Vector3.DOWN * 0.03 * size + out * 0.004, top + Vector3.UP * 0.012 + out * 0.004, 0.076 * size, 0.048 * size, out, "leather", 0.003)
	kit.rivet(top + Vector3.DOWN * 0.025 * size + out * 0.03 * size, out, "brass", 0.008)


static func _chisel(kit: Shapes, at: Vector3, long: float) -> void:
	var out := _out(at)
	var top := at + out * 0.022 + Vector3.UP * 0.045
	kit.bar(top, top + Vector3.DOWN * 0.07, 0.022, 0.022, out, "oak_beam", 0.002)
	kit.bar(top + Vector3.DOWN * 0.068, top + Vector3.DOWN * long, 0.014, 0.008, out, "iron_bar", 0.0)


static func _mallet(kit: Shapes, at: Vector3) -> void:
	var out := _out(at)
	var top := at + out * 0.03 + Vector3.UP * 0.01
	kit.bar(top, top + Vector3.DOWN * 0.13, 0.022, 0.022, out, "oak_beam", 0.002)
	var across := out.cross(Vector3.UP).normalized() * 0.045
	var head := top + Vector3.DOWN * 0.13
	kit.bar(head - across, head + across, 0.045, 0.045, Vector3.UP, "oak_end", 0.003)


static func _gear(kit: Shapes, at: Vector3, radius: float) -> void:
	var out := _out(at)
	kit.hoop(at, out, radius * 0.72, radius * 0.4, 0.012, "brass", 18)
	var side := out.cross(Vector3.UP).normalized()
	var up := side.cross(out).normalized()
	for i in 8:
		var way := side * cos(TAU * i / 8) + up * sin(TAU * i / 8)
		kit.bar(at + way * radius * 0.85, at + way * radius * 1.18, radius * 0.3, 0.012, out, "brass", 0.0)
		if i % 2 == 0:
			kit.bar(at, at + way * radius * 0.7, radius * 0.14, 0.008, out, "brass", 0.0)
	kit.rivet(at + out * 0.008, out, "iron_bar", radius * 0.24)
