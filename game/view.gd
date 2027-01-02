extends Node3D
## Draws the world state and gives it collision. Parts collide as plain boxes, as in the
## rules, and what you see is modelled to fit them. The land collides as the surface you see.
## Only the site near the player exists as nodes; the simulation keeps running for all of them.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const GoblinNpc := preload("res://npc.gd")
const TURN_SPEED := 2.5  # Radians a second at the speed of a waterwheel.
const BELT_WHEEL := 0.14
const DRUM := 0.155  # Radius of the rope on a winch, and of a rope pulley's groove.
const SHEAVE := 0.125

var world: World
var player: Node3D
var builder
var site := ""
var nodes: Dictionary = {}  # part id -> AnimatableBody3D
var _signatures: Dictionary = {}
var _grounds: Dictionary = {}  # site -> Ground. Sites you have been to stay made.
var _scenery := Node3D.new()
var _lantern_lights: Array[OmniLight3D] = []
var _yard_grizzle: GoblinNpc = null
var _moving := Node3D.new()  # Belts, their goods and cables, laid out again every frame.
var _laid := 0
var _delta := 0.0
var _built_revision := -1
var _turned: Dictionary = {}  # Key from spin_of() -> how far those parts have turned together, in radians.
var _advanced: Dictionary = {}  # The same keys, for those already moved on this frame.
var _fanned: Dictionary = {}  # part id -> belts drawn on it so far this frame


func _ready() -> void:
	add_child(_scenery)
	add_child(_moving)


func _fill_body(body: CollisionObject3D, size: Vector3, visual: Mesh) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	if visual == null:
		return
	var mesh := MeshInstance3D.new()
	mesh.mesh = visual
	body.add_child(mesh)


