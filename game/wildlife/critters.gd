extends Node3D
## Small life on the ground and in the air: frogs on the marsh banks, lizards on the high rocks,
## rats round the camp and the ruins, and leaves that drift down and skitter when a gust comes through. Decoration only, like the
## birds. Their sounds, and the wind's, are in audio/places.gd.

const Geo := preload("res://geo.gd")
const BirdMesh := preload("res://wildlife/bird_mesh.gd")

const MAX_FROGS := 8
const MAX_LIZARDS := 5
const MAX_LEAVES := 60
const MAX_RATS := 4
const RAT_SPEED := 1.7  # Metres a second.
const NEAR := 2.6  # A goblin this close sends them off.
const AROUND := 16.0

## For each site: frogs, lizards, leaves and rats. The quarry has leaves only.
const AREAS := {
	"yard": [0, 0, 35, 3],
	"quarry": [0, 0, 15, 0],
	"grove": [0, 0, 60, 0],
	"marsh": [8, 0, 25, 0],
	"mountain": [0, 5, 0, 0],
	"cavern": [0, 0, 0, 0],
	"workshop": [0, 4, 25, 4],
}
const LEAF_COLORS := [Color(0.55, 0.45, 0.12), Color(0.62, 0.34, 0.09), Color(0.38, 0.45, 0.14), Color(0.46, 0.28, 0.11)]

var game: Node3D
var frogs: Array[Dictionary] = []
var lizards: Array[Dictionary] = []
var leaves: Array[Dictionary] = []
var rats: Array[Dictionary] = []
var site := ""
var gust := 0.0  # 0 is still air, 1 the height of a gust.

var _luck := RandomNumberGenerator.new()
var _fill_wait := 0.0
var _gust_in := 6.0
var _gust_left := 0.0
var _wind := Vector3.RIGHT
var _leaf_mesh: MultiMeshInstance3D
var _meshes: Dictionary = {}


func _ready() -> void:
	_luck.randomize()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, 0, -0.055)
	var stem := Vector3(0, 0, 0.055)
	for side: float in [-1.0, 1.0]:
		for p: Vector3 in [tip, Vector3(0.032 * side, 0.008, 0), stem]:
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.85
	st.set_material(material)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = st.commit()
	many.instance_count = MAX_LEAVES
	many.visible_instance_count = 0
	_leaf_mesh = MultiMeshInstance3D.new()
	_leaf_mesh.multimesh = many
	_leaf_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_leaf_mesh.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))
	add_child(_leaf_mesh)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or game == null:
		return
	var eye := camera.global_position
	var here := Geo.site_at(eye)
	if here != site:
		site = here
		_clear(frogs)
		_clear(lizards)
		_clear(rats)
		leaves.clear()
		_fill_wait = 0.0
	var spec: Array = AREAS.get(site, AREAS.cavern)
	_fill_wait -= delta
	if _fill_wait <= 0.0:
		_fill_wait = 0.5
		_fill(spec, eye)
	_blow(delta)
	_move_frogs(delta)
	_move_lizards(delta)
	_move_rats(delta)
	_move_leaves(delta, eye)


func _fill(spec: Array, eye: Vector3) -> void:
	for list: Array[Dictionary] in [frogs, lizards, rats]:
		for critter: Dictionary in list.duplicate():
			if (critter.node as Node3D).position.distance_to(eye) > AROUND * 2.0:
				(critter.node as Node3D).queue_free()
				list.erase(critter)
	for i in mini(2, spec[0] - frogs.size()):
		var at: Variant = bank(eye)
		if at != null:
			_add(frogs, _frog(), at, eye)
	for i in mini(1, spec[1] - lizards.size()):
		var at: Variant = _spot(eye, eye.y)
		if at != null:
			_add(lizards, _lizard(), at, eye)
	for i in mini(1, spec[3] - rats.size()):
		var at: Variant = _spot(eye, eye.y)
		if at != null:
			_add(rats, _rat(), at, eye)
	for i in mini(8, spec[2] - leaves.size()):
		var at: Variant = _spot(eye, eye.y)
		if at != null:
			# The first of them are already on the ground.
			var height := 0.0 if leaves.size() < spec[2] / 2 else _luck.randf_range(1.0, 6.0)
			leaves.append({"at": at + Vector3.UP * (height + 0.02), "floor": at.y + 0.02, "clock": _luck.randf() * 50.0, "turn": _luck.randf() * TAU, "color": LEAF_COLORS[_luck.randi() % LEAF_COLORS.size()]})


