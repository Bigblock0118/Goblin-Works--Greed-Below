extends Node3D
## Draws the world state and gives it collision. Parts collide as plain boxes, as in the
## rules, and what you see is modelled to fit them. The land collides as the surface you see.
## Only the site near the player exists as nodes; the simulation keeps running for all of them.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const GoblinNpc := preload("res://npc.gd")
const GoblinSocial := preload("res://goblin_social.gd")
const RailsView := preload("res://rails_view.gd")
const HaulerView := preload("res://hauler_view.gd")
const JAM_SEEN_FROM := 25.0  # Metres from which Clank notices a jam in the yard.
const WORKER_JOBS := {"cranking": "crank", "stoking": "stoke", "watching": "watch", "waiting": "wait", "destination": "wait",
		"nothing": "ponder", "target": "ponder", "idle": "wait", "can't": "shrug", "scared": "cower"}  # By how its status starts.
const TURN_SPEED := 2.5  # Radians a second at the speed of a waterwheel.
const BELT_WHEEL := 0.14
const DRUM := 0.155  # Radius of the rope on a winch, and of a rope pulley's groove.
const SHEAVE := 0.125

var world: World
var player: Node3D
var look_from := Vector3.INF  # Shows this place instead of the player's, for the main menu.
var builder
var site := ""
var nodes: Dictionary = {}  # part id -> AnimatableBody3D
var _signatures: Dictionary = {}
var _ground: Ground  # The whole valley, made around the player as they go.
var _scenery := Node3D.new()
var _lantern_lights: Array[OmniLight3D] = []
var _incident_labels: Array[Label3D] = []
var _worker_nodes: Dictionary = {}  # worker_id -> StaticBody3D
var _yard_grizzle: GoblinNpc = null
var social := GoblinSocial.new()
var _was_powered: Dictionary = {}  # part id -> whether it was running last frame
var _npcs: Dictionary = {}  # npc id -> GoblinNpc, for the site on show
var _seen_step := -1  # The tutorial step last frame.
var _seen_delivered := -1
var _rails := RailsView.new()
var _moving := Node3D.new()  # Belts, their goods and cables, laid out again every frame.
var _laid := 0
var _delta := 0.0
var _built_revision := -1
var _turned: Dictionary = {}  # Key from spin_of() -> how far those parts have turned together, in radians.
var _advanced: Dictionary = {}  # The same keys, for those already moved on this frame.
var _fanned: Dictionary = {}  # part id -> belts drawn on it so far this frame
var _smelter_smoke: Dictionary = {}  # part id -> CPUParticles3D
var _banner_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _mist_mat: StandardMaterial3D
var _spark_mat: StandardMaterial3D
var _was_blocked: Dictionary = {}  # part id -> bool
var _tree_shudder: Dictionary = {}  # tree idx -> shudder timer
var _falling_trees: Dictionary = {}  # tree idx -> {node, axis, t}
var _seen_felled: Dictionary = {}  # tree idx -> bool (for co-op fall animation)
var _log_shudder: Dictionary = {}  # tree*8+seg -> shudder timer
var _log_nodes: Dictionary = {}  # tree*8+seg -> StaticBody3D
var _pings: Array[Dictionary] = []  # {node, life}


func _ready() -> void:
	add_child(_scenery)
	add_child(_moving)
	add_child(_rails)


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


func _get_banner_mat() -> ShaderMaterial:
	if _banner_mat == null:
		_banner_mat = ShaderMaterial.new()
		_banner_mat.shader = load("res://art/banner.gdshader")
		var canvas_mat: BaseMaterial3D = Art.material("canvas")
		_banner_mat.set_shader_parameter("cloth_albedo", canvas_mat.albedo_texture)
	return _banner_mat


func _get_water_mat() -> ShaderMaterial:
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = load("res://art/water.gdshader")
		_water_mat.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
	return _water_mat


func _make_puff_particles(at: Vector3, is_mist: bool, amount: int) -> CPUParticles3D:
	if not is_mist:
		return SiteFx.smoke(at, amount)
	if _mist_mat == null:
		_mist_mat = StandardMaterial3D.new()
		_mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_mist_mat.albedo_color = Color(0.50, 0.55, 0.57, 0.20)
	var p := CPUParticles3D.new()
	p.mesh = Models.smoke_puff()
	p.material_override = _mist_mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = amount
	p.lifetime = 2.6
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.6
	p.direction = Vector3(0.0, 1.0, 0.25).normalized()
	p.spread = 48.0
	p.gravity = Vector3(0.0, 0.25, 0.0)
	p.initial_velocity_min = 0.55
	p.initial_velocity_max = 1.35
	p.scale_amount_min = 1.4
	p.scale_amount_max = 3.2
	p.angular_velocity_min = -18.0
	p.angular_velocity_max = 18.0
	return p


func _make_banner_cloth() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: int = 4
	var rows: int = 6
	var w: float = 0.88
	var h: float = 1.85
	for r in rows:
		for c in cols:
			var u0: float = float(c) / float(cols)
			var u1: float = float(c + 1) / float(cols)
			var v0: float = float(r) / float(rows)
			var v1: float = float(r + 1) / float(rows)
			var drop00: float = (1.0 - absf(u0 - 0.5) * 1.6) * 0.22 if r == 0 else 0.0
			var drop10: float = (1.0 - absf(u1 - 0.5) * 1.6) * 0.22 if r == 0 else 0.0
			var p00 := Vector3((u0 - 0.5) * w, 1.08 + v0 * h + drop00, 0.08)
			var p10 := Vector3((u1 - 0.5) * w, 1.08 + v0 * h + drop10, 0.08)
			var p11 := Vector3((u1 - 0.5) * w, 1.08 + v1 * h, 0.08)
			var p01 := Vector3((u0 - 0.5) * w, 1.08 + v1 * h, 0.08)
			var verts: Array[Vector3] = [p00, p10, p11, p00, p11, p01]
			var uvs: Array[Vector2] = [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1)]
			for i in 6:
				st.set_normal(Vector3.BACK)
				st.set_uv(uvs[i])
				st.add_vertex(verts[i])
	var mesh: ArrayMesh = st.commit()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _get_banner_mat()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _build_yard_water(o: Vector3) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(9.5, 11.5)
	var water := MeshInstance3D.new()
	water.name = "CampMillStream"
	water.mesh = plane
	water.material_override = _get_water_mat()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = o + Vector3(18.75, -0.18, -20.75)
	_scenery.add_child(water)


func _build_quarry_water(o: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slices: Array = [
		[-34.0, 11.45, 2.0, 0.22],
		[-26.0, 11.45, 2.0, 0.20],
		[-18.0, 11.42, 2.0, 0.28],
		[-13.0, 11.35, 1.6, 0.58],
		[-11.8, 10.95, 1.10, 0.88],
		[-11.2, 9.50, 0.95, 0.96],
		[-10.8, 7.20, 1.05, 0.98],
		[-10.5, 4.60, 1.20, 0.98],
		[-10.2, 2.00, 1.40, 0.96],
		[-9.9, 0.20, 1.90, 0.95],
		[-9.2, -0.26, 2.60, 0.82],
		[-7.2, -0.30, 3.10, 0.52],
		[-3.5, -0.30, 2.75, 0.28],
		[4.0, -0.30, 2.70, 0.18],
		[14.0, -0.30, 2.75, 0.20],
		[24.0, -0.30, 2.80, 0.22],
		[35.0, -0.30, 2.85, 0.24],
	]
	var cols: int = 4
	var v_acc: float = 0.0
	for si in slices.size() - 1:
		var a: Array = slices[si]
		var b: Array = slices[si + 1]
		var seg_len: float = Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1])).length()
		var v0: float = v_acc * 0.22
		var v1: float = (v_acc + seg_len) * 0.22
		v_acc += seg_len
		var pa := Vector3(-20.2, float(a[1]), float(a[0]))
		var pb := Vector3(-20.2, float(b[1]), float(b[0]))
		var along := (pb - pa).normalized()
		var nrm := Vector3.RIGHT.cross(along).normalized()
		if nrm.y < 0.0 and nrm.z < 0.0:
			nrm = -nrm
		for ci in cols:
			var u0: float = float(ci) / float(cols)
			var u1: float = float(ci + 1) / float(cols)
			var x0a: float = lerpf(-float(a[2]), float(a[2]), u0)
			var x1a: float = lerpf(-float(a[2]), float(a[2]), u1)
			var x0b: float = lerpf(-float(b[2]), float(b[2]), u0)
			var x1b: float = lerpf(-float(b[2]), float(b[2]), u1)
			var q00 := Vector3(-20.2 + x0a, float(a[1]), float(a[0]))
			var q10 := Vector3(-20.2 + x1a, float(a[1]), float(a[0]))
			var q11 := Vector3(-20.2 + x1b, float(b[1]), float(b[0]))
			var q01 := Vector3(-20.2 + x0b, float(b[1]), float(b[0]))
			var ca := Color(float(a[3]), 0.0, 0.0, 1.0)
			var cb := Color(float(b[3]), 0.0, 0.0, 1.0)
			var verts: Array[Vector3] = [q00, q10, q11, q00, q11, q01]
			var uvs: Array[Vector2] = [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1)]
			var cols_v: Array[Color] = [ca, ca, cb, ca, cb, cb]
			for i in 6:
				st.set_normal(nrm)
				st.set_color(cols_v[i])
				st.set_uv(uvs[i])
				st.add_vertex(verts[i])
	var mesh: ArrayMesh = st.commit()
	var water := MeshInstance3D.new()
	water.name = "QuarryWater"
	water.mesh = mesh
	water.material_override = _get_water_mat()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = o
	_scenery.add_child(water)
	_scenery.add_child(_make_puff_particles(o + Vector3(-20.2, 0.4, -9.4), true, 16))
	_add_brook_rocks(o)