func _static(parent: Node3D, box: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.transform = box.xf
	body.set_meta("tag", box.tag)
	_fill_body(body, box.half * 2.0, Models.place(box.tag, box.half * 2.0))
	parent.add_child(body)


func _place_props(site_name: String) -> void:
	var o := Geo.origin(site_name)
	var items: Array = []
	if site_name == "yard":
		items = [
			["crate", Vector3(-3.2, 0, 2.5), 18.0],
			["crate", Vector3(-3.8, 0, 1.9), -12.0],
			["barrel", Vector3(-2.6, 0, 2.1), 0.0],
			["lantern", Vector3(-3.6, 0.0, -2.5), 35.0],
			["lantern", Vector3(14.2, 0.0, 15.8), 110.0],
			["lantern", Vector3(17.7, 0.0, 12.6), -70.0],
			["crate", Vector3(17.6, 0.0, 16.4), -15.0],
			["barrel", Vector3(14.3, 0.0, 16.8), 0.0],
			["ruined_gear", Vector3(4.5, 0.0, 3.2), 25.0],
		]
	elif site_name == "quarry":
		items = [
			["sign", Vector3(-3.5, 12.0, -10.6), 12.0],
			["lantern", Vector3(-4.8, 12.0, -10.4), -20.0],
			["lantern", Vector3(-11.0, 0.0, 8.5), 40.0],
			["crate", Vector3(-10.2, 0.0, 9.2), 8.0],
			["barrel", Vector3(-9.5, 0.0, 9.0), 0.0],
			["ruined_machine", Vector3(9.5, 0.0, 7.0), -25.0],
		]
	else:
		items = [
			["lantern", Vector3(-2.0, 0, 2.0), 20.0],
			["crate", Vector3(1.8, 0, 0.8), -15.0],
			["barrel", Vector3(2.5, 0, 0.5), 0.0],
		]
	for item: Array in items:
		var mesh := MeshInstance3D.new()
		mesh.mesh = Models.prop(item[0])
		mesh.position = o + item[1]
		mesh.rotation_degrees.y = item[2]
		if item[0] == "lantern":
			var light := OmniLight3D.new()
			light.position = Vector3(0.32, 0.9, 0)
			light.light_color = Color(1.0, 0.72, 0.35)
			light.light_energy = 1.6
			light.omni_range = 8.0
			mesh.add_child(light)
			_lantern_lights.append(light)
		elif item[0] == "sign":
			var lbl := Label3D.new()
			lbl.text = "Get the iron up here.\nHow is your problem."
			lbl.position = Vector3(0, 1.05, 0.1)
			lbl.pixel_size = 0.0045
			lbl.modulate = Color(0.95, 0.9, 0.78)
			lbl.outline_size = 8
			mesh.add_child(lbl)
		_scenery.add_child(mesh)
	if site_name == "yard":
		# Timber mine-shaft frames inside the collapsed cave.
		for z: float in [12.2, 14.5, 16.8]:
			for x: float in [13.7, 18.3]:
				var post := MeshInstance3D.new()
				post.mesh = Models.part("beam", Vector3(0.24, 2.8, 0.24))
				post.position = o + Vector3(x, 1.4, z)
				_scenery.add_child(post)
			var cap := MeshInstance3D.new()
			cap.mesh = Models.part("beam", Vector3(5.0, 0.24, 0.24))
			cap.position = o + Vector3(16.0, 2.85, z)
			_scenery.add_child(cap)
		_place_trees(o, 0)
	if site_name == "quarry":
		# Stream feeding the quarry's western power takeoff and exiting south.
		var stream := MeshInstance3D.new()
		var plane := BoxMesh.new()
		plane.size = Vector3(2.4, 0.06, 38.0)
		var water := StandardMaterial3D.new()
		water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		water.albedo_color = Color(0.18, 0.48, 0.50, 0.82)
		water.roughness = 0.12
		stream.mesh = plane
		stream.material_override = water
		stream.position = o + Vector3(-19.8, 0.05, 4.0)
		_scenery.add_child(stream)
		# Vertical waterfall cascade + foam pool dropping off the western cliff shoulder.
		var fall := MeshInstance3D.new()
		var fbox := BoxMesh.new()
		fbox.size = Vector3(2.2, 12.2, 0.45)
		var foam := StandardMaterial3D.new()
		foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		foam.albedo_color = Color(0.82, 0.93, 0.95, 0.78)
		foam.roughness = 0.3
		fall.mesh = fbox
		fall.material_override = foam
		fall.position = o + Vector3(-19.8, 6.0, -10.2)
		_scenery.add_child(fall)
		var pool := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(3.6, 0.12, 3.2)
		pool.mesh = pbox
		pool.material_override = foam
		pool.position = o + Vector3(-19.8, 0.1, -9.8)
		_scenery.add_child(pool)
		# Pine/conifer trees framing the +12 m quarry cliff rim.
		_place_conifers(o)
		# Exposed iron ore outcrops on the quarry floor.
		for spot: Vector3 in [Vector3(-4.5, 0.15, -4.5), Vector3(1.5, 0.15, -6.0), Vector3(5.2, 0.15, -3.5), Vector3(-2.0, 0.15, -2.2)]:
			var ore := MeshInstance3D.new()
			ore.mesh = Models.cargo("iron_ore")
			ore.position = o + spot
			ore.scale = Vector3.ONE * 1.6
			ore.rotation_degrees.y = spot.x * 23.0
			_scenery.add_child(ore)
		_place_trees(o, 4)


func _place_trees(o: Vector3, base_idx: int) -> void:
	var spots: Array[Vector3] = []
	if base_idx == 0:
		spots = [Vector3(-18.0, 0.0, -2.5), Vector3(-14.0, 0.0, 8.0), Vector3(8.5, 0.0, -6.0), Vector3(10.5, 0.0, 3.0)]
	else:
		spots = [Vector3(-22.5, 0.0, 10.5), Vector3(-24.5, 0.0, 17.0), Vector3(-19.5, 0.0, 20.5), Vector3(14.5, 0.0, 14.0)]
	var trunk_mat := Art.material("oak_board")
	var leaf_mat := Art.material("grass")
	for i in spots.size():
		var idx := base_idx + i
		var at := o + spots[i]
		# Snap base Y to actual SDF terrain surface.
		var d: float = world.land_distance(at)
		if absf(d) < 1.5:
			at.y -= d
		var body := StaticBody3D.new()
		body.set_meta("tag", "tree:%d" % idx)
		body.position = at
		var shape := CollisionShape3D.new()
		var cyl_col := CylinderShape3D.new()
		cyl_col.radius = 0.42
		cyl_col.height = 3.2
		shape.shape = cyl_col
		shape.position.y = 1.6
		body.add_child(shape)
		# Persistent stump (always visible even after chopping).
		var stump := MeshInstance3D.new()
		var smesh := CylinderMesh.new()
		smesh.top_radius = 0.36
		smesh.bottom_radius = 0.44
		smesh.height = 0.45
		stump.mesh = smesh
		stump.material_override = trunk_mat
		stump.position.y = 0.22
		body.add_child(stump)
		# Standing trunk + layered oak crown (hidden when chopped).
		var canopy := Node3D.new()
		canopy.name = "Canopy"
		var trunk := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.24
		cyl.bottom_radius = 0.36
		cyl.height = 3.2
		trunk.mesh = cyl
		trunk.material_override = trunk_mat
		trunk.position.y = 1.6
		canopy.add_child(trunk)
		for puff: Array in [[Vector3(0, 3.6, 0), 1.65, 2.5], [Vector3(0.9, 3.2, 0.5), 1.15, 1.8], [Vector3(-0.85, 3.1, -0.45), 1.1, 1.7]]:
			var crown := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = puff[1]
			sph.height = puff[2]
			crown.mesh = sph
			crown.material_override = leaf_mat
			crown.position = puff[0]
			canopy.add_child(crown)
		body.add_child(canopy)
		_scenery.add_child(body)


func _place_conifers(o: Vector3) -> void:
	var trunk_mat := Art.material("oak_board")
	var pine_mat := StandardMaterial3D.new()
	pine_mat.albedo_color = Color(0.14, 0.27, 0.16)
	pine_mat.roughness = 0.95
	for spot: Vector3 in [Vector3(-14.0, 12.0, -16.0), Vector3(-18.0, 12.0, -13.0), Vector3(12.0, 12.0, -15.0), Vector3(17.0, 12.0, -12.0)]:
		var tree := Node3D.new()
		tree.position = o + spot
		var trunk := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.18
		tc.bottom_radius = 0.28
		tc.height = 2.6
		trunk.mesh = tc
		trunk.material_override = trunk_mat
		trunk.position.y = 1.3
		tree.add_child(trunk)
		for tier: Array in [[2.6, 1.85, 2.4], [4.1, 1.4, 2.2], [5.4, 0.9, 1.9]]:
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05
			cm.bottom_radius = tier[1]
			cm.height = tier[2]
			cone.mesh = cm
			cone.material_override = pine_mat
			cone.position.y = tier[0]
			tree.add_child(cone)
		_scenery.add_child(tree)


func _place_pickups() -> void:
	var o := Geo.origin("yard")
	var pickups: Array = [
		["dig", Vector3(16.6, 0.35, 13.2), Vector3(0, 20, 35)],
		["fill", Vector3(-6.2, 0.35, 2.8), Vector3(0, -30, 30)],
		["axe", Vector3(-4.4, 0.35, 3.2), Vector3(0, 12, -25)],
		["level", Vector3(-7.4, 0.35, 3.6), Vector3(0, 15, 25)],
		["ramp", Vector3(-8.2, 0.35, 2.2), Vector3(0, 45, 20)],
		["build", Vector3(-2.6, 0.65, 2.1), Vector3(85, 15, 0)],
	]
	for p: Array in pickups:
		var body := StaticBody3D.new()
		body.set_meta("tag", "pickup:" + p[0])
		body.position = o + p[1]
		body.rotation_degrees = p[2]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.45, 0.7, 0.45)
		shape.shape = box
		body.add_child(shape)
		var mesh := MeshInstance3D.new()
		mesh.mesh = Models.tool(p[0])
		mesh.scale = Vector3.ONE * 1.4
		body.add_child(mesh)
		_scenery.add_child(body)