func _add(list: Array[Dictionary], body: Node3D, at: Vector3, eye: Vector3) -> void:
	# Never appear at somebody's feet.
	if at.distance_to(eye) < NEAR * 1.8:
		body.queue_free()
		return
	body.position = at
	body.rotation.y = _luck.randf() * TAU
	list.append({"node": body, "wait": _luck.randf_range(1.0, 5.0), "from": at, "to": at, "move": 0.0})


func _spot(eye: Vector3, near_y: float) -> Variant:
	var turn := _luck.randf() * TAU
	var far := _luck.randf_range(2.0, AROUND)
	return game.birds.floor_at(eye + Vector3(cos(turn), 0, sin(turn)) * far, near_y)


## A place on the marsh's bank, a hop or two from the water, or null.
func bank(eye: Vector3) -> Variant:
	var level: float = Geo.MARSH_WATER.y
	for attempt in 24:
		var at: Variant = _spot(eye, level)
		if at != null and at.y > level - 0.02 and at.y < level + 0.8 and _water_by(at):
			return at
	return null


func _water_by(at: Vector3) -> bool:
	for i in 8:
		var beside := at + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * 3.0
		if game.world.land_distance(Vector3(beside.x, Geo.MARSH_WATER.y - 0.05, beside.z)) > 0.0:
			return true
	return false


func _move_frogs(delta: float) -> void:
	var goblin: Vector3 = game.player.global_position
	for frog: Dictionary in frogs.duplicate():
		var node: Node3D = frog.node
		if frog.move > 0.0:
			frog.move -= delta
			var u := clampf(1.0 - frog.move / 0.35, 0.0, 1.0)
			node.position = frog.from.lerp(frog.to, u) + Vector3.UP * sin(u * PI) * 0.25
			node.rotation.x = lerpf(0.5, -0.4, u)
			if frog.move <= 0.0:
				node.rotation.x = 0.0
				# Gone under.
				if node.position.y < Geo.MARSH_WATER.y - 0.01:
					node.queue_free()
					frogs.erase(frog)
			continue
		frog.wait -= delta
		var scared := node.position.distance_to(goblin) < NEAR
		if not scared and frog.wait > 0.0:
			# Its throat works as it sits.
			node.scale.y = 1.0 + maxf(sin(frog.wait * 9.0), 0.0) * 0.08
			continue
		frog.wait = _luck.randf_range(3.0, 9.0)
		var way := node.position - goblin if scared else Vector3(_luck.randf_range(-1, 1), 0, _luck.randf_range(-1, 1))
		way.y = 0.0
		var to: Vector3 = node.position + way.normalized() * (0.9 if scared else 0.35)
		var ground: Variant = game.birds.floor_at(to, node.position.y)
		if ground == null or ground.y < Geo.MARSH_WATER.y - 0.02:
			if not scared:
				continue
			to.y = Geo.MARSH_WATER.y - 0.1
		elif absf(ground.y - node.position.y) > 0.4:
			continue
		else:
			to = ground
		_leap(frog, to, 0.35)


func _move_lizards(delta: float) -> void:
	var goblin: Vector3 = game.player.global_position
	for lizard in lizards:
		var node: Node3D = lizard.node
		if lizard.move > 0.0:
			lizard.move -= delta
			var u := clampf(1.0 - lizard.move / 0.4, 0.0, 1.0)
			node.position = lizard.from.lerp(lizard.to, u)
			# It wriggles as it runs.
			(node.get_child(0) as Node3D).rotation.y = sin(u * TAU * 4.0) * 0.25
			continue
		lizard.wait -= delta
		var scared := node.position.distance_to(goblin) < NEAR
		if not scared and lizard.wait > 0.0:
			continue
		lizard.wait = _luck.randf_range(2.0, 8.0)
		var way := node.position - goblin if scared else Vector3(_luck.randf_range(-1, 1), 0, _luck.randf_range(-1, 1))
		way.y = 0.0
		var to: Variant = game.birds.floor_at(node.position + way.normalized() * (1.6 if scared else 0.6), node.position.y)
		if to != null and absf(to.y - node.position.y) < 0.4:
			_leap(lizard, to, 0.4)