## Boulders along the banks and beside the falls, and gravel breaking the surface. They are
## only for looks, and the middle of the brook is left clear for waterwheels.
func _add_brook_rocks(o: Vector3) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 41
	for spot: Array in [
		[Vector3(-16.9, -0.35, -8.5), 15.0, 1.0],
		[Vector3(-23.4, -0.15, -7.8), 110.0, 1.0],
		[Vector3(-17.1, -0.45, -1.5), -35.0, 0.8],
		[Vector3(-23.5, -0.10, 6.2), 75.0, 1.0],
		[Vector3(-17.2, -0.45, 16.0), 40.0, 1.0],
		[Vector3(-22.6, -0.55, -10.2), 200.0, 0.9],
		[Vector3(-18.0, -0.55, -10.4), 300.0, 0.9],
		[Vector3(-23.2, -0.55, 18.0), 150.0, 0.9],
		[Vector3(-22.4, -0.6, 27.0), 20.0, 1.1],
		[Vector3(-18.3, -0.6, -22.0), 60.0, 0.8],
	]:
		var bnode := MeshInstance3D.new()
		bnode.mesh = Models.prop("river_boulders")
		bnode.position = o + spot[0]
		bnode.rotation_degrees.y = spot[1]
		bnode.scale = Vector3.ONE * float(spot[2])
		_scenery.add_child(bnode)
	var kit := Shapes.new(43)
	kit.stone(Vector3.ZERO, Vector3(0.5, 0.5, 0.45), "loose_rock", 0.35, 0.2, Basis.IDENTITY, 5)
	var stone := kit.build()
	var spots: Array[Transform3D] = []
	var turned := func(at: Vector3, size: Vector3) -> void:
		var turn := Basis.from_euler(Vector3(luck.randf_range(-0.4, 0.4), luck.randf() * TAU, luck.randf_range(-0.4, 0.4)))
		spots.append(Transform3D(turn.scaled_local(size), o + at))
	# Stones in the shallows at both banks, and a few out in the current.
	for i in 150:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := -20.2 + side * luck.randf_range(1.5, 2.9)
		if i % 11 == 0:
			x = -20.2 + luck.randf_range(-1.1, 1.1)
		var size := luck.randf_range(0.25, 0.75) * (0.6 if i % 11 == 0 else 1.0)
		turned.call(Vector3(x, -0.31 + luck.randf_range(-0.06, 0.08), luck.randf_range(-9.5, 33.0)), Vector3(size, size * 0.7, size))
	# Rough shoulders of rock either side of the falls.
	for i in 16:
		var side := -1.0 if i % 2 == 0 else 1.0
		var high := (i / 2) * 1.4 + luck.randf_range(-0.5, 0.5)
		var size := luck.randf_range(0.8, 2.3)
		turned.call(Vector3(-20.2 + side * luck.randf_range(1.25, 2.0) + side * size * 0.2, high, -11.35 + (1.0 - high / 10.5) * 0.9), Vector3(size, size * luck.randf_range(0.8, 1.6), size * 0.75))
	for place: Transform3D in spots:
		var node := MeshInstance3D.new()
		node.mesh = stone
		node.transform = place
		_scenery.add_child(node)


## Stores stacked out of the way: [cluster, where from the site's middle, yaw].
const SITE_STORES := {
	"yard": ["stores", Vector3(22.4, 0.0, -12.0), 0.0],
	"quarry": ["stores", Vector3(-10.4, 0.0, 25.6), 40.0],
}


func _place_props(site_name: String) -> void:
	var o := Geo.origin(site_name)
	if SITE_STORES.has(site_name):
		var store: Array = SITE_STORES[site_name]
		var group := SiteProps.cluster(store[0], 0)
		group.position = o + store[1]
		group.rotation_degrees.y = store[2]
		_scenery.add_child(group)
	var items: Array = []
	if site_name == "yard":
		items = [
			["crate", Vector3(-3.2, 0, 2.5), 18.0],
			["crate", Vector3(-3.8, 0, 1.9), -12.0],
			["barrel", Vector3(-2.6, 0, 2.1), 0.0],
			["lantern", Vector3(-3.6, 0.0, -2.5), 35.0, true],
			# Collapsed Chamber & Tutorial Canyon lights (well lit).
			["lantern", Vector3(14.5, 0.0, 17.8), 120.0, true],
			["lantern", Vector3(18.0, 0.0, 14.8), -75.0, true],
			["lantern", Vector3(17.9, 0.0, 9.2), -90.0, true],
			["lantern", Vector3(17.9, 0.0, 4.6), -90.0, true],
			["lantern", Vector3(14.5, 0.0, -0.4), 90.0, true],
			["lantern", Vector3(15.2, 0.0, -8.2), 30.0, true],
			["lantern", Vector3(18.6, 0.0, -8.3), -120.0, true],
			["crate", Vector3(17.9, 0.0, 18.0), -15.0],
			["barrel", Vector3(14.4, 0.0, 18.2), 0.0],
			["ruined_gear", Vector3(4.5, 0.0, 3.2), 25.0],
			["chop_stump", Vector3(14.9, 0.0, 8.8), 12.0],
			["brazier_pot", Vector3(14.3, 0.0, -10.8), 25.0],
			["incident_board", Vector3(12.8, 0.0, -12.6), 35.0],
			["banner", Vector3(14.0, 0.0, -14.8), 18.0],
			["banner", Vector3(18.4, 0.0, -14.8), -20.0],
			["stone_wall", Vector3(16.3, -1.75, -3.72), 0.0],
			["stone_wall", Vector3(16.3, -1.75, -5.88), 0.0],
			["stone_wall", Vector3(-14.5, 0.0, -11.5), 12.0],
		]
		if world == null or not bool(world.stock().get("gated", false)):
			# What the ready-made tools lie on. A campaign has none.
			items += [
				["crate", Vector3(17.0, 0.0, 15.2), 14.0],
				["rubble_pile", Vector3(17.1, 0.0, 15.4), 20.0],
				["crate", Vector3(14.8, 0.0, 4.9), -8.0],
				["crate", Vector3(17.2, 0.0, -1.4), -10.0],
			]
	elif site_name == "quarry":
		items = [
			["sign", Vector3(-3.5, 12.0, -10.6), 12.0],
			["lantern", Vector3(-4.8, 12.0, -10.4), -20.0, false],
			["lantern", Vector3(-11.0, 0.0, 8.5), 40.0, true],
			["crate", Vector3(-10.2, 0.0, 9.2), 8.0],
			["barrel", Vector3(-9.5, 0.0, 9.0), 0.0],
			["ruined_machine", Vector3(9.5, 0.0, 7.0), -25.0],
			["brazier_pot", Vector3(-13.8, 0.3, 12.5), 35.0],
			["incident_board", Vector3(-12.4, 0.3, 16.5), 42.0],
			["banner", Vector3(-15.5, 0.3, 8.2), 15.0],
			["banner", Vector3(-1.5, 12.0, -10.5), 0.0],
			["stone_wall", Vector3(-14.8, 0.0, 6.2), 0.0],
			["stone_wall", Vector3(18.5, 0.0, -9.2), -20.0],
			["scaffold", Vector3(-11.2, 0.0, -9.2), 0.0],
			["scaffold", Vector3(16.8, 0.0, -7.8), -35.0],
			["distant_castle", Vector3(42.0, 24.5, -74.0), -28.0],
		]
	elif site_name == "grove":
		items = [
			["lantern", Vector3(-2.0, 0, 2.0), 20.0, false],
			["crate", Vector3(1.8, 0, 0.8), -15.0],
			["barrel", Vector3(2.5, 0, 0.5), 0.0],
			["brazier_pot", Vector3(-3.8, 0.0, 3.6), 15.0],
			["banner", Vector3(-4.2, 0.0, -2.2), 18.0],
		]
	elif site_name == "marsh":
		items = [
			["ruined_machine", Vector3(8.5, 0.6, 2.0), -30.0],
			["crate", Vector3(-4.0, 0.6, -2.5), 14.0],
			["lantern", Vector3(-2.5, 0.6, 2.0), 35.0, true],
			["brazier_pot", Vector3(2.0, 0.6, 0.0), 0.0],
			["scaffold", Vector3(16.0, 0.0, 6.0), 20.0],
		]
	elif site_name == "mountain":
		items = [
			["ruined_gear", Vector3(-6.0, 0.0, 4.0), 15.0],
			["scaffold", Vector3(-12.0, 0.0, -8.0), 0.0],
			["lantern", Vector3(3.0, 0.0, 2.0), -25.0, true],
			["brazier_pot", Vector3(0.0, 0.0, 4.0), 20.0],
			["banner", Vector3(-8.0, 0.0, 6.0), 10.0],
		]
	elif site_name == "cavern":
		items = [
			["lantern", Vector3(-3.0, -4.0, 2.0), 40.0, true],
			["brazier_pot", Vector3(2.0, -4.0, -2.0), 0.0],
			["ruined_gear", Vector3(6.0, -4.0, 4.0), -18.0],
		]
	elif site_name == "workshop":
		items = [
			["ruined_machine", Vector3(-6.5, 0.0, -3.5), 12.0],
			["stone_wall", Vector3(-10.0, 0.0, 0.0), 90.0],
			["banner", Vector3(-4.0, 0.0, 5.0), 0.0],
			["brazier_pot", Vector3(3.5, 0.0, 3.5), 25.0],
			["lantern", Vector3(-2.5, 0.0, -2.5), -35.0, true],
		]
	else:
		items = [
			["lantern", Vector3(-2.0, 0, 2.0), 20.0, false],
			["crate", Vector3(1.8, 0, 0.8), -15.0],
		]
	for item: Array in items:
		var kind: String = item[0]
		if kind == "brazier_pot":
			var body := StaticBody3D.new()
			body.set_meta("tag", "brazier")
			body.position = o + item[1]
			body.rotation_degrees.y = item[2]
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.0, 1.4, 1.0)
			shape.shape = box
			shape.position.y = 0.7
			body.add_child(shape)
			var mesh := MeshInstance3D.new()
			mesh.mesh = Models.prop(kind)
			body.add_child(mesh)
			var fire := OmniLight3D.new()
			fire.position = Vector3(0.0, 0.45, 0.0)
			fire.light_color = Color(1.0, 0.62, 0.24)
			fire.light_energy = 2.0
			fire.omni_range = 9.0
			fire.set_meta("base_energy", 2.0)
			body.add_child(fire)
			_lantern_lights.append(fire)
			body.add_child(SiteFx.smoke(Vector3(0.0, 1.15, 0.0), 10))
			body.add_child(SiteFx.flame(Vector3(0.0, 0.88, 0.0)))
			_scenery.add_child(body)
			continue
		var holder: Node3D = _make_prop_body(kind)
		holder.position = o + item[1]
		holder.rotation_degrees.y = item[2]
		if kind in ["barrel", "crate"]:
			holder.add_child(SiteProps.model(kind))
		else:
			var mesh := MeshInstance3D.new()
			mesh.mesh = Models.prop(kind)
			holder.add_child(mesh)
		if kind == "lantern":
			var bright: bool = bool(item[3]) if item.size() > 3 else false
			var light := OmniLight3D.new()
			light.position = Vector3(0.32, 0.9, 0)
			light.light_color = Color(1.0, 0.72, 0.35)
			light.light_energy = 1.65 if bright else 0.55
			light.omni_range = 8.5 if bright else 4.5
			light.set_meta("base_energy", light.light_energy)
			holder.add_child(light)
			_lantern_lights.append(light)
		elif kind == "banner":
			holder.add_child(_make_banner_cloth())
		elif kind == "sign":
			var lbl := Label3D.new()
			lbl.text = "Get the iron up here.\nHow is your problem."
			lbl.font = Art.ui_font()
			lbl.position = Vector3(0, 1.05, 0.10)
			lbl.pixel_size = 0.0040
			lbl.modulate = Color(0.93, 0.86, 0.70)
			lbl.outline_modulate = Color(0.14, 0.09, 0.04)
			lbl.outline_size = 8
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.width = 290.0
			holder.add_child(lbl)
		elif kind == "incident_board":
			var lbl := Label3D.new()
			lbl.text = "DAYS SINCE\nLAST INCIDENT:\n0"
			lbl.font = Art.ui_font()
			lbl.position = Vector3(0, 1.36, 0.10)
			lbl.pixel_size = 0.0036
			lbl.modulate = Color(0.93, 0.86, 0.70)
			lbl.outline_modulate = Color(0.14, 0.09, 0.04)
			lbl.outline_size = 8
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.width = 290.0
			holder.add_child(lbl)
			_incident_labels.append(lbl)
		_scenery.add_child(holder)
	if site_name == "yard":
		# Interactive Camp Workbench, exposed ore vein (in open basin!), and Quarry travel arch.
		_add_interactive_bench(o + Geo.BENCHES.yard, -90.0)
		_add_camp_ore(o + Vector3(19.6, 0.0, -9.5))
		_add_travel_arch(o + Vector3(16.3, 0.0, -15.6), 0.0, "travel:quarry", "TO THE QUARRY")
		# Timber mine-shaft frames inside the collapsed chamber.
		for z: float in [14.2, 16.5, 18.8]:
			for x: float in [14.2, 18.4]:
				var post := MeshInstance3D.new()
				post.mesh = Models.part("beam", Vector3(0.24, 2.8, 0.24))
				post.position = o + Vector3(x, 1.4, z)
				_scenery.add_child(post)
			var cap := MeshInstance3D.new()
			cap.mesh = Models.part("beam", Vector3(4.6, 0.24, 0.24))
			cap.position = o + Vector3(16.3, 2.85, z)
			_scenery.add_child(cap)
		_place_oak_barrier(o)
		_place_trees(o, 0)
		_place_yard_conifers(o)
		_add_mishap_log(o + Vector3(14.55, 0.0, 15.8), 65.0, 0, "CREW #3 MISHAP LOG #1")
	_mark_seams(site_name)
	if site_name == "quarry":
		_add_interactive_bench(o + Geo.BENCHES.quarry, 90.0)
		_add_travel_arch(o + Vector3(-16.2, 0.3, 19.2), 180.0, "travel:yard", "TO RUINED CAMP")
		_add_mishap_log(o + Vector3(-7.4, 12.0, -11.6), 15.0, 1, "CREW #3 MISHAP LOG #2")
		_build_quarry_water(o)
		_place_conifers(o)
		_lantern_lights.append_array(Works.raise(_scenery, "quarry", world.land_top))
		for spot: Vector3 in [Vector3(-4.5, 0.02, -4.5), Vector3(1.5, 0.02, -6.0), Vector3(5.2, 0.02, -3.5), Vector3(-2.0, 0.02, -2.2)]:
			_add_ore_rock(o + spot, spot.x * 23.0)
		_place_trees(o, 4)


