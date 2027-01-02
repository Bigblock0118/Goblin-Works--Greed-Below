extends Node3D
## First-person tools: aim, preview, and turn key presses into world commands.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Cargo := preload("res://cargo.gd")
const MinerHelp := preload("res://miner_help.gd")
const Designs := preload("res://designs.gd")
const DesignFiles := preload("res://design_files.gd")
const TakeApart := preload("res://take_apart.gd")
const Placing := preload("res://placing.gd")
const Hud := preload("res://hud.gd")
const Guide := preload("res://guide.gd")
const Meters := preload("res://meters.gd")

const REACH := 10.0
const FAR_LOOK := 40.0  # How far off a machine can be read through goggles.
const GRID := 0.25
const FINE_GRID := 0.05
const TURN := 15
const FINE_TURN := 5
const DIG_EVERY := 0.52  # Seconds between strikes while digging.
const TOOL_FEEL := {
	"dig": {"speed": 2.1, "lag": 1.35, "kick": -2.4, "shake": 0.022},
	"fill": {"speed": 2.5, "lag": 1.15, "kick": -1.4, "shake": 0.012},
	"axe": {"speed": 2.4, "lag": 1.2, "kick": -2.0, "shake": 0.018},
	"level": {"speed": 2.8, "lag": 1.0, "kick": -1.0, "shake": 0.008},
	"ramp": {"speed": 2.3, "lag": 1.25, "kick": -1.8, "shake": 0.016},
	"skillet": {"speed": 2.4, "lag": 1.3, "kick": -2.0, "shake": 0.02},
	"boot": {"speed": 1.6, "lag": 1.5, "kick": 0.0, "shake": 0.0},
	"kettle": {"speed": 3.0, "lag": 1.3, "kick": 0.0, "shake": 0.0},
	"build": {"speed": 3.4, "lag": 0.75, "kick": -1.1, "shake": 0.008},
}
# Tools in the first-person view, in camera space: where the right hand grips and where the head points.
const HOLD_ONE: Array[Vector3] = [Vector3(0.38, -0.18, -0.64), Vector3(-0.16, 0.86, -0.46)]
const HOLD_BOTH: Array[Vector3] = [Vector3(0.43, -0.15, -0.65), Vector3(0.72, 0.48, -0.50)]  # The long, heavy ones.
const TWO_HANDED := ["dig", "fill", "axe", "level", "ramp"]
const TOOL_SIZE := 1.25
const TOOL_GIRTH := 0.95  # Slimmer than long, so that fingers close round the handle.
const GRIP_UP := -0.06  # Where the right hand is on the handle, from the middle of it.
const GRIP_APART := 0.16  # The left hand is this far nearer the end.
const SWING_ABOUT := Vector3(0.36, -0.30, -0.40)  # A swing turns tool and hands about here.
const REST := 0.08  # Seconds the part in hand stays put before its links are worked out.
const LONGEST := 25.0  # Metres. No conveyor goes further, and a drive belt reaches 15.
const DRAG_AFTER := 300  # Ms. Hold F longer than this and letting go connects.
const PUSH_EVERY := 0.15  # Seconds between pushes while T is held.
const MESSAGE_TIME := 5.0
const ARMS_VIEW := 75.0  # The field of view that the hands and tools are posed for.
const TURNING := ["gear", "bevel", "shaft", "joint", "governor"]
const PULLS := ["lever", "trip", "governor", "linkage", "timer"]
const WHEN := ["", "any rod is pulled", "all rods are pulled", "no rod is pulled", "changes each time"]
const TOOLS := ["dig", "fill", "axe", "level", "ramp", "torch"]
const Arms := preload("res://creatures/arms.gd")
const ArmsModels := preload("res://creatures/arms_models.gd")
const WEAPONS := ["skillet", "boot", "kettle", "jar"]  # On 7 to 0. Press 0 again for the keg.
## For each weapon: the point on it that the hand closes round, which way it is turned, and how big it is.
const WEAPON_HOLD := {
	"skillet": [Vector3(0, -0.12, 0), Vector3(0, 24, 0), 0.9],
	"boot": [Vector3(0, -0.08, 0.04), Vector3(0, 6, 0), 0.9],
	"kettle": [Vector3(0, -0.10, 0), Vector3(0, 10, 0), 0.9],
	"jar": [Vector3(0, 0.19, 0), Vector3(0, 0, 0), 0.8],
	"keg": [Vector3(0.11, 0.12, 0), Vector3(0, 30, 0), 0.8],  # Too fat to close on. It sits against the palm.
}
const TOOL_NAMES := {"dig": "Pickaxe (Break Stone)", "fill": "Shovel (Move Dirt)", "axe": "Axe (Chop Oak)", "level": "Rake (Level)", "ramp": "Grader (Ramp)", "torch": "Scouting Torch (Toss Light)"}
const ZOOP_KINDS := ["deck", "beam", "chute", "slat_belt", "guardrail", "ladder", "water_pipe"]
## Parts with nothing to say for themselves while building.
const PLAIN := ["beam", "deck", "guardrail", "stairs", "ladder", "torch", "post_lantern", "work_lamp", "slime_pad"]
const SCRAP_NAMES := ["Dry Sticks", "Flint & Cobbles", "Creek Reeds & Fiber", "Pine Pitch", "Marsh Slime", "Stream Clay", "Copper Ore", "Rock Oil", "Coal", "Limestone", "Raw Crystal", "Silver Ore"]

var world: World
var player: CharacterBody3D
var view: Node3D
var voices
var sounds
var send: Callable  # Sends a command to the world (or to the co-op host).
var send_ping: Callable
var open_workbench: Callable
var open_orders: Callable
var open_crafting: Callable
var turn_to_recipes: Callable  # Shows only the recipes that use something, in the crafting menu.
var strike: Callable  # A swing at a creature. True if it took the swing.
var fire: Callable  # Uses the weapon in hand. True if it did something.
var lid_up := 0.0  # How far the left arm holds the pot lid up, from 0 to 1.
var interact: Callable  # E on something to do with creatures. True if it did it.
var editor_of: Callable  # Which friend is changing a part, or 0.
var dev_shortcuts := true
var debug_run := OS.is_debug_build()  # False in the released game.

const MISHAP_LOGS := [
	"Crew #3 Log #1 (Collapsed Shaft): Clank's cousin dropped a boulder down the airshaft. Left hot soup on the brazier. Lash flint to a stick with reeds (C) and dig towards the daylight before you freeze!",
	"Crew #3 Log #2 (Quarry Rim): Two ways up this 12 m cliff—winch lift or graded belt ramp. Tried flinging ore with a catapult; dented Grizzle's cooking pot. Marsh south of the creek has copper & leak-sealing slime!",
	"Crew #3 Log #3 (Deep Warning): DO NOT PRY OPEN THE SINKHOLE PLANKS. Loud drop-hammers wake what sleeps below 30 m. Spin spider silk into braided cable and use quiet rollers if you like keeping your boots!",
]

var build_mode := false:
	set(on):
		build_mode = on
		if on:
			apart = false
var apart := false  # Taking things apart. Never together with build mode.
var apart_run := {}  # The belt, rope or rod aimed at meanwhile, as TakeApart.runs() gives it.
var found_logs: Array[int] = []
var hologram_locked := false
var _locked_candidate: Dictionary = {}
var _sweep_warning := ""
var tool := "dig"
var unlocked_tools: Array[String] = ["dig", "fill", "axe", "level", "ramp"]
var build_unlocked := true
var tutorial := Tutorial.new(self)
var tutorial_step: int:  # The tutorial's chapter, or -1 when it is over.
	get:
		return tutorial.chapter()
	set(value):
		tutorial.go_to_chapter(value)
var quarry_goals := QuarryGoals.new()
var game_waits: Callable  # True while the goblin creator is open, so nobody talks over it.
var kind := "deck"
var yaw := 0
var upright := false
var snap := true
var length := 2.0
var width := 2.0
var candidate: Dictionary = {}
var problem := ""
var aimed_id := 0
var aimed_tag := ""
var aimed_node: Object = null
var hit_point := Vector3.ZERO
var hit_normal := Vector3.UP
var selected: Array = []
var link_from := 0
var assign_worker_id := 0
var assign_src_id := 0
var blueprint := ""
var designs := Designs.new()
var stamping := false  # A copy is in hand instead of a single part.
var bp_mirror := false
var inspector_mode := false
var show_bill := true  # Free-Build's sheet of what a build would cost in a campaign. F10.
var _next_bill := 0.0
var dig_size := 0.75  # Radius in metres.
var ramp_from := Vector3.INF
var message := "":
	set(value):
		message = value
		_message_left = MESSAGE_TIME
var hud := Hud.new()

var _glowing: Node = null  # What the crosshair is on, and has lit up.
var _glow := StandardMaterial3D.new()

var _ghosts := Node3D.new()
var _next_dig := 0.0
var _pushing := 0  # What T is being held on, even if it swings out of sight.
var _next_push := 0.0
var _message_left := 0.0
var _partners: Array[int] = []  # What the part being connected could go to.
var _partners_for := [0, 0]
var _ore_ground := OreGround.new()
var _good := StandardMaterial3D.new()
var _bad := StandardMaterial3D.new()
var _mark := StandardMaterial3D.new()
var _fits := StandardMaterial3D.new()  # A wash over the part in hand, which shows its own wood and iron.
var _clash := StandardMaterial3D.new()
var _strap := StandardMaterial3D.new()  # The belt being run from one part to another.
var _strap_bad := StandardMaterial3D.new()
var _link_since := 0  # When F went down on the first part, in ms.
var _sweep := StandardMaterial3D.new()
var _arms := Node3D.new()
var _fp_goblin: Goblin = null
var _current_look: Dictionary = GoblinLook.plain()
var _hand_tool := MeshInstance3D.new()
var _hold_at := HOLD_ONE[0]  # Where the right hand is, which way the handle points, and how
var _hold_axis := HOLD_ONE[1]  # far the left hand is on it too. All ease across from tool to tool.
var _hold_both := 0.0
var _hand_kind := ""
var _swing := 0.0
var _overshoot := 0.0  # 1 as a dig or fill lands, then down to 0: the hands slip a little too far.
var _pending_tool := ""
var _pending_fired := false
var _bob := 0.0
var _quarry_time := 0.0
var _quarry_running := false
var _debris_root := Node3D.new()
var _debris: Array[Dictionary] = []
var _debris_meshes: Array[Mesh] = []
var _torches_root := Node3D.new()
var _thrown_torches: Array[Dictionary] = []
var _zoop_active := false
var _zoop_start := Vector3.ZERO
var _zoop_places: Array[Dictionary] = []
var _zoop_first: Dictionary = {}  # The part that the row starts with.
var _zoop_stop := ""  # Why the row is no longer.
var _zoop_seen: Array = []
var _row_held := false  # The row follows the mouse until left click is let go.
var _turned := false  # The player has turned the part in hand, so it no longer faces by itself.
var _ahead_near := ""  # What the part in hand could be connected to by hand.
var _ahead: Array = []  # What the part in hand would be joined to here.
var _ahead_of: Array = []
var _ahead_in := 0.0
var _shown := Transform3D.IDENTITY  # Where the part in hand is drawn. It glides after where it will go.
var _shown_kind := ""
var _q_held := false
var _q_hold_time := 0.0
var _radial_open := false
var _radial_idx := 0
var _rock_mat: Material
var _dirt_mat: Material
var _wood_mat: Material
var _wire_good := StandardMaterial3D.new()
var _joins := StandardMaterial3D.new()  # Lines to what a copy will join.
var _arm_lag := Vector2.ZERO
var _arm_speed := Vector2.ZERO  # The arms hang on springs, so they trail and then settle.
var _stride := 0.0  # 0 standing, 1 walking, as far as the arms are concerned.
var _breath := 0.0
var _rung := 0.0  # How far up a ladder the hands have gone.


func _ready() -> void:
	get_window().files_dropped.connect(take_in)
	for pair: Array in [[_good, Color(0.3, 1.0, 0.4, 0.35)], [_bad, Color(1.0, 0.25, 0.2, 0.35)], [_fits, Color(0.34, 0.46, 0.2, 0.26)], [_clash, Color(0.85, 0.16, 0.1, 0.55)], [_mark, Color(1.0, 0.9, 0.2, 0.3)], [_sweep, Color(1.0, 0.88, 0.25, 0.16)]]:
		pair[0].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pair[0].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pair[0].albedo_color = pair[1]
	for pair: Array in [[_strap, Color(0.5, 0.36, 0.2)], [_strap_bad, Color(0.72, 0.16, 0.1)]]:
		pair[0].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pair[0].albedo_color = pair[1]
		pair[0].cull_mode = BaseMaterial3D.CULL_DISABLED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color(0.55, 0.36, 0.14, 0.22)
	add_child(_ghosts)
	add_child(_ore_ground)
	add_child(_debris_root)
	add_child(_torches_root)
	_rock_mat = Art.material("quarry_rock")
	_dirt_mat = Art.material("earth")
	_wood_mat = Art.material("oak_board")
	for wp: Array in [[_wire_good, Color(0.35, 1.0, 0.5, 0.9)]]:
		wp[0].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wp[0].albedo_color = wp[1]
	_joins.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_joins.albedo_color = Color(1.0, 0.72, 0.28)
	_joins.no_depth_test = true
	add_child(hud)
	hud.is_unlocked = func(k: String) -> bool:
		return world == null or bool(world.kind_unlocked(k))
	hud.cost_of_part = func(k: String) -> Array:
		if world == null:
			return []
		var size: Vector3 = World.KINDS[k].size
		var cost := GoblinFactory.part_cost_of({"k": k, "p": Vector3.ZERO, "len": size.x, "wid": size.z}, true)
		var have := world.components_left()
		return Guide.COSTS.filter(func(id: String) -> bool: return int(cost.get(id, 0)) > 0).map(
				func(id: String) -> Array: return [id, int(have.get(id, 0)), int(cost[id])])
	hud.bill_nearby = func() -> Dictionary: return world.bill_near(player.position, Bill.NEAR) if world != null and player != null else {}
	hud.look_of_player = func() -> Dictionary: return _current_look if not _current_look.is_empty() else GoblinLook.plain()
	_build_arms()
	if player != null and player.camera != null and _arms.get_parent() == null:
		player.camera.add_child(_arms)
	hud.part_picked.connect(func(picked: String) -> void:
		hold(picked)
		show_inventory(false))
	hud.copy_picked.connect(func(title: String) -> void:
		_take_design(title)
		show_inventory(false))
	hud.tool_picked.connect(func(picked: String) -> void:
		build_mode = false
		tool = picked)
	hud.leave_wanted.connect(show_inventory.bind(false))
	hud.craft_wanted.connect(func(about: String) -> void:
		hud.close()  # The mouse stays free and where it is.
		if open_crafting.is_valid():
			open_crafting.call("pocket")
			if about != "" and turn_to_recipes.is_valid():
				turn_to_recipes.call(about))


func _ghost(xf: Transform3D, spec: Dictionary, look: Material, grow := 1.0) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = Models.part(spec.k, World.size_of(spec))
	mesh.material_override = look
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.transform = xf.scaled_local(Vector3.ONE * grow)
	_ghosts.add_child(mesh)


## The part in hand, as it will look, with a wash that says whether it fits.
func _in_hand(xf: Transform3D, spec: Dictionary, fits: bool) -> void:
	_ghost(xf, spec, null)
	var mesh: MeshInstance3D = _ghosts.get_child(-1)
	mesh.transparency = 0.25
	mesh.material_overlay = _fits if fits else _clash