func _place_npcs(site_name: String) -> void:
	var o := Geo.origin(site_name)
	var npcs: Array = []
	var voice_sys: Node = builder.voices if builder != null else null
	_yard_grizzle = null
	if site_name == "yard":
		npcs = [
			["grizzle", "quartermaster", Vector3(15.2, 0.0, 13.4), 2.6, {"skin": 1, "shirt": 1, "ears": 0.4, "nose": 0.7, "belly": 0.6, "height": 0.5, "hat": "pot", "beard": "bushy"},
				[Vector3.ZERO, Vector3(1.8, 0.0, -0.3), Vector3(1.6, 0.0, 1.4), Vector3(-0.4, 0.0, 1.2)]],
			["splinter", "scout", Vector3(-5.2, 0.0, 2.2), 1.3, {"skin": 2, "shirt": 4, "ears": 0.8, "nose": -0.3, "height": -0.4, "eyewear": "goggles", "hat": "cap"},
				[Vector3.ZERO, Vector3(2.4, 0.0, 0.6), Vector3(1.5, 0.0, 2.6), Vector3(-1.2, 0.0, 1.8)]],
			["clank", "tinker", Vector3(2.8, 0.0, 1.8), -1.1, {"skin": 0, "shirt": 3, "ears": 0.2, "nose": 0.3, "head": 0.4, "eyewear": "monocle", "hat": "bandana"},
				[Vector3.ZERO, Vector3(2.5, 0.0, -1.2), Vector3(1.2, 0.0, 2.2), Vector3(-1.5, 0.0, 0.8)]],
		]
	elif site_name == "quarry":
		npcs = [
			["grizzle", "quartermaster", Vector3(-2.5, 12.0, -11.5), 0.2, {"skin": 1, "shirt": 1, "ears": 0.4, "nose": 0.7, "belly": 0.6, "height": 0.5, "hat": "pot", "beard": "bushy"},
				[Vector3.ZERO, Vector3(3.0, 0.0, 0.0), Vector3(1.5, 0.0, -1.5), Vector3(-2.0, 0.0, -0.5)]],
			["splinter", "scout", Vector3(-15.0, 0.3, 14.5), 1.1, {"skin": 0, "shirt": 4, "eyewear": "goggles", "hat": "cap"},
				[Vector3.ZERO, Vector3(1.8, 0.0, 0.5), Vector3(0.8, 0.0, 1.8), Vector3(-1.0, 0.0, 1.0)]],
			["clank", "tinker", Vector3(-11.2, 0.3, 14.2), -0.4, {"skin": 2, "shirt": 3, "eyewear": "monocle", "hat": "bandana"},
				[Vector3.ZERO, Vector3(2.0, 0.0, -0.6), Vector3(1.2, 0.0, 1.6), Vector3(-0.8, 0.0, 0.8)]],
		]
	for entry: Array in npcs:
		var npc := GoblinNpc.new()
		var patrol: Array[Vector3] = []
		patrol.assign(entry[5])
		npc.setup(entry[0], o + entry[2], entry[3], entry[4], player, patrol, entry[1], voice_sys)
		if site_name == "yard" and entry[0] == "grizzle":
			_yard_grizzle = npc
		_scenery.add_child(npc)


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func refresh() -> void:
	var here := Geo.site_at(player.position)
	if here != site:
		site = here
		_lantern_lights.clear()
		_clear(_scenery)
		for box in Geo.static_boxes(site):
			_static(_scenery, box)
		_place_props(site)
		if site == "yard":
			_place_pickups()
			_place_npcs("yard")
		elif site == "quarry":
			_place_npcs("quarry")
		_show_ground()
		_built_revision = -1
	if _built_revision != world.revision:
		_built_revision = world.revision
		_sync_parts()
	for child in _scenery.get_children():
		var tag: String = child.get_meta("tag", "")
		if tag.begins_with("web:"):
			var gone: bool = world.harvested(int(tag.get_slice(":", 1)))
			child.visible = not gone
			child.get_child(0).disabled = gone
		elif tag.begins_with("tree:"):
			var gone: bool = world.tree_chopped(int(tag.get_slice(":", 1)))
			var canopy := child.get_node_or_null("Canopy") as Node3D
			if canopy != null:
				canopy.visible = not gone
			child.get_child(0).disabled = gone
		elif tag.begins_with("pickup:") and builder != null:
			var item_key := tag.get_slice(":", 1)
			var taken: bool = builder.build_unlocked if item_key == "build" else (item_key in builder.unlocked_tools)
			child.visible = not taken
			child.get_child(0).disabled = taken
	if site == "yard" and _yard_grizzle != null and is_instance_valid(_yard_grizzle) and builder != null and builder.tutorial_step >= 2:
		_yard_grizzle.lead_to(Vector3(0.4, 0.0, -7.2))