## Loose ore that shows where a seam reaches the surface.
func _mark_seams(site_name: String) -> void:
	for seam in Geo.SEAMS:
		if seam.site != site_name or seam.kind != "iron":
			continue
		for part: Vector2 in [Vector2(0.2, 0.3), Vector2(0.5, 0.7), Vector2(0.75, 0.25)]:
			var spot: Vector3 = Geo.origin(site_name) + seam.from + (seam.to - seam.from) * Vector3(part.x, 0, part.y)
			spot.y = world.land_top(spot.x, spot.z)
			if world.seam_at(spot).get("name", "") == seam.name:
				_add_ore_rock(spot + Vector3.UP * 0.02, spot.x * 23.0)


func _add_ore_rock(at: Vector3, turn: float) -> void:
	var ore := MeshInstance3D.new()
	ore.mesh = Models.cargo("iron_ore")
	ore.position = at
	ore.scale = Vector3.ONE * 1.6
	ore.rotation_degrees.y = turn
	_scenery.add_child(ore)


func _make_prop_body(kind: String) -> Node3D:
	if kind in ["banner", "distant_castle", "ruined_gear"]:
		return Node3D.new()
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	match kind:
		"crate":
			var b := BoxShape3D.new()
			b.size = Vector3(0.58, 0.54, 0.68)
			col.shape = b
			col.position.y = 0.27
		"barrel":
			var c := CylinderShape3D.new()
			c.radius = 0.33
			c.height = 0.76
			col.shape = c
			col.position.y = 0.38
		"chop_stump":
			var c := CylinderShape3D.new()
			c.radius = 0.42
			c.height = 0.54
			col.shape = c
			col.position.y = 0.27
		"rubble_pile":
			var b := BoxShape3D.new()
			b.size = Vector3(1.05, 0.42, 1.05)
			col.shape = b
			col.position.y = 0.21
		"ruined_machine":
			var b := BoxShape3D.new()
			b.size = Vector3(1.08, 0.88, 0.76)
			col.shape = b
			col.position.y = 0.44
		"scaffold":
			var b := BoxShape3D.new()
			b.size = Vector3(2.3, 3.6, 1.15)
			col.shape = b
			col.position.y = 1.8
		"sign", "incident_board":
			var b := BoxShape3D.new()
			b.size = Vector3(1.5, 1.85, 0.22)
			col.shape = b
			col.position.y = 0.92
		"stone_wall":
			var sz := Vector3(3.70, 1.75, 0.78)
			var b := BoxShape3D.new()
			b.size = sz
			col.shape = b
			col.position.y = sz.y * 0.5
			body.set_meta("tag", "wall")
			body.set_meta("wall_size", sz)
		"lantern":
			var c := CylinderShape3D.new()
			c.radius = 0.12
			c.height = 1.35
			col.shape = c
			col.position.y = 0.67
		_:
			col.queue_free()
			return body
	body.add_child(col)
	return body


func _add_interactive_bench(at: Vector3, yaw_deg: float) -> void:
	var body := StaticBody3D.new()
	body.set_meta("tag", "camp_bench")
	body.position = at
	body.rotation_degrees.y = yaw_deg
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.0, 1.0)
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = Models.place("bench", Vector3(2.0, 1.0, 1.0))
	body.add_child(mesh)
	var lbl := Label3D.new()
	lbl.text = "CAMP WORKBENCH"
	lbl.font = Art.ui_font()
	lbl.position = Vector3(0, 0.95, 0)
	lbl.pixel_size = 0.0038
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.95, 0.80, 0.40)
	lbl.outline_modulate = Color(0.14, 0.09, 0.04)
	lbl.outline_size = 8
	lbl.visibility_range_end = 10.0
	body.add_child(lbl)
	_scenery.add_child(body)


func _add_mishap_log(at: Vector3, yaw_deg: float, idx: int, title_text: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("tag", "mishap_log:%d" % idx)
	body.position = at
	body.rotation_degrees.y = yaw_deg
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.65, 1.05, 0.45)
	shape.shape = box
	shape.position.y = 0.52
	body.add_child(shape)
	var post := MeshInstance3D.new()
	post.mesh = Models.part("beam", Vector3(0.16, 0.95, 0.16))
	post.position = Vector3(0, 0.47, 0)
	body.add_child(post)
	var board := MeshInstance3D.new()
	board.mesh = Models.part("deck", Vector3(0.55, 0.08, 0.42))
	board.position = Vector3(0, 0.95, 0.04)
	board.rotation_degrees.x = 32.0
	body.add_child(board)
	var lbl := Label3D.new()
	lbl.text = title_text + "\n[E] Read Note"
	lbl.font = Art.ui_font()
	lbl.position = Vector3(0, 1.32, 0)
	lbl.pixel_size = 0.0034
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.95, 0.85, 0.52)
	lbl.outline_modulate = Color(0.14, 0.09, 0.04)
	lbl.outline_size = 8
	lbl.visibility_range_end = 10.0
	body.add_child(lbl)
	_scenery.add_child(body)


func _add_camp_ore(at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.set_meta("tag", "camp_ore")
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.35, 1.8)
	shape.shape = box
	shape.position.y = 0.67
	body.add_child(shape)
	var kit := Shapes.new(88)
	kit.stone(Vector3(0, 0.48, 0), Vector3(0.76, 0.58, 0.68), "loose_rock", 0.35, 0.22, Basis.IDENTITY, 4)
	var rock := MeshInstance3D.new()
	rock.mesh = kit.build()
	body.add_child(rock)
	for off: Vector3 in [
		Vector3(-0.32, 0.56, 0.34), Vector3(0.35, 0.46, -0.26),
		Vector3(0.0, 0.82, 0.06), Vector3(-0.28, 0.36, -0.34), Vector3(0.26, 0.62, 0.32),
	]:
		var ore := MeshInstance3D.new()
		ore.mesh = Models.cargo("iron_ore")
		ore.position = off
		ore.scale = Vector3.ONE * 1.65
		ore.rotation_degrees.y = off.x * 110.0
		body.add_child(ore)
	var lbl := Label3D.new()
	lbl.text = "IRON ORE VEIN\nMine with Pickaxe"
	lbl.font = Art.ui_font()
	lbl.position = Vector3(0.0, 1.48, 0.0)
	lbl.pixel_size = 0.0036
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.95, 0.82, 0.50)
	lbl.outline_modulate = Color(0.14, 0.09, 0.04)
	lbl.outline_size = 8
	lbl.visibility_range_end = 11.0
	body.add_child(lbl)
	_scenery.add_child(body)


func _add_travel_arch(at: Vector3, yaw_deg: float, tag: String, title_text: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("tag", tag)
	body.position = at
	body.rotation_degrees.y = yaw_deg
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 3.0, 0.8)
	shape.shape = box
	shape.position.y = 1.5
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = Models.prop("travel_arch")
	body.add_child(mesh)
	var lbl := Label3D.new()
	lbl.text = title_text
	lbl.font = Art.ui_font()
	lbl.position = Vector3(0, 3.16, 0.13)
	lbl.pixel_size = 0.0044
	lbl.modulate = Color(0.95, 0.87, 0.66)
	lbl.outline_modulate = Color(0.14, 0.09, 0.04)
	lbl.outline_size = 8
	body.add_child(lbl)
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.2, 0.0)
	light.light_color = Color(1.0, 0.76, 0.42)
	light.light_energy = 1.4
	light.omni_range = 7.5
	light.set_meta("base_energy", 1.4)
	body.add_child(light)
	_lantern_lights.append(light)
	_scenery.add_child(body)


func _place_oak_barrier(o: Vector3) -> void:
	# Step 2 Fallen Oak Barrier across the canyon pass at X = 14.8..17.8, Z = 6.8 (tree idx = 8).
	for seg: int in [1, 2, 3]:
		var x: float = 14.8 + float(seg - 1) * 1.5
		var body := StaticBody3D.new()
		body.set_meta("tag", "log:8:%d" % seg)
		body.set_meta("tree_idx", 8)
		body.set_meta("log_seg", seg)
		body.position = o + Vector3(x, 0.0, 6.8)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.6, 2.2, 0.9)
		shape.shape = box
		shape.position.y = 1.1
		body.add_child(shape)
		for row: int in [0, 1]:
			var m := MeshInstance3D.new()
			m.mesh = Trees.log_piece(seg + row)
			m.position.y = float(row) * 0.42
			body.add_child(m)
		_scenery.add_child(body)
		_log_nodes[8 * 8 + seg] = body