func aim(force_build := false) -> void:
	candidate = {}
	aimed_id = 0
	aimed_tag = ""
	aimed_node = null
	problem = "Nothing in reach."
	var camera: Camera3D = player.camera
	var from := camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH)
	ray.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	apart_run = {}
	if apart:
		var clear := REACH if hit.is_empty() else from.distance_to(hit.position) + 0.05
		apart_run = TakeApart.aimed(world, from, -camera.global_basis.z, clear)
		if not apart_run.is_empty():
			return
	if hit.is_empty():
		_check_pickup_assist(camera)
		if (build_mode or force_build) and hologram_locked and not _locked_candidate.is_empty():
			_refresh_locked_candidate()
		elif build_mode or force_build:
			_aim_past_edge()
		return
	aimed_id = hit.collider.get_meta("part_id", 0)
	aimed_tag = hit.collider.get_meta("tag", "")
	aimed_node = hit.collider
	hit_point = hit.position
	hit_normal = hit.normal
	if not aimed_tag.begins_with("pickup:") and aimed_id == 0:
		_check_pickup_assist(camera)
	if not build_mode and not force_build:
		problem = ""
		return
	if hologram_locked and not _locked_candidate.is_empty():
		_refresh_locked_candidate()
		return
	if not _turned and not stamping and not _zoop_active:
		yaw = Placing.facing(world, kind, aimed_id, hit_point, hit_normal, -camera.global_basis.z, yaw)
	# Out over a drop, the ground far below is not what is meant.
	if aimed_id == 0 and hit_point.y < player.global_position.y - 0.6 and _aim_past_edge():
		return
	var body := Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 0.65)
	# Snap decks & beams cleanly flush onto stone retaining walls / bridge abutments.
	if aimed_tag == "wall" and aimed_node is Node3D and kind in ["deck", "beam", "hinge", "torch", "post_lantern"]:
		var wall_xf: Transform3D = (aimed_node as Node3D).global_transform
		var wall_sz: Vector3 = aimed_node.get_meta("wall_size", Vector3(3.70, 1.75, 0.78))
		var top_y: float = wall_xf.origin.y + wall_sz.y
		var spec_w := {"k": kind, "len": length, "wid": width, "p": [0, 0, 0], "yaw": yaw, "up": upright}
		var sz_w := World.size_of(spec_w)
		var local_hit_w: Vector3 = wall_xf.affine_inverse() * hit_point
		var snap_x: float = snappedf(local_hit_w.x, GRID)
		var out_sign: float = 1.0 if local_hit_w.z >= 0.0 else -1.0
		var wall_cands: Array[Vector3] = []
		if kind in ["deck", "beam"] and not upright:
			var ext: float = wall_sz.z * 0.5 + sz_w.z * 0.5 - 0.12
			# Try extending across the open chasm side first (-out_sign, then +out_sign), then flush on top.
			for sgn: float in [-out_sign, out_sign]:
				wall_cands.append(wall_xf.origin + wall_xf.basis.x * snap_x + wall_xf.basis.z * sgn * ext + Vector3.UP * (wall_sz.y - sz_w.y * 0.5))
			wall_cands.append(wall_xf.origin + wall_xf.basis.x * snap_x + Vector3.UP * (wall_sz.y + sz_w.y * 0.5 - 0.02))
		else:
			wall_cands.append(wall_xf.origin + wall_xf.basis.x * snap_x + Vector3.UP * (wall_sz.y + sz_w.y * 0.5 - 0.02))
		for wp: Vector3 in wall_cands:
			var wcmd := {"c": "place", "k": kind, "p": wp, "yaw": yaw, "up": upright, "len": length, "wid": width, "on": 0}
			var wprob: String = world.place_problem(wcmd)
			var wxf := World.base_of({"k": kind, "len": length, "wid": width, "p": [wp.x, wp.y, wp.z], "yaw": yaw, "up": upright})
			if wprob == "" and not Geo.overlap(wxf, sz_w / 2.0, body, Vector3(0.3, 0.65, 0.3)):
				candidate = wcmd
				problem = ""
				return
		if not wall_cands.is_empty():
			var fp: Vector3 = wall_cands[0]
			candidate = {"c": "place", "k": kind, "p": fp, "yaw": yaw, "up": upright, "len": length, "wid": width, "on": 0}
			problem = world.place_problem(candidate)
			if problem == "":
				problem = "You are standing there."
			return
	var command := {"c": "place", "k": kind, "p": Vector3.ZERO, "yaw": yaw, "up": upright, "len": length, "wid": width, "on": aimed_id}
	# Gears mesh and shafts line up by themselves.
	for mount: Dictionary in world.mounts(command, hit_point, hit_normal):
		candidate = mount
		problem = world.place_problem(mount)
		var xf := World.base_of(_candidate_spec())
		if problem == "" and Geo.overlap(xf, World.size_of(mount) / 2.0, body, Vector3(0.3, 0.65, 0.3)):
			problem = "You are standing there."
		if problem == "":
			break
	if not candidate.is_empty():
		return
	var spec := {"k": kind, "len": length, "wid": width, "p": [0, 0, 0], "yaw": yaw, "up": upright}
	var size := World.size_of(spec)
	var turned := World.base_of(spec).basis
	var sides := _sides()
	for normal: Vector3 in sides:
		# Push the part out along the surface so that it rests flush against it.
		var extent := (absf(normal.dot(turned.x)) * size.x + absf(normal.dot(turned.y)) * size.y
				+ absf(normal.dot(turned.z)) * size.z) / 2.0
		var seat := -0.025 if aimed_id == 0 and not upright else 0.0
		var at: Vector3 = sides[normal] + normal * (extent + seat)
		var fine := Input.is_physical_key_pressed(KEY_SHIFT)
		var grid := 0.0 if not snap else FINE_GRID if fine else GRID
		if aimed_id != 0:
			command.yaw = yaw
			if snap and not fine:
				var next := Placing.carry_on(world, command, aimed_id, hit_point, _turned)
				if not next.is_empty():
					candidate = command.duplicate()
					candidate.merge(next, true)
					problem = _problem_at(candidate)
					# Over the bumps of rough ground.
					for lift in 4:
						if not problem.begins_with("Blocked by ground"):
							break
						candidate.p += Vector3.UP * 0.05
						problem = _problem_at(candidate)
					if problem == "":
						return
			at = Placing.against(world, spec, aimed_id, sides[normal], normal, grid, fine)
		elif snap:
			for axis in 3:
				if absf(normal[axis]) < 0.5:
					at[axis] = snappedf(at[axis], grid)
		command.p = at
		candidate = command
		problem = world.place_problem(command)
		# Rough ground: sit on the bumps rather than refuse.
		for lift in 4:
			if aimed_id != 0 or normal.y < 0.7 or upright or not problem.begins_with("Blocked by ground"):
				break
			command.p += Vector3.UP * 0.05
			problem = world.place_problem(command)
		if problem == "" and Geo.overlap(Transform3D(turned, at), size / 2.0, body, Vector3(0.3, 0.65, 0.3)):
			problem = "You are standing there."
		if problem == "":
			return


## Why a part can't go there, or "".
func _problem_at(place: Dictionary) -> String:
	var why: String = world.place_problem(place)
	if why != "":
		return why
	var at: Vector3 = place.p
	var xf := World.base_of({"k": place.k, "len": place.len, "wid": place.wid, "p": [at.x, at.y, at.z], "yaw": place.yaw, "up": place.up})
	var body := Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 0.65)
	return "You are standing there." if Geo.overlap(xf, World.size_of(place) / 2.0, body, Vector3(0.3, 0.65, 0.3)) else ""


## Standing on a deck and looking out past its edge, the next deck goes there.
func _aim_past_edge() -> bool:
	if kind != "deck" or not snap or stamping:
		return false
	var feet := player.global_position
	var down := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.5, feet + Vector3.DOWN * 0.5)
	down.exclude = [player.get_rid()]
	var space := get_world_3d().direct_space_state
	var under := space.intersect_ray(down)
	var on: int = under.collider.get_meta("part_id", 0) if not under.is_empty() else 0
	if on == 0:
		return false
	var camera: Camera3D = player.camera
	if not _turned and not _zoop_active:
		yaw = Placing.facing(world, kind, on, feet, Vector3.UP, -camera.global_basis.z, yaw)
	var place := {"c": "place", "k": kind, "yaw": yaw, "up": upright, "len": length, "wid": width}
	var next := Placing.past_edge(world, space, place, on, camera.global_position, -camera.global_basis.z, REACH)
	if next.is_empty():
		return false
	place.merge(next)
	var why := _problem_at(place)
	if why.begins_with("Blocked by ground"):
		return false  # It is the ground that is in reach here, not a drop.
	candidate = place
	problem = why
	return true


func _refresh_locked_candidate() -> void:
	_locked_candidate["k"] = kind
	_locked_candidate["yaw"] = yaw
	_locked_candidate["up"] = upright
	_locked_candidate["len"] = length
	_locked_candidate["wid"] = width
	candidate = _locked_candidate.duplicate()
	problem = world.place_problem(candidate)
	var lbody := Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 0.65)
	var lxf := World.base_of(_candidate_spec())
	if problem == "" and Geo.overlap(lxf, World.size_of(candidate) / 2.0, lbody, Vector3(0.3, 0.65, 0.3)):
		problem = "You are standing there."


func _candidate_spec() -> Dictionary:
	var at: Vector3 = candidate.p
	return {"k": kind, "len": length, "wid": width, "p": [at.x, at.y, at.z], "yaw": candidate.yaw, "up": candidate.up}


## Ways to face the new part, best first, each with the point it should touch. Usually only
## the surface aimed at. What a hinge swings goes against its side, wherever the hinge is hit.
func _sides() -> Dictionary:
	var spec := world.part(aimed_id)
	if spec.get("k") != "hinge" or spec.to != 0 or not kind in ["beam", "deck"]:
		return {hit_normal: hit_point}
	var hinge := world.pose(aimed_id)
	var side := hinge.basis.x.normalized()
	if absf(hit_normal.dot(side)) > 0.9:
		side = hit_normal  # Looking right at a side picks it. Otherwise, build away from the player.
	elif side.dot(hinge.origin - player.camera.global_position) < 0.0:
		side = -side
	var reach := World.size_of(spec).x / 2.0
	return {side: hinge.origin + side * reach, -side: hinge.origin - side * reach}


func try_place() -> void:
	build_mode = true
	aim(true)
	if stamping:
		_stamp()
		return
	if _zoop_active:
		_place_row()
		return
	if problem != "":
		message = problem
		return
	_set_down(candidate)


func _set_down(place: Dictionary) -> void:
	message = send.call(place)
	if message == "":
		hologram_locked = false
		_locked_candidate = {}
		_placed_feel(place)
		message = _joined(world.last_id)


## The knock of a part going into place.
func _placed_feel(place: Dictionary) -> void:
	_swing = 1.0
	if player.has_method("add_kick"):
		player.add_kick(-1.1, 0.008)


## Says what a part just placed was connected to.
func _joined(id: int) -> String:
	var spec := world.part(id)
	if spec.get("k") != kind:
		return ""  # A guest hears back from the host later.
	var said: Array[String] = []
	if spec.k == "rail":
		var lone: String = world.rail_problem(id)
		if lone != "":
			return "Not joined to the track. " + lone
		if spec.to != 0:
			return "Joined to the track."
		for other: int in world.ids():
			if other != id and world.part(other).k == "rail":
				return "Starts a new track."
		return "Lay another within 10 m, and they join."
	var driver := world.driver_of(id)
	if spec.k == "hauler":
		return "Build a bin on its bed, then aim at the hauler and press E to drive it."
	if spec.k == "dock":
		return "Carts stop here. Link a bin on the cart to a machine beside the clamp, or the other way around."
	if spec.k == "cart" and driver != 0:
		return "On the track, and the winch has hold of it." if world.motor_of(driver) != 0 else "On the track. Build a bin or deck on it, and hold T to push it."
	if driver != 0 and world.load_of(driver) == id:
		said.append("Connected to the %s." % _name(driver))
		if world.part(driver).k == "hinge":
			said.append("Press E to unlock the hinge, and it swings.")
		else:
			said.append("Aim at it and %s." % _how_to_move(driver))
	elif spec.to != 0:
		said.append("Connected to the %s." % _name(spec.to))
	if spec.from != 0:
		said.append("Its belt runs to the %s." % _name(spec.from))
	elif spec.k in TURNING and world.speed(id) != 0.0:
		said.append("It turns%s." % _pace(world.speed(id)))
	var reach := _could_join(id)
	if reach != "":
		said.append("Press F on it to connect it to the %s." % reach)
	return " ".join(said)


## The nearest part that a belt could join this one to, if it still needs one.
func _could_join(id: int) -> String:
	var spec := world.part(id)
	var joins := func(k: String) -> bool: return World.FEEDS.has(k) or World.NEEDS.has(k) or k in ["wheel", "windmill", "steam_engine", "pulley", "clutch", "chest"]
	if not joins.call(spec.k):
		return ""
	var at := world.pose(id).origin
	var best := LONGEST
	var name := ""
	for other: int in world.ids():
		var far := at.distance_to(world.pose(other).origin)
		var next := world.part(other)
		if other != id and far < best and joins.call(next.k) and next.to != id and next.from != id and world.link_problem(id, other) == "":
			best = far
			name = _name(other)
	return name


## How fast and which way, such as " backwards at 10 rpm".
func _pace(speed: float) -> String:
	return (" backwards" if speed < 0.0 else "") + " at %s rpm" % Hud.number(speed * World.WHEEL_RPM)


## The sums for an aimed part: what it takes, and how much of its waterwheels' power is used.
func _power_lines(id: int) -> Array[String]:
	var lines: Array[String] = []
	var k: String = world.part(id).k
	var power := world.power(id)
	if World.NEEDS.has(k) and not power.is_empty():
		var lifts := ", lifts up to %d" % world.capacity_of(id) if k == "winch" and world.speed(id) != 0.0 else ""
		lines.append("Takes %s power at %s rpm%s.   %s" % [Hud.number(power.takes), Hud.number(power.geared), lifts, Hud.needs(k)])
	elif World.NEEDS.has(k) and k != "hinge":
		lines.append(Hud.needs(k))
	if power.is_empty():
		return lines
	if power.needs > power.gives:
		lines.append("Waterwheels overloaded: %s power needed, %s given. Everything runs at %d%% speed." % [Hud.number(power.needs), Hud.number(power.gives), roundi(100.0 * power.gives / power.needs)])
		if k == "wheel":
			lines.append("Put another waterwheel beside it, or join one with F.")
	elif k != "wheel" or not world.stock().power:
		lines.append("Waterwheel power used: %s of %s" % [Hud.number(power.needs), Hud.number(power.gives)])
	return lines


## How T works on what this moves.
func _how_to_move(mover: int) -> String:
	var on_rails: bool = world.part(mover).k == "rail"
	var engine := world.motor_of(mover) if world.part(mover).k == "hinge" or on_rails else mover
	if on_rails and engine == 0:
		return "hold T to push it the way you face"
	if engine == 0:
		return "press T to move it" if world.part(mover).from != 0 or world.speed(mover) != 0.0 else "hold T to push it"
	return "hold T to crank it" if world.part(engine).k == "winch" and not world.turning(engine) else "press T to move it"


## Pushes an aimed cart that no winch pulls, the way the player faces. True if that is what was aimed at.
func _push_cart() -> bool:
	var start := world.mover_of(aimed_id)
	if start == 0 or world.part(start).k != "rail" or world.motor_of(start) != 0:
		return false
	var state := world.state(start)
	var on: bool = -player.camera.global_basis.z.dot(world.pose(world.load_of(start)).basis.x) > 0.0
	if state.prog == 0.0 or state.prog == 1.0:
		on = state.prog == 0.0  # There is only one way to go.
	if int(state.goal) != int(on):
		return _do({"c": "toggle", "id": start}) or true
	return _do({"c": "work", "id": start}) or true


## A cart pushed by hand needs somebody beside it, or riding on it.
func _keeps_up() -> bool:
	if world.part(_pushing).get("k") != "rail" or world.motor_of(_pushing) != 0:
		return true
	return world.pose(world.load_of(_pushing)).origin.distance_to(player.global_position) < 4.0


## Is a message on screen? The next part's problems can wait until it has been read.
func _just_told() -> bool:
	return message != "" and _message_left > 0.0


func _name(id: int) -> String:
	return Hud.title(world.part(id).get("k", ""))


func _targets() -> Array:
	if not selected.is_empty():
		return selected.duplicate()
	return Array(world.assembly(aimed_id))


## True unless it was refused. A guest hears about the host's refusal later.
func _do(command: Dictionary, done := "") -> bool:
	var result: String = send.call(command)
	if result != "" and (result.contains("Bedrock") or result.contains("Valley wall")):
		_spawn_debris(hit_point, hit_normal, 10, true)
		if player != null and player.has_method("add_kick"):
			player.add_kick(3.2, 0.035)
	message = result if result != "" else done
	return result == ""


func _on_land() -> bool:
	if aimed_tag != "land":
		message = "Aim at the ground."
	return aimed_tag == "land"


## Worn ground lies a little below the level it was made at.
func _floor_height() -> float:
	return snappedf(player.global_position.y, 0.5)


func start_tutorial() -> void:
	unlocked_tools = []
	build_unlocked = false
	build_mode = false
	tool = ""
	tutorial.start()


func unlock_sandbox_tools() -> void:
	unlocked_tools = ["dig", "fill", "axe", "level", "ramp"]
	build_unlocked = true
	if tool == "":
		tool = "dig"
	tutorial.stop()


## Preserves legacy callers without turning off campaign gating.
func unlock_all() -> void:
	unlock_sandbox_tools()


func export_session() -> Dictionary:
	return {
		"tutorial_step": tutorial_step,
		"tutorial": tutorial.step_id(),
		"tutorial_land": TutorialLand.SHAPE,
		"unlocked_tools": unlocked_tools.duplicate(),
		"build_unlocked": build_unlocked,
		"build_mode": build_mode,
		"tool": tool,
		"kind": kind,
		"quarry_time": _quarry_time,
		"quarry_running": _quarry_running,
		"found_logs": found_logs.duplicate(),
	}