func _show_ground() -> void:
	for other: String in _grounds:
		_grounds[other].visible = other == site
	if not _grounds.has(site):
		_grounds[site] = Ground.new(world, site)
		add_child(_grounds[site])


func _sync_parts() -> void:
	var wanted: Dictionary = {}
	for id in world.ids():
		var spec := world.part(id)
		if Geo.site_at(World.base_of(spec).origin) == site:
			wanted[id] = "%s %s %s %s" % [spec.k, World.size_of(spec), spec.p, spec.silk]
	for id: int in nodes.keys():
		if wanted.get(id) != _signatures.get(id):
			var old: Node = nodes[id]
			remove_child(old)
			old.queue_free()
			nodes.erase(id)
			_signatures.erase(id)
	for id: int in wanted:
		if not nodes.has(id):
			var spec := world.part(id)
			var body := AnimatableBody3D.new()
			body.transform = world.pose(id)
			body.set_meta("part_id", id)
			var halves := Models.halves(spec.k, spec.silk, World.size_of(spec))
			_fill_body(body, World.size_of(spec), Models.part(spec.k, World.size_of(spec), spec.silk) if halves.is_empty() else halves[0])
			if not halves.is_empty():
				var moving := MeshInstance3D.new()
				moving.name = "Moving"
				moving.mesh = halves[1]
				body.add_child(moving)
			if not spec.k in ["beam", "deck", "hinge", "pulley", "clutch", "sheave", "gear", "bevel", "shaft", "joint", "lever", "trip", "governor", "linkage", "timer"]:
				var label := Label3D.new()
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				label.font_size = 40
				label.pixel_size = 0.005
				label.outline_size = 10
				label.position.y = World.size_of(spec).y / 2.0 + 0.3
				label.name = "Status"
				label.visibility_range_begin = 3.5  # Any closer, and the crosshair says it instead.
				body.add_child(label)
			if spec.k in ["deck", "miner", "crusher", "smelter", "chest"] and world.mover_of(id) == 0 and not spec.get("up", false):
				_add_support_legs(body, world.pose(id), World.size_of(spec))
			add_child(body)
			nodes[id] = body
			_signatures[id] = wanted[id]