## Projects vertically downward to find flat solid ground clear of cliff walls.
func _find_tree_ground(at: Vector3) -> Variant:
	var y_top: float = at.y + 8.0
	var y_bot: float = -2.0
	var hit_y: float = NAN
	var prev_y: float = y_top
	var y: float = y_top
	while y >= y_bot:
		var d: float = world.land_distance(Vector3(at.x, y, at.z))
		if d <= 0.0:
			hit_y = y
			break
		prev_y = y
		y -= 0.25
	if is_nan(hit_y):
		return null
	var lo: float = hit_y
	var hi: float = prev_y
	for step in 5:
		var mid: float = (lo + hi) * 0.5
		if world.land_distance(Vector3(at.x, mid, at.z)) <= 0.0:
			lo = mid
		else:
			hi = mid
	var gy: float = lo
	# Reject any spot embedded in or hugging a cliff wall.
	if world.land_distance(Vector3(at.x, gy + 1.8, at.z)) <= 0.75:
		return null
	if world.land_distance(Vector3(at.x, gy + 3.2, at.z)) <= 0.75:
		return null
	# Slope flatness check across +-0.75 m.
	for off: Vector3 in [Vector3(0.75, 0, 0), Vector3(-0.75, 0, 0), Vector3(0, 0, 0.75), Vector3(0, 0, -0.75)]:
		var sy: float = gy + 1.5
		var found := false
		while sy >= gy - 1.5:
			if world.land_distance(Vector3(at.x + off.x, sy, at.z + off.z)) <= 0.0:
				found = true
				break
			sy -= 0.15
		if not found or absf(sy - gy) > 0.75:
			return null
	return Vector3(at.x, gy, at.z)


func _place_trees(o: Vector3, base_idx: int) -> void:
	var spots: Array[Vector3] = []
	if base_idx == 0:
		spots = [Vector3(-16.0, 0.0, -2.5), Vector3(-13.0, 0.0, 9.5), Vector3(11.0, 0.0, -10.5), Vector3(10.8, 0.0, 12.2)]
	else:
		spots = [Vector3(-15.5, 0.0, 18.0), Vector3(-13.8, 0.0, 21.0), Vector3(-24.8, 0.6, 17.5), Vector3(22.5, 4.5, 13.5)]
	for i in spots.size():
		var idx: int = base_idx + i
		var gpos: Variant = _find_tree_ground(o + spots[i])
		if gpos == null:
			continue
		var at: Vector3 = gpos
		var body := StaticBody3D.new()
		body.set_meta("tag", "tree:%d" % idx)
		body.position = at
		var trunk_col := CollisionShape3D.new()
		var cyl_col := CylinderShape3D.new()
		cyl_col.radius = 0.36
		cyl_col.height = 3.2
		trunk_col.shape = cyl_col
		trunk_col.position.y = 1.6
		body.add_child(trunk_col)
		var stump_col := CollisionShape3D.new()
		var scyl := CylinderShape3D.new()
		scyl.radius = 0.44
		scyl.height = 0.52
		stump_col.shape = scyl
		stump_col.position.y = 0.26
		body.add_child(stump_col)
		var stump := MeshInstance3D.new()
		stump.mesh = Trees.stump(idx % 3)
		stump.rotation_degrees.y = float(idx * 67)
		body.add_child(stump)
		var canopy := MeshInstance3D.new()
		canopy.name = "Canopy"
		canopy.mesh = Trees.oak(idx)
		canopy.rotation_degrees.y = float(idx * 67)
		body.add_child(canopy)
		_scenery.add_child(body)
		for seg: int in [1, 2, 3]:
			var lbody := StaticBody3D.new()
			lbody.set_meta("tag", "log:%d:%d" % [idx, seg])
			lbody.set_meta("tree_idx", idx)
			lbody.set_meta("log_seg", seg)
			lbody.position = at + Vector3(float(seg - 2) * 1.55, 0.0, 1.35)
			lbody.rotation_degrees.y = float(idx * 17 + seg * 8)
			var lshape := CollisionShape3D.new()
			var lbox := BoxShape3D.new()
			lbox.size = Vector3(1.5, 0.65, 0.65)
			lshape.shape = lbox
			lshape.position.y = 0.32
			lbody.add_child(lshape)
			var lmesh := MeshInstance3D.new()
			lmesh.mesh = Trees.log_piece(seg)
			lbody.add_child(lmesh)
			lbody.visible = false
			lshape.disabled = true
			_scenery.add_child(lbody)
			_log_nodes[idx * 8 + seg] = lbody


func _make_pine_body(at: Vector3, variant: int, yaw_deg: float, sc: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("tag", "pine")
	body.position = at
	body.rotation_degrees.y = yaw_deg
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.34 * sc
	cyl.height = 4.5 * sc
	col.shape = cyl
	col.position.y = 2.25 * sc
	body.add_child(col)
	body.add_child(Trees.pine_node(variant, sc))
	return body


func _place_yard_conifers(o: Vector3) -> void:
	var spots: Array[Vector3] = [
		Vector3(-15.5, 0.0, -14.5), Vector3(-12.5, 0.0, -15.0),
		Vector3(11.0, 0.0, -15.0), Vector3(21.2, 0.0, -14.2),
		Vector3(-15.2, 0.0, 16.0),
	]
	for i in spots.size():
		var gpos: Variant = _find_tree_ground(o + spots[i])
		if gpos == null:
			continue
		_scenery.add_child(_make_pine_body(gpos, i % Trees.PINES, float(i * 53), 0.9 + float(i % 3) * 0.14))


func _place_conifers(o: Vector3) -> void:
	var spots: Array[Vector3] = [
		Vector3(-14.0, 12.0, -16.0), Vector3(-16.0, 12.0, -14.5),
		Vector3(11.0, 12.0, -15.5), Vector3(17.0, 9.0, -17.0),
		Vector3(-25.0, 13.5, -14.5), Vector3(-27.2, 13.5, -19.0),
		Vector3(-26.8, 5.5, 2.5), Vector3(-26.5, 5.5, 11.5),
		Vector3(24.0, 4.5, -2.5), Vector3(28.0, 10.5, 8.5),
		# Thicker stands along the western cliffs and far back from the rim.
		Vector3(-29.5, 13.5, -15.0), Vector3(-32.0, 13.5, -24.0), Vector3(-31.0, 13.5, -4.0),
		Vector3(-33.0, 13.5, 6.0), Vector3(-30.5, 13.5, 15.0), Vector3(-32.5, 13.5, 27.0),
		Vector3(-12.0, 12.0, -27.0), Vector3(-7.0, 12.0, -30.0), Vector3(9.0, 12.0, -28.0),
		Vector3(22.0, 9.0, -26.0), Vector3(31.0, 10.5, 16.0), Vector3(-27.5, 5.5, 22.0),
	]
	for i in spots.size():
		var gpos: Variant = _find_tree_ground(o + spots[i])
		if gpos == null:
			continue
		_scenery.add_child(_make_pine_body(gpos, i % Trees.PINES, float(i * 71), 0.92 + float(i % 3) * 0.16))


## Signs where the roads part. Each stands beside the road and faces whoever comes along it.
func _place_waysigns(holder: Node3D) -> void:
	for entry: Array in [
		[Vector3(46, 0, -10.5), 90.0, "QUARRY, south road\nMOUNTAIN, north road"],
		[Vector3(200.5, 0, 45.5), 0.0, "QUARRY, behind you\nMARSH, downhill"],
		[Vector3(209.5, 0, 54), -90.0, "GROVE and WORKSHOP, east\nCAMP, west"],
		[Vector3(241, 0, 42.5), -45.0, "WORKSHOP, high road north\nGROVE, straight on"],
		[Vector3(288, 0, 40.5), -90.0, "ROARING SINK\nMind the hole"],
		[Vector3(182, -14.5, 189), -60.0, "SUNKEN DRAIN\nDown to the cavern"],
		[Vector3(165, 36, -207), 180.0, "MOUNTAIN SEAM, up\nWORKSHOP, east road"],
		[Vector3(376.5, 16, -106.5), -90.0, "RUINED WORKSHOP\nThe bridge is out"],
		[Vector3(393.5, 18, -148.8), -90.0, "BRIDGE OUT. Oak holds 6 m,\nstrapped 14, steel 30"],
		[Vector3(304, 12, -226.5), 60.0, "GORGE BOTTOM, down\nMOUNTAIN ROAD, up"],
	]:
		var at: Vector3 = entry[0]
		var post := Node3D.new()
		post.position = Vector3(at.x, world.land_top(at.x, at.z) - 0.05, at.z)
		post.rotation_degrees.y = entry[1]
		var board := MeshInstance3D.new()
		board.mesh = Models.prop("sign")
		board.visibility_range_end = 120.0
		post.add_child(board)
		for side: float in [0.0, 180.0]:
			var text := Label3D.new()
			text.text = entry[2]
			text.font = Art.ui_font()
			text.position = Vector3(0, 1.05, 0.10 if side == 0.0 else -0.10)
			text.rotation_degrees.y = side
			text.pixel_size = 0.0034
			text.modulate = Color(0.93, 0.86, 0.70)
			text.outline_modulate = Color(0.14, 0.09, 0.04)
			text.outline_size = 8
			text.width = 330.0
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.visibility_range_end = 30.0
			post.add_child(text)
		holder.add_child(post)


## Pines along the roads between the sites, the same ones for every player.
func _plant_valley(holder: Node3D) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 4107
	var roads: Array[Dictionary] = Geo.trails().filter(func(t: Dictionary) -> bool: return t.way == Geo.Way.PATH)
	var beds: Array[Dictionary] = Geo.trails().filter(func(t: Dictionary) -> bool: return t.way == Geo.Way.CUT)
	for road in roads:
		var run: Vector3 = road.to - road.from
		var side := Vector3(run.z, 0, -run.x).normalized()
		for i in int(run.length() / 5.0):
			var at: Vector3 = road.from + run * luck.randf() + side * luck.randf_range(7.0, 34.0) * (1.0 if luck.randf() < 0.5 else -1.0)
			var size := luck.randf_range(0.85, 1.35)
			var yaw := luck.randf() * 360.0
			var clear := true
			for other in roads + beds:
				var near := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(other.from.x, other.from.z), Vector2(other.to.x, other.to.z))
				clear = clear and near.distance_to(Vector2(at.x, at.z)) > other.width / 2.0 + 3.0
			for site_land in Geo.footprints():
				clear = clear and not site_land.area.grow(3.0).has_point(Vector2(at.x, at.z))
			at.y = world.land_top(at.x, at.z)
			if clear and absf(world.land_top(at.x + 1.0, at.z) - at.y) < 0.6 and absf(world.land_top(at.x, at.z + 1.0) - at.y) < 0.6:
				var pine := _make_pine_body(at - Vector3.UP * 0.15, i % Trees.PINES, yaw, size)
				(pine.get_child(1) as MeshInstance3D).visibility_range_end = 220.0
				holder.add_child(pine)