func restore_session(meta: Dictionary, is_gated: bool) -> void:
	if meta.is_empty():
		if not is_gated:
			unlock_sandbox_tools()
		else:
			var any_kit: bool = _any_kit_unlocked()
			tutorial_step = -1 if any_kit else 1
			unlocked_tools.assign(["dig"] if any_kit else [])
			build_unlocked = any_kit
			build_mode = false
			tool = "dig" if any_kit else ""
		return
	tutorial.restore(meta)
	if meta.has("unlocked_tools") and meta["unlocked_tools"] is Array:
		var restored: Array[String] = []
		for t: Variant in meta["unlocked_tools"]:
			var ts: String = str(t)
			if ts in TOOLS and not (ts in restored):
				restored.append(ts)
		unlocked_tools = restored
	if meta.has("build_unlocked"):
		build_unlocked = bool(meta["build_unlocked"])
	if meta.has("build_mode"):
		build_mode = bool(meta["build_mode"]) and build_unlocked
	if meta.has("tool"):
		var tval: String = str(meta["tool"])
		tool = tval if (tval in unlocked_tools) else (unlocked_tools[0] if not unlocked_tools.is_empty() else "")
	if meta.has("kind") and World.KINDS.has(str(meta["kind"])):
		kind = str(meta["kind"])
	if meta.has("quarry_time"):
		_quarry_time = maxf(0.0, float(meta["quarry_time"]))
	if meta.has("quarry_running"):
		_quarry_running = bool(meta["quarry_running"])
	if meta.has("found_logs") and meta["found_logs"] is Array:
		found_logs.clear()
		for lv: Variant in meta["found_logs"]:
			var li: int = int(lv)
			if not (li in found_logs):
				found_logs.append(li)


func _any_kit_unlocked() -> bool:
	if world == null:
		return false
	return world.unlocks().any(func(group: Dictionary) -> bool: return group.open)


func _talk_npc(npc_name: String) -> void:
	if is_instance_valid(aimed_node) and aimed_node.has_method("speak"):
		aimed_node.speak(tutorial.line_for(npc_name) if Geo.site_at(player.position) == "yard" else "")


func _start_tool_swing(action: String) -> void:
	if action == "" or _swing > 0.15:
		return
	if action == "fill_place":
		if not ("fill" in unlocked_tools):
			return
		if world != null and int(world.stock().get("stone", 0)) <= 0:
			message = "Out of carried fill stone (0 L) — dig rock or dirt first!"
			return
	elif not (action in unlocked_tools):
		return
	_swing = 1.0
	_pending_tool = action
	_pending_fired = false
	var dig_cd: float = DIG_EVERY
	if action == "dig" and world != null and bool(world.stock().get("gated", false)):
		var ptier: int = int(world.stock().get("pick_tier", 0))
		if ptier == 1:
			dig_cd = 0.72
		elif ptier >= 2:
			dig_cd = 0.44
	_next_dig = dig_cd


func _execute_tool_impact(action: String) -> void:
	aim()
	if strike.is_valid() and strike.call():
		return
	match action:
		"dig":
			if aimed_tag == "camp_ore":
				var feel_ore: Dictionary = TOOL_FEEL.dig
				if player.has_method("add_kick"):
					player.add_kick(feel_ore.kick, feel_ore.shake)
				_spawn_debris(hit_point, hit_normal, 8, true)
				if _do({"c": "mine_vein", "p": hit_point}, "+1 Iron Ore! Feed it into the Crusher (E)!"):
					_overshoot = 1.0
				return
			if not _on_land():
				return
			var soil: int = world.land_soil(hit_point)
			if soil != Geo.Soil.ROCK and Geo.site_at(hit_point) != "quarry":
				message = "Loose earth needs the Shovel (2)."
				if player.has_method("add_kick"):
					player.add_kick(-0.7, 0.005)
				return
			var feel: Dictionary = TOOL_FEEL.dig
			if player.has_method("add_kick"):
				player.add_kick(feel.kick, feel.shake)
			_spawn_debris(hit_point, hit_normal, 8, true)
			if _do({"c": "dig", "p": hit_point, "size": dig_size}):
				_overshoot = 1.0
				if bool(world.stock().get("gated", false)) and world.my_ore() >= World.ARMFUL and int(world.seam_at(hit_point).get("cargo", -1)) == 0:
					message = "Your arms are full (%d ore), so this ore stays in the rock. Feed a machine or a bin." % World.ARMFUL
		"fill":
			if not _on_land():
				return
			var soil: int = world.land_soil(hit_point)
			if soil == Geo.Soil.ROCK:
				message = "Solid rock needs the Pickaxe (1)."
				if player.has_method("add_kick"):
					player.add_kick(-1.0, 0.01)
				return
			var feel: Dictionary = TOOL_FEEL.fill
			if player.has_method("add_kick"):
				player.add_kick(feel.kick, feel.shake)
			_spawn_debris(hit_point, hit_normal, 6, false)
			if _do({"c": "dig", "p": hit_point, "size": dig_size}):
				_overshoot = 1.0
		"fill_place":
			if not _on_land():
				return
			var feel: Dictionary = TOOL_FEEL.fill
			if player.has_method("add_kick"):
				player.add_kick(feel.kick, feel.shake)
			_spawn_debris(hit_point, hit_normal, 6, false)
			if _do({"c": "fill", "p": hit_point, "size": dig_size}):
				_overshoot = 1.0
		"axe":
			if aimed_tag.begins_with("tree:"):
				var feel: Dictionary = TOOL_FEEL.axe
				if player.has_method("add_kick"):
					player.add_kick(feel.kick, feel.shake)
				_spawn_debris(hit_point, hit_normal, 8, false, _wood_mat)
				var tree_idx: int = int(aimed_tag.get_slice(":", 1))
				var was_felled: bool = bool(world.tree_felled(tree_idx))
				var err: String = send.call({"c": "strike_tree", "tree": tree_idx, "p": hit_point})
				if err != "":
					message = err
				if err == "" and sounds != null:
					sounds.play_chop(hit_point, bool(world.tree_felled(tree_idx)) and not was_felled)
				if err != "":
					pass
				elif tree_idx >= Forest.FIRST:
					view.shake_wild_tree(tree_idx)
					message = "TIMBER! +6 Timber" if bool(world.tree_felled(tree_idx)) else "Chopping... (%d/4)" % int(world.tree_hit_count(tree_idx))
				elif bool(world.tree_felled(tree_idx)):
					if view != null and view.has_method("shudder_tree"):
						view.shudder_tree(tree_idx, player.global_position, not was_felled)
					message = "TIMBER! Chop the fallen logs for wood!"
					if voices != null:
						voices.trigger_bark("on_tree_chopped")
				else:
					if view != null and view.has_method("shudder_tree"):
						view.shudder_tree(tree_idx, player.global_position, false)
					message = "Chopping oak... (%d/4)" % int(world.tree_hit_count(tree_idx))
			elif aimed_tag.begins_with("log:"):
				var feel_l: Dictionary = TOOL_FEEL.axe
				if player.has_method("add_kick"):
					player.add_kick(feel_l.kick, feel_l.shake)
				_spawn_debris(hit_point, hit_normal, 8, false, _wood_mat)
				var tidx: int = int(aimed_tag.get_slice(":", 1))
				var seg: int = int(aimed_tag.get_slice(":", 2))
				var err_l: String = send.call({"c": "strike_log", "tree": tidx, "seg": seg, "p": hit_point})
				if view != null and view.has_method("shudder_log"):
					view.shudder_log(tidx, seg)
				if err_l == "" and sounds != null:
					sounds.play_chop(hit_point, false)
				if err_l != "":
					message = err_l
				elif bool(world.log_chopped(tidx, seg)):
					message = "+4 Timber!"
				else:
					message = "Splitting log... (%d/2)" % int(world.log_hit_count(tidx, seg))
			else:
				message = "Aim at an oak tree or fallen log with the Axe!"
		"level":
			if not _on_land():
				return
			var feel: Dictionary = TOOL_FEEL.level
			if player.has_method("add_kick"):
				player.add_kick(feel.kick, feel.shake)
			_spawn_debris(hit_point, hit_normal, 6, false)
			_do({"c": "level", "p": Vector3(hit_point.x, _floor_height(), hit_point.z), "size": dig_size}, "Leveled.")
		"ramp":
			if not _on_land():
				return
			var feel: Dictionary = TOOL_FEEL.ramp
			if ramp_from == Vector3.INF:
				if player.has_method("add_kick"):
					player.add_kick(feel.kick * 0.6, feel.shake * 0.6)
				ramp_from = hit_point
				message = "Ramp starts here. Click its other end (right click cancels)."
			else:
				if player.has_method("add_kick"):
					player.add_kick(feel.kick, feel.shake)
				_spawn_debris(hit_point, hit_normal, 6, false)
				_do({"c": "grade", "from": ramp_from, "to": hit_point, "size": dig_size * 1.5}, "Ramp made.")
				ramp_from = Vector3.INF


func _dig() -> void:
	if not ("dig" in unlocked_tools):
		message = "Pick up the Pickaxe first."
		return
	_next_dig = DIG_EVERY
	_swing = 1.0
	_execute_tool_impact("dig")


func _check_pickup_assist(camera: Camera3D) -> void:
	if view == null or not ("_scenery" in view):
		return
	var scenery: Node = view._scenery
	var cam_pos: Vector3 = camera.global_position
	var cam_fwd: Vector3 = -camera.global_basis.z
	var best_dot: float = cos(deg_to_rad(26.0))
	var best_tag: String = ""
	var best_node: Node = null
	for ch in scenery.get_children():
		if not (ch is Node3D) or not (ch as Node3D).visible:
			continue
		var t: String = str(ch.get_meta("tag", ""))
		if not t.begins_with("pickup:") and not t.begins_with("scrap:"):
			continue
		var to_p: Vector3 = (ch as Node3D).global_position - cam_pos
		var dist: float = to_p.length()
		if dist > 2.3 or dist < 0.05:
			continue
		var d: float = cam_fwd.dot(to_p / dist)
		if d > best_dot:
			best_dot = d
			best_tag = t
			best_node = ch
	if best_tag != "":
		aimed_tag = best_tag
		aimed_node = best_node
		problem = ""


func _take_weapon(at: int) -> void:
	if at < 0 or at >= WEAPONS.size():
		return
	var wanted: String = WEAPONS[at]
	if wanted == "jar" and tool == "jar" or wanted == "jar" and Arms.count(world.stock(), "jar") == 0 and Arms.count(world.stock(), "keg") != 0:
		wanted = "keg"
	if Arms.count(world.stock(), wanted) == 0:
		message = "No %s yet. Press C to make one." % Arms.TITLES[wanted]
		return
	tool = wanted
	message = Arms.HINTS[wanted]


func _use_tool() -> void:
	if tool in Arms.ALL:
		if fire.is_valid() and fire.call():
			_swing = 1.0
		return
	if tool == "torch":
		_toss_scouting_torch()
		return
	if unlocked_tools.is_empty():
		message = "Your hands are empty. Gather what lies about (E), then press C to craft."
		return
	# Smart contextual auto-switch among unlocked hand tools on Left-click.
	if aimed_tag.begins_with("tree:") or aimed_tag.begins_with("log:"):
		if "axe" in unlocked_tools:
			tool = "axe"
		else:
			message = "You need a hatchet for that. Press C to craft one."
			return
	elif aimed_tag == "camp_ore":
		if "dig" in unlocked_tools:
			tool = "dig"
		else:
			message = "You need a pickaxe for that. Press C to craft one."
			return
	elif aimed_tag == "land" and world != null:
		var soil: int = world.land_soil(hit_point)
		if soil != Geo.Soil.ROCK and Geo.site_at(hit_point) != "quarry" and tool == "dig":
			if "fill" in unlocked_tools:
				tool = "fill"
			else:
				message = "Loose earth needs a spade. Press C to craft one."
				return
		elif soil == Geo.Soil.ROCK and tool == "fill":
			if "dig" in unlocked_tools:
				tool = "dig"
	if tool == "" or not (tool in unlocked_tools):
		return
	_start_tool_swing(tool)


func _ensure_debris_meshes() -> void:
	if not _debris_meshes.is_empty():
		return
	var rkit := Shapes.new(21)
	rkit.stone(Vector3.ZERO, Vector3(0.06, 0.045, 0.05), "quarry_rock", 0.35, 0.24, Basis.IDENTITY, 3)
	_debris_meshes.append(rkit.build())
	var dkit := Shapes.new(22)
	dkit.stone(Vector3.ZERO, Vector3(0.055, 0.04, 0.055), "earth", 0.12, 0.22, Basis.IDENTITY, 3)
	_debris_meshes.append(dkit.build())
	var wkit := Shapes.new(23)
	wkit.bar(Vector3(-0.08, 0, 0), Vector3(0.08, 0, 0), 0.025, 0.014, Vector3.UP, "oak_board", 0.008)
	_debris_meshes.append(wkit.build())


func _spawn_debris(at: Vector3, normal: Vector3, count: int, is_rock: bool, mat_override: Material = null) -> void:
	_ensure_debris_meshes()
	var mesh_idx: int = 2 if mat_override == _wood_mat else (0 if is_rock else 1)
	var chosen_mesh: Mesh = _debris_meshes[mesh_idx]
	for i in count:
		var mesh := MeshInstance3D.new()
		mesh.mesh = chosen_mesh
		mesh.scale = Vector3.ONE * randf_range(0.75, 1.45)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.position = at + normal * 0.08
		_debris_root.add_child(mesh)
		var out := (normal + Vector3(randf_range(-0.9, 0.9), randf_range(0.4, 1.3), randf_range(-0.9, 0.9))).normalized()
		var vel := out * randf_range(1.5, 3.8)
		var spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		_debris.append({"node": mesh, "vel": vel, "spin": spin, "life": 0.55})


func _update_debris(delta: float) -> void:
	var i := _debris.size() - 1
	while i >= 0:
		var d: Dictionary = _debris[i]
		var life: float = d.life - delta
		var node: MeshInstance3D = d.node
		if life <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_debris.remove_at(i)
		else:
			var vel: Vector3 = d.vel + Vector3.DOWN * (12.0 * delta)
			node.position += vel * delta
			node.rotation += d.spin * delta
			var fade := clampf(life / 0.25, 0.01, 1.0)
			node.scale = Vector3.ONE * fade
			d.vel = vel
			d.life = life
		i -= 1


func _draw_preview() -> void:
	if player != null and world != null:
		_ore_ground.show_near(world, player.global_position, build_mode and kind == "miner" and not stamping)
	for child in _ghosts.get_children():
		_ghosts.remove_child(child)
		child.queue_free()
	if not candidate.is_empty():
		if stamping:
			_draw_design()
		elif not _zoop_active:
			var spec := _candidate_spec()
			if problem == "" or not _just_told():
				var xf := World.base_of(spec)
				if _shown_kind != kind or _shown.origin.distance_to(xf.origin) > 2.5:
					_shown = xf
				else:
					_shown = _shown.interpolate_with(xf, 0.45)
				_shown_kind = kind
				_in_hand(_shown, spec, problem == "")
				if problem == "":
					_draw_lines(Designs.links(_ahead))
	if _zoop_active:
		for place: Dictionary in _zoop_places:
			var at: Vector3 = place.p
			var spec := {"k": place.k, "len": place.len, "wid": place.wid, "p": [at.x, at.y, at.z], "yaw": place.yaw, "up": place.up}
			_in_hand(World.base_of(spec), spec, true)
	if apart:
		var ids := _to_take() if apart_run.is_empty() else []
		for id: int in ids:
			_ghost(world.pose(id), world.part(id), _clash, 1.03)
		for run: Dictionary in TakeApart.runs(world) if apart_run.is_empty() and not ids.is_empty() else [apart_run]:
			if not run.is_empty() and (run == apart_run or run.from in ids or run.to in ids):
				var bar := TakeApart.bar(run)
				bar.material_override = _clash
				_ghosts.add_child(bar)
	for id: int in selected:
		if not world.part(id).is_empty():
			_ghost(world.pose(id), world.part(id), _mark, 1.05)
	if link_from != 0:
		for id in _find_partners():
			_ghost(world.pose(id), world.part(id), _good, 1.04)
		_draw_stretch()
		return
	# Target plane / slope preview for Rake (level) and Grader (ramp).
	if not build_mode and aimed_tag == "land" and tool in ["level", "ramp"]:
		_draw_grading_preview()
	# 8-step stop-to-stop motion-sweep trail: where an aimed hinge, winch or ram carries its load.
	_sweep_warning = ""
	var driver := world.mover_of(aimed_id)
	if driver != 0 and (world.part(aimed_id).get("k", "") in ["hinge", "winch", "ram", "sheave"] or build_mode):
		var moves := world.moves(driver)
		var ignore := Array(moves) + [driver, world.motor_of(driver)]
		for step_t: float in [0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1.0]:
			for id in moves:
				var xf := world.pose_if(id, driver, step_t)
				var why: String = world.blocker(xf, World.size_of(world.part(id)) / 2.0, ignore)
				var clear := why == ""
				if not clear and _sweep_warning == "":
					_sweep_warning = "Motion sweep hits %s around %d%% travel" % [why, roundi(step_t * 100.0)]
				var mat: Material = (_mark if is_equal_approx(step_t, 1.0) else _sweep) if clear else _bad
				_ghost(xf, world.part(id), mat)


