extends RefCounted
## Small birds built from code: a body with head, beak and tail, and two wings that flap on their
## own. Meshes are shared by every bird of a kind. A bird faces -Z and stands with its feet at y = 0.

## Length in metres, then back, belly, wing and beak colors.
const KINDS := {
	"sparrow": [0.17, Color(0.36, 0.26, 0.17), Color(0.62, 0.55, 0.45), Color(0.27, 0.19, 0.12), Color(0.35, 0.28, 0.2)],
	"finch": [0.16, Color(0.33, 0.33, 0.16), Color(0.68, 0.52, 0.2), Color(0.17, 0.15, 0.1), Color(0.5, 0.35, 0.24)],
	"wagtail": [0.2, Color(0.28, 0.29, 0.3), Color(0.7, 0.68, 0.62), Color(0.12, 0.12, 0.13), Color(0.12, 0.11, 0.1)],
	"chough": [0.4, Color(0.05, 0.05, 0.07), Color(0.07, 0.07, 0.08), Color(0.04, 0.04, 0.06), Color(0.7, 0.24, 0.1)],
	"crow": [0.48, Color(0.06, 0.065, 0.08), Color(0.09, 0.09, 0.1), Color(0.045, 0.05, 0.065), Color(0.08, 0.075, 0.07)],
	"swallow": [0.2, Color(0.08, 0.11, 0.19), Color(0.72, 0.66, 0.56), Color(0.06, 0.07, 0.12), Color(0.1, 0.09, 0.08)],
	"hawk": [0.62, Color(0.28, 0.18, 0.1), Color(0.6, 0.49, 0.34), Color(0.22, 0.14, 0.08), Color(0.65, 0.52, 0.2)],
}

static var _meshes: Dictionary = {}
static var _material: StandardMaterial3D


## A node with children "Body", "Left" and "Right". The wings turn about Z at the shoulders.
static func make(kind: String) -> Node3D:
	var parts: Array = _parts(kind)
	var bird := Node3D.new()
	var length: float = KINDS[kind][0]
	for i in 3:
		var node := MeshInstance3D.new()
		node.name = ["Body", "Left", "Right"][i]
		node.mesh = parts[i]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 60.0 + length * 250.0
		bird.add_child(node)
	bird.get_child(1).position = Vector3(-length * 0.13, length * 0.42, -length * 0.08)
	bird.get_child(2).position = Vector3(length * 0.13, length * 0.42, -length * 0.08)
	return bird


## 0 folds the wings to the sides, 1 spreads them. `beat` lifts the tips (radians).
static func pose(bird: Node3D, spread: float, beat: float) -> void:
	var left: Node3D = bird.get_child(1)
	var right: Node3D = bird.get_child(2)
	var fold := (1.0 - spread) * 1.45
	left.rotation = Vector3(0, fold, -beat - (1.0 - spread) * 0.5)
	right.rotation = Vector3(0, -fold, beat + (1.0 - spread) * 0.5)
	var size := lerpf(0.55, 1.0, spread)
	left.scale = Vector3(size, 1, 1)
	right.scale = Vector3(size, 1, 1)


static func _parts(kind: String) -> Array:
	if _meshes.has(kind):
		return _meshes[kind]
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.8
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var spec: Array = KINDS[kind]
	var s: float = spec[0]
	var back: Color = spec[1]
	var belly: Color = spec[2]
	var wing: Color = spec[3]
	var beak: Color = spec[4]
	var body := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	_blob(body, Vector3(0, s * 0.34, 0.02 * s), Vector3(s * 0.17, s * 0.18, s * 0.32), back, belly)
	_blob(body, Vector3(0, s * 0.53, -s * 0.28), Vector3(s * 0.12, s * 0.12, s * 0.13), back, back.lerp(belly, 0.6))
	# Beak, tail, legs and eyes.
	var tip := Vector3(0, s * 0.5, -s * 0.54)
	var ring: Array[Vector3] = [Vector3(-0.035, 0.54, -0.38) * s, Vector3(0.035, 0.54, -0.38) * s, Vector3(0, 0.48, -0.38) * s]
	for i in 3:
		_tri(body, ring[i], ring[(i + 1) % 3], tip, beak)
	var forked := kind == "swallow"
	var root := Vector3(0, 0.37, 0.26) * s
	var end := 0.78 if forked else 0.66
	_tri(body, root, Vector3(-0.13, 0.36, end) * s, Vector3(0, 0.36, 0.5 if forked else 0.68) * s, wing)
	_tri(body, root, Vector3(0, 0.36, 0.5 if forked else 0.68) * s, Vector3(0.13, 0.36, end) * s, wing)
	for side: float in [-1.0, 1.0]:
		var hip := Vector3(0.06 * side, 0.2, 0.02) * s
		var foot := Vector3(0.07 * side, 0.0, 0.0) * s
		var wide := Vector3(0.018 * s, 0, 0)
		_tri(body, hip - wide, hip + wide, foot, beak.darkened(0.3))
		_tri(body, foot, foot + Vector3(-0.05, 0, -0.1) * s, foot + Vector3(0.05, 0, -0.1) * s, beak.darkened(0.3))
		_blob(body, Vector3(0.1 * side, 0.56, -0.32) * s, Vector3.ONE * s * 0.022, Color(0.02, 0.02, 0.02), Color(0.02, 0.02, 0.02), 4)
	var out: Array = [_finish(body)]
	var long := 1.0 if kind != "hawk" and kind != "swallow" else 1.25
	for side: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lead := Vector3(0, 0, -0.1) * s
		var trail := Vector3(0, 0, 0.22) * s
		var elbow := Vector3(0.38 * side * long, 0.015, -0.13) * s
		var behind := Vector3(0.36 * side * long, 0, 0.2) * s
		var point := Vector3(0.82 * side * long, 0, 0.04 if kind != "swallow" else 0.2) * s
		_tri(st, lead, elbow, behind, wing)
		_tri(st, lead, behind, trail, wing.lerp(back, 0.4))
		_tri(st, elbow, point, behind, wing.darkened(0.25))
		out.append(_finish(st))
	_meshes[kind] = out
	return out


static func _finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	st.set_material(_material)
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_color(color)
		st.set_smooth_group(-1)
		st.add_vertex(p)


## An egg shape, colored from `top` down to `under`.
static func _blob(st: SurfaceTool, at: Vector3, half: Vector3, top: Color, under: Color, around := 8) -> void:
	var rows := 5
	var point := func(row: int, i: int) -> Vector3:
		var up := PI * float(row) / rows - PI / 2.0
		var turn := TAU * float(i) / around
		return at + Vector3(cos(up) * cos(turn) * half.x, sin(up) * half.y, cos(up) * sin(turn) * half.z)
	for row in rows:
		for i in around:
			var quad := [point.call(row, i), point.call(row, i + 1), point.call(row + 1, i + 1), point.call(row + 1, i)]
			var color := under.lerp(top, smoothstep(0.25, 0.75, (row + 0.5) / rows))
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(color)
				st.set_smooth_group(0)
				st.add_vertex(quad[k])