func set_incident_days(days: int) -> void:
	for lbl: Label3D in _incident_labels:
		if is_instance_valid(lbl):
			lbl.text = "DAYS SINCE\nLAST INCIDENT:\n%d" % maxi(0, days)


func _place_pickups() -> void:
	if world != null and bool(world.stock().get("gated", false)):
		return
	var o := Geo.origin("yard")
	var pickups: Array = [
		["dig", Vector3(17.0, 0.86, 15.2), Vector3(0, 20, 22), "[E] Pickaxe\nBreak cave-in rock"],
		["axe", Vector3(14.9, 0.88, 8.8), Vector3(10, 18, -22), "[E] Axe\nChop fallen oak logs"],
		["fill", Vector3(14.8, 0.86, 4.9), Vector3(0, -25, 22), "[E] Shovel & Grading Kit\nDig dirt mound & fill ditch"],
		["build", Vector3(17.2, 0.86, -1.4), Vector3(18, 25, -18), "[E] Builder's Wrench\nPress B to bridge gap"],
	]
	for p: Array in pickups:
		var body := StaticBody3D.new()
		body.set_meta("tag", "pickup:" + str(p[0]))
		body.position = o + p[1]
		body.rotation_degrees = p[2]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.15, 1.35, 1.15)
		shape.shape = box
		body.add_child(shape)
		var mesh := MeshInstance3D.new()
		mesh.mesh = Models.tool(str(p[0]))
		mesh.scale = Vector3.ONE * 1.45
		body.add_child(mesh)
		var lbl := Label3D.new()
		lbl.text = str(p[3])
		lbl.font = Art.ui_font()
		lbl.position = Vector3(0.0, 0.72, 0.0)
		lbl.pixel_size = 0.0034
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.96, 0.83, 0.44)
		lbl.outline_modulate = Color(0.14, 0.09, 0.04)
		lbl.outline_size = 8
		lbl.visibility_range_end = 9.5
		body.add_child(lbl)
		_scenery.add_child(body)


func _place_npcs(site_name: String) -> void:
	var o := Geo.origin(site_name)
	var npcs: Array = []
	var voice_sys: Node = builder.voices if builder != null else null
	_yard_grizzle = null
	if site_name == "yard":
		npcs = [
			["grizzle", "quartermaster", Vector3(15.0, 0.0, 16.0), 2.8, {"body": "goblin_grumpy", "skin": 1, "shirt": 1, "ears": 0.4, "nose": 0.7, "belly": 0.6, "height": 0.5, "hat": "pot", "beard": "long"},
				[Vector3.ZERO, Vector3(1.1, 0.0, -0.3), Vector3(0.9, 0.0, 0.9), Vector3(-0.3, 0.0, 0.6)]],
			["splinter", "scout", Vector3(17.3, 0.0, 4.9), 1.3, {"body": "goblin_scout", "skin": 2, "shirt": 4, "ears": 0.8, "nose": -0.3, "height": 0.5, "eyewear": "goggles", "hat": "miner_cap"},
				[Vector3.ZERO, Vector3(0.6, 0.0, 0.6), Vector3(-0.4, 0.0, 0.9), Vector3(-0.5, 0.0, -0.4)]],
			["clank", "tinker", Vector3(15.1, 0.0, -1.4), -1.1, {"body": "goblin_tinker", "skin": 0, "shirt": 3, "ears": 0.2, "nose": 0.3, "head": 0.4, "eyewear": "monocle", "hat": "top_hat"},
				[Vector3.ZERO, Vector3(0.8, 0.0, -0.5), Vector3(0.5, 0.0, 0.8), Vector3(-0.4, 0.0, 0.4)]],
		]
	elif site_name == "quarry":
		npcs = [
			["grizzle", "quartermaster", Vector3(-2.5, 12.0, -11.5), 0.2, {"body": "goblin_grumpy", "skin": 1, "shirt": 1, "ears": 0.4, "nose": 0.7, "belly": 0.6, "height": 0.5, "hat": "pot", "beard": "long"},
				[Vector3.ZERO, Vector3(3.0, 0.0, 0.0), Vector3(1.5, 0.0, -1.5), Vector3(-2.0, 0.0, -0.5)]],
			["splinter", "scout", Vector3(-15.0, 0.3, 14.5), 1.1, {"body": "goblin_scout", "skin": 2, "shirt": 4, "ears": 0.8, "nose": -0.3, "height": 0.5, "eyewear": "goggles", "hat": "miner_cap"},
				[Vector3.ZERO, Vector3(1.8, 0.0, 0.5), Vector3(0.8, 0.0, 1.8), Vector3(-1.0, 0.0, 1.0)]],
			["clank", "tinker", Vector3(-11.2, 0.3, 14.2), -0.4, {"body": "goblin_tinker", "skin": 0, "shirt": 3, "ears": 0.2, "nose": 0.3, "head": 0.4, "eyewear": "monocle", "hat": "top_hat"},
				[Vector3.ZERO, Vector3(2.0, 0.0, -0.6), Vector3(1.2, 0.0, 1.6), Vector3(-0.8, 0.0, 0.8)]],
		]
	for entry: Array in npcs:
		var npc := GoblinNpc.new()
		var patrol: Array[Vector3] = []
		patrol.assign(entry[5])
		npc.setup(entry[0], o + entry[2], entry[3], entry[4], player, patrol, entry[1], voice_sys)
		npc.world = world
		if site_name == "yard" and entry[0] == "grizzle":
			_yard_grizzle = npc
		_npcs[entry[0]] = npc
		_scenery.add_child(npc)


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func tree_hits(idx: int) -> int:
	return int(world.tree_hit_count(idx)) if world != null else 0


func shudder_tree(idx: int, from_pos: Vector3, start_fall: bool) -> void:
	_tree_shudder[idx] = 1.0
	if start_fall:
		_seen_felled[idx] = true
		for child in _scenery.get_children():
			if str(child.get_meta("tag", "")) == "tree:%d" % idx:
				var canopy := child.get_node_or_null("Canopy") as Node3D
				if canopy != null and not _falling_trees.has(idx):
					var away: Vector3 = (child.global_position - from_pos)
					away.y = 0.0
					if away.length_squared() < 0.01:
						away = Vector3.FORWARD
					var fall_axis := Vector3.UP.cross(away.normalized()).normalized()
					_falling_trees[idx] = {"node": canopy, "axis": fall_axis, "t": 0.0}
				break


func shudder_log(idx: int, seg: int) -> void:
	_log_shudder[idx * 8 + seg] = 1.0


func _place_scraps(site_name: String) -> void:
	var o := Geo.origin(site_name)
	var mesh_names: Array[String] = ["scrap_stick", "scrap_flint", "scrap_fiber", "scrap_pitch", "scrap_pitch", "scrap_flint", "scrap_flint", "scrap_pitch", "scrap_flint", "scrap_flint", "scrap_flint", "scrap_flint"]
	var label_names: Array[String] = ["[E] Pit-Prop Sticks", "[E] Flint & Cobbles", "[E] Creek Reeds", "[E] Pine Pitch", "[E] Marsh Slime", "[E] Stream Clay", "[E] Copper Ore", "[E] Rock Oil", "[E] Coal Seam", "[E] Limestone", "[E] Raw Crystal", "[E] Silver Ore"]
	var spots: Array = []
	if site_name == "yard":
		# One pile of each thing at each stop, by the wall and out of the way. A whole pile is taken at
		# once. The first three are enough for the pickaxe and the hatchet.
		spots = [
			[range(0, 4), 0, Vector3(14.75, 0.02, 17.0)], [range(4, 9), 1, Vector3(17.75, 0.02, 16.6)], [range(9, 12), 2, Vector3(17.75, 0.02, 15.5)],
			# Past the oak, by Splinter: the spade, the mallet's rope and some over.
			[range(12, 16), 0, Vector3(14.8, 0.02, 5.6)], [range(16, 21), 1, Vector3(14.8, 0.02, 4.7)], [range(21, 26), 2, Vector3(15.7, 0.02, 5.7)],
			# The camp's stores, in a row. There is flint here for a kiln, a crusher and a smelter.
			[range(29, 33), 0, Vector3(14.6, 0.02, -12.2)], [[33, 34, 35, 36, 37, 38, 200, 201, 202, 203], 1, Vector3(14.6, 0.02, -13.2)],
			[range(39, 44), 2, Vector3(15.6, 0.02, -13.4)], [[26, 27, 28, 44, 45, 46], 3, Vector3(16.5, 0.02, -13.6)],
		]
	elif site_name == "quarry":
		spots = [
			[47, 0, Vector3(-11.8, 0.02, 11.2)], [48, 0, Vector3(-14.2, 0.02, 12.8)],
			[49, 1, Vector3(-9.6, 0.02, 11.8)], [50, 1, Vector3(-12.6, 0.02, 10.2)],
			[51, 2, Vector3(-15.0, 0.02, 9.8)], [52, 2, Vector3(-10.8, 0.02, 13.5)],
			[53, 3, Vector3(-13.4, 0.02, 14.0)],
		]
	elif site_name == "marsh":
		spots = [
			[58, 4, Vector3(-3.0, 0.6, 3.5)], [59, 4, Vector3(1.5, 0.6, 4.0)],
			[60, 5, Vector3(-5.0, 0.6, 1.0)], [61, 5, Vector3(3.0, 0.6, -2.0)],
			[62, 6, Vector3(10.0, 0.6, 0.0)], [63, 6, Vector3(12.0, 0.6, 3.0)],
			[64, 7, Vector3(-8.0, 0.6, -3.0)], [65, 7, Vector3(-10.0, 0.6, 2.0)],
		]
	elif site_name == "mountain":
		spots = [
			[66, 8, Vector3(-4.0, 0.05, 1.5)], [67, 8, Vector3(-1.5, 0.05, 3.5)],
			[68, 9, Vector3(3.5, 0.05, 1.0)], [69, 9, Vector3(6.0, 0.05, -2.0)],
		]
	elif site_name == "workshop":
		spots = [
			[70, 10, Vector3(6.0, 0.05, -2.0)], [71, 10, Vector3(8.5, 0.05, 1.5)],
			[72, 11, Vector3(4.5, 0.05, 4.0)], [73, 11, Vector3(7.0, 0.05, 5.5)],
		]
	elif site_name == "grove":
		spots = [
			[54, 0, Vector3(-3.2, 0.02, 1.8)], [55, 1, Vector3(2.4, 0.02, 2.2)],
			[56, 2, Vector3(-1.4, 0.02, 3.0)], [57, 3, Vector3(1.2, 0.02, -1.8)],
		]
	else:
		spots = []
	for s: Array in spots:
		var sids: Array = Array(s[0]) if s[0] is Array else [int(s[0])]
		var sid: int = int(sids[0])
		var skind: int = int(s[1])
		var body := StaticBody3D.new()
		body.collision_layer = 2  # Aimed at, but never walked into.
		body.set_meta("sids", sids)
		body.set_meta("tag", "scrap:%d:%d" % [skind, sid])
		body.position = o + (s[2] as Vector3)
		body.rotation_degrees.y = float(sid * 37)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.1, 0.8, 1.1)
		shape.shape = box
		shape.position.y = 0.35
		body.add_child(shape)
		for i in clampi(ceili(sids.size() / 2.0), 1, 3):
			var mesh := MeshInstance3D.new()
			mesh.mesh = Models.prop(mesh_names[skind])
			mesh.position = [Vector3.ZERO, Vector3(0.24, 0.0, 0.16), Vector3(0.04, 0.12, 0.08)][i]
			mesh.rotation_degrees.y = i * 65.0
			body.add_child(mesh)
		var lbl := Label3D.new()
		lbl.text = label_names[skind] if sids.size() == 1 else "%s x%d" % [label_names[skind], sids.size()]
		lbl.font = Art.ui_font()
		lbl.position = Vector3(0.0, 0.65, 0.0)
		lbl.pixel_size = 0.0032
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.95, 0.86, 0.56)
		lbl.outline_modulate = Color(0.14, 0.09, 0.04)
		lbl.outline_size = 8
		lbl.visibility_range_end = 5.5
		body.add_child(lbl)
		_scenery.add_child(body)