## The belt being run, slung from the first part to whatever the player points at.
func _draw_stretch() -> void:
	var from := world.pose(link_from).origin
	var camera: Camera3D = player.camera
	var to := hit_point
	if aimed_id != 0 and aimed_id != link_from:
		to = world.pose(aimed_id).origin
	elif aimed_id == link_from or aimed_id == 0 and aimed_node == null:
		to = camera.global_position - camera.global_basis.z * 2.5 + Vector3.DOWN * 0.3
	var long := from.distance_to(to)
	if long < 0.3:
		return
	var fits := long <= _belt_reach() if aimed_id == 0 or aimed_id == link_from else world.link_problem(link_from, aimed_id) == ""
	var side := (to - from).cross(Vector3.UP)
	side = (Vector3.RIGHT if side.length() < 0.01 else side.normalized()) * 0.06
	var strap := ImmediateMesh.new()
	# Two runs, as a belt has, the lower one slacker.
	for run: Array in [[0.12, 0.02], [-0.12, 0.05]]:
		strap.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 17:
			var f := i / 16.0
			var at: Vector3 = from.lerp(to, f) + Vector3.UP * (run[0] - sin(f * PI) * long * float(run[1]))
			strap.surface_add_vertex(at - side)
			strap.surface_add_vertex(at + side)
		strap.surface_end()
		# And its edge, or it is a thread when seen from the side.
		strap.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 17:
			var f := i / 16.0
			var at: Vector3 = from.lerp(to, f) + Vector3.UP * (run[0] - sin(f * PI) * long * float(run[1]))
			strap.surface_add_vertex(at)
			strap.surface_add_vertex(at + Vector3.DOWN * 0.05)
		strap.surface_end()
	var node := MeshInstance3D.new()
	node.mesh = strap
	node.material_override = _strap if fits else _strap_bad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghosts.add_child(node)


## How far a belt from the first part can go at most.
func _belt_reach() -> float:
	return LONGEST if World.FEEDS.has(world.part(link_from).get("k", "")) else 15.0


func _draw_grading_preview() -> void:
	var wire := ImmediateMesh.new()
	wire.surface_begin(Mesh.PRIMITIVE_LINES)
	if tool == "level":
		var y: float = _floor_height() + 0.02
		var r: float = dig_size
		var cx: float = hit_point.x
		var cz: float = hit_point.z
		for s: float in [-1.0, -0.33, 0.33, 1.0]:
			wire.surface_add_vertex(Vector3(cx - r, y, cz + s * r))
			wire.surface_add_vertex(Vector3(cx + r, y, cz + s * r))
			wire.surface_add_vertex(Vector3(cx + s * r, y, cz - r))
			wire.surface_add_vertex(Vector3(cx + s * r, y, cz + r))
		wire.surface_add_vertex(hit_point)
		wire.surface_add_vertex(Vector3(cx, y, cz))
	elif tool == "ramp":
		var hw: float = dig_size * 1.5
		if ramp_from == Vector3.INF:
			var p0: Vector3 = hit_point + Vector3.UP * 0.03
			wire.surface_add_vertex(p0 + Vector3(-hw * 0.5, 0, 0))
			wire.surface_add_vertex(p0 + Vector3(hw * 0.5, 0, 0))
			wire.surface_add_vertex(p0 + Vector3(0, 0, -hw * 0.5))
			wire.surface_add_vertex(p0 + Vector3(0, 0, hw * 0.5))
		else:
			var a: Vector3 = ramp_from + Vector3.UP * 0.03
			var b: Vector3 = hit_point + Vector3.UP * 0.03
			var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
			var side: Vector3 = (flat.normalized().cross(Vector3.UP) if flat.length() > 0.05 else Vector3.RIGHT) * hw
			wire.surface_add_vertex(a - side)
			wire.surface_add_vertex(b - side)
			wire.surface_add_vertex(a + side)
			wire.surface_add_vertex(b + side)
			for i in 7:
				var f: float = float(i) / 6.0
				var mid: Vector3 = a.lerp(b, f)
				wire.surface_add_vertex(mid - side)
				wire.surface_add_vertex(mid + side)
	wire.surface_end()
	var node := MeshInstance3D.new()
	node.mesh = wire
	node.material_override = _wire_good
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghosts.add_child(node)


## Parts that the one being connected can go to. Worked out again only when the build changes.
func _find_partners() -> Array[int]:
	var now := [link_from, world.revision]
	if _partners_for != now:
		_partners_for = now
		_partners.clear()
		var from := world.pose(link_from).origin
		for id in world.ids():
			if id != link_from and from.distance_to(world.pose(id).origin) < 30.0 and world.link_problem(link_from, id) == "":
				_partners.append(id)
	return _partners


## What can be done with whatever is under the crosshair.
func aim_text() -> String:
	var lines: Array[String] = []
	var spec := world.part(aimed_id)
	if link_from != 0:
		if aimed_id == 0 or aimed_id == link_from:
			lines.append("Connecting the %s" % _name(link_from))
			lines.append("Nothing in reach can take it." if _find_partners().is_empty() else "Aim at a green part, then click or press F.")
			if aimed_id == 0 and aimed_node != null:
				lines.append("%.0f m of %.0f m" % [world.pose(link_from).origin.distance_to(hit_point), _belt_reach()])
			lines.append("Right click   cancel")
		else:
			var why := world.link_problem(link_from, aimed_id)
			lines.append("%s to %s, %.1f m" % [_name(link_from), _name(aimed_id), world.pose(link_from).origin.distance_to(world.pose(aimed_id).origin)])
			var price := _price(world.link_cost(link_from, aimed_id))
			if price != "":
				lines.append("The belt takes " + price)
			lines.append("Click or F   connect them" if why == "" else why)
		return "\n".join(lines)
	if apart and (not apart_run.is_empty() or aimed_id != 0):
		return "\n".join(_apart_lines())
	if spec.is_empty():
		if aimed_tag == "":
			lines.append_array(_far_machine())
		if aimed_tag.begins_with("npc:"):
			lines.append(aimed_tag.get_slice(":", 1).capitalize())
			var mutter: String = str(aimed_node.get("muttering")) if is_instance_valid(aimed_node) else ""
			if mutter != "" and mutter != "<null>":
				lines.append(mutter)
			if is_instance_valid(aimed_node) and str(aimed_node.get("mood")) not in ["", "<null>"]:
				lines.append(aimed_node.mood)
			lines.append("E   talk")
		elif aimed_tag.begins_with("pickup:"):
			var item_key := aimed_tag.get_slice(":", 1)
			var label: String = "Builder's Wrench (Build Mode)" if item_key == "build" else str(TOOL_NAMES.get(item_key, item_key))
			lines.append("E   Pick up %s" % label)
		elif aimed_tag.begins_with("scrap:"):
			var skind: int = int(aimed_tag.get_slice(":", 1))
			var left: int = (aimed_node.get_meta("sids", [0]) as Array).filter(func(one: int) -> bool: return not world.scrap_gathered(one)).size() if is_instance_valid(aimed_node) else 1
			lines.append(str(SCRAP_NAMES[clampi(skind, 0, SCRAP_NAMES.size() - 1)]))
			var verb: String = ["snap off", "pry out", "cut", "scrape off"][skind] if skind < 4 and is_instance_valid(aimed_node) and aimed_node.has_meta("source") else "gather"
			lines.append("E   " + verb if left <= 1 else "E   %s all %d" % [verb, left])
		elif aimed_tag.begins_with("worker:"):
			var wid_t: int = int(aimed_tag.get_slice(":", 1))
			lines.append("Goblin Worker #%d" % wid_t)
			for wd: Dictionary in world.workers_list():
				if int(wd.get("id", 0)) == wid_t:
					var roles: Array[String] = ["Idle", "Cranker", "Porter", "Stoker", "Watchman"]
					lines[-1] = "%s, %s" % [str(wd.get("name", "Goblin")), roles[clampi(int(wd.get("role", 0)), 0, 4)].to_lower()]
					if str(wd.get("status", "")) != "":
						lines.append(str(wd.status).left(1).to_upper() + str(wd.status).substr(1))
					lines.append_array(Cargo.porter_lines(world, wd))
			lines.append("E   Assign Role (Cranker / Porter / Stoker / Watchman)")
		elif aimed_tag.begins_with("rescue:"):
			lines.append("Stranded Crew #3 Goblin")
			lines.append("E   Rescue & recruit to your workforce!")
		elif aimed_tag.begins_with("mishap_log:"):
			var lidx: int = int(aimed_tag.get_slice(":", 1))
			lines.append("Crew #3 Mishap Log #%d" % (lidx + 1))
			lines.append("E   Read & copy into Tinker's Sketchbook")
		elif aimed_tag == "brazier":
			lines.append("Camp Brazier")
			lines.append("E   Wait until morning")
		elif aimed_tag == "camp_bench":
			lines.append("Camp Workbench")
			lines.append("E   Reverse-engineer Act 1 machines")
		elif aimed_tag == "order_board":
			lines.append("Order Board")
			lines.append("E   Read the letters")
		elif aimed_tag == "motherlode_hoist":
			lines.append("Grand Motherlode Hoist (Act 5)")
			lines.append("E   Commission Hoist (2 Steel, 1 Crystal, 1 Silver)")
		elif aimed_tag.begins_with("log:"):
			lines.append("Fallen Oak Log")
			lines.append("Left-click with Axe to split for +4 Timber")
		elif aimed_tag == "camp_ore":
			lines.append("Exposed Iron Vein")
			lines.append("Left-click with Pickaxe to mine raw ore")
		elif aimed_tag.begins_with("web:"):
			lines.append("E   gather silk")
		elif aimed_tag == "bench":
			lines.append("E   unlock silk cable (needs %d silk and %d iron)" % [World.SILK_COST, World.IRON_COST])
		elif not _find_zipline_segment().is_empty() and (build_unlocked or not bool(world.stock().get("gated", false))):
			lines.append("E   Hook Wrench & Zipline downhill (Space drops off)")
		elif aimed_tag == "land" and not build_mode and tool in ["dig", "fill", "level", "ramp"]:
			if tool == "dig" and not world.seam_at(hit_point).is_empty():
				lines.append(Hud.seam_line(world.seam_at(hit_point)))
			var near_lost: int = int(world.unanchored_near_dig(hit_point, dig_size))
			if near_lost > 0:
				lines.append("Warning: digging here undermines %d grounded part(s)!" % near_lost)
			if tool == "fill":
				var litres: int = int(world.stock().get("stone", 0))
				lines.append("Right-click / C: fill (%s)" % ("%d L stone carried" % litres if litres > 0 else "0 L stone — dig rock or dirt first"))
			elif tool == "level":
				lines.append("Click / M: flatten to boot height (%.2f m)" % _floor_height())
		return "\n".join(lines)

	var take := "X   take apart      Middle click   hold one like it"
	if build_mode and spec.k in PLAIN and world.mover_of(aimed_id) == 0 and world.hinge_of(aimed_id) == 0:
		lines.append(_name(aimed_id).left(1).to_upper() + _name(aimed_id).substr(1))
		if editor_of.is_valid() and int(editor_of.call(aimed_id)) > 0:
			lines.append("A teammate is changing this.")
		lines.append(take)
		return "\n".join(lines)
	var status: String = world.state(aimed_id).status
	var canon: String = str(world.machine_state(aimed_id))
	var mover := world.mover_of(aimed_id)
	var power: bool = world.stock().power
	var hinge := world.hinge_of(aimed_id)
	var locked: bool = hinge != 0 and not world.state(hinge).free
	lines.append("[%s] %s%s" % [canon, Hud.PARTS[spec.k][0], "" if status == "" else ": " + status])
	if editor_of.is_valid() and int(editor_of.call(aimed_id)) > 0:
		lines.append("A teammate is changing this.")
	if inspector_mode:
		var noise: float = float(world.machine_noise(aimed_id))
		var tier: int = int(spec.get("tier", 0))
		if noise > 0.0 or tier > 0:
			lines.append("Noise %.0f%s" % [noise, "   •   Retrofit tier %d" % tier if tier > 0 else ""])
	if _sweep_warning != "":
		lines.append(_sweep_warning)
	if spec.k == "miner":
		lines.append_array(MinerHelp.lines(world, aimed_id, _name, player.rotation.y))
	if spec.k != "miner" or spec.from != 0:
		lines.append_array(Meters.lines(world.report(aimed_id)))
	lines.append_array(Cargo.lines(world, aimed_id))
	if spec.k in ["hinge", "ram"] and spec.to == 0:
		lines.append("Place a part against it to make it move, or press F to choose one.")
	elif spec.k == "winch" and spec.to == 0:
		lines.append("Place a deck right below it, or press F to lead its rope to a rope pulley, a hinge or a mine cart.")
	elif spec.k == "sheave" and spec.to == 0:
		lines.append("Place a deck right below it, or press F to choose what hangs from it.")
	elif spec.k == "rail":
		var alone: String = world.rail_problem(aimed_id)
		if alone != "":
			lines.append("Not joined to the track. " + alone)
		elif mover == 0:
			lines.append("Put a mine cart on the first or last rail.")
	elif spec.k == "flap_gate":
		lines.append_array(Cargo.gate_lines(world, aimed_id, _name))
	elif spec.k in World.FEEDS and spec.to == 0 and not Cargo.MAKERS.has(spec.k) and spec.k != "miner":
		lines.append("Press F on it, then on a %s, to send things on." % " or ".join(Array(World.FEEDS[spec.k]).filter(func(k: String) -> bool: return k != spec.k)))
	elif spec.k == "sheave":
		lines.append("Holds the %s%s" % [_name(spec.to), "" if world.winch_over(aimed_id) != 0 else ". Now press F to lead a winch's rope here."])
	elif spec.to != 0:
		var load := world.load_of(aimed_id)
		if world.part(load).get("k") == "hinge":
			load = world.load_of(load)  # What matters is what the hinge swings.
		elif world.part(load).get("k") == "rail":
			load = world.load_of(load)  # Or the cart on the rail.
		lines.append("%s the %s" % ["Moves" if spec.k in ["hinge", "ram", "winch"] else "Feeds", _name(load if load != 0 else spec.to)])
	elif mover != 0:
		var hauler := world.motor_of(mover) if world.part(mover).k == "rail" else mover
		lines.append("Moved by the %s" % _name(hauler) if hauler != 0 else "Runs on the track")
	if spec.k == "joint":
		lines.append("Press F on this and another universal joint to run a driveshaft between them." if not _has_driveshaft(aimed_id) else "Holds one end of a driveshaft")
	elif spec.from != 0:
		lines.append("Belt from the %s" % _name(spec.from))
	if spec.k == "linkage":
		lines.append("Pulls when %s" % WHEN[int(spec.set)] if spec.set < 4 else "Changes each time a rod is pulled")
	lines.append_array(_rod_lines(spec))
	lines.append_array(_power_lines(aimed_id))
	if status.begins_with("stuck"):
		lines.append("Two paths turn it at different speeds or ways. Let out a clutch or take a gear away.")
	elif status.begins_with("too slow") and world.power(aimed_id).needs <= world.power(aimed_id).gives:
		lines.append("Speed it up: a bigger gear turning a smaller one.")
	elif status.begins_with("too fast"):
		lines.append("Slow it down: a smaller gear turning a bigger one.")
	if status == "no belt" and spec.k != "miner" or spec.k == "ram" and spec.from == 0 and world.speed(aimed_id) == 0.0:
		lines.append("Press F on it, then on a waterwheel or pulley within 15 m, to run a belt. A driveshaft works too.")
	elif status == "no power" or status == "conveyor is not turning":
		lines.append("Press P to start the waterwheels." if not power else "Follow its belt: a clutch is let out, or no waterwheel is connected.")
	elif spec.k == "winch" and spec.from == 0 and world.speed(aimed_id) == 0.0:
		lines.append("Turned by hand. Press F on it and a waterwheel, pulley or clutch to give it a belt.")
	var keys: Array[String] = []
	if spec.k == "lever":
		keys.append("T   pull" if world.state(aimed_id).goal == 0 else "T   push back")
	elif spec.k == "flap_gate" and spec.rods.is_empty():
		keys.append("T   share evenly again" if spec.set >= 2 else "T   sort out what went through last")
	elif spec.k in PULLS or not spec.rods.is_empty():
		pass  # A rod works it, not a hand.
	elif spec.k == "clutch":
		keys.append("T   %s" % ("let it in" if world.state(aimed_id).goal != 0 else "let it out"))
	elif mover != 0 and not locked:
		keys.append(_how_to_move(mover).replace("press T to", "T  ").replace("hold T to", "Hold T  "))
	if hinge != 0 and world.load_of(hinge) != 0 and spec.k != "chest":
		keys.append("E   %s the hinge" % ("unlock" if locked else "lock"))
	keys.append("F   connect")
	if not build_mode:
		keys.append("X   take apart")
	if spec.k == "hauler":
		keys.append("E   drive")
	if spec.k == "chest":
		keys.append("E   collect")
	elif spec.k == "smelter" and int(world.state(aimed_id).get("out", 0)) > 0:
		keys.append("E   collect %d ingot" % int(world.state(aimed_id).get("out", 0)))
	elif spec.k == "kiln":
		keys.append("E   load 1 timber (%d/4)" % int(world.state(aimed_id).get("in", 0)))
	elif spec.k == "sawmill":
		keys.append("E   load 1 timber (%d/6)" % int(world.state(aimed_id).get("in", 0)))
	elif spec.k == "trip_hammer":
		keys.append("E   load 1 ingot (%d/4)" % int(world.state(aimed_id).get("in", 0)))
		keys.append("T   mode (%s)" % ("Mechanisms" if int(world.state(aimed_id).get("goal", 0)) != 0 else "Fittings x3"))
	elif spec.k == "water_pipe":
		keys.append("E   caulk leaky joint (Marsh Slime)" if int(spec.get("tier", 0)) == 0 else "Sealed pipe (%d PSI)" % int(world.state(aimed_id).get("out", 0)))
	elif spec.k == "steam_engine":
		keys.append("E   load charcoal/coal (%d/6)" % int(world.state(aimed_id).get("in", 0)))
	elif spec.k == "blast_furnace":
		var is_steel: bool = int(world.state(aimed_id).get("goal", 0)) == 1
		if int(world.state(aimed_id).get("out", 0)) > 0:
			keys.append("E   collect %d %s" % [int(world.state(aimed_id).get("out", 0)), "steel" if is_steel else "iron"])
		elif is_steel:
			keys.append("E   load 1 iron ingot (%d/8)" % int(world.state(aimed_id).get("in", 0)))
		keys.append("T   mode (%s)" % ("Steel" if is_steel else "Iron 2x"))
	elif spec.k == "workbench":
		keys.append("E   open Workbench crafting")
	elif spec.k == "anvil":
		keys.append("E   open Blacksmith Anvil forging")
	elif spec.k == "camp_bell":
		keys.append("E   ring Bell (wake crew / summon recruit)")
	elif spec.k == "soup_cauldron":
		keys.append("E   add rations (fiber/timber) for 125% hustle")
	elif spec.k in ["bin", "hopper"]:
		var load_key := Cargo.load_key(world, aimed_id)
		if load_key != "":
			keys.append(load_key)
	elif spec.k == "crusher" and world.my_ore() > 0:
		var cap := 8
		var held_in: int = int(world.state(aimed_id).get("in", 0))
		if held_in >= cap:
			keys.append("Input full (%d/%d)" % [held_in, cap])
		else:
			keys.append("E   feed 1 ore (%d/%d, %d carried)" % [held_in, cap, world.my_ore()])
	if spec.k == "crusher" and not world.turning(aimed_id):
		keys.append("Hold T   crank by hand")
	if mover != 0 or status.begins_with("jammed") or status.begins_with("blocked") or status.begins_with("stalled") or status.begins_with("stuck") or float(world.state(aimed_id).get("prog", 0.0)) > 0.0:
		keys.append("Backspace   Safe Reset")
	if spec.k in World.SETTINGS and not (spec.k == "winch" and hinge != 0):
		keys.append("[ ]   change when it pulls" if spec.k == "linkage" else "[ ]   change what it does" if spec.k == "flap_gate" else "[ ]   %s %s" % [{"governor": "pulls from", "timer": "waits", "dock": "waits up to", "winch": "lift", "ram": "push"}.get(spec.k, "holds"),
				"%.2f m" % spec.set if spec.k in ["winch", "ram"] else "%s rpm" % Hud.number(spec.set * World.WHEEL_RPM) if spec.k == "governor" else "%d s" % spec.set if spec.k in ["timer", "dock"] else str(int(spec.set))])
	lines.append("      ".join(keys))
	if build_mode:
		lines.append(take)
	return "\n".join(lines)


