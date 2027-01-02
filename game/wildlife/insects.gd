extends Node3D
## Insects for atmosphere: butterflies and dragonflies by day, midges and fireflies towards night,
## moths round the lanterns. Decoration only, like the birds. Crickets are heard from audio/places.gd.

const Geo := preload("res://geo.gd")

const MAX_BUTTERFLIES := 10
const MAX_DRAGONFLIES := 5
const MAX_FIREFLIES := 36
const MAX_MIDGES := 60
const MAX_MOTHS := 12  # Three at each of the four nearest lanterns.
const AROUND := 14.0  # How far from the viewer they are made.

## For each site: butterflies, dragonflies, fireflies and midge swarms.
const AREAS := {
	"yard": [7, 0, 20, 1],
	"quarry": [4, 3, 10, 1],
	"grove": [10, 2, 36, 1],
	"marsh": [4, 5, 36, 3],
	"mountain": [5, 0, 0, 0],
	"cavern": [0, 0, 0, 0],
	"workshop": [4, 0, 16, 0],
}
const WINGS := [Color(0.60, 0.55, 0.34), Color(0.50, 0.24, 0.09), Color(0.62, 0.60, 0.54), Color(0.27, 0.34, 0.46)]
## The outlines of a front and a back wing, for a wing one unit long.
const FORE := [Vector2(0, -0.18), Vector2(0.45, -0.60), Vector2(0.92, -0.80), Vector2(1.06, -0.62), Vector2(0.94, -0.26), Vector2(0.70, 0.02), Vector2(0, 0.06)]
const HIND := [Vector2(0, 0), Vector2(0.58, 0.02), Vector2(0.82, 0.24), Vector2(0.76, 0.54), Vector2(0.50, 0.76), Vector2(0.24, 0.60), Vector2(0, 0.28)]

var game: Node3D
var butterflies: Array[Dictionary] = []
var dragonflies: Array[Dictionary] = []
var moths: Array[Dictionary] = []
var fireflies: Array[Dictionary] = []
var midges: Array[Dictionary] = []
var site := ""

var _luck := RandomNumberGenerator.new()
var _fill_wait := 0.0
var _firefly_mesh: MultiMeshInstance3D
var _midge_mesh: MultiMeshInstance3D
var _meshes: Dictionary = {}


func _ready() -> void:
	_luck.randomize()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.billboard_keep_scale = true
	_firefly_mesh = _swarm(0.055, glow, MAX_FIREFLIES)
	var dark := glow.duplicate() as StandardMaterial3D
	_midge_mesh = _swarm(0.012, dark, MAX_MIDGES)


static func day(time_of_day: float) -> bool:
	return time_of_day > 0.23 and time_of_day < 0.76


static func dusk_or_night(time_of_day: float) -> bool:
	return time_of_day > 0.74 or time_of_day < 0.18


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or game == null:
		return
	var eye := camera.global_position
	var here := Geo.site_at(eye)
	if here != site:
		site = here
		for swarm in [butterflies, dragonflies, moths]:
			_clear(swarm)
		fireflies.clear()
		midges.clear()
		_fill_wait = 0.0
	var spec: Array = AREAS.get(site, AREAS.cavern)
	_fill_wait -= delta
	if _fill_wait <= 0.0:
		_fill_wait = 0.6
		_fill(spec, eye)
	_move_butterflies(delta)
	_move_dragonflies(delta)
	_move_moths(delta)
	_move_fireflies(delta)
	_move_midges(delta)