## Rats go in quick runs, with a stop to sniff between them. They are bolder after dark.
func _move_rats(delta: float) -> void:
	var goblin: Vector3 = game.player.global_position
	var dark: bool = game.time_of_day > 0.78 or game.time_of_day < 0.18
	for rat in rats:
		var node: Node3D = rat.node
		var skin: ShaderMaterial = node.get_meta("skin")
		var gait := 0.0
		var scared := node.position.distance_to(goblin) < NEAR
		if rat.move > 0.0:
			rat.move -= delta
			node.position = rat.to.lerp(rat.from, clampf(rat.move / rat.long, 0.0, 1.0))
			gait = 1.0
		else:
			rat.wait -= delta
			if scared or rat.wait <= 0.0:
				rat.wait = _luck.randf_range(0.4, 2.0) if dark else _luck.randf_range(1.5, 6.0)
				var way := node.position - goblin if scared else Vector3(_luck.randf_range(-1, 1), 0, _luck.randf_range(-1, 1))
				way.y = 0.0
				way = way.normalized().rotated(Vector3.UP, _luck.randf_range(-0.5, 0.5))
				var to: Variant = game.birds.floor_at(node.position + way * (2.5 if scared else _luck.randf_range(0.4, 1.6)), node.position.y)
				if to != null and absf(to.y - node.position.y) < 0.35:
					_leap(rat, to, node.position.distance_to(to) / (RAT_SPEED * (1.6 if scared else 1.0)))
					rat.long = maxf(rat.move, 0.01)
		skin.set_shader_parameter("gait", gait)
		skin.set_shader_parameter("phase", fmod(float(skin.get_shader_parameter("phase")) + delta * 26.0 * gait, TAU))


func _rat() -> Node3D:
	var node: Node3D = Node3D.new()
	var model: Node3D = load("res://wildlife/rat/rat.glb").instantiate()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var body: MeshInstance3D = meshes[0]
	var plain: BaseMaterial3D = body.mesh.surface_get_material(0)
	var skin := ShaderMaterial.new()
	skin.shader = load("res://wildlife/rat/rat.gdshader")
	skin.set_shader_parameter("albedo", plain.albedo_texture)
	skin.set_shader_parameter("normals", plain.normal_texture)
	skin.set_shader_parameter("phase", 0.0)
	for part: MeshInstance3D in meshes:
		part.material_override = skin
		part.visibility_range_end = 35.0
	# The model faces +Z and is small: a goblin's rats are a good size.
	model.rotation.y = PI
	model.scale = Vector3.ONE * 2.7
	node.add_child(model)
	node.set_meta("skin", skin)
	add_child(node)
	return node


func _leap(critter: Dictionary, to: Vector3, long: float) -> void:
	var node: Node3D = critter.node
	critter.from = node.position
	critter.to = to
	critter.move = long
	var way := to - node.position
	node.rotation.y = atan2(-way.x, -way.z)


func _blow(delta: float) -> void:
	_gust_left -= delta
	_gust_in -= delta
	if _gust_in <= 0.0:
		_gust_in = _luck.randf_range(12.0, 30.0)
		_gust_left = 3.5
		_wind = Vector3.RIGHT.rotated(Vector3.UP, _luck.randf_range(-0.6, 0.6))
	var want := sin(clampf(_gust_left / 3.5, 0.0, 1.0) * PI)
	gust = move_toward(gust, want, delta * 1.5)