## The place being looked at.
func eye() -> Vector3:
	return player.position if look_from == Vector3.INF else look_from


func refresh() -> void:
	var here := Geo.site_at(eye())
	if here != site:
		site = here
		_lantern_lights.clear()
		_incident_labels.clear()
		_log_nodes.clear()
		_falling_trees.clear()
		_npcs.clear()
		_clear(_scenery)
		for box in Geo.static_boxes(site):
			_static(_scenery, box)
		_place_props(site)
		_place_scraps(site)
		if site == "yard":
			_place_pickups()
			_place_npcs("yard")
			_build_yard_water(Geo.origin("yard"))
		elif site == "quarry":
			_place_npcs("quarry")
			_add_rescue_goblin(0, Geo.origin("quarry") + Vector3(-15.8, 0.0, -6.8), "Wedge", {"skin": 1, "shirt": 2, "hat": "pot"})
		elif site == "grove":
			_add_rescue_goblin(1, Geo.origin("grove") + Vector3(-4.5, 0.0, -3.5), "Bramble", {"skin": 2, "shirt": 4, "hat": "miner_cap"})
		elif site == "marsh":
			_add_rescue_goblin(2, Geo.origin("marsh") + Vector3(4.5, 0.6, 2.5), "Kettle", {"skin": 0, "shirt": 3, "hat": "pot"})
		elif site == "mountain":
			_add_rescue_goblin(3, Geo.origin("mountain") + Vector3(2.0, 0.0, -1.5), "Clover", {"skin": 1, "shirt": 1, "hat": "miner_cap"})
		elif site == "workshop":
			_add_motherlode_hoist(Geo.origin("workshop") + Vector3(0.0, 0.0, 0.0))
		_show_ground()
		_built_revision = -1
	if _built_revision != world.revision:
		_built_revision = world.revision
		_sync_parts()
		_rails.world = world
		_rails.refresh()
	for child in _scenery.get_children():
		var tag: String = child.get_meta("tag", "")
		if tag.begins_with("web:"):
			var gone: bool = world.harvested(int(tag.get_slice(":", 1)))
			child.visible = not gone
			child.get_child(0).disabled = gone
		elif tag.begins_with("tree:"):
			var idx: int = int(tag.get_slice(":", 1))
			var felled: bool = world.tree_felled(idx)
			var was_seen: bool = bool(_seen_felled.get(idx, felled))
			if felled and not was_seen:
				shudder_tree(idx, player.global_position, true)
			_seen_felled[idx] = felled
			var canopy := child.get_node_or_null("Canopy") as Node3D
			if canopy != null and not _falling_trees.has(idx):
				canopy.visible = not felled
			child.get_child(0).disabled = felled
		elif tag.begins_with("log:"):
			var tidx: int = int(child.get_meta("tree_idx", 0))
			var seg: int = int(child.get_meta("log_seg", 1))
			var show_log: bool = world.tree_felled(tidx) and not _falling_trees.has(tidx) and not world.log_chopped(tidx, seg)
			child.visible = show_log
			child.get_child(0).disabled = not show_log
		elif tag.begins_with("pickup:") and builder != null:
			var item_key := tag.get_slice(":", 1)
			var taken: bool = builder.build_unlocked if item_key == "build" else (item_key in builder.unlocked_tools)
			child.visible = not taken
			child.get_child(0).disabled = taken
		elif tag.begins_with("scrap:") and world != null:
			var taken_s: bool = child.get_meta("sids").all(func(sid: int) -> bool: return world.scrap_gathered(sid))
			child.visible = not taken_s
			child.get_child(0).disabled = taken_s
		elif tag.begins_with("rescue:") and world != null:
			var rid: int = int(tag.get_slice(":", 1))
			var saved: bool = bool(world.worker_rescued(rid))
			child.visible = not saved
			child.get_child(0).disabled = saved
	_sync_workers()
	if site == "yard" and _yard_grizzle != null and is_instance_valid(_yard_grizzle) and builder != null and builder.tutorial_step >= 2:
		# He trips on the way out only as the player breaks through, not on later visits.
		if _seen_step == 1 and builder.tutorial_step == 2:
			_yard_grizzle.trip_after(1.6)
		_yard_grizzle.lead_to(Vector3(0.4, 0.0, -7.2))
	_seen_step = builder.tutorial_step if builder != null else -1
	var delivered: int = int(world.quarry_report().get("delivered", 0))
	if _seen_delivered == 0 and delivered > 0:
		_grizzle_sees_ingot()
	_seen_delivered = delivered


## Clank can't look when a yard machine jams, then points at what jammed it. The machine
## stops, sparks and says why first, so he only ever repeats it.
func _clank_sees_jam(id: int, why: String) -> void:
	var clank: GoblinNpc = _npcs.get("clank")
	if site != "yard" or clank == null or clank.performing():
		return
	var at: Vector3 = world.pose(id).origin
	if clank.global_position.distance_to(at) > JAM_SEEN_FROM:
		return
	# Point at the culprit only if there is no doubt which part it is.
	var culprits: Array[Vector3] = []
	for other: int in world.ids():
		if other != id and str(world.part(other).k) == why.trim_prefix("jammed by ") and world.pose(other).origin.distance_to(at) < 5.0:
			culprits.append(world.pose(other).origin)
	if culprits.size() == 1:
		at = culprits[0]
	clank.perform([{"secs": 0.9}, {"secs": GoblinGags.length("cover_and_point"), "look": at, "gag": "cover_and_point"}])


## The foreman leans over the rim at the first ingot, checks the chest, then eyes the pit again.
func _grizzle_sees_ingot() -> void:
	var grizzle: GoblinNpc = _npcs.get("grizzle")
	if site != "quarry" or grizzle == null:
		return
	var pit := Geo.origin("quarry") + Vector3(0.0, 0.0, 4.0)
	var chest := Vector3.INF
	for id: int in world.ids():
		var at: Vector3 = world.pose(id).origin
		# Only chests up on the rim count, as in the scoreboard.
		if world.part(id).k == "chest" and at.y >= 6.0 and grizzle.global_position.distance_to(at) < grizzle.global_position.distance_to(chest):
			chest = at
	if not chest.is_finite():
		chest = pit
	grizzle.perform([{"secs": GoblinGags.length("lean"), "look": pit, "gag": "lean"}, {"secs": 1.6, "look": chest}, {"secs": 1.6, "look": pit}])


func _add_rescue_goblin(rid: int, at: Vector3, gname: String, look: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.set_meta("tag", "rescue:%d" % rid)
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.4, 0.9)
	shape.shape = box
	shape.position.y = 0.7
	body.add_child(shape)
	var gob := Goblin.new()
	GoblinLook.dress(gob, GoblinLook.plain().merged(look, true))
	gob.rotation.x = 0.35
	body.add_child(gob)
	var lbl := Label3D.new()
	lbl.text = "STRANDED: %s\n[E] Rescue Crew #3" % gname
	lbl.font = Art.ui_font()
	lbl.position = Vector3(0.0, 1.62, 0.0)
	lbl.pixel_size = 0.0036
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.85, 0.42)
	lbl.outline_modulate = Color(0.14, 0.09, 0.04)
	lbl.outline_size = 8
	lbl.visibility_range_end = 12.0
	body.add_child(lbl)
	_scenery.add_child(body)


func _add_motherlode_hoist(at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.set_meta("tag", "motherlode_hoist")
	body.position = at
	var col := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.6, 2.8, 2.6)
	col.shape = bx
	col.position.y = 1.4
	body.add_child(col)
	var base := MeshInstance3D.new()
	base.mesh = Models.part("blast_furnace", Vector3(1.5, 1.9, 1.5))
	base.position = Vector3(0.0, 0.95, 0.0)
	body.add_child(base)
	var lbl := Label3D.new()
	lbl.text = "GRAND MOTHERLODE HOIST\n[E] Commission (2 Steel, 1 Crystal, 1 Silver)"
	lbl.font = Art.ui_font()
	lbl.position = Vector3(0.0, 2.5, 0.0)
	lbl.pixel_size = 0.0042
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.45, 0.92, 0.88)
	lbl.outline_modulate = Color(0.08, 0.12, 0.12)
	lbl.outline_size = 10
	body.add_child(lbl)
	_scenery.add_child(body)


## What a worker looks to be doing, from what the rules say about it.
static func _worker_job(wd: Dictionary) -> String:
	if float(wd.get("nap", 0.0)) > 0.0:
		return "doze"
	if int(wd.get("carried", 0)) > 0:
		return "haul"
	var status := str(wd.get("status", ""))
	for start: String in WORKER_JOBS:
		if status.begins_with(start):
			return WORKER_JOBS[start]
	return ""


## Every goblin on show.
func _goblins() -> Array[Goblin]:
	var out: Array[Goblin] = []
	for npc: GoblinNpc in _npcs.values():
		out.append(npc.goblin)
	for body: Node in _worker_nodes.values():
		out.append(body.get_node("Goblin") as Goblin)
	return out