## A machine too far off to touch: goggles, the wrench or the inspector still read its state.
func _far_machine() -> Array[String]:
	var goggles: bool = int(world.stock().get("goggles_tier", 0)) >= 1 or str(_current_look.get("eyewear", "")) == "goggles"
	if not (goggles or build_mode or inspector_mode):
		return []
	var camera: Camera3D = player.camera
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - camera.global_basis.z * FAR_LOOK)
	ray.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var id: int = hit.collider.get_meta("part_id", 0) if not hit.is_empty() else 0
	if not world.part(id).get("k", "") in SignalArm.KINDS:
		return []
	var status := str(world.state(id).get("status", ""))
	return ["[%s] %s%s" % [world.machine_state(id), Hud.PARTS[world.part(id).k][0], "" if status == "" else ": " + status]]


func _has_driveshaft(joint: int) -> bool:
	if world.part(joint).from != 0:
		return true
	for id in world.ids():
		if world.part(id).from == joint:
			return true
	return false


## What its rods come from, and what it pulls.
func _rod_lines(spec: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var sources: Array = spec.rods.map(func(id: int) -> String: return _name(id) + (" (pulled)" if world.rod_is_pulled(id, aimed_id) else ""))
	if not sources.is_empty():
		lines.append("Worked by the %s" % ", ".join(sources))
	if spec.k in PULLS + ["bin", "chest"]:
		var pulled: Array[String] = []
		for id in world.ids():
			if aimed_id in world.part(id).rods:
				pulled.append(_name(id))
		if not pulled.is_empty():
			lines.append("Pulls the %s%s" % [", ".join(pulled), " when full" if spec.k in ["bin", "chest"] else ""])
		elif spec.k in PULLS:
			lines.append("Press F on it and a clutch, winch, ram, hinge, linkage or timer to join them with a rod.")
	return lines


## Warms what the crosshair is on, if it can be used, so nothing needs a label to be found.
func _glow_on_aimed() -> void:
	var now: Node = null
	if aimed_id == 0 and is_instance_valid(aimed_node):
		for start: String in ["scrap:", "pickup:", "log:", "camp_ore", "camp_bench", "order_board", "mishap_log:", "brazier", "web:", "motherlode"]:
			if aimed_tag.begins_with(start):
				now = aimed_node as Node
	if now == _glowing:
		return
	if is_instance_valid(_glowing):
		for mesh in _glowing.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_overlay = null
	_glowing = now
	if now != null:
		for mesh in now.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_overlay = _glow


func _physics_process(delta: float) -> void:
	selected = selected.filter(func(id: int) -> bool: return not world.part(id).is_empty())
	if world.part(link_from).is_empty():
		link_from = 0
	aim()
	_glow_on_aimed()
	designs.update(world, delta)
	_update_row()
	_look_ahead(delta)
	_draw_preview()
	_next_dig -= delta
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if apart:
			pass  # A click takes something apart. No tool is in hand.
		elif not build_mode and tool in ["dig", "fill", "axe"] and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _swing <= 0.0:
			_start_tool_swing(tool)
		elif not build_mode and tool in ["skillet", "kettle"] and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_use_tool()
	_message_left -= delta
	_next_push -= delta
	if _pushing != 0:
		if not Input.is_physical_key_pressed(KEY_T) or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_pushing = 0
		elif _next_push <= 0.0 and _keeps_up():
			_next_push = PUSH_EVERY
			send.call({"c": "work", "id": _pushing})
	var stock := world.stock()
	if bool(stock.get("gated", false)):
		_sync_tools_from_stock(stock)
	if _q_held and build_mode and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_q_hold_time += delta
		if _q_hold_time >= 0.18:
			_radial_open = true
			var vp_sz: Vector2 = get_viewport().get_visible_rect().size
			var mdir: Vector2 = get_viewport().get_mouse_position() - vp_sz * 0.5
			if mdir.length() > 16.0:
				_radial_idx = posmod(roundi((mdir.angle() + PI) / (TAU / 6.0)), 6)
	hud.show_radial(_radial_open, _radial_idx)
	var left := world.components_left()
	left.raw_ore = world.my_ore()  # The rest of it is in the other goblins' arms.
	hud.show_stock(stock, world.timber_left(), left)
	var in_quarry := Geo.site_at(player.position) == "quarry" and tutorial.step_id() != "road"
	var qrep: Dictionary = world.quarry_report()
	var delivered: int = int(qrep.get("delivered", 0))
	if bool(qrep.get("active", false)):
		_quarry_running = true
	if _quarry_running and delivered < 20 and bool(stock.get("power", false)):
		_quarry_time += delta
	if in_quarry:
		quarry_goals.update(delta, world, delivered)
		qrep["next"] = quarry_goals.next()
		if delivered >= 20 and bool(stock.get("gated", false)):
			qrep["order"] = Orders.sheet(world.orders())
	hud.show_quarry(in_quarry, delivered, int(stock.get("ore", 0)), int(stock.get("charcoal", 0)), _quarry_time, qrep)
	_show_bill(delta, bool(stock.get("gated", false)))
	tutorial.update(delta)
	hud.show_tutorial(tutorial.sheet(), player)
	if build_mode:
		hud.show_part(kind, shape_text(), blueprint if stamping else "")
	elif unlocked_tools.is_empty():
		hud.show_tool("", unlocked_tools, "Empty hands", "E: Gather  •  C: Craft", stock)
	elif apart:
		hud.show_tool("", unlocked_tools, "Take apart", "Left click: take it down  •  L: Select several  •  Ctrl+Z: Undo  •  X or right click: Done", stock)
	else:
		hud.show_tool(tool, unlocked_tools, "Hand tools: %s" % TOOL_NAMES.get(tool, Arms.TITLES.get(tool, "")),
				Arms.HINTS[tool] if tool in Arms.ALL else "1-6: Switch Tool  •  C: Craft  •  G: Toss Torch" + ("  •  B: Build Mode  •  X: Take Apart" if build_unlocked else ""), stock)
	hud.show_prompts(aim_text(), hint_text(), message_text())
	_update_hand_tool(delta)
	_update_debris(delta)
	_update_thrown_torches(delta)


func _update_hand_tool(delta: float) -> void:
	var wanted := "build" if build_mode or apart else tool
	var feel: Dictionary = TOOL_FEEL.get(wanted, TOOL_FEEL.build)
	var mesh_key: String = wanted
	if world != null and bool(world.stock().get("gated", false)):
		var st: Dictionary = world.stock()
		if wanted == "dig" and int(st.get("pick_tier", 0)) == 1:
			mesh_key = "dig_crude"
		elif wanted == "fill" and int(st.get("shovel_tier", 0)) == 1:
			mesh_key = "fill_crude"
		elif wanted == "axe" and int(st.get("axe_tier", 0)) == 1:
			mesh_key = "axe_crude"
		elif wanted == "build" and int(st.get("wrench_tier", 0)) < 2:
			mesh_key = "mallet"
	if wanted == "torch":
		mesh_key = "torch_item"
	if wanted == "":
		_hand_tool.visible = false
	else:
		_hand_tool.visible = true
		if _hand_kind != mesh_key:
			_hand_kind = mesh_key
			_hand_tool.mesh = ArmsModels.mesh(mesh_key) if ArmsModels.has(mesh_key) else Models.tool(mesh_key)
	_arms.visible = not hud.is_open() and not player.frozen
	# The hands are posed for ARMS_VIEW. This keeps them the same size in the picture at any other.
	var shrink := tan(deg_to_rad(player.camera.fov) / 2.0) / tan(deg_to_rad(ARMS_VIEW) / 2.0)
	_arms.scale = Vector3(shrink, shrink, 1.0)
	_swing = maxf(0.0, _swing - delta * float(feel.speed))
	if _pending_tool != "" and not _pending_fired and (1.0 - _swing) >= 0.36:
		_pending_fired = true
		_execute_tool_impact(_pending_tool)
	if _swing <= 0.0:
		_pending_tool = ""
		_pending_fired = false
	var flat_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var moving: bool = flat_speed > 0.4 and player.is_on_floor() and not player.frozen
	_stride = lerpf(_stride, clampf(flat_speed / 4.0, 0.0, 1.6) if moving else 0.0, 1.0 - exp(-8.0 * delta))
	# In step with the head, so that the hands dip as each foot comes down.
	_bob = player._walk_bob
	_breath += delta

	# A swing gathers, drives through and stops hard, then the weight carries it back past
	# where it started before it settles. The blow lands at 0.36, halfway down the drive.
	var sw_y := 0.0
	var sw_z := 0.0
	var sw_pitch := 0.0
	var sw_turn := 0.0
	if _swing > 0.0:
		var p := 1.0 - _swing
		if p < 0.26:
			var t := smoothstep(0.0, 1.0, p / 0.26)
			sw_y = 0.07 * t
			sw_z = 0.06 * t
			sw_pitch = 34.0 * t
			sw_turn = -0.12 * t
		elif p < 0.44:
			var t := pow((p - 0.26) / 0.18, 2.2)
			sw_y = lerpf(0.07, -0.1, t)
			sw_z = lerpf(0.06, -0.16, t)
			sw_pitch = lerpf(34.0, -72.0, t)
			sw_turn = lerpf(-0.12, 0.14, t)
		else:
			var t := (p - 0.44) / 0.56
			# A jolt off whatever it hit, then a slow draw back.
			var jolt := sin(clampf(t / 0.22, 0.0, 1.0) * PI) * 11.0
			var back := smoothstep(0.1, 1.0, t)
			var over := sin(clampf((t - 0.55) / 0.45, 0.0, 1.0) * PI)
			sw_y = lerpf(-0.1, 0.0, back) + over * 0.012
			sw_z = lerpf(-0.16, 0.0, back)
			sw_pitch = lerpf(-72.0, 0.0, back) + jolt + over * 7.0
			sw_turn = lerpf(0.14, 0.0, back)

	# The hands carry on past the strike and come back. Only the arms move, never the view.
	_overshoot = maxf(0.0, _overshoot - delta * 3.4)
	var slip := sin(_overshoot * PI)

	var look: Vector2 = player.look_delta if "look_delta" in player else Vector2.ZERO
	var lag := float(feel.lag)
	# Trail a turn of the head, drop back as a jump starts and float up in a fall.
	var target_lag := Vector2(clampf(-look.x * 0.0013 * lag, -0.05, 0.05),
			clampf(look.y * 0.0011 * lag, -0.05, 0.05) + (0.0 if player.on_ladder else clampf(-player.velocity.y * 0.009, -0.045, 0.06)))
	# Short steps keep the springs steady when a frame runs long.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var bit := minf(left, 1.0 / 120.0)
		_arm_speed += ((target_lag - _arm_lag) * 220.0 - _arm_speed * 21.0) * bit
		_arm_lag += _arm_speed * bit
		left -= bit
	var dip: float = (player.land_dip * 0.6) if "land_dip" in player else 0.0

	if _fp_goblin != null and is_instance_valid(_fp_goblin):
		var rest := 1.0 - minf(_stride, 1.0)
		var breathe := sin(_breath * 1.9) * rest
		# Hand over hand up a ladder, as far as it has climbed.
		var climb := 0.0
		if player.on_ladder:
			_rung += player.velocity.y * delta
			climb = sin(_rung / 0.7 * TAU) * 0.55
		# A figure of eight while walking: across once for each pair of steps, down at each.
		var across := sin(_bob) * 0.016 * _stride
		var down := -absf(cos(_bob)) * 0.022 * _stride
		_fp_goblin.position = Vector3(_arm_lag.x + across, -0.96 + down + breathe * 0.004 + _arm_lag.y + dip, -0.10 + sw_z * 0.25)
		_fp_goblin.rotation.z = -_arm_lag.x * 0.9 + sin(_bob) * 0.012 * _stride
		var sk: Skeleton3D = _fp_goblin.skeleton
		var sw_rad: float = deg_to_rad(sw_pitch)
		var pump: float = sin(_bob) * 0.012 * _stride + breathe * 0.004

		var two: bool = wanted in TWO_HANDED and not player.on_ladder
		var ease := 1.0 - exp(-10.0 * delta)
		var hold := HOLD_BOTH if wanted in TWO_HANDED else HOLD_ONE
		_hold_at = _hold_at.lerp(hold[0], ease)
		_hold_axis = _hold_axis.lerp(hold[1].normalized(), ease).normalized()
		_hold_both = lerpf(_hold_both, 1.0 if two else 0.0, ease)
		# The swing turns the handle and carries the grip round with it, so the hands never leave it.
		var turn := Basis(Vector3.UP, sw_turn) * Basis(Vector3.RIGHT, sw_rad * 0.75)
		var drift := Vector3(_arm_lag.x + across, _arm_lag.y + down + breathe * 0.004 + dip + pump, 0)
		var at := SWING_ABOUT + turn * (_hold_at - SWING_ABOUT) + Vector3(0, sw_y, sw_z * 0.6) + drift
		var axis := (turn * (Basis(Vector3.BACK, -_arm_lag.x * 1.6 + slip * 0.12) * _hold_axis)).normalized()
		var back := (Vector3.BACK - axis * axis.z).normalized()
		var tool_at := Transform3D(Basis(axis.cross(back), axis, back), at - axis * GRIP_UP * TOOL_SIZE)
		if WEAPON_HOLD.has(_hand_kind):
			var held: Array = WEAPON_HOLD[_hand_kind]
			var turned := Basis.from_euler((held[1] as Vector3) * (PI / 180.0)) * Basis.from_scale(Vector3.ONE * float(held[2]))
			_hand_tool.transform = Transform3D(tool_at.basis, at) * Transform3D(turned, -(turned * (held[0] as Vector3)))
		else:
			_hand_tool.transform = tool_at.scaled_local(Vector3(TOOL_GIRTH, TOOL_SIZE, TOOL_GIRTH))

		var right := at
		var spare := Vector3(-0.38, -0.62, -0.5)  # Down by its side, out of sight.
		spare += Vector3(drift.x - across * 2.0, drift.y - pump * 2.0, 0)
		spare = spare.lerp(at - axis * GRIP_APART, _hold_both)
		var spare_axis := Vector3(0.25, 0.75, -0.6).normalized().lerp(axis, _hold_both).normalized()
		# The pot lid comes up in front, held by the bar across its back.
		spare = spare.lerp(Vector3(-0.27, -0.18, -0.54) + drift, lid_up)
		spare_axis = spare_axis.lerp(Vector3.RIGHT, lid_up).normalized()
		if player.on_ladder:
			right.y += climb * 0.16
			spare = Vector3(-0.22, -0.26 - climb * 0.16, -0.52)
		_hold_with("right", right, axis, Vector3(0.15, 0.2, -1.0))
		_hold_with("left", spare, spare_axis, Vector3(0.3, 0.2, -0.95))


## Reaches one arm out so that the curled hand closes on a handle at `at` running along `axis`,
## with the knuckles facing as near `fingers` as that allows. All of it is in camera space.
func _hold_with(side: String, at: Vector3, axis: Vector3, fingers: Vector3) -> void:
	var sk: Skeleton3D = _fp_goblin.skeleton
	var grip: Dictionary = GoblinLook.grips.get(side, {})
	if grip.is_empty() or not sk.is_inside_tree():
		return
	var arm := sk.find_bone(side + "_arm")
	var fore := sk.find_bone(side + "_forearm")
	var hand := sk.find_bone(side + "_hand")
	var into := sk.global_transform.affine_inverse() * _arms.global_transform
	var target := into * at
	var thumb := (into.basis * axis).normalized()
	var along := into.basis * fingers
	along = (along - thumb * along.dot(thumb)).normalized()
	var hinge: Vector3 = thumb * float(grip.thumb)
	var turned := (Basis(along, hinge.cross(along), hinge) * (grip.frame as Basis).inverse()).get_rotation_quaternion()
	var wrist: Vector3 = target - turned * (grip.centre as Vector3)

	var shoulder_rest := sk.get_bone_global_rest(arm)
	var elbow_rest := sk.get_bone_global_rest(fore)
	var wrist_rest := sk.get_bone_global_rest(hand)
	var a := shoulder_rest.origin.distance_to(elbow_rest.origin)
	var b := elbow_rest.origin.distance_to(wrist_rest.origin)
	# The forearm leaves the picture by the nearest corner, and the rest of the arm stays out of it.
	var side_way := signf(shoulder_rest.origin.x)
	# Two hands on one handle: the left forearm drops steeply, clear of the row of tools.
	var out := 0.55 if side == "right" else lerpf(0.55, 0.15, _hold_both)
	var elbow := wrist + (into.basis * Vector3(out * side_way, -0.75, 0.36)).normalized() * b
	var shoulder := elbow + (into.basis * Vector3(0.2 * side_way, -0.75, 0.6)).normalized() * a

	var upper := Quaternion((elbow_rest.origin - shoulder_rest.origin).normalized(), (elbow - shoulder).normalized())
	var bone_way := (upper * (wrist_rest.origin - elbow_rest.origin)).normalized()
	var aim := (wrist - elbow).normalized()
	var lower := Quaternion(bone_way, aim) * upper
	# The forearm turns most of the way with the hand, or the wrist wrings like a cloth.
	var wring := turned * lower.inverse()
	var part := aim * aim.dot(Vector3(wring.x, wring.y, wring.z))
	var twist := Quaternion(part.x, part.y, part.z, wring.w)
	if twist.length_squared() > 0.0001:
		lower = Quaternion.IDENTITY.slerp(twist.normalized(), 0.65) * lower

	var parent := sk.get_bone_parent(arm)
	var above := sk.get_bone_global_rest(parent)
	var arm_turn := upper * shoulder_rest.basis.get_rotation_quaternion()
	var fore_turn := lower * elbow_rest.basis.get_rotation_quaternion()
	var hand_turn := turned * wrist_rest.basis.get_rotation_quaternion()
	sk.set_bone_pose_position(arm, above.affine_inverse() * shoulder)
	sk.set_bone_pose_rotation(arm, above.basis.get_rotation_quaternion().inverse() * arm_turn)
	sk.set_bone_pose_rotation(fore, arm_turn.inverse() * fore_turn)
	sk.set_bone_pose_rotation(hand, fore_turn.inverse() * hand_turn)


func set_look(look: Dictionary) -> void:
	_current_look = GoblinLook.checked(look)
	if _fp_goblin != null and is_instance_valid(_fp_goblin):
		GoblinLook.dress_arms(_fp_goblin, _current_look)


func _build_arms() -> void:
	_fp_goblin = Goblin.new()
	_fp_goblin.name = "FirstPersonGoblin"
	_fp_goblin.animate = false
	_fp_goblin.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fp_goblin.body.extra_cull_margin = 2.0
	_fp_goblin.position = Vector3(0.0, -0.96, -0.10)
	_arms.add_child(_fp_goblin)
	_fp_goblin.set_process(false)
	GoblinLook.dress_arms(_fp_goblin, _current_look)
	_hand_tool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arms.add_child(_hand_tool)
	_update_hand_tool(0.016)


## Takes a part in hand, at its usual size, and enters Build Mode.
func hold(part: String) -> void:
	build_mode = true
	stamping = false
	designs.forget()
	hologram_locked = false
	_locked_candidate = {}
	_drop_row()
	_turned = false
	if kind != part:
		upright = false  # A new kind of part starts lying down.
	kind = part
	var size: Vector3 = World.KINDS[kind].size
	length = size.y if kind == "ladder" else size.x
	width = size.z


## Copies what is selected, for this game and every other.
func _save_design() -> void:
	blueprint = designs.new_name(world)
	if _do({"c": "blueprint", "name": blueprint, "ids": _targets()}, "Saved %s. Press Ctrl+V to put down a copy, here or in any other game." % blueprint):
		designs.keep(blueprint)
	selected.clear()


## Puts the copy in hand in a file, and shows the player where it is.
func _share_design() -> void:
	var parts: Array = designs.all(world).get(blueprint, [])
	if parts.is_empty():
		message = "No copy in hand. Press Ctrl+C on something you built, then Ctrl+K to share it."
		return
	var path := DesignFiles.write(blueprint, parts)
	if path == "":
		message = "The file could not be written."
		return
	message = "Saved %s.json. Send it to a friend, who drops it on their game window." % DesignFiles.named(blueprint)
	if DisplayServer.get_name() != "headless":
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))