func _add_support_legs(body: Node3D, xf: Transform3D, sz: Vector3) -> void:
	for sx: float in [-0.42, 0.42]:
		for sz_f: float in [-0.42, 0.42]:
			var local_top := Vector3(sz.x * sx, -sz.y * 0.5, sz.z * sz_f)
			var world_top := xf * local_top
			var dist := world.land_distance(world_top)
			if dist <= 0.08:
				continue
			var drop := 0.0
			while drop < 2.2:
				drop += 0.25
				if world.land_distance(world_top + Vector3.DOWN * drop) <= 0.0:
					break
			if drop >= 0.15 and drop <= 2.2 and world.land_distance(world_top + Vector3.DOWN * drop) <= 0.05:
				var leg_h := drop + 0.15
				var leg := MeshInstance3D.new()
				leg.mesh = Models.part("beam", Vector3(0.18, leg_h, 0.18))
				leg.position = local_top + Vector3.DOWN * (leg_h * 0.5 - 0.05)
				body.add_child(leg)


func _physics_process(_delta: float) -> void:
	refresh()
	var remade := world.take_remade()
	for ground: Ground in _grounds.values():
		ground.remake(remade, player.position)
	for id: int in nodes:
		var body: AnimatableBody3D = nodes[id]
		var target := world.pose(id)
		if not body.global_transform.is_equal_approx(target):
			body.global_transform = target
		var label := body.get_node_or_null("Status") as Label3D
		if label != null:
			var kind: String = world.part(id).k
			var s := world.state(id)
			label.global_position = target.origin + Vector3.UP * (World.size_of(world.part(id)).y / 2.0 + 0.3)
			label.text = World.title(kind) if s.status == "" else "%s: %s" % [World.title(kind), s.status]


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in _lantern_lights.size():
		var light := _lantern_lights[i]
		if is_instance_valid(light):
			light.light_energy = 1.5 + sin(t * 7.3 + i * 2.1) * 0.14 + cos(t * 13.1 + i) * 0.08
	_laid = 0
	_advanced.clear()
	_delta = delta
	_fanned.clear()
	for id: int in nodes:
		var spec := world.part(id)
		if spec.is_empty():
			continue
		if spec.from != 0 and not world.part(spec.from).is_empty():
			if spec.k == "joint":
				_driveshaft(spec.from, id)
			else:
				_belt(spec.from, id)
		for source: int in spec.rods:
			_rod(source, id)
		if spec.k in ["wheel", "gear", "bevel", "shaft", "joint", "governor"]:
			var axle := Vector3.BACK if spec.k in ["wheel", "gear", "bevel"] else Vector3.RIGHT
			nodes[id].get_child(1).basis = Basis(axle, _angle(id))
		elif spec.k in ["lever", "trip", "linkage", "timer"]:
			_logic(id, spec, delta)
		elif spec.k == "hinge" and not world.state(id).free:
			_lay(Models.fitting("bolt"), world.pose(id))
		elif spec.k == "clutch":
			var out: bool = world.state(id).goal != 0
			var lever: Node3D = nodes[id].get_node("Moving")
			lever.position.x = move_toward(lever.position.x, 0.07 if out else 0.0, delta * 0.3)
		if spec.k in ["winch", "ram", "sheave"]:
			_rope(id, spec)
		elif spec.k in World.FEEDS and not world.part(spec.to).is_empty():
			_conveyor(id, spec)
	for i in range(_laid, _moving.get_child_count()):
		_moving.get_child(i).visible = false