## Brings the numbers up or down to what the place and hour ask for.
func _fill(spec: Array, eye: Vector3) -> void:
	var time: float = game.time_of_day
	var light := day(time)
	var dark := dusk_or_night(time)
	_drop_far(butterflies, eye, light)
	_drop_far(dragonflies, eye, light)
	for i in spec[0] - butterflies.size() if light else 0:
		var home: Variant = _spot(eye)
		if home != null:
			var body := _butterfly(WINGS[_luck.randi() % WINGS.size()], 0.05)
			body.position = home + Vector3.UP * 0.5
			butterflies.append({"node": body, "home": home, "to": body.position, "wait": 0.0, "clock": _luck.randf() * 9.0})
	for i in spec[1] - dragonflies.size() if light else 0:
		var home: Variant = _spot(eye)
		if home != null:
			var body := _dragonfly()
			body.scale = Vector3.ONE * 1.9
			body.position = home + Vector3.UP * 0.8
			dragonflies.append({"node": body, "home": home, "to": body.position, "wait": _luck.randf(), "clock": _luck.randf() * 9.0})
	for list: Array in [fireflies, midges]:
		var far := list.filter(func(bug: Dictionary) -> bool: return (bug.home as Vector3).distance_to(eye) > AROUND * 2.0)
		for bug: Dictionary in far:
			list.erase(bug)
	if not dark:
		fireflies.clear()
	else:
		for i in mini(6, spec[2] - fireflies.size()):
			var home: Variant = _spot(eye, 10.0)
			if home != null:
				fireflies.append({"home": home + Vector3.UP * _luck.randf_range(0.25, 1.4), "clock": _luck.randf() * 100.0})
	# Midges dance in the warm end of the day.
	if time < 0.6 or time > 0.84:
		midges.clear()
	elif midges.size() < mini(spec[3] * 20, MAX_MIDGES):
		var home: Variant = _spot(eye)
		if home != null:
			for i in 20:
				midges.append({"home": home + Vector3.UP * 1.1, "clock": _luck.randf() * 100.0})
	_keep_moths(eye, dark)


func _spot(eye: Vector3, reach := AROUND) -> Variant:
	var turn := _luck.randf() * TAU
	var far := _luck.randf_range(2.5, reach)
	return game.birds.floor_at(eye + Vector3(cos(turn), 0, sin(turn)) * far, eye.y)


func _drop_far(list: Array[Dictionary], eye: Vector3, keep: bool) -> void:
	for bug: Dictionary in list.duplicate():
		if not keep or (bug.home as Vector3).distance_to(eye) > AROUND * 2.0:
			(bug.node as Node3D).queue_free()
			list.erase(bug)


## Moths belong to the lamps that are lit nearest by.
func _keep_moths(eye: Vector3, dark: bool) -> void:
	var lamps: Array = []
	if dark:
		lamps = game.view._lantern_lights.filter(func(lamp: Variant) -> bool:
			return is_instance_valid(lamp) and lamp.is_inside_tree() and lamp.global_position.distance_to(eye) < 25.0)
		lamps.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
		lamps = lamps.slice(0, MAX_MOTHS / 3)
	var ids: Array = lamps.map(func(lamp: Node3D) -> int: return lamp.get_instance_id())
	for moth: Dictionary in moths.duplicate():
		if not moth.lamp in ids:
			(moth.node as Node3D).queue_free()
			moths.erase(moth)
	for lamp: Node3D in lamps:
		var id := lamp.get_instance_id()
		if moths.any(func(moth: Dictionary) -> bool: return moth.lamp == id):
			continue
		for i in 3:
			var body := _butterfly(Color(0.86, 0.8, 0.66), 0.035)
			moths.append({"node": body, "lamp": id, "at": lamp.global_position, "clock": _luck.randf() * 20.0})


func _move_butterflies(delta: float) -> void:
	for bug in butterflies:
		var node: Node3D = bug.node
		bug.clock += delta
		bug.wait -= delta
		if bug.wait <= 0.0 or node.position.distance_to(bug.to) < 0.15:
			bug.wait = _luck.randf_range(0.6, 2.0)
			bug.to = bug.home + Vector3(_luck.randf_range(-2.5, 2.5), _luck.randf_range(0.2, 1.2), _luck.randf_range(-2.5, 2.5))
		var way: Vector3 = (bug.to - node.position).limit_length(1.0)
		node.position += way * delta * 0.9 + Vector3.UP * sin(bug.clock * 11.0) * delta * 0.35
		# A gust pushes it off its line, and it has to beat back.
		node.position += Vector3(Wind.direction.x, 0.0, Wind.direction.y) * maxf(Wind.strength - 0.3, 0.0) * delta * 0.7
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-way.x, -way.z), delta * 4.0)
		_flap(node, sin(bug.clock * 15.0) * 0.75 + 0.65)