## Files that were dropped on the game's window.
func take_in(paths: PackedStringArray) -> void:
	for path: String in paths:
		var got := DesignFiles.read(path)
		if got.has("problem"):
			message = got.problem
			continue
		var title: String = designs.take_in(DesignFiles.named(path.get_file().get_basename()), got.parts, world)
		if build_mode:
			_take_design(title)
		else:
			message = "Got %s. Press B, then Shift+H until you hold it." % title


func _next_design() -> void:
	var titles := designs.all(world).keys()
	if titles.is_empty():
		message = "No copies yet. Aim at something you built and press Ctrl+C."
	else:
		_take_design(titles[(titles.find(blueprint) + 1) % titles.size()])


## Takes a copy in hand, and shows how it would stand where the player aims.
func _take_design(title: String) -> void:
	var parts: Array = designs.all(world).get(title, [])
	if parts.is_empty():
		message = "That copy is gone."
		return
	if not world.data.blueprints.has(title):
		var refused: String = send.call({"c": "bring_blueprint", "name": title, "parts": parts})
		if refused != "":
			message = refused
			return
	var first: Dictionary = Designs.foot(parts)
	hold(str(first.k))
	length = float(first.len)
	width = float(first.wid)
	upright = bool(first.up)
	blueprint = title
	stamping = true
	_turned = true
	message = "Holding %s. Click to put it down, V to mirror it." % title


func _stamp() -> void:
	if blueprint == "":
		message = "No copy in hand. Aim at something you built and press Ctrl+C."
		return
	# With a part in hand, this first shows what is about to be built.
	if not stamping:
		_take_design(blueprint)
		return
	if candidate.is_empty():
		message = "Aim at the ground or something you built."
		return
	designs.look = {}
	if _do({"c": "stamp", "name": blueprint, "p": _design_start(), "yaw": yaw, "mirror": bp_mirror}, "Built %s%s." % [blueprint, " (mirrored)" if bp_mirror else ""]):
		_swing = 1.0
		hologram_locked = false
		_locked_candidate = {}


func _design_start() -> Vector3:
	var parts: Array = designs.all(world).get(blueprint, [])
	return candidate.p if parts.is_empty() else Designs.start(parts, candidate.p, yaw, bp_mirror)


func _draw_design() -> void:
	designs.aim(world, blueprint, _design_start(), yaw, bp_mirror)
	if designs.look.is_empty():
		return
	problem = designs.look.problem
	for part: Dictionary in designs.look.parts:
		_ghost(World.base_of(part), part, _good if problem == "" else _bad)
	_draw_lines(designs.lines())


func _draw_lines(lines: ImmediateMesh) -> void:
	if lines != null:
		var node := MeshInstance3D.new()
		node.mesh = lines
		node.material_override = _joins
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghosts.add_child(node)


## While the inventory is open the mouse is free and the goblin stands still.
func show_inventory(opened: bool, page := "") -> void:
	if opened:
		hud.open(designs.all(world), page if page != "" else "build" if build_mode else "pack")
	else:
		hud.close()
	player.frozen = opened
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if opened else Input.MOUSE_MODE_CAPTURED


## The size and cost of the part about to be placed, then the keys that change it.
func shape_text() -> String:
	var facts: Array[String] = []
	if kind in ["gear", "bevel"]:
		facts.append("%.1f m wide, %d teeth" % [length, roundi(length * 16.0)])
	elif kind == "deck":
		facts.append("%.1f x %.1f m" % [length, width])
	elif World.LENGTHS.has(kind):
		facts.append("%.1f m" % length)
	var cost := _price(_part_cost())
	if cost != "":
		facts.append(cost)
	if _zoop_active and _zoop_places.size() > 1:
		facts.append("%d in a row" % _zoop_places.size())
	if not snap:
		facts.append("snapping off (G)")
	if hologram_locked:
		facts.append("held in place: arrows and PgUp/PgDn move it, H lets go")
	var keys: Array[String] = ["Wheel  turn", "R  quarter turn", "V  %s" % ("lay flat" if upright else "stand up")]
	if World.LENGTHS.has(kind):
		keys.append("[ ]  size")
	if kind in ZOOP_KINDS:
		keys.append("Hold and drag  build a row")
	return "   •   ".join(facts) + ("\n" if not facts.is_empty() else "") + "   ".join(keys)


## Free-Build's planning sheet: the copy in hand, or else everything standing nearby.
func _show_bill(delta: float, gated: bool) -> void:
	_next_bill -= delta
	if gated or not show_bill or not build_mode:
		hud.show_bill("", "")
	elif _next_bill <= 0.0:
		_next_bill = 0.25
		var copies: Dictionary = world.data.get("blueprints", {})
		var held: bool = stamping and copies.has(blueprint)
		var bill: Dictionary = GoblinFactory.bill_of(copies[blueprint]) if held else world.bill_near(player.position, Bill.NEAR)
		hud.show_bill("The copy in hand" if held else "Built around you", ("" if held or bill.parts == 0 else "Within %d m: " % Bill.NEAR) + Bill.text(bill, GoblinFactory.catalog().craft_recipes))


func _price(cost: Dictionary) -> String:
	return Guide.price(cost, world.components_left(), bool(world.stock().get("gated", false)))


## What the part about to be placed would use up in a campaign.
func _part_cost() -> Dictionary:
	var spec := {"k": kind, "p": Vector3.ZERO, "len": length, "wid": width}
	var cost: Dictionary = GoblinFactory.part_cost_of(spec if candidate.is_empty() else candidate, true)
	if _zoop_active and not stamping:
		for item: String in cost:
			cost[item] = int(cost[item]) * maxi(1, _zoop_places.size())
	return cost


func _blueprint_summary(bp_name: String) -> String:
	var copies: Dictionary = world.data.get("blueprints", {})
	if bp_name == "" or not copies.has(bp_name):
		return ""
	var entries: Array = copies[bp_name]
	var power_need: float = 0.0
	var power_give: float = 0.0
	for item in entries:
		var entry: Dictionary = item
		var nk: String = str(entry.get("k", ""))
		if nk == "wheel":
			power_give += World.WHEEL_POWER
		elif World.NEEDS.has(nk):
			var n: Array = World.NEEDS[nk]
			power_need += float(n[0]) * float(n[2])
	var extra := ""
	if power_need > 0.0 or power_give > 0.0:
		extra = " • power %s/%s" % [Hud.number(power_need), Hud.number(power_give)] if power_give > 0.0 else " • ~%s power load" % Hud.number(power_need)
	var mir_s: String = " [MIRRORED]" if bp_mirror else ""
	if not stamping:
		return "J: put down '%s' (%d parts)" % [bp_name, entries.size()]
	var said: String = designs.says()
	return "Copy '%s'%s: %d parts • %s%s%s" % [bp_name, mir_s, entries.size(), _price(GoblinFactory.bill_of(entries)), extra, "" if said == "" else "\n" + said]


## What a click would do here, or why it can't.
func hint_text() -> String:
	var bp_line := _blueprint_summary(blueprint) if build_mode and blueprint != "" else ""
	if link_from != 0 or _just_told():
		return bp_line
	if candidate.is_empty():
		var far := build_mode and blueprint == "" and problem == "Nothing in reach."
		return "Can't place: out of reach. Aim at the ground or a part nearer to you." if far else bp_line
	var base := ""
	if problem == "" and kind in TURNING and world.part(aimed_id).get("k", "") == kind and kind in ["gear", "bevel"]:
		base = "Click: these two gears will turn each other"
	elif problem != "":
		var cost := _part_cost()
		var have: Dictionary = world.components_left()
		var short := problem.begins_with("Need ") and not Guide.shortfalls(cost, have).is_empty()
		base = "Can't place here: " + ("not enough materials." if short else problem)
		var fix := Guide.fix(problem, kind, cost, have)
		if fix != "":
			base += "\n" + fix
		elif kind == "miner" and problem == "No ore here.":
			base += "\n" + MinerHelp.nearest(world, candidate.p, player.rotation.y)
	elif kind == "miner":
		base = "\n".join([Hud.seam_line(world.seam_at(World.base_of(_candidate_spec()).origin)), _ahead_text()]).strip_edges()
	else:
		var onto := world.part(aimed_id)
		if onto.get("k") in ["hinge", "ram"] and onto.to == 0 and not kind in ["ram", "winch"]:
			base = "Click: this %s will %s" % [Hud.title(kind), "swing on the hinge" if onto.k == "hinge" else "be pushed by the ram"]
		elif World.NEEDS.has(kind) and aimed_id != 0:
			var pinfo: Dictionary = world.power(aimed_id)
			if not pinfo.is_empty():
				var extra_need: float = float(World.NEEDS[kind][0]) * float(World.NEEDS[kind][2])
				if float(pinfo.needs) + extra_need > float(pinfo.gives):
					base = "Note: adding this will overload the connected waterwheel (slowing the line)."
	if problem == "" and base == "" and not stamping:
		base = _ahead_text()
	if _zoop_active and _zoop_stop != "" and not stamping:
		base = "The row stops here: " + _zoop_stop
	if bp_line != "" and base != "":
		return bp_line + "\n" + base
	return bp_line if base == "" else base


## What the part in hand would be joined to, such as "Click: it will feed the smelter".
func _ahead_text() -> String:
	var said: Array[String] = []
	for join: Array in _ahead:
		var name := _name(int(join[3]))
		var out: bool = (join[0] as Vector3).is_equal_approx(candidate.p)
		var line := ""
		if join[2]:
			line = "turn the " + name if out else "be turned by the " + name
		elif out:
			line = ("move the " if kind in ["hinge", "ram", "winch", "sheave", "rail"] else "feed the ") + name
		else:
			var mover: bool = str(world.part(int(join[3])).k) in ["hinge", "ram", "winch", "sheave", "rail"]
			line = ("be moved by the " if mover else "be fed by the ") + name
		if kind == "rail":
			line = "join the track"
		if not line in said:
			said.append(line)
	if said.is_empty():
		return "" if _ahead_near == "" else "Once it stands, press F on it to connect it to the %s." % _ahead_near
	return "Click: it will " + " and ".join(said)


## The nearest part that the one in hand could send things to or get them from, once it stands.
func _near_partner() -> String:
	var at: Vector3 = candidate.p
	var best := LONGEST
	var name := ""
	for other: int in world.ids():
		var next := world.part(other)
		var far := at.distance_to(world.pose(other).origin)
		var feeds: bool = World.FEEDS.has(kind) and next.k in World.FEEDS[kind]
		var fed: bool = World.FEEDS.has(next.k) and next.to == 0 and kind in World.FEEDS[next.k]
		if far < best and (feeds or fed):
			best = far
			name = _name(other)
	return name


## Works out what the part in hand would be joined to, when it has come to rest somewhere new.
func _look_ahead(delta: float) -> void:
	if not build_mode or stamping or _zoop_active or candidate.is_empty() or problem != "":
		_ahead = []
		_ahead_near = ""
		_ahead_of = []
		return
	var now := [candidate, world.revision]
	if now != _ahead_of:
		_ahead_near = ""
		_ahead = []  # Never lines to where it no longer is.
		_ahead_of = now
		_ahead_in = REST
	elif _ahead_in > 0.0:
		_ahead_in -= delta
		if _ahead_in <= 0.0:
			_ahead = world.look_at_place(candidate)  # 3 ms with 600 parts, so not while it moves.
			_ahead_near = _near_partner()