## How far a part has turned about its own axle.
func _angle(id: int) -> float:
	var spin := world.spin_of(id)
	var key := int(spin[0])
	if not _advanced.has(key):
		_advanced[key] = true
		_turned[key] = _turned.get(key, 0.0) + spin[3] * TURN_SPEED * _delta
	return fmod(spin[2] + spin[1] * _turned[key], TAU * 1000.0)


## Moves the handle of a lever, the plate of a trip and so on to where the rules say it is.
func _logic(id: int, spec: Dictionary, delta: float) -> void:
	var state := world.state(id)
	var moving: Node3D = nodes[id].get_node("Moving")
	var to := 1.0 if state.goal != 0 else 0.0
	match spec.k:
		"lever": moving.rotation.z = move_toward(moving.rotation.z, lerpf(0.5, -0.5, to), delta * 6.0)
		"linkage": moving.rotation.z = move_toward(moving.rotation.z, lerpf(0.35, -0.35, to), delta * 5.0)
		"trip": moving.position.y = move_toward(moving.position.y, -0.03 * to, delta * 0.3)
		"timer": moving.rotation.z = PI * state.t / spec.set


## The rod by which one part pulls another. It slides along when pulled.
func _rod(from: int, to: int) -> void:
	if world.part(from).is_empty():
		return
	var a := _rod_end(from)
	var b := _rod_end(to)
	var pulled := (a - b).normalized() * (0.1 if world.rod_is_pulled(from, to) else 0.0)
	_run("pull_rod", a + pulled, b + pulled)
	for at: Vector3 in [a, b]:
		_lay(Models.fitting("rod_end"), Transform3D(_facing(b - a), at + pulled))