func _sync_workers() -> void:
	if world == null:
		return
	var list: Array = world.workers_list()
	var seen: Dictionary = {}
	for item: Variant in list:
		var wd: Dictionary = item
		var wid: int = int(wd.get("id", 0))
		var pos_a: Array = wd.get("pos", [0.0, 0.0, 0.0])
		var wp := Vector3(float(pos_a[0]), float(pos_a[1]), float(pos_a[2]))
		if Geo.site_at(wp) != site:
			continue
		seen[wid] = true
		var body: StaticBody3D = _worker_nodes.get(wid)
		if body == null or not is_instance_valid(body):
			body = StaticBody3D.new()
			body.set_meta("tag", "worker:%d" % wid)
			var col := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(0.8, 1.45, 0.8)
			col.shape = bx
			col.position.y = 0.72
			body.add_child(col)
			var gob := Goblin.new()
			gob.name = "Goblin"
			gob.top_level = true  # It moves itself, so that its legs see how far it has gone.
			var seed_v: int = int(wd.get("look_seed", 1))
			GoblinLook.dress(gob, GoblinLook.plain().merged({"body": GoblinBody.KINDS.keys()[posmod(seed_v, GoblinBody.KINDS.size())], "skin": seed_v % 3, "shirt": (seed_v / 3) % 5}, true))
			body.add_child(gob)
			var lbl := Label3D.new()
			lbl.name = "Label"
			lbl.font = Art.ui_font()
			lbl.position = Vector3(0.0, 1.65, 0.0)
			lbl.pixel_size = 0.0034
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.modulate = Color(0.95, 0.89, 0.74)
			lbl.outline_modulate = Color(0.13, 0.08, 0.04)
			lbl.outline_size = 8
			lbl.visibility_range_end = 11.0
			body.add_child(lbl)
			add_child(body)
			_worker_nodes[wid] = body
		var prev_pos: Vector3 = body.position
		body.position = wp
		var gob_n := body.get_node_or_null("Goblin") as Goblin
		if gob_n != null:
			var step_v: Vector3 = wp - prev_pos
			var along := Vector2(step_v.x, step_v.z).length()
			# Up or down a ladder's pace with nowhere to go along. Anything faster is a fall.
			gob_n.climbing = along < 0.005 and absf(step_v.y) > 0.005 and absf(step_v.y) < 0.07
			var face := step_v
			if along < 0.005:
				# At its post it faces what it works on.
				var post := int(wd.get("src" if int(wd.get("role", 0)) == 2 and int(wd.get("carried", 0)) == 0 else "dst", 0))
				face = world.pose(post).origin - wp if post != 0 and not world.part(post).is_empty() else Vector3.ZERO
			var yaw_w: float = atan2(-face.x, -face.z) if Vector2(face.x, face.z).length() > 0.005 else gob_n.rotation.y
			gob_n.go(wp, yaw_w)
			var load_kind := ""
			if int(wd.get("carried", 0)) > 0:
				load_kind = {5: "steel_ingot", 2: "iron_ingot", 1: "quarry_rock"}.get(int(wd.get("cargo", 0)), "iron_ore")
			gob_n.carry(Models.cargo(load_kind) if load_kind != "" else null)
			gob_n.job = _worker_job(wd)
		var lbl_n := body.get_node_or_null("Label") as Label3D
		if lbl_n != null:
			var role_names: Array[String] = ["Idle", "Cranker", "Porter", "Stoker", "Watchman"]
			var ri: int = clampi(int(wd.get("role", 0)), 0, 4)
			var status_s: String = str(wd.get("status", ""))
			lbl_n.text = "%s (%s)\n%s" % [str(wd.get("name", "Goblin")), role_names[ri], status_s]
	for wid_v: Variant in _worker_nodes.keys():
		var wkey: int = int(wid_v)
		if not seen.has(wkey):
			var old_n: Node = _worker_nodes[wkey]
			if is_instance_valid(old_n):
				old_n.queue_free()
			_worker_nodes.erase(wkey)


## The valley's ground belongs to one world. Call this when that changes.
func forget_ground() -> void:
	if _ground != null:
		_ground.queue_free()
		_ground = null


func _show_ground() -> void:
	if _ground == null:
		_ground = Ground.new(world)
		add_child(_ground)
		_place_waysigns(_ground)
		Works.raise(_ground, "", world.land_top)
		ValleyWater.build(_ground, world, _get_water_mat())
		_plant_valley(_ground)
	_ground.enter(site, eye())


func _sync_parts() -> void:
	var wanted: Dictionary = {}
	for id in world.ids():
		var spec := world.part(id)
		# A cart and its load leave the area they were built in.
		var hauled: bool = spec.k in ["rail", "hauler"] or world.part(world.driver_of(id)).get("k") in ["rail", "hauler"]
		if hauled or Geo.site_at(World.base_of(spec).origin) == site:
			wanted[id] = "%s %s %s %s" % [spec.k, World.size_of(spec), spec.p, spec.silk]
	for id: int in nodes.keys():
		if wanted.get(id) != _signatures.get(id):
			var old: Node = nodes[id]
			remove_child(old)
			old.queue_free()
			nodes.erase(id)
			_signatures.erase(id)
			_smelter_smoke.erase(id)
	for id: int in wanted:
		if not nodes.has(id):
			var spec := world.part(id)
			var body := AnimatableBody3D.new()
			body.transform = world.pose(id)
			var sz: Vector3 = World.size_of(spec)
			body.set_meta("part_id", id)
			body.set_meta("part_kind", spec.k)
			body.set_meta("part_size", sz)
			if spec.k == "ladder":
				body.add_to_group("ladders")
			elif spec.k == "slime_pad":
				body.add_to_group("slime_pads")
			var halves := Models.halves(spec.k, spec.silk, sz)
			var vis_mesh: Mesh = Models.part(spec.k, sz, spec.silk) if halves.is_empty() else halves[0]
			if spec.k == "stairs":
				for si in 6:
					var f: float = float(si) / 5.0
					var tshape := CollisionShape3D.new()
					var tbox := BoxShape3D.new()
					tbox.size = Vector3(sz.x, 0.25, sz.z / 5.2)
					tshape.shape = tbox
					tshape.position = Vector3(0.0, lerpf(-sz.y * 0.5 + 0.125, sz.y * 0.5 - 0.125, f), lerpf(sz.z * 0.5 - 0.16, -sz.z * 0.5 + 0.16, f))
					body.add_child(tshape)
				if vis_mesh != null:
					var smesh := MeshInstance3D.new()
					smesh.mesh = vis_mesh
					body.add_child(smesh)
			else:
				_fill_body(body, sz, vis_mesh)
			if spec.k == "cart":
				RailsView.add_wheels(body)
			elif spec.k == "hauler":
				HaulerView.add_wheels(body)
			elif not halves.is_empty():
				var moving := MeshInstance3D.new()
				moving.name = "Moving"
				moving.mesh = halves[1]
				if spec.k == "windmill":
					moving.position = Vector3(0.0, 0.52, 0.48)
				body.add_child(moving)
			if not spec.k in ["beam", "deck", "hinge", "pulley", "clutch", "sheave", "gear", "bevel", "shaft", "joint", "lever", "trip", "governor", "linkage", "timer", "torch", "post_lantern", "work_lamp", "rail"]:
				var label := Label3D.new()
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				label.font = Art.ui_font()
				label.modulate = Color(0.95, 0.89, 0.74)
				label.outline_modulate = Color(0.13, 0.08, 0.04)
				label.font_size = 36
				label.pixel_size = 0.0046
				label.outline_size = 10
				label.position.y = World.size_of(spec).y / 2.0 + 0.3
				label.name = "Status"
				label.visibility_range_begin = 3.5  # Any closer, and the crosshair says it instead.
				body.add_child(label)
			if spec.k in ["torch", "post_lantern", "work_lamp"]:
				var l := OmniLight3D.new()
				if spec.k == "torch":
					l.position = Vector3(0.0, 0.24, 0.0)
					l.light_color = Color(1.0, 0.64, 0.28)
					l.light_energy = 1.45
					l.omni_range = 7.5
				elif spec.k == "post_lantern":
					l.position = Vector3(0.11, 0.36, 0.0)
					l.light_color = Color(1.0, 0.76, 0.40)
					l.light_energy = 1.85
					l.omni_range = 11.5
				else:
					l.position = Vector3(0.0, -0.08, 0.0)
					l.light_color = Color(1.0, 0.86, 0.60)
					l.light_energy = 2.35
					l.omni_range = 15.5
				l.set_meta("base_energy", l.light_energy)
				body.add_child(l)
				_lantern_lights.append(l)
			if spec.k in ["wheel", "winch", "windmill", "steam_engine"]:
				var dial := MeshInstance3D.new()
				dial.name = "GaugeDial"
				dial.mesh = Models.fitting("gauge_dial")
				match spec.k:
					"wheel": dial.position = Vector3(0.0, 0.36, 0.28)
					"windmill": dial.position = Vector3(0.0, -0.50, 0.52)
					"steam_engine": dial.position = Vector3(-0.14, 0.52, 0.42)
					_: dial.position = Vector3(0.0, 0.26, 0.46)
				var needle := MeshInstance3D.new()
				needle.name = "GaugeNeedle"
				needle.mesh = Models.fitting("gauge_needle")
				dial.add_child(needle)
				body.add_child(dial)
			if spec.k in ["deck", "miner", "crusher", "smelter", "chest", "hopper", "tipper"] and world.mover_of(id) == 0 and not spec.get("up", false):
				_add_support_legs(body, world.pose(id), World.size_of(spec))
			if spec.k in ["smelter", "blast_furnace"]:
				var smoke := _make_puff_particles(Vector3(0.0, 0.56 if spec.k == "smelter" else 0.92, 0.0), false, 12)
				smoke.emitting = false
				smoke.name = "Smoke"
				body.add_child(smoke)
				_smelter_smoke[id] = smoke
			elif spec.k in ["crusher", "cam_hammer", "crushing_rollers"]:
				var dust := SiteFx.dust(Vector3(0.0, 0.45, 0.0))
				dust.emitting = false
				dust.name = "Dust"
				body.add_child(dust)
				_smelter_smoke[id] = dust
			elif spec.k == "steam_engine":
				var steam := _make_puff_particles(Vector3(-0.50, 0.72, 0.0), true, 16)
				steam.emitting = false
				steam.name = "Steam"
				body.add_child(steam)
				_smelter_smoke[id] = steam
			elif spec.k == "water_pipe":
				var spray := _make_puff_particles(Vector3(0.0, 0.14, 0.0), true, 12)
				spray.emitting = false
				spray.name = "LeakSpray"
				body.add_child(spray)
				_smelter_smoke[id] = spray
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