## The result of the last thing done, for a few seconds.
func message_text() -> String:
	return message if _just_told() else ""


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and not button.pressed:
		if button.button_index == MOUSE_BUTTON_LEFT and _row_held:
			_let_go_of_row()
	if button != null and button.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if link_from != 0 and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if button.button_index == MOUSE_BUTTON_LEFT:
				press(KEY_F)
			else:
				link_from = 0
				message = "Cancelled."
			return
		if apart and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if button.button_index == MOUSE_BUTTON_LEFT:
				_take_away()
			else:
				_set_apart(false)
			return
		var turn_step := FINE_TURN if Input.is_physical_key_pressed(KEY_SHIFT) else TURN
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				if build_mode:
					if strike.is_valid() and strike.call():
						_swing = 1.0
					elif kind in ZOOP_KINDS and not stamping and not hologram_locked and not _zoop_active:
						_start_row()
					else:
						try_place()
				else:
					aim()
					_use_tool()
			MOUSE_BUTTON_RIGHT:
				if build_mode:
					_give_up()
				elif ramp_from != Vector3.INF:
					ramp_from = Vector3.INF
					message = "Ramp cancelled."
				elif tool == "fill":
					_start_tool_swing("fill_place")
				elif tool == "dig" and aimed_tag == "land":
					_start_tool_swing("fill_place")
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN when build_mode and Input.is_physical_key_pressed(KEY_ALT):
				aim()
				_resize(1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else -1, Input.is_physical_key_pressed(KEY_SHIFT), 0.5, false)
			MOUSE_BUTTON_WHEEL_UP:
				if build_mode:
					_turn(turn_step)
				elif unlocked_tools.size() > 1:
					tool = unlocked_tools[posmod(unlocked_tools.find(tool) - 1, unlocked_tools.size())]
			MOUSE_BUTTON_WHEEL_DOWN:
				if build_mode:
					_turn(-turn_step)
				elif unlocked_tools.size() > 1:
					tool = unlocked_tools[posmod(unlocked_tools.find(tool) + 1, unlocked_tools.size())]
			MOUSE_BUTTON_MIDDLE:
				aim()
				if build_mode and aimed_id != 0:
					_hold_one_like(aimed_id)
				else:
					_ping_aimed()
	var key := event as InputEventKey
	if key != null and not key.echo:
		if key.physical_keycode == KEY_F and not key.pressed:
			_let_go_of_link()
			return
		if key.physical_keycode == KEY_Q and not key.pressed:
			if _radial_open:
				_radial_open = false
				_execute_radial(_radial_idx)
			_q_held = false
			_q_hold_time = 0.0
			return
		if key.pressed:
			if hud.is_open():
				get_viewport().set_input_as_handled()  # Or Esc would free the mouse again.
			press(key.physical_keycode, key.ctrl_pressed)


func press(code: Key, ctrl := false) -> void:
	aim()
	message = ""
	var slot := Hud.SLOT_KEYS.find(code)
	if slot >= 0:
		if hud.is_open():
			if hud.pointed != "":
				hud.assign(hud.pointed, slot)
			else:
				_select_build_preset(slot)
		elif build_mode:
			_select_build_preset(slot)
		else:
			apart = false
			if slot >= TOOLS.size():
				_take_weapon(slot - TOOLS.size())
			else:
				var target_tool: String = TOOLS[slot]
				var st_cur: Dictionary = world.stock() if world != null else {}
				var has_torch: bool = target_tool == "torch" and (not bool(st_cur.get("gated", false)) or int(st_cur.get("torches", 0)) > 0)
				if (target_tool in unlocked_tools) or has_torch:
					tool = target_tool
					message = "Equipped %s." % TOOL_NAMES.get(target_tool, target_tool)
				else:
					message = "%s not crafted yet — press C to open Pocket Crafting." % str(TOOL_NAMES.get(target_tool, target_tool)).get_slice(" ", 0)
		return
	if hud.is_open():
		if code in [KEY_TAB, KEY_ESCAPE]:
			show_inventory(false)
		return
	match code:
		KEY_B:
			if not build_unlocked:
				message = "Craft a Wooden Mallet (press C) to unlock Build Mode."
				return
			build_mode = not build_mode
			if not build_mode:
				hologram_locked = false
				_locked_candidate = {}
				_drop_row()
			message = "Build Mode: %s" % Hud.PARTS[kind][0] if build_mode else "Hand Tools: %s" % TOOL_NAMES.get(tool, "")
		KEY_R: _turn(FINE_TURN if Input.is_physical_key_pressed(KEY_SHIFT) else 90)
		KEY_V:
			if ctrl:
				_stamp()
			elif stamping:
				press(KEY_M)
			else:
				upright = not upright
		KEY_G:
			if build_mode:
				snap = not snap
			else:
				_toss_scouting_torch()
		KEY_TAB: show_inventory(true)
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_SEMICOLON, KEY_APOSTROPHE:
			var direction := -1 if code in [KEY_BRACKETLEFT, KEY_SEMICOLON] else 1
			var wide := code in [KEY_SEMICOLON, KEY_APOSTROPHE]
			var size_step := 0.1 if Input.is_physical_key_pressed(KEY_SHIFT) else 0.5
			_resize(direction, wide, size_step, ctrl)
		KEY_BACKSPACE:
			if aimed_id != 0:
				_do({"c": "safe_reset", "id": aimed_id}, "Safe reset: machine parked at start, cargo intact.")
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN:
			if build_mode and hologram_locked and not _locked_candidate.is_empty():
				_nudge_locked_hologram(code)
		KEY_F:
			apart = false
			if link_from == 0:
				link_from = aimed_id
				_link_since = Time.get_ticks_msec()
				if aimed_id == 0:
					message = "Aim at a machine first, then press F."
			elif aimed_id == 0:
				message = "No part there. Aim at a green part."
			elif aimed_id == link_from:
				link_from = 0
				message = "Cancelled."
			else:
				_do({"c": "link", "from": link_from, "to": aimed_id}, "Connected the %s and the %s." % [_name(link_from), _name(aimed_id)])
				if world.link_problem(link_from, aimed_id) == "":
					link_from = 0
					_swing = 1.0
		KEY_T:
			if aimed_tag.begins_with("worker:"):
				_change_load(int(aimed_tag.get_slice(":", 1)))
				return
			if not _push_cart():
				_do({"c": "toggle", "id": aimed_id})
			var tk: String = world.part(aimed_id).get("k", "")
			if tk == "crusher":
				_pushing = aimed_id
			else:
				_pushing = 0 if tk in ["lever", "clutch"] else world.mover_of(aimed_id)
			_next_push = PUSH_EVERY
		KEY_P: _do({"c": "power"})
		KEY_I:
			var ik: String = str(world.part(aimed_id).get("k", ""))
			if ik == "winch" and bool(world.stock().get("unlocked", false)) and not bool(world.part(aimed_id).get("silk", false)):
				_do({"c": "silk", "id": aimed_id}, "Silk cable fitted.")
			else:
				_do({"c": "retrofit", "id": aimed_id}, "Retrofitted in place!")
		KEY_L:
			if aimed_id in selected:
				selected.erase(aimed_id)
			elif aimed_id != 0:
				selected.append(aimed_id)
		KEY_N:
			_do({"c": "group", "ids": selected.duplicate()}, "Grouped.")
			selected.clear()
		KEY_U: _do({"c": "ungroup", "ids": _targets()}, "Ungrouped.")
		KEY_K:
			if ctrl:
				_share_design()
			else:
				_save_design()
		KEY_H:
			if Input.is_physical_key_pressed(KEY_SHIFT) or not build_mode:
				_next_design()
			elif hologram_locked:
				hologram_locked = false
				_locked_candidate = {}
				message = "Hologram unlocked."
			elif not candidate.is_empty():
				hologram_locked = true
				_locked_candidate = candidate.duplicate()
				message = "Hologram locked! Walk around to inspect, Arrow keys / PgUp / PgDn to nudge, Click to build."
			else:
				message = "Aim at a surface first to lock the hologram."
		KEY_J:
			_stamp()
		KEY_Z:
			if ctrl:
				_do({"c": "undo"})
			elif build_mode:
				_toggle_zoop()
			elif "axe" in unlocked_tools:
				tool = "axe"
				build_mode = false
				_start_tool_swing("axe")
		KEY_Y:
			if ctrl:
				_do({"c": "redo"})
		KEY_E:
			if interact.is_valid() and interact.call():
				return
			if assign_worker_id != 0 and aimed_id != 0:
				_handle_worker_assign_target(aimed_id)
				return
			if aimed_tag.begins_with("worker:"):
				assign_worker_id = int(aimed_tag.get_slice(":", 1))
				assign_src_id = 0
				message = "Assigning Worker #%d: press E on Crusher/Winch (Cranker), Kiln (Stoker), Lever (Watchman), or Source -> Target (Porter). Shift+E on a kiln: carry its charcoal." % assign_worker_id
				return
			if aimed_tag.begins_with("rescue:"):
				var rid: int = int(aimed_tag.get_slice(":", 1))
				_do({"c": "rescue_worker", "id": rid, "p": player.global_position}, "Rescued Crew #3 survivor!")
				return
			if aimed_tag.begins_with("npc:"):
				_talk_npc(aimed_tag.get_slice(":", 1))
			elif aimed_tag.begins_with("scrap:"):
				var sid: int = int(aimed_tag.get_slice(":", 2))
				var skind: int = int(aimed_tag.get_slice(":", 1))
				var sname: String = str(SCRAP_NAMES[clampi(skind, 0, SCRAP_NAMES.size() - 1)])
				_swing = 0.65
				var pile: Array = aimed_node.get_meta("sids", [sid]) if aimed_node != null else [sid]
				pile = pile.filter(func(one: int) -> bool: return not world.scrap_gathered(one))
				for one: int in pile:
					_do({"c": "gather", "scrap": one, "kind": skind, "p": player.global_position}, "+%d %s! (Press C to craft)" % [pile.size(), sname])
			elif aimed_tag.begins_with("mishap_log:"):
				var lidx: int = clampi(int(aimed_tag.get_slice(":", 1)), 0, MISHAP_LOGS.size() - 1)
				if not (lidx in found_logs):
					found_logs.append(lidx)
				message = str(MISHAP_LOGS[lidx])
				if voices != null:
					voices.show_text("Crew #3 Log #%d" % (lidx + 1), str(MISHAP_LOGS[lidx]))
			elif aimed_tag.begins_with("pickup:"):
				var item_key := aimed_tag.get_slice(":", 1)
				_swing = 0.8
				if item_key == "build":
					build_unlocked = true
					build_mode = true
					message = "Picked up Builder's Wrench! Press B anytime for Build Mode."
				elif item_key == "fill":
					for ek: String in ["fill", "level", "ramp"]:
						if not (ek in unlocked_tools):
							unlocked_tools.append(ek)
					tool = "fill"
					build_mode = false
					message = "Picked up Shovel, Rake & Grader! Dig dirt mound & fill across the ditch."
				else:
					if not (item_key in unlocked_tools):
						unlocked_tools.append(item_key)
					tool = item_key
					build_mode = false
					message = "Picked up %s!" % TOOL_NAMES.get(item_key, item_key)
			elif aimed_tag == "brazier":
				_do({"c": "morning"}, "Rested by the fire until crisp morning.")
			elif aimed_tag == "order_board":
				open_orders.call()
			elif aimed_tag == "camp_bench":
				if open_workbench.is_valid():
					open_workbench.call()
			elif aimed_tag == "motherlode_hoist":
				_do({"c": "deliver_motherlode"}, "GRAND MOTHERLODE HOIST COMMISSIONED! The valley belongs to the goblins!")
			elif aimed_tag.begins_with("web:"):
				_do({"c": "harvest", "web": int(aimed_tag.get_slice(":", 1))}, "Silk gathered.")
			elif aimed_tag == "bench":
				_do({"c": "unlock"}, "Silk cable unlocked!")
			elif aimed_id == 0 and (build_unlocked or not bool(world.stock().get("gated", false))) and not _find_zipline_segment().is_empty():
				var zseg: Array = _find_zipline_segment()
				player.start_zipline(zseg[0], zseg[1])
				message = "Ziplining downhill! Press Space to drop off."
			elif world.hinge_of(aimed_id) != 0 and world.part(aimed_id).k != "chest":
				var free: bool = world.state(world.hinge_of(aimed_id)).free
				_do({"c": "lock", "id": aimed_id}, "Hinge locked." if free else "Hinge unlocked.")
			elif world.part(aimed_id).get("k", "") in ["workbench", "anvil"]:
				if open_crafting.is_valid():
					open_crafting.call(str(world.part(aimed_id).get("k", "workbench")))
			elif world.part(aimed_id).get("k", "") == "camp_bell":
				_do({"c": "ring_bell", "id": aimed_id}, "DING-DONG! Woke crew & checked Camp Bell recruits.")
			elif world.part(aimed_id).get("k", "") == "soup_cauldron":
				_do({"c": "feed", "id": aimed_id}, "Hot soup bubbling! Crew hustle buff active (125%).")
			elif world.part(aimed_id).get("k", "") == "smelter" and int(world.state(aimed_id).get("out", 0)) > 0:
				_do({"c": "collect", "id": aimed_id}, "Collected iron ingot.")
			elif world.part(aimed_id).get("k", "") in ["kiln", "sawmill"]:
				_do({"c": "feed", "id": aimed_id}, "Loaded 1 timber.")
			elif world.part(aimed_id).get("k", "") == "trip_hammer":
				_do({"c": "feed", "id": aimed_id}, "Loaded 1 iron ingot.")
			elif world.part(aimed_id).get("k", "") == "water_pipe":
				_do({"c": "feed", "id": aimed_id}, "Caulked leaky pipe joint with Marsh Slime!")
			elif world.part(aimed_id).get("k", "") == "steam_engine":
				_do({"c": "feed", "id": aimed_id}, "Stoked boiler firebox.")
			elif world.part(aimed_id).get("k", "") == "blast_furnace":
				if int(world.state(aimed_id).get("out", 0)) > 0:
					_do({"c": "collect", "id": aimed_id}, "Collected ingots from blast furnace.")
				else:
					_do({"c": "feed", "id": aimed_id}, "Loaded 1 iron ingot for steel smelting.")
			elif world.part(aimed_id).get("k", "") in ["bin", "hopper"]:
				_do({"c": "feed", "id": aimed_id}, Cargo.loaded(world, aimed_id))
			elif world.part(aimed_id).get("k", "") in ["crusher", "cam_hammer", "crushing_rollers"]:
				_do({"c": "feed", "id": aimed_id}, "Fed 1 iron ore.")
			else:
				_do({"c": "collect", "id": aimed_id}, "Collected.")
		KEY_X:
			_set_apart(not apart)
		KEY_C when ctrl and build_mode:
			_save_design()
		KEY_C:
			if open_crafting.is_valid():
				open_crafting.call("pocket")
			elif "fill" in unlocked_tools:
				tool = "fill"
				if _on_land():
					_do({"c": "fill", "p": hit_point, "size": dig_size})
		KEY_M:
			if build_mode and blueprint != "":
				bp_mirror = not bp_mirror
				message = "Blueprint mirror: %s" % ("ON" if bp_mirror else "OFF")
				return
			if not ("level" in unlocked_tools):
				message = "Craft Iron Shovel/Rake first."
				return
			tool = "level"
			if _on_land():
				# At the height you stand on, so it also cuts a level way into a slope.
				_do({"c": "level", "p": Vector3(hit_point.x, _floor_height(), hit_point.z), "size": dig_size}, "Leveled.")
		KEY_Q:
			if build_mode:
				_q_held = true
				_q_hold_time = 0.0
				return
			if not ("ramp" in unlocked_tools):
				message = "Craft Iron Shovel/Grader first."
				return
			tool = "ramp"
			if not _on_land():
				pass
			elif ramp_from == Vector3.INF:
				ramp_from = hit_point
				message = "Ramp starts here. Aim at its other end and press Q."
			else:
				_do({"c": "grade", "from": ramp_from, "to": hit_point, "size": dig_size * 1.5}, "Ramp made.")
				ramp_from = Vector3.INF
		KEY_COMMA, KEY_PERIOD:
			dig_size = clampf(dig_size + (-0.25 if code == KEY_COMMA else 0.25), 0.5, 2.5)
			message = "Digging %.1f m wide." % (dig_size * 2.0)
		KEY_F1, KEY_F2, KEY_F3:
			if _dev_off():
				message = "Developer shortcuts are off in this campaign."
				return
			player.position = Geo.SPAWNS[code - KEY_F1]
			player.velocity = Vector3.ZERO
		KEY_F4:
			if _dev_off():
				message = "Developer shortcuts are off in this campaign."
				return
			_do({"c": "reset_test"}, "Quarry test stock reset.")
			if message == "Quarry test stock reset.":
				_quarry_time = 0.0
				_quarry_running = false
		KEY_F5: _do({"c": "save"}, "Saved.")
		KEY_F8:
			inspector_mode = not inspector_mode
			message = "Load & Bottleneck Inspector: %s" % ("ON" if inspector_mode else "OFF")
		KEY_F9: _do({"c": "load"}, "Loaded.")
		KEY_F10:
			if bool(world.stock().get("gated", false)):
				message = "The cost sheet is for planning in Free-Build."
			else:
				show_bill = not show_bill
				_next_bill = 0.0
				message = "Campaign cost sheet: %s" % ("shown in Build Mode" if show_bill else "hidden")
		KEY_F6:
			if _dev_off():
				message = "Developer shortcuts are off in this campaign."
				return
			if bool(world.stock().get("gated", false)):
				message = "Examples (F6) are only available in Free-Build Sandbox mode."
				return
			_do({"c": "example", "site": Geo.site_at(player.position)}, "Example built.")