## Just clear of the top of most parts, so that rods don't run through them.
func _rod_end(id: int) -> Vector3:
	var pose := world.pose(id)
	match world.part(id).k:
		"lever": return pose.origin + Vector3.DOWN * 0.1
		"linkage": return pose.origin + Vector3.UP * 0.1
		"clutch": return pose * Vector3(0.03, 0.27, 0.15)
		"trip", "hinge": return pose.origin
	return pose.origin + Vector3.UP * World.size_of(world.part(id)).y * 0.5


## A driveshaft between two universal joints, with a fork on each end of it.
func _driveshaft(from: int, to: int) -> void:
	var a := world.pose(from)
	var b := world.pose(to)
	if a.origin.distance_to(b.origin) < 0.1:
		return
	var along := _facing(b.origin - a.origin)
	var way := 1.0 if along.z.dot(a.basis.x) >= 0.0 else -1.0
	var turn := Basis(along.z, _angle(from) * way) * along
	var length := a.origin.distance_to(b.origin)
	_lay(Models.run("driveshaft"), Transform3D(turn.scaled_local(Vector3(1, 1, length)), a.origin))
	_lay(Models.fitting("yoke"), Transform3D(turn, a.origin))
	_lay(Models.fitting("yoke"), Transform3D(turn * Basis(Vector3.UP, PI), b.origin))


func _conveyor(id: int, spec: Dictionary) -> void:
	var a := world.pose(id).origin + Vector3.UP * 0.5
	var b := world.pose(spec.to).origin + Vector3.UP * 0.5
	if "bin" in [spec.k, world.part(spec.to).k] and a.distance_to(b) > 3.3:
		return  # A bin tips its ore out once it is near enough.
	_run("belt", a, b)
	var length := maxf(a.distance_to(b), 0.01)
	for travelled: float in world.state(id).belt:
		_lay(Models.cargo("iron_ingot" if spec.k == "smelter" else "iron_ore"), Transform3D(_facing(b - a), a.lerp(b, travelled / length)))


## A winch's rope over its pulleys to what it holds, or the rod of a ram.
func _rope(id: int, spec: Dictionary) -> void:
	var line := world.line(id)
	if spec.k == "ram":
		if line.size() == 2:
			_run("rod", line[0], line[1])
			_lay(Models.fitting("hook"), Transform3D(Basis.IDENTITY, line[1]))
		return
	if line.is_empty():
		return  # A rope pulley on a winch's rope is drawn with that.
	var kind := "spider_silk" if spec.silk else "rope"
	var length := 0.0
	for i in range(1, line.size()):
		length += line[i].distance_to(line[i - 1])
	var start := line[0]
	if spec.k == "winch":
		var drum: Node3D = nodes[id].get_node("Moving")
		drum.transform = Transform3D(Basis(Vector3.BACK, length / DRUM), Vector3(0, 0.02, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0))
		if line.size() > 1:
			# Off the side of the drum, not out of its middle.
			start += world.pose(id).basis.z.cross(line[1] - line[0]).normalized() * DRUM
	for i in range(1, line.size()):
		if i == line.size() - 1:
			_run(kind, start, line[i])
			break
		# In on one side of the pulley's wheel, around it, and off the other.
		var back := (start - line[i]).normalized()
		var on := (line[i + 1] - line[i]).normalized()
		var outside := -(back + on)
		if outside.length() < 0.05:
			outside = Vector3.UP
		var enter := (outside - back * outside.dot(back)).normalized()
		var leave := (outside - on * outside.dot(on)).normalized()
		_run(kind, start, line[i] + enter * SHEAVE)
		var from := line[i] + enter * SHEAVE
		for step in range(1, 7):
			var to := line[i] + enter.slerp(leave, step / 6.0) * SHEAVE
			_run(kind, from, to)
			from = to
		start = from
	var slings := world.slings(id)
	if not slings.is_empty():
		_lay(Models.fitting("hook"), Transform3D(Basis.IDENTITY, line[-1]))
	for corner in slings:
		_run(kind, line[-1], corner)