func _move_leaves(delta: float, eye: Vector3) -> void:
	var many := _leaf_mesh.multimesh
	for leaf: Dictionary in leaves.duplicate():
		leaf.clock += delta
		if (leaf.at as Vector3).distance_to(eye) > AROUND * 1.8:
			leaves.erase(leaf)
	many.visible_instance_count = leaves.size()
	for i in leaves.size():
		var leaf: Dictionary = leaves[i]
		var t: float = leaf.clock
		var at: Vector3 = leaf.at
		var aloft: bool = at.y > leaf.floor + 0.005
		var basis := Basis(Vector3.UP, leaf.turn)
		if aloft:
			# Down it comes, rocking from side to side.
			at += (Vector3(sin(t * 2.3) * 0.35, -0.55, cos(t * 1.7) * 0.25) + _wind * (0.25 + gust * 2.2)) * delta
			basis = Basis(Vector3.UP, leaf.turn + t * 1.4) * Basis(Vector3.RIGHT, sin(t * 3.1) * 0.9)
		elif gust > 0.25:
			# A strong breath picks it up off the ground and rolls it along.
			at += _wind * gust * (1.0 + sin(leaf.turn) * 0.4) * delta * 1.6
			basis = Basis(_wind.cross(Vector3.DOWN), t * 9.0) * basis
			if gust > 0.7 and _luck.randf() < delta * 0.6:
				at.y += _luck.randf_range(0.2, 0.8)
		at.y = maxf(at.y, leaf.floor)
		leaf.at = at
		many.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * 1.5), at))
		many.set_instance_color(i, leaf.color)


func _frog() -> Node3D:
	var back := Color(0.2, 0.3, 0.1)
	var belly := Color(0.55, 0.52, 0.3)
	return _critter("frog", func(st: SurfaceTool) -> void:
		BirdMesh._blob(st, Vector3(0, 0.035, 0.01), Vector3(0.038, 0.03, 0.055), back, belly)
		BirdMesh._blob(st, Vector3(0, 0.048, -0.045), Vector3(0.03, 0.022, 0.028), back, belly)
		for side: float in [-1.0, 1.0]:
			BirdMesh._blob(st, Vector3(0.018 * side, 0.068, -0.048), Vector3.ONE * 0.011, Color(0.6, 0.45, 0.1), back, 6)
			BirdMesh._blob(st, Vector3(0.02 * side, 0.07, -0.058), Vector3.ONE * 0.004, Color.BLACK, Color.BLACK, 4)
			# Folded back legs and small front ones.
			BirdMesh._blob(st, Vector3(0.045 * side, 0.022, 0.03), Vector3(0.018, 0.016, 0.042), back.darkened(0.15), belly, 6)
			BirdMesh._blob(st, Vector3(0.052 * side, 0.006, 0.0), Vector3(0.014, 0.006, 0.032), back.darkened(0.25), back, 5)
			BirdMesh._blob(st, Vector3(0.028 * side, 0.015, -0.045), Vector3(0.009, 0.017, 0.012), back, belly, 5))


func _lizard() -> Node3D:
	var back := Color(0.3, 0.24, 0.14)
	var belly := Color(0.5, 0.42, 0.26)
	return _critter("lizard", func(st: SurfaceTool) -> void:
		BirdMesh._blob(st, Vector3(0, 0.022, 0), Vector3(0.022, 0.017, 0.07), back, belly)
		BirdMesh._blob(st, Vector3(0, 0.03, -0.09), Vector3(0.018, 0.012, 0.028), back, belly)
		BirdMesh._tri(st, Vector3(-0.014, 0.022, 0.055), Vector3(0.014, 0.022, 0.055), Vector3(0.02, 0.004, 0.22), back.darkened(0.2))
		for side: float in [-1.0, 1.0]:
			for along: float in [-0.04, 0.045]:
				BirdMesh._tri(st, Vector3(0.012 * side, 0.022, along - 0.008), Vector3(0.012 * side, 0.022, along + 0.008), Vector3(0.055 * side, 0.002, along - 0.012), back.darkened(0.3))
			BirdMesh._blob(st, Vector3(0.012 * side, 0.038, -0.095), Vector3.ONE * 0.004, Color.BLACK, Color.BLACK, 4))


## A node with one child holding the mesh, which is drawn once for each kind.
func _critter(kind: String, draw: Callable) -> Node3D:
	if not _meshes.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		draw.call(st)
		st.generate_normals()
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = 0.6
		st.set_material(material)
		_meshes[kind] = st.commit()
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _meshes[kind]
	# A little larger than life, to be seen from a goblin's height.
	body.scale = Vector3.ONE * 1.5
	body.visibility_range_end = 35.0
	node.add_child(body)
	add_child(node)
	return node


func _clear(list: Array[Dictionary]) -> void:
	for critter in list:
		(critter.node as Node3D).queue_free()
	list.clear()