func _move_dragonflies(delta: float) -> void:
	for bug in dragonflies:
		var node: Node3D = bug.node
		bug.clock += delta
		bug.wait -= delta
		# Hang still, then dart.
		if bug.wait <= 0.0:
			bug.wait = _luck.randf_range(0.5, 2.2)
			bug.to = bug.home + Vector3(_luck.randf_range(-3.0, 3.0), _luck.randf_range(0.4, 1.3), _luck.randf_range(-3.0, 3.0))
			var way: Vector3 = bug.to - node.position
			node.rotation.y = atan2(-way.x, -way.z)
		node.position = node.position.lerp(bug.to, 1.0 - exp(-7.0 * delta)) + Vector3.UP * sin(bug.clock * 9.0) * 0.002
		_flap(node, sin(bug.clock * 90.0) * 0.35)


func _move_moths(delta: float) -> void:
	for moth in moths:
		var node: Node3D = moth.node
		moth.clock += delta
		var t: float = moth.clock
		var ring := 0.28 + sin(t * 1.7) * 0.16
		var at: Vector3 = moth.at + Vector3(cos(t * 3.1) * ring, sin(t * 4.3) * 0.18 + 0.05, sin(t * 2.6) * ring)
		var way := at - node.position
		node.position = at
		node.rotation.y = atan2(-way.x, -way.z)
		_flap(node, sin(t * 31.0) * 0.8 + 0.2)


func _move_fireflies(delta: float) -> void:
	var many := _firefly_mesh.multimesh
	many.visible_instance_count = fireflies.size()
	for i in fireflies.size():
		var bug: Dictionary = fireflies[i]
		bug.clock += delta
		var t: float = bug.clock
		var at: Vector3 = bug.home + Vector3(sin(t * 0.41) * 1.2 + sin(t * 1.3) * 0.2, sin(t * 0.67) * 0.35, cos(t * 0.33) * 1.2)
		# The whole swarm leans downwind.
		at += Vector3(Wind.direction.x, 0.0, Wind.direction.y) * (Wind.strength - 0.3) * 0.8
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		# A slow blink, each in its own time.
		var on := smoothstep(0.3, 0.8, sin(t * 1.9 + i))
		many.set_instance_color(i, Color(0.25, 0.28, 0.08).lerp(Color(2.4, 2.8, 0.7), on))


func _move_midges(delta: float) -> void:
	var many := _midge_mesh.multimesh
	many.visible_instance_count = midges.size()
	for i in midges.size():
		var bug: Dictionary = midges[i]
		bug.clock += delta
		var t: float = bug.clock
		var at: Vector3 = bug.home + Vector3(sin(t * 3.7) * 0.4 + sin(t * 9.1) * 0.08, sin(t * 2.9) * 0.3, cos(t * 4.3) * 0.4)
		# The whole swarm leans downwind.
		at += Vector3(Wind.direction.x, 0.0, Wind.direction.y) * (Wind.strength - 0.3) * 0.8
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		many.set_instance_color(i, Color(0.09, 0.08, 0.06))


func _swarm(size: float, material: Material, count: int) -> MultiMeshInstance3D:
	var dot := SphereMesh.new()
	dot.radius = size / 2.0
	dot.height = size
	dot.radial_segments = 5
	dot.rings = 3
	dot.material = material
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = dot
	many.instance_count = count
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Its instances roam the whole map, so it must never be left out as off screen.
	node.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))
	add_child(node)
	return node