func _physics_process(delta: float) -> void:
	refresh()
	social.update(delta, _goblins(), player.position)
	var remade := world.take_remade()
	_ground.follow(eye())
	_ground.remake(remade, eye())
	for id: int in nodes:
		var body: AnimatableBody3D = nodes[id]
		var target := world.pose(id)
		var canon: String = str(world.machine_state(id))
		var st_txt := str(world.state(id).get("status", ""))
		if not body.global_transform.is_equal_approx(target):
			body.global_transform = target
		# Visible strain rattle on ANY stalled/overloaded part (gears, shafts, wheels, winches, machines).
		if canon == "Stalled":
			var jitter := sin(Time.get_ticks_msec() * 0.045 + float(id)) * 0.012
			body.global_position = target.origin + Vector3(jitter, 0.0, -jitter)
		# Short spark burst when a part newly jams.
		var is_jammed: bool = canon == "Blocked" and st_txt.begins_with("jammed")
		if is_jammed and not bool(_was_blocked.get(id, false)):
			_spawn_jam_sparks(target.origin + Vector3.UP * 0.25)
			_clank_sees_jam(id, st_txt)
			social.happened(target.origin, true, _goblins())
		var powered := canon == "Powered"
		if powered and _was_powered.get(id, true) == false:
			social.happened(target.origin, false, _goblins())
		_was_powered[id] = powered
		_was_blocked[id] = is_jammed
		var label := body.get_node_or_null("Status") as Label3D
		if label != null:
			var kind: String = world.part(id).k
			var state_info := _machine_state_badge(canon)
			label.global_position = target.origin + Vector3.UP * (World.size_of(world.part(id)).y / 2.0 + 0.3)
			label.modulate = state_info[1]
			var wrench_out: bool = builder == null or bool(builder.build_mode)
			var has_goggles: bool = int(world.stock().get("goggles_tier", 0)) >= 1 or (builder != null and str(builder._current_look.get("eyewear", "")) == "goggles")
			var insp: bool = builder != null and bool(builder.get("inspector_mode"))
			var edit_peer: int = 0
			var main_node := get_parent()
			if main_node != null and main_node.get("net") != null and main_node.net.has_method("active_lock_peer"):
				var lp: int = int(main_node.net.active_lock_peer(id))
				if lp > 0 and lp != multiplayer.get_unique_id():
					edit_peer = lp
			var edit_prefix: String = "[Teammate is editing] " if edit_peer > 0 else ""
			var urgent: bool = state_info[2] or edit_peer > 0
			label.visible = insp or wrench_out or has_goggles or urgent or kind == "chest"
			if insp:
				var pw_i: Dictionary = world.power(id)
				var rpm_s: String = (" %.0frpm" % float(pw_i.get("rpm", 0.0))) if not pw_i.is_empty() else ""
				var psi_s: String = (" %dPSI" % int(world.state(id).get("out", 0))) if kind == "water_pipe" else ""
				var noise_v: float = float(world.machine_noise(id)) if world.has_method("machine_noise") else 0.0
				var noise_s: String = (" N:%.0f" % noise_v) if noise_v > 0.0 else ""
				var tier_v: int = int(world.part(id).get("tier", 0))
				var tier_s: String = (" T%d" % tier_v) if tier_v > 0 else ""
				label.text = "%s%s [%s]%s%s%s%s %s" % [edit_prefix, state_info[0], canon, tier_s, rpm_s, psi_s, noise_s, World.title(kind)]
			else:
				label.text = "%s%s [%s] %s" % [edit_prefix, state_info[0], canon, World.title(kind) if st_txt == "" else "%s: %s" % [World.title(kind), st_txt]]
		var dial := body.get_node_or_null("GaugeDial") as Node3D
		if dial != null:
			var needle := dial.get_node_or_null("GaugeNeedle") as Node3D
			if needle != null:
				var ratio := 0.0
				var k_str: String = world.part(id).k
				if k_str in ["wheel", "windmill", "steam_engine"]:
					var pw := world.power(id)
					if not pw.is_empty() and float(pw.gives) > 0.0:
						ratio = float(pw.needs) / float(pw.gives)
				elif k_str == "winch":
					var cap := maxi(1, world.capacity_of(id))
					var load_w: int = world.strain_of(id)
					ratio = float(load_w) / float(cap)
				var jitter_deg := sin(Time.get_ticks_msec() * 0.05) * 6.0 if ratio > 1.0 else 0.0
				needle.rotation_degrees.z = -lerpf(-110.0, 110.0, clampf(ratio, 0.0, 1.15)) + jitter_deg
		if _smelter_smoke.has(id):
			var smoke: CPUParticles3D = _smelter_smoke[id]
			if is_instance_valid(smoke):
				var pst: Dictionary = world.state(id)
				var pk: String = world.part(id).k
				if pk == "water_pipe":
					smoke.emitting = int(pst.get("goal", 0)) == 1
				elif pk == "steam_engine":
					smoke.emitting = float(pst.get("t", 0.0)) > 0.0 and int(pst.get("cargo", 0)) >= 20
				elif pk in ["crusher", "cam_hammer", "crushing_rollers"]:
					smoke.emitting = str(pst.get("status", "")).contains("crushing")
				else:
					smoke.emitting = str(pst.get("status", "")).contains("smelting")


func spark_look() -> StandardMaterial3D:
	if _spark_mat == null:
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.albedo_color = Color(1.0, 0.68, 0.22)
	return _spark_mat


func _spawn_jam_sparks(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.mesh = Models.smoke_puff()
	p.material_override = spark_look()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 10
	p.lifetime = 0.45
	p.position = at
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.initial_velocity_min = 2.2
	p.initial_velocity_max = 4.6
	p.scale_amount_min = 0.14
	p.scale_amount_max = 0.28
	add_child(p)
	p.emitting = true
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())


func show_ping(at: Vector3, label_text: String) -> void:
	var marker := Node3D.new()
	marker.position = at + Vector3.UP * 0.65
	var lbl := Label3D.new()
	lbl.text = "◆ " + label_text
	lbl.font = Art.ui_font()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1.0, 0.86, 0.36)
	lbl.outline_modulate = Color(0.12, 0.08, 0.04)
	lbl.outline_size = 10
	lbl.pixel_size = 0.0055
	marker.add_child(lbl)
	add_child(marker)
	_pings.append({"node": marker, "life": 6.0})


func _process(delta: float) -> void:
	var pi_i: int = _pings.size() - 1
	while pi_i >= 0:
		var pinfo: Dictionary = _pings[pi_i]
		var left: float = float(pinfo.life) - delta
		var pnode: Node3D = pinfo.node
		if left <= 0.0 or not is_instance_valid(pnode):
			if is_instance_valid(pnode):
				pnode.queue_free()
			_pings.remove_at(pi_i)
		else:
			pinfo.life = left
			pnode.position.y += sin(left * 4.0) * 0.002
		pi_i -= 1
	var t := Time.get_ticks_msec() * 0.001
	for i in _lantern_lights.size():
		var light := _lantern_lights[i]
		if is_instance_valid(light):
			var base_e: float = float(light.get_meta("base_energy", 1.5))
			light.light_energy = base_e + sin(t * 7.3 + i * 2.1) * (base_e * 0.09) + cos(t * 13.1 + i) * (base_e * 0.05)
	for tidx: int in _tree_shudder.keys():
		var amt: float = float(_tree_shudder[tidx]) - delta * 4.5
		if amt <= 0.0:
			_tree_shudder.erase(tidx)
		else:
			_tree_shudder[tidx] = amt
		for child in _scenery.get_children():
			if str(child.get_meta("tag", "")) == "tree:%d" % tidx:
				var canopy := child.get_node_or_null("Canopy") as Node3D
				if canopy != null and not _falling_trees.has(tidx):
					canopy.rotation.z = sin(amt * 28.0) * amt * 0.06
				break
	for tidx: int in _falling_trees.keys():
		var info: Dictionary = _falling_trees[tidx]
		var ft: float = float(info.t) + delta
		var node: Node3D = info.node
		if not is_instance_valid(node) or ft >= 1.0:
			if is_instance_valid(node):
				node.visible = false
				node.rotation = Vector3.ZERO
			_falling_trees.erase(tidx)
		else:
			info.t = ft
			var eased: float = ft * ft
			var axis: Vector3 = info.axis
			node.basis = Basis(axis, eased * deg_to_rad(88.0))
	for lkey: int in _log_shudder.keys():
		var amt: float = float(_log_shudder[lkey]) - delta * 5.0
		if amt <= 0.0:
			_log_shudder.erase(lkey)
		else:
			_log_shudder[lkey] = amt
		var ln: Node3D = _log_nodes.get(lkey)
		if ln != null and is_instance_valid(ln):
			ln.rotation.z = sin(amt * 32.0) * amt * 0.05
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
		if spec.k in ["wheel", "windmill", "gear", "bevel", "shaft", "joint", "governor"]:
			var axle := Vector3.BACK if spec.k in ["wheel", "windmill", "gear", "bevel"] else Vector3.RIGHT
			nodes[id].get_child(1).basis = Basis(axle, _angle(id))
		elif spec.k in ["lever", "trip", "linkage", "timer"]:
			_logic(id, spec, delta)
		elif spec.k == "hinge" and not world.state(id).free:
			_lay(Models.fitting("bolt"), world.pose(id))
		elif spec.k == "clutch":
			var out: bool = world.state(id).goal != 0
			var lever: Node3D = nodes[id].get_node("Moving")
			lever.position.x = move_toward(lever.position.x, 0.07 if out else 0.0, delta * 0.3)
		elif spec.k == "dock":
			var jaws: Node3D = nodes[id].get_node("Moving")
			var holding: bool = str(world.state(id).status) == "holding"
			jaws.position.z = move_toward(jaws.position.z, -0.2 if holding else 0.0, delta * 0.8)
		elif spec.k == "cart":
			RailsView.roll(id, nodes[id], world)
		elif spec.k == "hauler":
			HaulerView.roll(id, nodes[id], world, delta)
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


func _machine_state_badge(canon: String) -> Array:
	match canon:
		"Powered": return ["[▶]", Color(0.58, 0.96, 0.62), false]
		"Stalled": return ["[⚡]", Color(1.0, 0.76, 0.28), true]
		"Blocked": return ["[✖]", Color(1.0, 0.50, 0.44), true]
		_: return ["[◯]", Color(0.92, 0.88, 0.78), false]


func _conveyor(id: int, spec: Dictionary) -> void:
	var a := world.pose(id).origin + Vector3.UP * 0.5
	var b := world.pose(spec.to).origin + Vector3.UP * 0.5
	if "bin" in [spec.k, world.part(spec.to).k] and a.distance_to(b) > 3.6:
		return  # A bin tips its cargo out once it is near enough.
	var st := world.state(id)
	if spec.k != "chute":
		_run("belt", a, b)
	var length := maxf(a.distance_to(b), 0.01)
	var cargo_kind := "steel_ingot" if int(st.get("cargo", 0)) == 5 else ("iron_ingot" if (spec.k == "smelter" or int(st.get("cargo", 0)) == 2) else ("quarry_rock" if (spec.k in ["crusher", "cam_hammer", "crushing_rollers"] or int(st.get("cargo", 0)) == 1) else "iron_ore"))
	for travelled: float in st.belt:
		_lay(Models.cargo(cargo_kind), Transform3D(_facing(b - a), a.lerp(b, travelled / length)))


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
	if world.part(spec.to).get("k") == "rail":
		# To a cart, it lies between the rails.
		for i in range(1, line.size()):
			_run(kind, start if i == 1 else line[i - 1], line[i])
		return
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