## A belt from one part's wheel to another's. It runs while the source turns.
func _belt(from: int, to: int) -> void:
	var a := world.pose(from)
	var b := world.pose(to)
	var across := (b.origin - a.origin).cross(Vector3.UP)
	across = a.basis.x if across.length() < 0.05 else across.normalized()
	var start := _belt_end(from, a, across, b.origin)
	var end := _belt_end(to, b, across, a.origin)
	if start.distance_to(end) < 0.1:
		return
	var along := _facing(end - start)
	var axle := Vector3.BACK if world.part(from).k in ["wheel", "gear", "bevel"] else Vector3.RIGHT
	var turned := _angle(from) * (-1.0 if (a.basis * axle).dot(along.x) < -0.01 else 1.0)
	var phase := turned * BELT_WHEEL
	var turn := Basis(along.x, turned) * along
	for at: Vector3 in [start, end]:
		_lay(Models.fitting("belt_wheel"), Transform3D(turn, at))
	var rim := along.y * 0.145
	_run("strap", start + rim, end + rim)
	_run("strap", end - rim, start - rim)
	var length := start.distance_to(end)
	var offset := fposmod(phase, 1.0)
	for i in ceili(length):
		if i + offset < length:
			_lay(Models.fitting("lace"), Transform3D(along, start + rim + along.z * (i + offset)))
			_lay(Models.fitting("lace"), Transform3D(along, end - rim - along.z * (i + offset)))


## Where a belt meets a part: on its near side, next to any other belts there.
func _belt_end(id: int, pose: Transform3D, across: Vector3, towards: Vector3) -> Vector3:
	var kind: String = world.part(id).k
	var nth: int = _fanned.get(id, 0)
	_fanned[id] = nth + 1
	match kind:
		"shaft":
			# Around the nearest bit of the shaft, so that it runs straight across.
			var room := maxf(World.size_of(world.part(id)).x / 2.0 - 0.1, 0.0)
			var along := clampf((towards - pose.origin).dot(pose.basis.x) + 0.11 * nth, -room, room)
			return pose.origin + pose.basis.x * along
		"pulley":
			return pose.origin + across * (0.11 * ((nth + 1) / 2) * (1 if nth % 2 else -1))
		"clutch":
			var side := 1.0 if nth > 0 else -1.0  # Its own belt is drawn when its turn comes.
			if (towards - pose.origin).dot(pose.basis.x) != 0.0:
				side = signf((towards - pose.origin).dot(pose.basis.x))
			return pose.origin + pose.basis.x * side * 0.32
		"wheel":
			var side := signf((towards - pose.origin).dot(pose.basis.z))
			return pose.origin + pose.basis.z * (1.0 if side == 0.0 else side) * (0.36 + 0.12 * nth)
	var half := World.size_of(world.part(id)) / 2.0
	var out := absf(across.dot(pose.basis.x)) * half.x + absf(across.dot(pose.basis.y)) * half.y + absf(across.dot(pose.basis.z)) * half.z
	return pose.origin + across * (out + 0.1)


## Turns z along a direction, keeping y as upright as it can.
func _facing(along: Vector3) -> Basis:
	var z := along.normalized()
	var x := (Vector3.UP if absf(z.y) < 0.99 else Vector3.RIGHT).cross(z).normalized()
	return Basis(x, z.cross(x), z)


## Lays lengths of belt, rope or rod end to end, each squeezed a little to fit.
func _run(kind: String, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	if length < 0.05:
		return
	var count := maxi(1, roundi(length))
	var basis_along := _facing(b - a)
	basis_along.z *= length / count
	for i in count:
		_lay(Models.run(kind), Transform3D(basis_along, a.lerp(b, float(i) / count)))


func _lay(mesh: Mesh, at: Transform3D) -> void:
	if _laid == _moving.get_child_count():
		_moving.add_child(MeshInstance3D.new())
	var node: MeshInstance3D = _moving.get_child(_laid)
	node.mesh = mesh
	node.transform = at
	node.visible = true
	_laid += 1