## A campaign only has them in a debug run, and then only if Settings leaves them on.
func _dev_off() -> bool:
	return bool(world.stock().get("gated", false)) and not (dev_shortcuts and debug_run)


func _sync_tools_from_stock(stock: Dictionary) -> void:
	if int(stock.get("pick_tier", 0)) >= 1 and not ("dig" in unlocked_tools):
		unlocked_tools.append("dig")
	if int(stock.get("axe_tier", 0)) >= 1 and not ("axe" in unlocked_tools):
		unlocked_tools.append("axe")
	if int(stock.get("shovel_tier", 0)) >= 1 and not ("fill" in unlocked_tools):
		unlocked_tools.append("fill")
	if int(stock.get("shovel_tier", 0)) >= 2:
		for t: String in ["level", "ramp"]:
			if not (t in unlocked_tools):
				unlocked_tools.append(t)
	if int(stock.get("mallet_tier", 0)) >= 1 or int(stock.get("wrench_tier", 0)) >= 2:
		build_unlocked = true
	if tool == "" and not unlocked_tools.is_empty():
		tool = unlocked_tools[0]


## Tells a porter to carry the next kind of thing that its destination takes.
func _change_load(worker_id: int) -> void:
	var choices: Array = world.porter_choices(worker_id)
	if choices.is_empty():
		message = "Only a porter who takes from a chest, bin, belt or chute can be told what to carry."
		return
	for wd: Dictionary in world.workers_list():
		if int(wd.id) == worker_id:
			choices.push_front(-1)
			var want: int = choices[(choices.find(int(wd.want)) + 1) % choices.size()]
			_do({"c": "porter_load", "worker": worker_id, "want": want}, "%s will carry %s." % [wd.name, world.porter_says(want)])


func _handle_worker_assign_target(target_id: int) -> void:
	var tk: String = str(world.part(target_id).get("k", ""))
	if assign_src_id != 0:
		var err_p: String = send.call({"c": "assign_worker", "worker": assign_worker_id, "role": 2, "src": assign_src_id, "dst": target_id})
		message = "Assigned Porter!" if err_p == "" else err_p
		assign_worker_id = 0
		assign_src_id = 0
		return
	if tk in ["crusher", "winch"]:
		_do({"c": "assign_worker", "worker": assign_worker_id, "role": 1, "src": 0, "dst": target_id}, "Assigned Cranker!")
		assign_worker_id = 0
	elif tk in ["kiln", "soup_cauldron", "steam_engine"] and not (tk == "kiln" and Input.is_physical_key_pressed(KEY_SHIFT)):
		_do({"c": "assign_worker", "worker": assign_worker_id, "role": 3, "src": 0, "dst": target_id}, "Assigned Stoker!")
		assign_worker_id = 0
	elif tk == "lever":
		_do({"c": "assign_worker", "worker": assign_worker_id, "role": 4, "src": 0, "dst": target_id}, "Assigned Watchman!")
		assign_worker_id = 0
	elif tk in ["kiln", "miner", "smelter", "blast_furnace", "sawmill", "trip_hammer", "bin", "hopper", "chest", "chute", "slat_belt"]:
		assign_src_id = target_id
		message = "Porter source set (%s). Press E on destination machine!" % Hud.title(tk)
	else:
		assign_worker_id = 0
		message = "Cancelled worker assignment."


func _select_build_preset(slot: int) -> void:
	var val: String = str(hud.slots[slot])
	if val.begins_with("bp:"):
		_take_design(val.trim_prefix("bp:"))
	else:
		hold(val)


func _find_zipline_segment() -> Array:
	if world == null or player == null or player.camera == null:
		return []
	var cam_pos: Vector3 = player.camera.global_position
	var best_dist: float = 2.3
	var best_seg: Array = []
	for id: int in world.ids():
		if str(world.part(id).get("k", "")) != "winch":
			continue
		var pts: PackedVector3Array = world.line(id)
		for i in range(pts.size() - 1):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			if absf(a.y - b.y) < 0.6 or a.distance_to(b) < 2.0:
				continue
			var ab: Vector3 = b - a
			var t: float = clampf((cam_pos - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			var closest: Vector3 = a + ab * t
			var d: float = closest.distance_to(cam_pos)
			if d < best_dist:
				best_dist = d
				best_seg = [a, b] if a.y >= b.y else [b, a]
	return best_seg


func _toggle_zoop() -> void:
	if not (kind in ZOOP_KINDS):
		message = "Zoop works with Deck, Beam, Chute, and Slat Belt."
		return
	if _zoop_active:
		_drop_row()
		message = "Row cancelled."
	elif problem == "" and not candidate.is_empty():
		_begin_row()
		message = "Look along the row and click to build it. Z cancels."
	else:
		message = problem


func _begin_row() -> void:
	_zoop_active = true
	_zoop_first = candidate.duplicate()
	_zoop_start = candidate.p
	_zoop_seen = []
	_update_row()


## Left click went down with a part that can go in rows: one if it is let go here, more if it is dragged.
func _start_row() -> void:
	aim(true)
	if problem != "":
		message = problem
		return
	message = ""
	_row_held = true
	_begin_row()


func _let_go_of_row() -> void:
	_row_held = false
	if not _zoop_active:
		return
	if _zoop_places.size() > 1:
		_place_row()
	else:
		var first := _zoop_first
		_drop_row()
		_set_down(first)


func _place_row() -> void:
	var places: Array = []
	places.append_array(_zoop_places)  # The rules can't read a typed array.
	if places.is_empty():
		message = _zoop_stop
		return
	_drop_row()
	message = send.call({"c": "zoop", "places": places})
	if message == "":
		_placed_feel(places[-1])
		message = "Built %d in a row." % places.size()


func _drop_row() -> void:
	_zoop_active = false
	_row_held = false
	_zoop_places.clear()
	_zoop_stop = ""


## Lays the row out from its first part towards where the player looks, as far as it can be built.
func _update_row() -> void:
	if _row_held and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
		_drop_row()  # A menu opened.
	if not _zoop_active:
		return
	var spec := _zoop_first
	var size := World.size_of(spec)
	var sides := World.base_of({"k": kind, "len": spec.len, "wid": spec.wid, "p": [0, 0, 0], "yaw": spec.yaw, "up": spec.up}).basis
	var tall := kind == "ladder"
	var camera: Camera3D = player.camera
	var seen: Variant = Plane(sides.z if tall else sides.y, _zoop_start).intersects_ray(camera.global_position, -camera.global_basis.z)
	if seen == null:
		return  # Looking away from it. The row stays as it was.
	var far: Vector3 = (seen as Vector3) - _zoop_start
	var axis := 1 if tall else 0
	if kind == "deck" and absf(far.dot(sides.z)) / size.z > absf(far.dot(sides.x)) / size.x:
		axis = 2
	var steps := clampi(roundi(far.dot(sides[axis]) / size[axis]), -7, 7)
	var now := [axis, steps, world.revision]
	if now == _zoop_seen:
		return
	_zoop_seen = now
	var wanted: Array = []
	for i in absi(steps) + 1:
		var place := spec.duplicate()
		place.p = _zoop_start + sides[axis] * (size[axis] * i * signi(steps))
		if i > 0:
			place.on = 0
		wanted.append(place)
	var fit: Array = world.row_fits(wanted)
	_zoop_stop = fit[1]
	_zoop_places.assign(wanted.slice(0, int(fit[0])))


## F can be held on one part and let go on the other.
func _let_go_of_link() -> void:
	if link_from == 0 or Time.get_ticks_msec() - _link_since < DRAG_AFTER:
		return
	aim()
	if aimed_id != 0 and aimed_id != link_from:
		press(KEY_F)


func _resize(direction: int, wide: bool, size_step: float, ctrl: bool) -> void:
	# The part in hand, unless the one pointed at has a setting or Ctrl is held.
	var mine: bool = build_mode and World.LENGTHS.has(kind) and not stamping and not ctrl and not World.SETTINGS.has(world.part(aimed_id).get("k", ""))
	if aimed_id != 0 and not hologram_locked and not mine:
		_do({"c": "adjust", "id": aimed_id, "dir": direction, "wide": wide})
	elif wide:
		width = clampf(width + direction * size_step, 0.5, 6.0)
	else:
		var limits: Array = World.LENGTHS.get(kind, [0.5, 8.0])
		length = clampf(length + direction * size_step, limits[0], limits[1])


func _turn(degrees: int) -> void:
	yaw = posmod(yaw + degrees, 360)
	_turned = true


## Takes another of the part pointed at in hand, cut and turned the same.
func _hold_one_like(id: int) -> void:
	var spec := world.part(id)
	hold(spec.k)
	length = spec.len
	width = spec.wid
	yaw = posmod(int(spec.yaw), 360)
	upright = spec.up
	_turned = true
	message = "Holding another %s." % _name(id)


## Right click: backs out of whatever is under way, or starts to take away what is pointed at.
## Right click in build mode gives up on what is in hand. Taking things away is its own mode.
func _give_up() -> void:
	aim()
	if _zoop_active:
		_drop_row()
		message = "Row cancelled."
	elif link_from != 0:
		link_from = 0
		message = "Cancelled."
	elif hologram_locked:
		hologram_locked = false
		_locked_candidate = {}
	elif aimed_id != 0:
		message = "Press X to take things apart."


## The one way to take down what was built. X starts and ends it.
func _set_apart(on: bool) -> void:
	if on == apart:
		return
	if on and not build_unlocked:
		message = "Craft a Wooden Mallet (press C) first. It builds, and takes apart."
		return
	apart = on
	apart_run = {}
	if on:
		_drop_row()
		build_mode = false
		link_from = 0
		hologram_locked = false
		_locked_candidate = {}
	message = "Taking apart. Left click what you want gone." if on else ""


func _to_take() -> Array:
	return selected.duplicate() if aimed_id in selected else [] if aimed_id == 0 else [aimed_id]


## What would come down, and what comes back with it, for the panel.
func _apart_lines() -> Array[String]:
	var ids := _to_take()
	if apart_run.is_empty() and ids.is_empty():
		return []
	var lines: Array[String] = []
	var back: Dictionary
	if not apart_run.is_empty():
		lines.append("The %s from the %s to the %s" % [apart_run.what, _name(apart_run.from), _name(apart_run.to)])
		back = world.back_from_cut(apart_run.from, apart_run.to)
	else:
		lines.append(_name(ids[0]).left(1).to_upper() + _name(ids[0]).substr(1) if ids.size() == 1 else "%d parts" % ids.size())
		if ids.size() == 1 and editor_of.is_valid() and int(editor_of.call(aimed_id)) > 0:
			lines.append("A teammate is changing this.")
		var hanging := TakeApart.runs(world).filter(func(run: Dictionary) -> bool: return run.from in ids or run.to in ids).size()
		if hanging > 0:
			lines.append("%d belt%s or rod%s come%s off with it" % [hanging, "" if hanging == 1 else "s", "" if hanging == 1 else "s", "s" if hanging == 1 else ""])
		var lost: int = int(world.unanchored_if_removed(ids))
		if lost > 0:
			lines.append("Warning: this holds up %d other part%s!" % [lost, "" if lost == 1 else "s"])
		back = world.back_from(ids)
	var got := Guide.amounts(back)
	lines.append("You get back " + got if got != "" else "Nothing to get back")
	lines.append("Left click   take it apart")
	return lines


func _take_away() -> void:
	aim()
	var ids := _to_take()
	if not apart_run.is_empty():
		var run := apart_run
		var got := Guide.amounts(world.back_from_cut(run.from, run.to))
		if _do({"c": "cut", "from": run.from, "to": run.to}, "Took off the %s%s. Ctrl+Z puts it back." % [run.what, "" if got == "" else ", and got back " + got]):
			_swing = 0.8
	elif not ids.is_empty():
		var what := "the %s" % _name(ids[0]) if ids.size() == 1 else "%d parts" % ids.size()
		var got := Guide.amounts(world.back_from(ids))
		if _do({"c": "remove", "ids": ids}, "Took apart %s%s. Ctrl+Z puts it back." % [what, "" if got == "" else ", and got back " + got]):
			_swing = 0.8
			selected.clear()
	else:
		message = "Aim at something you built, or at a belt."


func _toss_scouting_torch() -> void:
	if player == null or world == null:
		return
	var err: String = send.call({"c": "use_torch"})
	if err != "":
		message = err
		return
	_swing = 0.75
	var node := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = Models.tool("torch_item")
	m.scale = Vector3.ONE * 1.15
	node.add_child(m)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.34, 0)
	light.light_color = Color(1.0, 0.68, 0.28)
	light.light_energy = 2.0
	light.omni_range = 11.0
	node.add_child(light)
	var cam: Camera3D = player.camera
	node.position = cam.global_position - cam.global_basis.z * 0.6
	_torches_root.add_child(node)
	var vel: Vector3 = -cam.global_basis.z * 9.5 + Vector3.UP * 2.4
	_thrown_torches.append({"node": node, "vel": vel, "life": 60.0, "rest": false})
	message = "Tossed scouting torch!"


func _update_thrown_torches(delta: float) -> void:
	var i: int = _thrown_torches.size() - 1
	while i >= 0:
		var t: Dictionary = _thrown_torches[i]
		var life: float = float(t.life) - delta
		var node: Node3D = t.node
		if life <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_thrown_torches.remove_at(i)
		else:
			if not bool(t.rest):
				var vel: Vector3 = (t.vel as Vector3) + Vector3.DOWN * (11.5 * delta)
				var next_pos: Vector3 = node.position + vel * delta
				if world != null and world.land_distance(next_pos) <= 0.08:
					vel = Vector3(vel.x * 0.42, absf(vel.y) * 0.28, vel.z * 0.42)
					if vel.length() < 0.8:
						t.rest = true
						vel = Vector3.ZERO
						node.rotation = Vector3(0.4, node.rotation.y, 0.2)
				else:
					node.position = next_pos
					node.rotation.x += delta * 5.0
				t.vel = vel
			t.life = life
		i -= 1


func _execute_radial(idx: int) -> void:
	match idx:
		0:
			_do({"c": "group", "ids": selected.duplicate()}, "Grouped.")
			selected.clear()
		1: _do({"c": "ungroup", "ids": _targets()}, "Ungrouped.")
		2:
			_save_design()
		3:
			_next_design()
		4: press(KEY_H)
		5:
			if aimed_id != 0:
				_do({"c": "safe_reset", "id": aimed_id}, "Safe reset: machine parked at start, cargo intact.")


func _nudge_locked_hologram(code: Key) -> void:
	var step: float = FINE_GRID if (Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_ALT)) else GRID
	var cam_fwd: Vector3 = -player.camera.global_basis.z
	cam_fwd.y = 0.0
	var fwd_axis: Vector3 = Vector3(signf(cam_fwd.x), 0.0, 0.0) if absf(cam_fwd.x) >= absf(cam_fwd.z) else Vector3(0.0, 0.0, signf(cam_fwd.z))
	if fwd_axis == Vector3.ZERO:
		fwd_axis = Vector3.FORWARD
	var right_axis: Vector3 = fwd_axis.cross(Vector3.UP)
	var offset := Vector3.ZERO
	match code:
		KEY_LEFT: offset = -right_axis * step
		KEY_RIGHT: offset = right_axis * step
		KEY_UP: offset = fwd_axis * step
		KEY_DOWN: offset = -fwd_axis * step
		KEY_PAGEUP: offset = Vector3.UP * step
		KEY_PAGEDOWN: offset = Vector3.DOWN * step
	var prev_p: Vector3 = _locked_candidate["p"]
	_locked_candidate["p"] = prev_p + offset
	_locked_candidate["on"] = 0
	_refresh_locked_candidate()


func _ping_aimed() -> void:
	if not send_ping.is_valid() or (aimed_id == 0 and aimed_tag == ""):
		return
	var label := "Here"
	if aimed_id != 0:
		var pspec := world.part(aimed_id)
		var pk: String = str(pspec.get("k", ""))
		var pst: String = str(world.state(aimed_id).get("status", ""))
		var ptitle: String = str(Hud.PARTS[pk][0]) if Hud.PARTS.has(pk) else pk
		label = ptitle if pst == "" else "%s (%s)" % [ptitle, pst]
	elif aimed_tag == "camp_ore":
		label = "Iron Seam"
	elif aimed_tag == "land" and not world.seam_at(hit_point).is_empty():
		label = str(world.seam_at(hit_point).name)
	elif aimed_tag.begins_with("tree:") or aimed_tag.begins_with("log:"):
		label = "Oak Timber"
	elif aimed_tag.begins_with("npc:"):
		label = aimed_tag.get_slice(":", 1).capitalize()
	elif aimed_tag == "camp_bench":
		label = "Camp Workbench"
	elif aimed_tag == "order_board":
		label = "Order Board"
	send_ping.call(hit_point, label)
	message = "Pinged: " + label