## Children "Body", "Left" and "Right". `span` is the length of one wing.
## One wing: its color inside, a dark border round it, and a pale spot or two in the border.
static func _wing(tris: Array, edge: Array, middle: Vector2, size: Vector2, color: Color, dark: Color) -> void:
	var at := func(p: Vector2) -> Vector3: return Vector3(p.x * size.x, 0, p.y * size.y)
	for i in edge.size():
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[(i + 1) % edge.size()]
		var inner_a := middle.lerp(a, 0.76)
		var inner_b := middle.lerp(b, 0.76)
		tris.append([at.call(middle), at.call(inner_a), at.call(inner_b), color.darkened(0.12 * (i % 2))])
		tris.append([at.call(inner_a), at.call(a), at.call(b), dark])
		tris.append([at.call(inner_a), at.call(b), at.call(inner_b), dark if i % 3 != 2 else color.lightened(0.2)])


func _butterfly(color: Color, span: float) -> Node3D:
	var key := "b%s%s" % [color.to_html(), span]
	if not _meshes.has(key):
		var s := span
		var dark := color.darkened(0.8)
		var wings: Array = []
		for side: float in [-1.0, 1.0]:
			var tris: Array = []
			_wing(tris, FORE, Vector2(0.5, -0.3), Vector2(side, 1) * s, color, dark)
			_wing(tris, HIND, Vector2(0.4, 0.32), Vector2(side, 1) * s, color.darkened(0.2), dark)
			wings.append(_flat(tris))
		var body := _flat([[Vector3(-0.08 * s, 0, -0.5 * s), Vector3(0.08 * s, 0, -0.5 * s), Vector3(0, 0, 0.55 * s), dark]])
		_meshes[key] = [body, wings[0], wings[1]]
	return _winged(_meshes[key])


func _dragonfly() -> Node3D:
	if not _meshes.has("dragon"):
		var body := Color(0.08, 0.32, 0.38)
		var glass := Color(0.72, 0.8, 0.82)
		var wings: Array = []
		for side: float in [-1.0, 1.0]:
			wings.append(_flat([
				[Vector3(0, 0, -0.02), Vector3(0.085 * side, 0, -0.045), Vector3(0.08 * side, 0, -0.02), glass],
				[Vector3(0, 0, 0.0), Vector3(0.075 * side, 0, 0.012), Vector3(0.07 * side, 0, 0.033), glass],
			]))
		var trunk := _flat([
			[Vector3(-0.012, 0, -0.03), Vector3(0.012, 0, -0.03), Vector3(0, 0, 0.11), body],
			[Vector3(0, 0.012, -0.03), Vector3(0, -0.012, -0.03), Vector3(0, 0, 0.11), body.darkened(0.3)],
			[Vector3(-0.015, 0, -0.03), Vector3(0, 0, -0.055), Vector3(0.015, 0, -0.03), body.darkened(0.5)],
		])
		_meshes["dragon"] = [trunk, wings[0], wings[1]]
	return _winged(_meshes["dragon"])


func _winged(parts: Array) -> Node3D:
	var bug := Node3D.new()
	for i in 3:
		var node := MeshInstance3D.new()
		node.mesh = parts[i]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 35.0
		bug.add_child(node)
	add_child(bug)
	return bug


func _flap(bug: Node3D, angle: float) -> void:
	(bug.get_child(1) as Node3D).rotation.z = -angle
	(bug.get_child(2) as Node3D).rotation.z = angle


## A mesh of flat triangles, each [a, b, c, color], seen from both sides.
func _flat(triangles: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri: Array in triangles:
		for i in 3:
			st.set_color(tri[3])
			st.set_normal(Vector3.UP)
			st.add_vertex(tri[i])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.7
	# A touch of their own light, or pale wings vanish in the dark.
	material.emission_enabled = true
	material.emission = Color(0.02, 0.018, 0.014)
	st.set_material(material)
	return st.commit()


func _clear(list: Array[Dictionary]) -> void:
	for bug in list:
		(bug.node as Node3D).queue_free()
	list.clear()
