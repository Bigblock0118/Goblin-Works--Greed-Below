class_name Models
## What each part looks like. Every model fits the box that the rules give the part,
## so collision and building stay the same. To use a model made elsewhere instead,
## save it as res://art/models/<kind>.glb at the same size.

const FILE := "res://art/models/%s.glb"
## Parts that bake_models.gd has made beforehand, with shade in their corners and simpler shapes for
## far away. Run it again after changing one. The game's test fails if you forget.
const BAKED := "res://art/models/baked/%s.res"
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

const FlapGate := preload("res://art/flap_gate.gd")

static var _made: Dictionary = {}


static func part(kind: String, size: Vector3, silk := false) -> Mesh:
	var key := [kind, size, silk]
	if not _made.has(key):
		if ResourceLoader.exists(FILE % kind):
			_made[key] = _imported(kind)
		else:
			_made[key] = baked(file_name(kind, size, silk), _model.bind(kind, size, silk))
	return _made[key]


static func file_name(kind: String, size: Vector3, silk := false) -> String:
	return "%s_%dx%dx%d%s" % [kind, roundi(size.x * 100), roundi(size.y * 100), roundi(size.z * 100), "_silk" if silk else ""]


## The baked mesh of this name, or a plainer one made on the spot.
static func baked(title: String, make: Callable) -> Mesh:
	if not ResourceLoader.exists(BAKED % title):
		return make.call()
	Worn.material()
	return load(BAKED % title)


## A 1.3 m goblin, standing on the origin and facing -Z as the player does. `kind` is from GoblinBody.KINDS.
static func goblin(kind := GoblinBody.PLAIN) -> Mesh:
	if not _made.has(kind):
		_made[kind] = _imported(kind)
	return _made[kind]


static func has(kind: String) -> bool:
	return ResourceLoader.exists(FILE % kind) or kind in ["beam", "deck", "hinge", "ram", "winch", "wheel", "miner", "crusher", "smelter", "chest", "bin", "pulley", "clutch", "sheave", "gear", "bevel", "shaft", "joint", "lever", "trip", "governor", "linkage", "timer", "torch", "post_lantern", "work_lamp", "hopper", "chute", "slat_belt", "tipper", "workbench", "kiln", "anvil", "sawmill", "trip_hammer", "ladder", "stairs", "guardrail", "slime_pad", "camp_bell", "soup_cauldron", "windmill", "pump", "water_pipe", "steam_engine", "cam_hammer", "crushing_rollers", "bellows", "blast_furnace", "runic_relay", "rail", "cart", "dock", "hauler", "flap_gate"]


static func _imported(kind: String) -> Mesh:
	var scene: Node = load(FILE % kind).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = found[0].mesh if not found.is_empty() else null
	scene.free()
	return mesh


static func _model(kind: String, size: Vector3, silk: bool) -> Mesh:
	var kit := Worn.new(hash(kind) + int(size.x * 10.0) + int(size.z * 100.0))
	match kind:
		"beam": kit.bar(-X * size.x / 2, X * size.x / 2, size.z, size.y, Y, "oak_beam", 0.014, "oak_end")
		"deck": _deck(kit, size)
		"hinge": _hinge(kit, size)
		"ram": _ram(kit)
		"winch":
			_winch_frame(kit)
			_winch_drum(kit, "spider_silk" if silk else "rope")
		"pulley": _pulley(kit)
		"clutch":
			_clutch_frame(kit)
			_clutch_lever(kit)
		"sheave": _sheave(kit)
		"gear": _cog(kit, size, false)
		"bevel": _cog(kit, size, true)
		"shaft": _shaft(kit, size)
		"joint": _joint(kit)
		"governor": _governor(kit)
		"lever", "trip", "linkage", "timer":
			_logic_frame(kit, kind)
			_logic_arm(kit, kind)
		"wheel": _wheel(kit)
		"miner": _miner(kit)
		"crusher": _crusher(kit)
		"smelter": _smelter(kit)
		"chest": _chest(kit, size)
		"bin": _bin(kit)
		"torch": _torch(kit)
		"post_lantern": _post_lantern(kit)
		"work_lamp": _work_lamp(kit)
		"hopper": _hopper(kit)
		"chute": _chute(kit, size)
		"slat_belt": _slat_belt(kit, size)
		"flap_gate": FlapGate.frame(kit)
		"tipper": _tipper(kit)
		"workbench": _workbench(kit, size)
		"kiln": _kiln(kit, size)
		"anvil": _anvil(kit, size)
		"sawmill": _sawmill(kit, size)
		"trip_hammer": _trip_hammer(kit, size)
		"ladder": _ladder(kit, size)
		"stairs": _stairs(kit, size)
		"guardrail": _guardrail(kit, size)
		"slime_pad": _slime_pad(kit, size)
		"camp_bell": _camp_bell(kit, size)
		"soup_cauldron": _soup_cauldron(kit, size)
		"windmill":
			_windmill_tower(kit, size)
			_windmill_sails(kit, Vector3(0.0, 0.52, 0.48))
		"pump": _pump(kit, size)
		"water_pipe": _water_pipe(kit, size)
		"steam_engine": _steam_engine(kit, size)
		"cam_hammer": _cam_hammer(kit, size)
		"crushing_rollers": _crushing_rollers(kit, size)
		"bellows": _bellows(kit, size)
		"blast_furnace": _blast_furnace(kit, size)
		"runic_relay": _runic_relay(kit, size)
		"rail": _rail(kit)
		"hauler":
			_hauler_bed(kit)
			for x: float in [-1.0, 1.0]:
				_hauler_axle(kit, Vector3(x, -0.07, 0))
				for z: float in [-0.6, 0.6]:
					_hauler_wheel(kit, Vector3(x, -0.07, z))
		"dock":
			_dock_post(kit)
			_dock_jaws(kit)
		"cart":
			_cart_bed(kit)
			_cart_truck(kit, -0.3)
			for x: float in [-0.5, 0.5]:
				_cart_axle(kit, Vector3(x, -0.13, 0))
		_:
			push_error("No model for '%s'. Add one in res://art/models.gd." % kind)
			kit.stone(Vector3.ZERO, size / 2, "missing")
	return kit.build(-size.y / 2)


static func _deck(kit: Shapes, size: Vector3) -> void:
	var half := size / 2
	var boards := maxi(1, roundi(size.z / 0.22))
	var wide := size.z / boards
	for i in boards:
		var z := -half.z + wide * (i + 0.5)
		var drop := kit._luck.randf_range(0.0, 0.008)
		var trim := Vector2(kit._luck.randf_range(0.0, 0.03), kit._luck.randf_range(0.0, 0.03))
		kit.bar(Vector3(-half.x + trim.x, half.y - 0.03 - drop, z), Vector3(half.x - trim.y, half.y - 0.03 - drop, z), wide - 0.008, 0.06, Y, "oak_board", 0.006, "oak_end")
	var joists := maxi(2, ceili(size.x / 1.2) + 1)
	for i in joists:
		var x := lerpf(-half.x + 0.16, half.x - 0.16, float(i) / (joists - 1))
		kit.bar(Vector3(x, -half.y + 0.045, -half.z + 0.02), Vector3(x, -half.y + 0.045, half.z - 0.02), 0.12, 0.088, Y, "oak_beam", 0.006, "oak_end")
		for j in boards:
			for side: float in [-0.035, 0.035]:
				kit.rivet(Vector3(x + side, half.y - 0.006, -half.z + wide * (j + 0.5) + side), Y, "iron_bar", 0.009)


static func _hinge(kit: Shapes, size: Vector3) -> void:
	kit.pipe(-Z * size.z / 2, Z * size.z / 2, 0.03, "iron_bar")
	var knuckles := 7
	for i in knuckles:
		var z := lerpf(-size.z / 2 + 0.14, size.z / 2 - 0.14, i / (knuckles - 1.0))
		kit.turned(Vector3(0, 0, z - 0.1), Z, [Vector2(0, 0.03), Vector2(0, 0.056), Vector2(0.01, 0.062), Vector2(0.19, 0.062), Vector2(0.2, 0.056), Vector2(0.2, 0.03)], "iron_plate", 16)
		var side := 1.0 if i % 2 else -1.0
		kit.bar(Vector3(0, -0.055, z), Vector3(side * 0.075, -0.055, z), 0.12, 0.02, Y, "iron_bar", 0.001)
		kit.rivet(Vector3(side * 0.058, -0.045, z), Y)


static func _ram(kit: Shapes) -> void:
	kit.bar(Vector3(-0.15, -0.47, 0), Vector3(0.15, -0.47, 0), 0.3, 0.06, Y, "iron_plate", 0.002)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		kit.rivet(Vector3(corner.x * 0.115, -0.44, corner.y * 0.115), Y, "iron_bar", 0.018)
	kit.turned(Vector3(0, -0.44, 0), Y, [Vector2(0, 0.13), Vector2(0.04, 0.13), Vector2(0.06, 0.11), Vector2(0.56, 0.11), Vector2(0.6, 0.095), Vector2(0.61, 0.045)], "copper_plate", 28)
	for y: float in [-0.34, -0.14, 0.06]:
		kit.hoop(Vector3(0, y, 0), Y, 0.12, 0.05, 0.012, "iron_bar", 28)
		for i in 6:
			var out := Vector3(cos(i * TAU / 6), 0, sin(i * TAU / 6))
			kit.rivet(Vector3(0, y, 0) + out * 0.118, out, "iron_bar", 0.01)
	kit.hoop(Vector3(0, 0.17, 0), Y, 0.065, 0.05, 0.03, "leather")
	kit.pipe(Vector3(0, 0.15, 0), Vector3(0, 0.4, 0), 0.038, "iron_ingot", 18)
	kit.turned(Vector3(-0.06, 0.43, 0), X, [Vector2(0, 0.03), Vector2(0, 0.065), Vector2(0.12, 0.065), Vector2(0.12, 0.03), Vector2(0, 0.03)], "iron_bar", 18)
	kit.pipe(Vector3(0.1, -0.3, 0), Vector3(0.145, -0.3, 0), 0.025, "brass")


## A part that has a moving piece, as [what stands still, what moves]. Empty for other parts.
## Nothing stands still on a gear or shaft.
static func halves(kind: String, silk := false, size := Vector3.ONE) -> Array:
	if kind in ["gear", "bevel", "shaft", "joint", "governor", "wheel"]:
		return [null, part(kind, size)]
	if kind == "slat_belt":
		return [piece("slat_belt_still", size), null]
	if kind in ["hauler", "cart"]:  # Their wheels are in hauler_view.gd and rails_view.gd.
		return [piece(kind + "_bed"), null]
	if not kind in ["winch", "clutch", "lever", "trip", "linkage", "timer", "windmill", "dock", "crusher", "flap_gate"] or ResourceLoader.exists(FILE % kind):
		return []
	if kind == "windmill":
		return [piece("windmill_still", size), piece("windmill_moving")]
	return [piece(kind + "_still"), piece(kind + ("_moving_silk" if silk and kind == "winch" else "_moving"))]


## Every piece of a part that moves on its own, or that stands still while the rest moves.
const PIECES := ["hauler_bed", "cart_bed", "winch_still", "winch_moving", "winch_moving_silk", "clutch_still", "clutch_moving", "lever_still", "lever_moving",
	"trip_still", "trip_moving", "linkage_still", "linkage_moving", "timer_still", "timer_moving", "windmill_moving", "dock_still", "dock_moving",
	"crusher_still", "crusher_moving", "crusher_moving_back", "flap_gate_still", "flap_gate_moving"]


static func piece(title: String, size := Vector3.ONE) -> Mesh:
	var key := ["piece", title, size]
	if not _made.has(key):
		_made[key] = baked(title if size == Vector3.ONE else file_name(title, size), _piece.bind(title, size))
	return _made[key]


static func _piece(title: String, size := Vector3.ONE) -> Mesh:
	var kind := title.get_slice("_", 0)
	var kit := Worn.new(hash(kind) + (1 if "_moving" in title else 0))
	match title:
		"hauler_bed": _hauler_bed(kit)
		"cart_bed": _cart_bed(kit)
		"winch_still": _winch_frame(kit)
		"winch_moving": _winch_drum(kit, "rope")
		"winch_moving_silk": _winch_drum(kit, "spider_silk")
		"clutch_still": _clutch_frame(kit)
		"clutch_moving": _clutch_lever(kit)
		"dock_still": _dock_post(kit)
		"dock_moving": _dock_jaws(kit)
		"windmill_still": _windmill_tower(kit, size)
		"windmill_moving": _windmill_sails(kit, Vector3.ZERO)
		"slat_belt_still": _slat_belt(kit, size, true)
		"crusher_still": _crusher_frame(kit)
		"flap_gate_still": FlapGate.frame(kit)
		"flap_gate_moving": FlapGate.flap(kit)
		"crusher_moving": _crusher_roller(kit, Vector3.ZERO, false)
		"crusher_moving_back": _crusher_roller(kit, Vector3.ZERO, true)
		_:
			if title.ends_with("_still"):
				_logic_frame(kit, kind)
			else:
				_logic_arm(kit, kind)
	return kit.build()


## A wooden gear that turns about z, with an iron hub and a tooth every 20 cm. It starts with a
## tooth on x, as the rules expect. Teeth of a bevel gear slant both ways, to meet one at a corner.
static func _cog(kit: Shapes, size: Vector3, bevel: bool) -> void:
	var radius := size.x / 2
	var teeth := roundi(size.x * 16.0)
	var rim := radius - (0.1 if bevel else 0.045)
	var thick := 0.13 if bevel else 0.16
	var inside := maxf(rim - 0.11, 0.07)
	if inside < 0.15:  # Too small for spokes.
		kit.turned(-Z * thick / 2, Z, [Vector2(0, 0.04), Vector2(0, rim), Vector2(thick, rim), Vector2(thick, 0.04)], "oak_board", teeth * 2)
	else:
		kit.hoop(Vector3.ZERO, Z, rim, thick, rim - inside, "oak_board", teeth * 2)
		var spokes := 4 if radius < 0.7 else 6
		for i in spokes:
			var out := Basis(Z, (i + 0.5) * TAU / spokes) * X
			kit.bar(out * 0.06, out * (inside + 0.02), 0.09, thick * 0.6, Z, "oak_beam", 0.004, "oak_end")
	for z: float in [-thick / 2, thick / 2]:
		kit.hoop(Vector3(0, 0, z), Z, rim - 0.012, 0.014, 0.03, "iron_bar", teeth * 2)
	kit.turned(-Z * 0.1, Z, [Vector2(0, 0), Vector2(0, 0.085), Vector2(0.02, 0.1), Vector2(0.18, 0.1), Vector2(0.2, 0.085), Vector2(0.2, 0)], "iron_plate", 16)
	for i in teeth:
		var out := Basis(Z, i * TAU / teeth) * X
		if bevel:
			for side: float in [-1.0, 1.0]:
				kit.bar(out * (rim - 0.02) + Z * side * 0.07, out * (radius + 0.03) - Z * side * 0.03, 0.075, 0.07, out.cross(Z), "oak_end", 0.0)
		else:
			kit.bar(out * (rim - 0.02), out * (radius + 0.04), 0.075, thick * 0.9, Z, "oak_end", 0.0)


## An iron-shod timber that turns about x. The keys along it show that it turns.
static func _shaft(kit: Shapes, size: Vector3) -> void:
	var half := size.x / 2
	kit.turned(-X * half, X, [Vector2(0, 0), Vector2(0, 0.046), Vector2(size.x, 0.046), Vector2(size.x, 0)], "oak_beam", 8)
	for x: float in [-half + 0.03, half - 0.03]:
		kit.hoop(Vector3(x, 0, 0), X, 0.058, 0.06, 0.014, "iron_bar", 12)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-half + 0.06, side * 0.046, 0), Vector3(half - 0.06, side * 0.046, 0), 0.024, 0.022, Y, "brass", 0.0)


## The fork and cross of a universal joint. It turns about x.
static func _joint(kit: Shapes) -> void:
	for side: float in [-1.0, 1.0]:
		kit.turned(X * side * 0.15, -X * side, [Vector2(0, 0), Vector2(0, 0.06), Vector2(0.05, 0.06), Vector2(0.06, 0.04), Vector2(0.06, 0)], "iron_bar", 14)
	kit.hoop(Vector3.ZERO, X, 0.1, 0.04, 0.025, "iron_plate", 20)
	for way: Vector3 in [Y, Z]:
		kit.pipe(-way * 0.13, way * 0.13, 0.022, "brass", 12)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-0.1, side * 0.08, 0), Vector3(0.1, side * 0.08, 0), 0.05, 0.02, Y, "iron_bar", 0.0)


## Two brass balls that fly around a driveshaft.
static func _governor(kit: Shapes) -> void:
	kit.turned(-X * 0.14, X, [Vector2(0, 0.045), Vector2(0, 0.085), Vector2(0.05, 0.085), Vector2(0.05, 0.065), Vector2(0.23, 0.065), Vector2(0.23, 0.085), Vector2(0.28, 0.085), Vector2(0.28, 0.045)], "iron_plate", 18)
	for side: float in [-1.0, 1.0]:
		var ball := Vector3(0, side * 0.19, 0)
		for x: float in [-0.11, 0.11]:
			kit.bar(Vector3(x, side * 0.07, 0), ball, 0.025, 0.014, Z, "iron_bar", 0.0)
		kit.turned(ball - X * 0.055, X, [Vector2(0, 0), Vector2(0.01, 0.03), Vector2(0.03, 0.05), Vector2(0.055, 0.056), Vector2(0.08, 0.05), Vector2(0.1, 0.03), Vector2(0.11, 0)], "brass", 16)


static func _logic_frame(kit: Shapes, kind: String) -> void:
	match kind:
		"lever":
			kit.bar(Vector3(-0.15, -0.32, 0), Vector3(0.15, -0.32, 0), 0.28, 0.06, Y, "oak_beam", 0.006, "oak_end")
			for z: float in [-0.06, 0.06]:
				kit.bar(Vector3(0, -0.3, z), Vector3(0, -0.06, z), 0.12, 0.03, Z, "iron_plate", 0.0)
			kit.pipe(Vector3(0, -0.1, -0.1), Vector3(0, -0.1, 0.1), 0.02, "brass", 12)
		"trip":
			kit.bar(Vector3(-0.25, -0.04, 0), Vector3(0.25, -0.04, 0), 0.5, 0.04, Y, "oak_beam", 0.004, "oak_end")
		"linkage":
			kit.bar(Vector3(-0.25, -0.17, 0), Vector3(0.25, -0.17, 0), 0.24, 0.06, Y, "oak_beam", 0.006, "oak_end")
			for z: float in [-0.07, 0.07]:
				kit.bar(Vector3(0, -0.15, z), Vector3(0, 0.07, z), 0.1, 0.025, Z, "iron_plate", 0.0)
			kit.pipe(Vector3(0, 0.02, -0.1), Vector3(0, 0.02, 0.1), 0.022, "brass", 12)
		"timer":
			for y: float in [-0.27, 0.27]:
				kit.bar(Vector3(-0.15, y, 0), Vector3(0.15, y, 0), 0.28, 0.05, Y, "oak_beam", 0.005, "oak_end")
			for x: float in [-0.125, 0.125]:
				kit.bar(Vector3(x, -0.26, -0.11), Vector3(x, 0.26, -0.11), 0.03, 0.03, X, "iron_bar", 0.0)
				kit.bar(Vector3(x, -0.26, 0.11), Vector3(x, 0.26, 0.11), 0.03, 0.03, X, "iron_bar", 0.0)


## What moves on a lever, trip plate, linkage or timer. View.gd turns it about z.
static func _logic_arm(kit: Shapes, kind: String) -> void:
	match kind:
		"lever":
			kit.bar(Vector3(0, -0.14, 0), Vector3(0, 0.27, 0), 0.05, 0.04, X, "oak_board", 0.003, "oak_end")
			kit.turned(Vector3(0, 0.22, 0), Y, [Vector2(0, 0.0), Vector2(0.01, 0.035), Vector2(0.06, 0.045), Vector2(0.1, 0.035), Vector2(0.12, 0)], "brass", 14)
		"trip":
			kit.bar(Vector3(-0.22, 0.04, 0), Vector3(0.22, 0.04, 0), 0.44, 0.03, Y, "brass", 0.0)
			for x: float in [-0.16, 0.16]:
				for z: float in [-0.16, 0.16]:
					kit.pipe(Vector3(x, -0.03, z), Vector3(x, 0.035, z), 0.02, "iron_bar", 8)
		"linkage":
			kit.bar(Vector3(-0.2, 0.02, 0), Vector3(0.2, 0.02, 0), 0.06, 0.035, Y, "iron_bar", 0.0)
			kit.bar(Vector3(0, 0.02, 0), Vector3(0, 0.17, 0), 0.06, 0.035, X, "iron_bar", 0.0)
			for at: Vector3 in [Vector3(-0.2, 0.02, 0), Vector3(0.2, 0.02, 0), Vector3(0, 0.16, 0)]:
				kit.pipe(at - Z * 0.04, at + Z * 0.04, 0.03, "brass", 12)
		"timer":
			var glass: Array[Vector2] = [Vector2(0, 0), Vector2(0, 0.09), Vector2(0.06, 0.1), Vector2(0.14, 0.075), Vector2(0.2, 0.02)]
			for side: float in [-1.0, 1.0]:
				kit.turned(Vector3(0, side * 0.2, 0), -Y * side, glass, "copper_plate", 18)
				kit.hoop(Vector3(0, side * 0.19, 0), Y, 0.108, 0.03, 0.02, "brass", 18)


## A post with a fork on top. The belt wheels in the fork are drawn with their belts.
static func _pulley(kit: Shapes) -> void:
	kit.bar(Vector3(-0.25, -0.27, 0), Vector3(0.25, -0.27, 0), 0.3, 0.06, Y, "oak_beam", 0.006, "oak_end")
	kit.bar(Vector3(0, -0.25, 0), Vector3(0, -0.12, 0), 0.13, 0.13, X, "oak_beam", 0.006, "oak_end")
	for x: float in [-0.19, 0.19]:
		kit.bar(Vector3(x * 0.3, -0.16, 0), Vector3(x, -0.12, 0), 0.05, 0.03, Y, "iron_bar", 0.0)
		kit.bar(Vector3(x, -0.13, 0), Vector3(x, 0.04, 0), 0.05, 0.03, X, "iron_bar", 0.0)
		kit.rivet(Vector3(x * 1.06, 0, 0), X * signf(x), "brass", 0.025)
	kit.pipe(Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0), 0.022, "iron_bar")


static func _clutch_frame(kit: Shapes) -> void:
	kit.bar(Vector3(-0.25, -0.27, 0), Vector3(0.25, -0.27, 0), 0.5, 0.06, Y, "oak_beam", 0.006, "oak_end")
	for x: float in [-0.2, 0.2]:
		kit.bar(Vector3(x, -0.24, 0), Vector3(x, 0.05, 0), 0.12, 0.05, X, "oak_beam", 0.005, "oak_end")
		kit.turned(Vector3(x - 0.03, 0, 0), X, [Vector2(0, 0.022), Vector2(0, 0.055), Vector2(0.06, 0.055), Vector2(0.06, 0.022)], "brass", 16)
	kit.pipe(Vector3(-0.25, 0, 0), Vector3(0.25, 0, 0), 0.02, "iron_bar")
	kit.turned(Vector3(-0.12, 0, 0), X, [Vector2(0, 0.02), Vector2(0, 0.17), Vector2(0.05, 0.17), Vector2(0.06, 0.1)], "copper_plate", 24)


## The plate and lever of a clutch, let in. Slide it along x to let it out.
static func _clutch_lever(kit: Shapes) -> void:
	kit.turned(Vector3(-0.055, 0, 0), X, [Vector2(0, 0.1), Vector2(0.01, 0.17), Vector2(0.06, 0.17), Vector2(0.06, 0.05), Vector2(0.1, 0.05), Vector2(0.1, 0.02)], "iron_plate", 24)
	kit.bar(Vector3(0.03, 0.02, 0.05), Vector3(0.03, 0.3, 0.16), 0.035, 0.025, X, "oak_board", 0.002, "oak_end")
	kit.turned(Vector3(0.03, 0.3, 0.16), Y, [Vector2(-0.02, 0.0), Vector2(0, 0.03), Vector2(0.03, 0.03), Vector2(0.05, 0.0)], "brass", 12)


## A grooved wheel between two iron cheeks, hung by a ring.
static func _sheave(kit: Shapes) -> void:
	for z: float in [-0.06, 0.06]:
		kit.bar(Vector3(0, -0.16, z), Vector3(0, 0.15, z), 0.09, 0.016, Z, "iron_bar", 0.0)
		kit.rivet(Vector3(0, 0, z * 1.15), Z * signf(z), "brass", 0.028)
	kit.bar(Vector3(0, 0.145, -0.07), Vector3(0, 0.145, 0.07), 0.09, 0.02, Y, "iron_bar", 0.0)
	kit.hoop(Vector3(0, 0.175, 0), Z, 0.03, 0.02, 0.012, "iron_bar", 12)
	kit.turned(Vector3(0, 0, -0.045), Z, [Vector2(0, 0), Vector2(0, 0.145), Vector2(0.015, 0.145), Vector2(0.045, 0.115), Vector2(0.075, 0.145), Vector2(0.09, 0.145), Vector2(0.09, 0)], "oak_board", 24)


static func _winch_frame(kit: Worn) -> void:
	for z: float in [-0.25, 0.25]:
		var out := Z * signf(z)
		kit.bar(Vector3(-0.3, -0.255, z), Vector3(0.3, -0.255, z), 0.085, 0.085, Y, "oak_beam", 0.006, "oak_end")
		for side: float in [-1.0, 1.0]:
			kit.bar(Vector3(side * 0.225, -0.225, z), Vector3(side * 0.03, 0.27, z), 0.07, 0.075, X, "oak_beam", 0.005, "oak_end")
			kit.strap(Vector3(side * 0.225, -0.27, z + signf(z) * 0.045), Vector3(side * 0.17, -0.11, z + signf(z) * 0.045), 0.05, out, 2, "iron_bar", 0.008)
			kit.band(Vector3(side * 0.27, -0.255, z), X, Y, 0.085, 0.085, 0.034)
		# The bearing, bolted over the crossed legs.
		kit.bar(Vector3(-0.1, 0.02, z), Vector3(0.1, 0.02, z), 0.085, 0.07, Y, "oak_beam", 0.004, "oak_end")
		kit.grease = 0.8
		kit.turned(Vector3(0, 0.02, z - 0.05), Z, [Vector2(0, 0), Vector2(0, 0.05), Vector2(0.008, 0.058), Vector2(0.092, 0.058), Vector2(0.1, 0.05), Vector2(0.1, 0)], "brass", 16)
		kit.grease = 0.0
		for x: float in [-0.078, 0.078]:
			kit.nut(Vector3(x, 0.02, z + signf(z) * 0.036), out, 0.011)
		kit.strap(Vector3(-0.065, 0.235, z + signf(z) * 0.045), Vector3(0.065, 0.235, z + signf(z) * 0.045), 0.05, out, 2, "iron_bar", 0.008)
	for x: float in [-0.235, 0.235]:
		kit.bar(Vector3(x, -0.25, -0.29), Vector3(x, -0.25, 0.29), 0.075, 0.07, Y, "oak_beam", 0.005, "oak_end")
	kit.bar(Vector3(0, 0.265, -0.31), Vector3(0, 0.265, 0.31), 0.07, 0.06, Y, "oak_beam", 0.005, "oak_end")
	# The pawl that stops the load running back.
	kit.bar(Vector3(0.15, -0.2, 0.2), Vector3(0.14, -0.06, 0.2), 0.03, 0.018, Z, "iron_bar", 0.001)
	kit.nut(Vector3(0.15, -0.19, 0.21), Z, 0.01)


## Everything on a winch that turns about z, through (0, 0.02, 0), with a crank on each end.
static func _winch_drum(kit: Worn, rope: String) -> void:
	kit.pipe(Vector3(0, 0.02, -0.33), Vector3(0, 0.02, 0.33), 0.026, "iron_bar")
	for side: float in [-1.0, 1.0]:
		var end := Vector3(0, 0.02 + side * 0.19, side * 0.325)
		kit.forged([Vector3(0, 0.02 - side * 0.035, side * 0.325), Vector3(0, 0.02 + side * 0.05, side * 0.325), end + Y * side * 0.022], [Vector2(0.03, 0.013), Vector2(0.022, 0.011), Vector2(0.018, 0.01)], Z, "iron_bar")
		kit.nut(Vector3(0, 0.02, side * 0.337), Z * side, 0.014)
		kit.turned(end, Z * side, [Vector2(0.008, 0.012), Vector2(0.014, 0.018), Vector2(0.06, 0.023), Vector2(0.11, 0.018), Vector2(0.122, 0.0)], "oak_board", 10)
	kit.turned(Vector3(0, 0.02, -0.15), Z, [Vector2(0, 0.06), Vector2(0, 0.13), Vector2(0.3, 0.13), Vector2(0.3, 0.06)], "oak_beam", 14)
	kit.coil(Vector3(0, 0.02, -0.135), Vector3(0, 0.02, 0.135), 0.144, 0.0145, rope, 18)
	for z: float in [-0.17, 0.15]:
		kit.turned(Vector3(0, 0.02, z), Z, [Vector2(0, 0), Vector2(0, 0.195), Vector2(0.025, 0.195), Vector2(0.025, 0)], "oak_board", 24, 0.002)
		kit.hoop(Vector3(0, 0.02, z + 0.0125), Z, 0.204, 0.03, 0.01, "iron_bar", 24)
		for i in 4:
			var out := Basis(Z, (i + 0.5) * TAU / 4) * X
			kit.strap(Vector3(0, 0.02, z + (-0.004 if z < 0.0 else 0.029)) + out * 0.045, Vector3(0, 0.02, z + (-0.004 if z < 0.0 else 0.029)) + out * 0.185, 0.03, Z * signf(z), 3, "iron_bar", 0.008)
	kit.grease = 0.4
	kit.cog(Vector3(0, 0.02, 0.204), Z, 0.165, 0.026, 18, "iron_bar")
	kit.grease = 0.0


static func _gear(kit: Shapes, at: Vector3, axis: Vector3, radius: float, thick: float, teeth: int) -> void:
	kit.hoop(at, axis, radius, thick, radius * 0.25, "iron_bar", teeth * 2)
	var a := axis.cross(X if absf(axis.x) < 0.9 else Y).normalized()
	var b := axis.cross(a)
	for i in teeth:
		var out := a * cos(i * TAU / teeth) + b * sin(i * TAU / teeth)
		kit.bar(at + out * (radius - 0.006), at + out * (radius + radius * 0.14), thick, radius * 0.17, axis, "iron_bar", 0.0)
	for i in 4:
		var out := a * cos(i * TAU / 4) + b * sin(i * TAU / 4)
		kit.bar(at, at + out * radius * 0.8, thick * 0.8, radius * 0.16, axis, "iron_bar", 0.0)


## A waterwheel that turns about z: two rims of curved boards on clasped spokes, with a bucket board
## over each joint and an oak axle shod with iron.
static func _wheel(kit: Worn) -> void:
	var spokes := 8
	kit.grease = 0.7
	kit.turned(-Z * 0.25, Z, [Vector2(0, 0), Vector2(0, 0.036), Vector2(0.01, 0.042), Vector2(0.49, 0.042), Vector2(0.5, 0.036), Vector2(0.5, 0)], "iron_bar", 14)
	kit.grease = 0.0
	kit.turned(-Z * 0.225, Z, [Vector2(0, 0.04), Vector2(0, 0.1), Vector2(0.012, 0.112), Vector2(0.438, 0.112), Vector2(0.45, 0.1), Vector2(0.45, 0.04)], "oak_beam", 8, 0.003)
	for z: float in [-0.205, -0.07, 0.07, 0.205]:
		kit.hoop(Vector3(0, 0, z), Z, 0.119, 0.03, 0.012, "iron_bar", 16)
	for z: float in [-0.155, 0.155]:
		var to := Z * z
		var face := Z * signf(z)
		for i in spokes:
			var angle := i * TAU / spokes
			var out := Vector3(cos(angle), sin(angle), 0)
			kit.bar(out * 0.09 + to, out * 0.655 + to, 0.072, 0.046, Z, "oak_beam", 0.005, "oak_end", 0.85)
			kit.nut(out * 0.155 + to + face * 0.023, face, 0.013)
			# The rim's boards, each a slice of a ring, and the plates that join them.
			kit.turned(to - Z * 0.025, Z, [Vector2(0, 0.575), Vector2(0, 0.67), Vector2(0.05, 0.67), Vector2(0.05, 0.575), Vector2(0, 0.575)], "oak_board", 4, 0.0, TAU / spokes - 0.012, angle + 0.006)
			var across := face.cross(out)
			kit.strap(out * 0.622 + to + face * 0.03 - across * 0.085, out * 0.622 + to + face * 0.03 + across * 0.085, 0.05, face, 4, "iron_bar", 0.009)
		# Ties between the spokes.
		for i in spokes:
			var a := (i + 0.0) * TAU / spokes
			var b := (i + 1.0) * TAU / spokes
			kit.bar(Vector3(cos(a), sin(a), 0) * 0.36 + to - face * 0.03, Vector3(cos(b), sin(b), 0) * 0.36 + to - face * 0.03, 0.045, 0.02, Z, "oak_board", 0.003)
	# The sole that closes the buckets, and the boards that the water pushes.
	for i in 16:
		var angle := (i + 0.5) * TAU / 16
		var out := Vector3(cos(angle), sin(angle), 0)
		var on := Z.cross(out)
		kit.bar(out * 0.588 - Z * 0.128, out * 0.588 + Z * 0.128, 0.225, 0.018, out, "oak_board", 0.003)
		kit.bar(out * 0.655 - Z * 0.235, out * 0.655 + Z * 0.235, 0.15, 0.024, (on + out * 0.18).normalized(), "oak_board", 0.005, "oak_end")
		for side: float in [-0.155, 0.155]:
			kit.nut(out * 0.69 + Z * side + on * 0.014, on, 0.01)


static func _miner(kit: Shapes) -> void:
	for z: float in [-0.34, 0.34]:
		kit.bar(Vector3(-0.5, -0.44, z), Vector3(0.5, -0.44, z), 0.13, 0.12, Y, "oak_beam", 0.01, "oak_end")
		kit.bar(Vector3(-0.32, -0.4, z), Vector3(-0.32, 0.3, z), 0.1, 0.1, X, "oak_beam", 0.008, "oak_end")
		kit.bar(Vector3(0.3, -0.4, z), Vector3(0.3, 0.3, z), 0.1, 0.1, X, "oak_beam", 0.008, "oak_end")
		kit.bar(Vector3(-0.42, 0.32, z), Vector3(0.42, 0.32, z), 0.1, 0.1, Y, "oak_beam", 0.008, "oak_end")
		for x: float in [-0.32, 0.3]:
			kit.bar(Vector3(x, 0.2, z + signf(z) * 0.055), Vector3(x, 0.37, z + signf(z) * 0.055), 0.07, 0.01, Z, "iron_bar", 0.0)
			kit.rivet(Vector3(x, 0.24, z + signf(z) * 0.06), Z * signf(z))
			kit.rivet(Vector3(x, 0.33, z + signf(z) * 0.06), Z * signf(z))
	for x: float in [-0.3, 0.28]:
		kit.bar(Vector3(x, -0.36, -0.42), Vector3(x, -0.36, 0.42), 0.12, 0.07, Y, "oak_beam", 0.008, "oak_end")
	# A copper boiler lying between the posts, with a stack.
	kit.turned(Vector3(-0.42, 0.02, 0), X, [Vector2(0, 0), Vector2(0.02, 0.14), Vector2(0.07, 0.22), Vector2(0.13, 0.25), Vector2(0.62, 0.25), Vector2(0.67, 0.22), Vector2(0.7, 0.14)], "copper_plate", 32)
	for x: float in [-0.24, 0.0, 0.18]:
		kit.hoop(Vector3(x, 0.02, 0), X, 0.262, 0.05, 0.014, "iron_bar", 32)
		for i in 12:
			var out := Vector3(0, cos(i * TAU / 12), sin(i * TAU / 12))
			kit.rivet(Vector3(x, 0.02, 0) + out * 0.26, out, "iron_bar", 0.011)
	kit.turned(Vector3(-0.12, 0.24, 0), Y, [Vector2(0, 0.07), Vector2(0.2, 0.055), Vector2(0.2, 0.08), Vector2(0.25, 0.085), Vector2(0.25, 0.05), Vector2(0.1, 0.04)], "iron_plate", 18)
	kit.turned(Vector3(-0.44, 0.06, 0), -X, [Vector2(0, 0.06), Vector2(0.02, 0.06), Vector2(0.025, 0.045), Vector2(0.02, 0)], "brass", 20)
	# The drill, biting down in front.
	var bit: Array[Vector2] = [Vector2(0, 0.06), Vector2(0.04, 0.15)]
	for i in 6:
		var wide := 0.15 * (1.0 - i / 6.5)
		bit.append_array([Vector2(0.06 + i * 0.05, wide), Vector2(0.085 + i * 0.05, wide * 0.72)])
	bit.append(Vector2(0.4, 0))
	var down := Vector3(0.45, -1, 0).normalized()
	kit.turned(Vector3(0.26, -0.06, 0), down, bit, "iron_ingot", 20)
	kit.hoop(Vector3(0.27, -0.06, 0), down, 0.17, 0.07, 0.05, "iron_plate")


## Two toothed rollers in an oak frame, under a hopper. They turn towards each other about x.
static func _crusher(kit: Worn) -> void:
	_crusher_frame(kit)
	for z: float in [-CRUSHER_ROLLER.z, CRUSHER_ROLLER.z]:
		_crusher_roller(kit, Vector3(0, CRUSHER_ROLLER.y, z), z < 0.0)


const CRUSHER_ROLLER := Vector3(0, 0.03, 0.122)  # Where the front one turns. The other is as far back.


static func _crusher_frame(kit: Worn) -> void:
	# Skids with their ends strapped, tied together by sills.
	for z: float in [-0.33, 0.33]:
		kit.bar(Vector3(-0.49, -0.435, z), Vector3(0.49, -0.435, z), 0.13, 0.125, Y, "oak_beam", 0.008, "oak_end")
		for x: float in [-0.44, 0.44]:
			kit.band(Vector3(x, -0.435, z), X, Y, 0.13, 0.125, 0.05)
	for x: float in [-0.35, 0.35]:
		kit.bar(Vector3(x, -0.325, -0.43), Vector3(x, -0.325, 0.43), 0.11, 0.1, Y, "oak_beam", 0.007, "oak_end")
		for z: float in [-0.33, 0.33]:
			kit.nut(Vector3(x, -0.275, z), Y)
			# The post, its foot iron and the cap beam on top.
			var lean := signf(z) * 0.03
			kit.bar(Vector3(x, -0.28, z - lean), Vector3(x, 0.25, z - lean * 2.6), 0.1, 0.095, X, "oak_beam", 0.007, "oak_end")
			kit.strap(Vector3(x + signf(x) * 0.053, -0.33, z - lean), Vector3(x + signf(x) * 0.053, -0.17, z - lean * 1.3), 0.062, X * signf(x))
			kit.strap(Vector3(x + signf(x) * 0.053, 0.15, z - lean * 2.3), Vector3(x + signf(x) * 0.053, 0.3, z - lean * 2.6), 0.062, X * signf(x))
		kit.bar(Vector3(x, 0.275, -0.37), Vector3(x, 0.275, 0.37), 0.105, 0.09, Y, "oak_beam", 0.007, "oak_end")
		# An iron cheek that holds both rollers, with a brass bearing for each.
		kit.bar(Vector3(x * 0.82, 0.03, -0.27), Vector3(x * 0.82, 0.03, 0.27), 0.27, 0.03, X, "iron_plate", 0.002)
		kit.bar(Vector3(x, -0.045, -0.3), Vector3(x, -0.045, 0.3), 0.07, 0.05, Y, "oak_beam", 0.005, "oak_end")
		for z: float in [-CRUSHER_ROLLER.z, CRUSHER_ROLLER.z]:
			kit.grease = 0.75
			kit.bar(Vector3(x - 0.035, 0.03, z), Vector3(x + 0.035, 0.03, z), 0.1, 0.095, Y, "brass", 0.001)
			kit.grease = 0.0
			for side: float in [-0.038, 0.038]:
				kit.nut(Vector3(x, 0.077, z + side), Y, 0.009)
	for z: float in [-0.3, 0.3]:
		kit.bar(Vector3(-0.46, 0.275, z * 0.87), Vector3(0.46, 0.275, z * 0.87), 0.075, 0.075, Y, "oak_beam", 0.006, "oak_end")
	# Braces on the back.
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 0.31, -0.27, -0.3), Vector3(side * 0.03, 0.22, -0.28), 0.065, 0.05, Z, "oak_beam", 0.005, "oak_end")
	# The apron that the crushed ore slides down, with boards at its sides.
	for i in 3:
		kit.bar(Vector3(-0.19 + i * 0.19, -0.16, -0.22), Vector3(-0.19 + i * 0.19, -0.365, 0.44), 0.184, 0.028, Vector3(0, 1, 0.3), "oak_board", 0.004, "oak_end")
	kit.strap(Vector3(-0.28, -0.343, 0.425), Vector3(0.28, -0.343, 0.425), 0.04, Vector3(0, 1, 0.3), 4)
	for x: float in [-0.285, 0.285]:
		kit.bar(Vector3(x, -0.1, -0.2), Vector3(x, -0.31, 0.45), 0.13, 0.03, X, "oak_board", 0.004, "oak_end")
	for i in 30:
		var f := kit._luck.randf()
		var big := kit._luck.randf_range(0.014, 0.034)
		var at := Vector3(kit._luck.randf_range(-0.24, 0.24), lerpf(-0.14, -0.335, f) + big * 0.5, lerpf(-0.2, 0.42, f))
		kit.stone(at, Vector3(big, big * 0.7, big * 0.85), "loose_rock" if i % 4 else "iron_ore", 0.35, 0.22, Basis.from_euler(Vector3(f * 9, f * 31, f * 17)), 2)
	# The hopper: boards that spread upwards, bound with iron.
	for side in 4:
		var turn := Basis(Y, side * PI / 2)
		var low := Vector2(0.235, 0.19) if side % 2 == 0 else Vector2(0.19, 0.235)
		for i in 4:
			var a := (i - 1.5) / 2.0
			var drop := kit._luck.randf_range(-0.05, -0.035)
			kit.bar(turn * Vector3(a * low.x, 0.19, low.y), turn * Vector3(a * 0.43, 0.515 + drop, 0.415), low.x * 0.5 - 0.002, 0.03, turn * Vector3(0, -0.57, 0.82), "oak_board", 0.004, "oak_end", 0.43 / low.x)
		for high: float in [0.28, 0.45]:
			var f := (high - 0.19) / 0.325
			var out := lerpf(low.y, 0.415, f) + 0.021
			var half := lerpf(low.x, 0.43, f) + 0.012
			kit.strap(turn * Vector3(-half, high, out), turn * Vector3(half, high, out), 0.042, turn * Vector3(0, -0.57, 0.82), 4)
		kit.bar(turn * Vector3(-0.45, 0.5, 0.425), turn * Vector3(0.45, 0.5, 0.425), 0.06, 0.045, Y, "oak_beam", 0.006, "oak_end")
		# Corner irons hide where the boards meet.
		var foot := turn * Vector3(low.x + 0.004, 0.2, low.y + 0.004)
		var top := turn * Vector3(0.425, 0.5, 0.425)
		kit.bar(foot, top, 0.05, 0.03, turn * Vector3(1, -0.6, 1), "iron_bar", 0.002)


## One roller about x, with its cog. The back one carries the crank for turning it by hand.
static func _crusher_roller(kit: Worn, at: Vector3, crank: bool) -> void:
	kit.pipe(at - X * 0.45, at + X * 0.475, 0.026, "iron_bar", 12)
	kit.turned(at - X * 0.262, X, [Vector2(0, 0.03), Vector2(0, 0.088), Vector2(0.008, 0.096), Vector2(0.516, 0.096), Vector2(0.524, 0.088), Vector2(0.524, 0.03)], "iron_plate", 20, 0.0015)
	for j in 6:
		for i in 8:
			var out := Basis(X, (i + (j % 2) * 0.5) * TAU / 8) * Y
			var from := at + X * (-0.215 + j * 0.086) + out * 0.09
			kit.bar(from, from + out * 0.034, 0.04, 0.034, X, "iron_ingot", 0.0, "", 0.35)
	kit.grease = 0.5
	kit.cog(at + X * 0.445, X, 0.136, 0.042, 14, "iron_bar", 0.0 if crank else PI / 14)
	kit.grease = 0.0
	if crank:
		kit.bar(at - X * 0.44, at - X * 0.44 + Y * 0.17, 0.042, 0.022, X, "iron_bar", 0.0015)
		kit.pipe(at - X * 0.43 + Y * 0.155, at - X * 0.55 + Y * 0.155, 0.019, "oak_board", 10)
		kit.nut(at - X * 0.45, -X, 0.014)


## A bottle of fieldstones round a brick-arched fire, bound with iron.
static func _smelter(kit: Worn) -> void:
	kit.soot = 0.5
	kit.turned(Vector3(0, -0.5, 0), Y, [Vector2(0, 0.4), Vector2(0.3, 0.385), Vector2(0.5, 0.32), Vector2(0.68, 0.2), Vector2(0.8, 0.145), Vector2(0.97, 0.14), Vector2(0.97, 0.1), Vector2(0.7, 0.09)], "loose_rock", 20, 0.004)
	var courses: Array[Vector3] = [Vector3(-0.44, 0.4, 0.062), Vector3(-0.325, 0.395, 0.058), Vector3(-0.215, 0.38, 0.057), Vector3(-0.105, 0.35, 0.056), Vector3(0.0, 0.31, 0.055),
			Vector3(0.1, 0.25, 0.053), Vector3(0.195, 0.19, 0.05), Vector3(0.285, 0.155, 0.046), Vector3(0.42, 0.142, 0.05)]
	for c in courses.size():
		var course := courses[c]
		var stones := maxi(9, roundi(course.y * TAU / 0.165))
		for i in stones:
			var angle := (i + 0.5 * (c % 2) + kit._luck.randf_range(-0.12, 0.12)) * TAU / stones
			var out := Vector3(sin(angle), 0, cos(angle))
			if course.x < -0.02 and absf(wrapf(angle, -PI, PI)) * course.y < (0.2 if course.x < -0.15 else 0.13):
				continue  # The mouth.
			kit.soot = (0.75 if c > 6 else 0.1) + (0.55 if absf(wrapf(angle, -PI, PI)) < 0.4 and course.x > -0.15 and c < 7 else 0.0)
			var lean := Basis(Y, angle) * Basis(X, 0.0 if c < 3 else -0.35)
			kit.stone(out * (course.y + 0.012) + Y * course.x, Vector3(course.y * PI / stones * kit._luck.randf_range(0.96, 1.1), course.z * kit._luck.randf_range(0.95, 1.1), 0.07), "loose_rock", 0.45, 0.13, lean, 3)
	kit.soot = 0.35
	# Iron bands, each with its bolted joint.
	for ring: Vector2 in [Vector2(-0.05, 0.415), Vector2(0.355, 0.188)]:
		kit.hoop(Vector3(0, ring.x, 0), Y, ring.y, 0.048, 0.022, "iron_bar", 28)
		for i in 8:
			var out := Vector3(sin(i * TAU / 8 + 0.3), 0, cos(i * TAU / 8 + 0.3))
			kit.rivet(out * ring.y + Y * ring.x, out, "iron_bar", 0.014)
	# The mouth: brick sides and arch, an iron sill, a grate, and the fire behind it.
	kit.soot = 0.3
	for side: float in [-1.0, 1.0]:
		for i in 3:
			kit.bar(Vector3(side * 0.165, -0.47 + i * 0.07, 0.31), Vector3(side * 0.165, -0.47 + i * 0.07, 0.47), 0.085, 0.064, Y, "furnace_brick", 0.005)
	for i in 9:
		var angle := PI * i / 8.0
		var out := Vector3(cos(angle), sin(angle), 0)
		kit.soot = 0.25 + 0.5 * sin(angle)
		kit.bar(Vector3(0, -0.265, 0.31) + out * 0.165, Vector3(0, -0.265, 0.475) + out * 0.165, 0.085, 0.058, out.cross(Z), "furnace_brick", 0.004)
	kit.soot = 0.9
	kit.turned(Vector3(0, -0.27, 0.335), Z, [Vector2(0, 0), Vector2(0, 0.14)], "loose_rock", 14)
	kit.soot = 0.5
	kit.bar(Vector3(-0.22, -0.485, 0.43), Vector3(0.22, -0.485, 0.43), 0.13, 0.03, Y, "iron_plate", 0.003)
	for i in 5:
		kit.pipe(Vector3(-0.1 + i * 0.05, -0.47, 0.44), Vector3(-0.1 + i * 0.05, -0.36, 0.44), 0.008, "iron_bar", 6)
	kit.pipe(Vector3(-0.13, -0.36, 0.44), Vector3(0.13, -0.36, 0.44), 0.009, "iron_bar", 6)
	for i in 18:
		kit.stone(Vector3(kit._luck.randf_range(-0.1, 0.1), -0.45 + (i % 4) * 0.045, 0.39 + kit._luck.randf_range(-0.02, 0.025)), Vector3(0.045, 0.036, 0.036), "embers" if i % 4 else "charcoal", 0.35, 0.2, Basis(Y, i * 1.3), 2)
	kit.soot = 0.0
	# A tongs and a rake lean on it.
	kit.pipe(Vector3(0.36, -0.49, 0.38), Vector3(0.27, 0.1, 0.27), 0.011, "iron_bar", 7)
	kit.hoop(Vector3(0.268, 0.115, 0.268), Vector3(1, 0, 1), 0.026, 0.012, 0.01, "iron_bar", 10)
	kit.pipe(Vector3(0.325, -0.49, 0.41), Vector3(0.255, 0.1, 0.285), 0.011, "iron_bar", 7)


## A strongbox of oak, strapped with iron, with a brass lock. It is where the ingots go.
static func _chest(kit: Worn, size: Vector3) -> void:
	var half := size / 2
	var lid := half.y - 0.3
	var deep := half.z - 0.05
	for side in 4:
		var turn := Basis(Y, side * PI / 2)
		for i in 3:
			var high := (lid + half.y - 0.05) / 3
			kit.bar(turn * Vector3(-half.x + 0.05, -half.y + 0.05 + high * (i + 0.5), half.z - 0.075), turn * Vector3(half.x - 0.05, -half.y + 0.05 + high * (i + 0.5), half.z - 0.075), high - 0.005, 0.05, turn * Z, "oak_board", 0.005)
		# Skirting, and an iron shoe and edge on each corner.
		kit.bar(turn * Vector3(-half.x + 0.03, -half.y + 0.045, half.z - 0.05), turn * Vector3(half.x - 0.03, -half.y + 0.045, half.z - 0.05), 0.09, 0.07, turn * Z, "oak_beam", 0.005)
		for way: Vector3 in [turn * X, turn * Z]:
			var corner := turn * Vector3(half.x - 0.042, 0, half.z - 0.042)
			var flat := (turn * (X + Z) - way) * 0.032
			kit.bar(corner - flat + way * 0.012 - Y * half.y, corner - flat + way * 0.012 + Y * (lid - 0.005), 0.085, 0.014, way, "iron_bar", 0.002)
			for i in 4:
				kit.rivet(corner - flat * 1.35 + way * 0.018 + Y * lerpf(-half.y + 0.05, lid - 0.05, i / 3.0), way, "iron_bar", 0.012)
	kit.bar(Vector3(-half.x + 0.06, -half.y + 0.09, 0), Vector3(half.x - 0.06, -half.y + 0.09, 0), size.z - 0.12, 0.03, Y, "oak_board", 0.003)
	# The rim under the lid.
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-half.x + 0.03, lid - 0.012, side * (half.z - 0.045)), Vector3(half.x - 0.03, lid - 0.012, side * (half.z - 0.045)), 0.04, 0.06, Z, "iron_bar", 0.002)
		kit.bar(Vector3(side * (half.x - 0.045), lid - 0.012, -half.z + 0.05), Vector3(side * (half.x - 0.045), lid - 0.012, half.z - 0.05), 0.04, 0.06, X, "iron_bar", 0.002)
	# A barrel-topped lid of staves, with straps that run down the front.
	var staves := 9
	var point := func(i: float, out: float) -> Vector3:
		var angle: float = PI * i / staves
		return Vector3(0, lid + 0.01 + sin(angle) * (0.245 + out), cos(angle) * (deep - 0.005 + out))
	for i in staves:
		var a: Vector3 = point.call(i, 0.0)
		var b: Vector3 = point.call(i + 1, 0.0)
		var middle := (a + b) / 2
		var out := (b - a).cross(X).normalized()
		if out.dot(middle - Vector3(0, lid - 0.1, 0)) < 0.0:
			out = -out
		kit.bar(middle - X * (half.x - 0.035), middle + X * (half.x - 0.035), a.distance_to(b) + 0.003, 0.036, out, "oak_board", 0.004, "oak_end")
		for x: float in [-half.x + 0.06, -0.19, 0.19, half.x - 0.06]:
			kit.bar(point.call(i, 0.022) + X * x - (b - a) * 0.02, point.call(i + 1, 0.022) + X * x + (b - a) * 0.02, 0.062, 0.01, out, "iron_bar", 0.0)
			kit.rivet(middle + X * x + out * 0.026, out, "iron_bar", 0.013)
	for x: float in [-half.x + 0.05, half.x - 0.05]:
		for i in 3:
			var high := 0.05 + i * 0.075
			var reach := sqrt(maxf(0.0, 1.0 - pow(high / 0.25, 2.0))) * (deep - 0.02)
			kit.bar(Vector3(x, lid + high - 0.01, -reach), Vector3(x, lid + high - 0.01, reach), 0.078, 0.03, X, "oak_board", 0.003)
	for x: float in [-0.19, 0.19]:
		kit.strap(Vector3(x, -half.y + 0.06, half.z - 0.044), Vector3(x, lid - 0.02, half.z - 0.044), 0.062, Z, 4)
	# The hasp, the lock plate and the padlock that hangs from it.
	kit.bar(Vector3(0, lid - 0.14, half.z - 0.045), Vector3(0, lid + 0.0, half.z - 0.045), 0.15, 0.016, Z, "brass", 0.002)
	for x: float in [-0.058, 0.058]:
		for y: float in [-0.125, -0.015]:
			kit.rivet(Vector3(x, lid + y, half.z - 0.038), Z, "iron_bar", 0.01)
	kit.strap(Vector3(0, lid + 0.07, half.z - 0.026), Vector3(0, lid - 0.07, half.z - 0.026), 0.05, Z, 1)
	kit.turned(Vector3(0, lid - 0.075, half.z - 0.022), X, [Vector2(-0.007, 0.018), Vector2(-0.007, 0.03), Vector2(0.007, 0.03), Vector2(0.007, 0.018), Vector2(-0.007, 0.018)], "iron_bar", 12)
	kit.bar(Vector3(0, lid - 0.19, half.z - 0.016), Vector3(0, lid - 0.1, half.z - 0.016), 0.085, 0.034, Z, "brass", 0.002)
	kit.turned(Vector3(0, lid - 0.14, half.z + 0.0), Z, [Vector2(0, 0.012), Vector2(0.004, 0.01), Vector2(0.001, 0)], "iron_bar", 8)
	# Ring handles.
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * (half.x - 0.045), lid - 0.17, -0.05), Vector3(side * (half.x - 0.045), lid - 0.17, 0.05), 0.05, 0.014, X, "iron_bar", 0.001)
		kit.hoop(Vector3(side * (half.x - 0.018), lid - 0.235, 0), X, 0.07, 0.014, 0.014, "iron_bar", 16)


static func _bin(kit: Shapes) -> void:
	var staves := 16
	for i in staves:
		var angle := i * TAU / staves
		var out := Vector3(cos(angle), 0, sin(angle))
		kit.bar(out * 0.29 - Y * 0.39, out * 0.365 + Y * kit._luck.randf_range(0.36, 0.39), 0.15, 0.035, out, "oak_board", 0.004, "oak_end")
	kit.turned(Vector3(0, -0.34, 0), Y, [Vector2(0, 0.29), Vector2(0.03, 0.29), Vector2(0.03, 0)], "oak_board", 24)
	for band: Vector2 in [Vector2(-0.27, 0.328), Vector2(0.02, 0.359), Vector2(0.28, 0.386)]:
		kit.hoop(Vector3(0, band.x, 0), Y, band.y, 0.055, 0.02, "iron_bar", 32)
	for side: float in [-1.0, 1.0]:
		kit.rivet(Vector3(side * 0.385, 0.28, 0), X * side, "iron_bar", 0.02)
	# Ore heaped inside.
	for i in 14:
		var angle := i * 2.4
		var far := 0.27 * sqrt(i / 14.0)
		kit.stone(Vector3(cos(angle) * far, 0.2 - far * 0.15, sin(angle) * far), Vector3(0.085, 0.07, 0.08), "iron_ore", 0.35, 0.16, Basis(Vector3(1, i, 2).normalized(), angle), 3)


## Handheld / wall-mounted flickering torch (fits 0.3 x 0.7 x 0.3).
static func _torch(kit: Shapes) -> void:
	kit.bar(Vector3(0, -0.32, 0), Vector3(0, 0.16, 0), 0.055, 0.055, Z, "oak_beam", 0.006, "oak_end")
	kit.hoop(Vector3(0, -0.10, 0), Y, 0.048, 0.036, 0.014, "iron_bar", 12)
	kit.hoop(Vector3(0, 0.15, 0), Y, 0.056, 0.03, 0.012, "iron_bar", 12)
	kit.hoop(Vector3(0, 0.24, 0), Y, 0.084, 0.024, 0.012, "iron_bar", 12)
	for i in 4:
		var ang: float = i * TAU / 4.0
		var bot := Vector3(cos(ang) * 0.048, 0.14, sin(ang) * 0.048)
		var top := Vector3(cos(ang) * 0.086, 0.26, sin(ang) * 0.086)
		kit.pipe(bot, top, 0.010, "iron_bar", 6)
	kit.turned(Vector3(0, 0.15, 0), Y, [Vector2(0, 0.042), Vector2(0.06, 0.074), Vector2(0.11, 0.066), Vector2(0.15, 0.024), Vector2(0.16, 0.0)], "embers", 12, 0.006)


## Sturdy timber lantern post (fits 0.5 x 1.4 x 0.5).
static func _post_lantern(kit: Shapes) -> void:
	kit.stone(Vector3(-0.11, -0.62, 0), Vector3(0.11, 0.06, 0.11), "loose_rock", 0.78, 0.06)
	kit.bar(Vector3(-0.11, -0.58, 0), Vector3(-0.11, 0.65, 0), 0.10, 0.10, Z, "oak_beam", 0.008, "oak_end")
	kit.bar(Vector3(-0.15, 0.60, 0), Vector3(0.16, 0.60, 0), 0.07, 0.07, Y, "oak_beam", 0.005, "oak_end")
	kit.bar(Vector3(-0.08, 0.34, 0), Vector3(0.06, 0.58, 0), 0.045, 0.045, Z, "oak_beam", 0.004)
	kit.pipe(Vector3(0.11, 0.45, 0), Vector3(0.11, 0.58, 0), 0.012, "iron_bar", 8)
	kit.turned(Vector3(0.11, 0.42, 0), Y, [Vector2(0, 0.092), Vector2(0.05, 0.036), Vector2(0.06, 0.0)], "brass", 12)
	kit.turned(Vector3(0.11, 0.25, 0), Y, [Vector2(0, 0.055), Vector2(0.03, 0.082), Vector2(0.13, 0.082), Vector2(0.16, 0.04)], "embers", 12)
	kit.turned(Vector3(0.11, 0.23, 0), Y, [Vector2(0, 0.068), Vector2(0.025, 0.068)], "iron_plate", 12)


## Industrial copper-hooded hanging work-lamp (fits 0.4 x 0.7 x 0.4).
static func _work_lamp(kit: Shapes) -> void:
	kit.hoop(Vector3(0, 0.30, 0), Z, 0.035, 0.016, 0.01, "iron_bar", 10)
	kit.pipe(Vector3(0, 0.16, 0), Vector3(0, 0.29, 0), 0.016, "iron_bar", 8)
	kit.turned(Vector3(0, 0.06, 0), Y, [Vector2(0, 0.165), Vector2(0.05, 0.115), Vector2(0.10, 0.055), Vector2(0.11, 0.03)], "copper_plate", 18, 0.002)
	kit.hoop(Vector3(0, -0.20, 0), Y, 0.095, 0.02, 0.012, "brass", 14)
	for i in 4:
		var ang: float = i * TAU / 4.0
		var p_top := Vector3(cos(ang) * 0.115, 0.06, sin(ang) * 0.115)
		var p_bot := Vector3(cos(ang) * 0.095, -0.20, sin(ang) * 0.095)
		kit.pipe(p_top, p_bot, 0.008, "brass", 6)
	kit.turned(Vector3(0, -0.18, 0), Y, [Vector2(0, 0.045), Vector2(0.05, 0.085), Vector2(0.17, 0.085), Vector2(0.22, 0.04)], "embers", 14)


## Flared oak-and-iron feed hopper (fits 0.9 x 0.8 x 0.9).
static func _hopper(kit: Shapes) -> void:
	for sx: float in [-0.36, 0.36]:
		for sz_f: float in [-0.36, 0.36]:
			kit.bar(Vector3(sx, -0.37, sz_f), Vector3(sx, 0.35, sz_f), 0.08, 0.08, X, "oak_beam", 0.005, "oak_end")
	var profile: Array[Vector2] = [
		Vector2(0.0, 0.16), Vector2(0.14, 0.18), Vector2(0.58, 0.40),
		Vector2(0.62, 0.40), Vector2(0.62, 0.34), Vector2(0.16, 0.13), Vector2(0.0, 0.13),
	]
	kit.turned(Vector3(0, -0.26, 0), Y, profile, "oak_board", 4, 0.004)
	kit.hoop(Vector3(0, 0.33, 0), Y, 0.39, 0.05, 0.02, "iron_bar", 4)
	kit.hoop(Vector3(0, -0.22, 0), Y, 0.18, 0.045, 0.02, "iron_bar", 12)


## An open trough lined with battered iron, for loads that slide (fits len x 0.35 x 0.6).
static func _chute(kit: Worn, size: Vector3) -> void:
	var count := maxi(1, roundi(size.x))
	var each := size.x / count
	for i in count:
		kit.here = Transform3D(Basis(Y, PI / 2) * Basis.from_scale(Vector3(1, 1, each)), Vector3(-size.x / 2 + i * each, -0.05, 0))
		BeltModels.build(kit, "belt_trough")
	kit.here = Transform3D.IDENTITY


## A powered belt of oak slats (fits len x 0.35 x 0.7). view.gd draws its slats apart, so they travel.
static func _slat_belt(kit: Worn, size: Vector3, still := false) -> void:
	var run := belt_run(size.x)
	var turn := Basis(Y, PI / 2)
	var from := Vector3(-run / 2, BELT_TOP, 0)
	var count := maxi(1, roundi(run))
	for i in count:
		kit.here = Transform3D(turn * Basis.from_scale(Vector3(1, 1, run / count)), from + X * run * i / count)
		BeltModels.build(kit, "belt_frame")
		if not still:
			BeltModels.build(kit, "belt_slats")
	for end: float in [0.0, 1.0]:
		kit.here = Transform3D(turn * Basis(Y, PI * (1.0 - end)), from + X * run * end)
		BeltModels.build(kit, "belt_end")
		if not still:
			kit.here = Transform3D(turn, from + X * run * end - Y * BeltModels.DRUM)
			BeltModels.build(kit, "belt_drum")
	kit.here = Transform3D.IDENTITY


const BELT_TOP := 0.11  # The top of a placed slat belt, over its middle.


## From drum to drum.
static func belt_run(long: float) -> float:
	return maxf(long - 0.2, 0.5)


## Cage/bin tipper coupler cradle with brass trunnions and dump lip (fits 0.9 x 0.7 x 0.9).
static func _tipper(kit: Shapes) -> void:
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 0.36, -0.30, -0.34), Vector3(side * 0.36, -0.30, 0.34), 0.08, 0.08, Y, "oak_beam", 0.004, "oak_end")
		kit.bar(Vector3(side * 0.36, -0.28, 0.0), Vector3(side * 0.36, 0.24, 0.0), 0.10, 0.08, Z, "oak_beam", 0.004, "oak_end")
		kit.pipe(Vector3(side * 0.30, 0.16, 0.0), Vector3(side * 0.41, 0.16, 0.0), 0.036, "brass", 12)
	kit.bar(Vector3(-0.32, -0.06, -0.36), Vector3(0.32, -0.06, -0.36), 0.06, 0.26, Z, "iron_plate", 0.002)
	kit.bar(Vector3(-0.30, -0.14, -0.36), Vector3(-0.30, 0.04, 0.28), 0.05, 0.04, X, "iron_bar")
	kit.bar(Vector3(0.30, -0.14, -0.36), Vector3(0.30, 0.04, 0.28), 0.05, 0.04, X, "iron_bar")
	kit.bar(Vector3(-0.30, -0.12, -0.38), Vector3(0.30, -0.12, -0.38), 0.16, 0.03, Y, "copper_plate", 0.002)


# ------------------------------------------------------------ The map

## Fixed pieces of the map, by the first word of their tag. Returns null for land.
static func place(tag: String, size: Vector3) -> Mesh:
	var name := tag.get_slice(":", 0)
	var key := [name, size]
	if not _made.has(key):
		var kit := Worn.new(hash(name))
		match name:
			"ledge": _ledge(kit, size)
			"steps": _steps(kit, size)
			"ramp": _ramp(kit, size)
			"bench": _bench(kit, size)
			"web": _web(kit, size)
			_:
				push_error("No model for '%s'. Add one in res://art/models.gd." % name)
				kit.stone(Vector3.ZERO, size / 2, "missing")
		_made[key] = kit.build()
	return _made[key]


## Dry-stone walls with flagstones on top.
static func _ledge(kit: Shapes, size: Vector3) -> void:
	var half := size / 2
	var courses := roundi(size.y / 0.4)
	var tall := (size.y - 0.14) / courses
	for side in 4:
		var turn := Basis(Y, side * PI / 2)
		var reach := half.x if side % 2 == 0 else half.z
		var out := half.z if side % 2 == 0 else half.x
		for course in courses:
			var x := -reach
			while x < reach - 0.05:
				var wide := minf(kit._luck.randf_range(0.4, 0.85), reach - x)
				if reach - x - wide < 0.3:
					wide = reach - x
				kit.stone(turn * Vector3(x + wide / 2, -half.y + tall * (course + 0.5), out - 0.16), Vector3(wide / 2, tall / 2 + 0.008, 0.16), "loose_rock", 0.85, 0.07, turn)
				x += wide
	var across := roundi(size.z / 0.7)
	for j in across:
		var x := -half.x
		while x < half.x - 0.05:
			var wide := minf(kit._luck.randf_range(0.6, 1.2), half.x - x)
			if half.x - x - wide < 0.4:
				wide = half.x - x
			kit.stone(Vector3(x + wide / 2, half.y - 0.08, -half.z + (j + 0.5) * size.z / across), Vector3(wide / 2, 0.08, size.z / across / 2), "loose_rock", 0.92, 0.04)
			x += wide


## Stone treads laid up a slope. The box itself is tilted, so each tread tilts back.
static func _steps(kit: Shapes, size: Vector3) -> void:
	var level := Basis(X, -atan(0.5))
	var count := roundi(size.z / 0.36)
	for i in count:
		kit.stone(Vector3(0, 0.0, lerpf(-size.z / 2 + 0.2, size.z / 2 - 0.1, i / (count - 1.0))), Vector3(size.x / 2, 0.12, 0.24), "loose_rock", 0.92, 0.04, level, 5)


## A timber causeway on trestles.
static func _ramp(kit: Shapes, size: Vector3) -> void:
	var half := size / 2
	var slope := atan(12.0 / 18.0)
	var down := Basis(X, -slope) * -Y
	for x: float in [-half.x + 0.2, 0.0, half.x - 0.2]:
		kit.bar(Vector3(x, -0.1, -half.z), Vector3(x, -0.1, half.z), 0.18, 0.22, Y, "oak_beam", 0.012, "oak_end")
	var boards := roundi(size.z / 0.26)
	for i in boards:
		var z := lerpf(-half.z + 0.13, half.z - 0.13, i / (boards - 1.0))
		kit.bar(Vector3(-half.x + kit._luck.randf_range(0, 0.08), half.y - 0.035, z), Vector3(half.x - kit._luck.randf_range(0, 0.08), half.y - 0.035, z), 0.245, 0.07, Y, "oak_board", 0.008, "oak_end")
	for i in 8:
		var z := lerpf(-half.z + 0.6, half.z - 2.5, i / 7.0)
		var tall := (half.z - z) * sin(slope) + 0.3
		for x: float in [-half.x + 0.2, half.x - 0.2]:
			kit.bar(Vector3(x, -0.2, z), Vector3(x * 1.05, -0.2, z) + down * tall, 0.2, 0.2, X, "oak_beam", 0.015, "oak_end")
		if tall > 2.0:
			kit.bar(Vector3(-half.x + 0.2, -0.2, z) + down * tall * 0.9, Vector3(half.x - 0.2, -0.2, z) + down * tall * 0.15, 0.12, 0.08, Z, "oak_beam", 0.008, "oak_end")
			kit.bar(Vector3(half.x - 0.2, -0.2, z) + down * tall * 0.9, Vector3(-half.x + 0.2, -0.2, z) + down * tall * 0.15, 0.12, 0.08, Z, "oak_beam", 0.008, "oak_end")


## A heavy bench with a leg vice, a shelf of stock, and the tools left out on it.
static func _workbench(kit: Worn, size: Vector3) -> void:
	var hx: float = size.x * 0.5 - 0.04
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5 - 0.05
	var top := hy - 0.14
	for i in 4:
		var wide := (hz * 2) / 4
		kit.bar(Vector3(-hx + kit._luck.randf_range(0, 0.03), top - 0.04, -hz + wide * (i + 0.5)), Vector3(hx - kit._luck.randf_range(0, 0.03), top - 0.04, -hz + wide * (i + 0.5)), wide - 0.005, 0.08, Y, "oak_board", 0.006, "oak_end")
		for x: float in [-hx + 0.16, hx - 0.16]:
			kit.rivet(Vector3(x, top, -hz + wide * (i + 0.5)), Y, "iron_bar", 0.015)
	for x: float in [-hx + 0.15, hx - 0.15]:
		kit.bar(Vector3(x, top - 0.12, -hz + 0.03), Vector3(x, top - 0.12, hz - 0.03), 0.1, 0.08, Y, "oak_beam", 0.006, "oak_end")
		for z: float in [-hz + 0.1, hz - 0.1]:
			kit.bar(Vector3(x, -hy, z), Vector3(x, top - 0.1, z), 0.115, 0.115, X, "oak_beam", 0.008, "oak_end")
			kit.band(Vector3(x, -hy + 0.07, z), Y, X, 0.115, 0.115, 0.05)
			kit.strap(Vector3(x + signf(x) * 0.062, top - 0.25, z), Vector3(x + signf(x) * 0.062, top - 0.085, z), 0.06, X * signf(x))
		kit.bar(Vector3(x, -hy + 0.2, -hz + 0.05), Vector3(x, -hy + 0.2, hz - 0.05), 0.08, 0.075, Y, "oak_beam", 0.006, "oak_end")
	for i in 3:
		kit.bar(Vector3(-hx + 0.08, -hy + 0.255, (i - 1) * 0.2), Vector3(hx - 0.08, -hy + 0.255, (i - 1) * 0.2), 0.19, 0.035, Y, "oak_board", 0.005, "oak_end")
	kit.bar(Vector3(-hx + 0.1, top - 0.13, hz - 0.07), Vector3(hx - 0.1, top - 0.13, hz - 0.07), 0.1, 0.05, Z, "oak_beam", 0.005)
	# The vice, with its screw and bar.
	kit.bar(Vector3(-0.38, -hy + 0.06, hz - 0.02), Vector3(-0.38, top - 0.005, hz + 0.005), 0.13, 0.06, Z, "oak_beam", 0.006, "oak_end")
	kit.grease = 0.5
	kit.pipe(Vector3(-0.38, top - 0.2, hz - 0.1), Vector3(-0.38, top - 0.2, hz + 0.065), 0.024, "iron_bar", 12)
	kit.pipe(Vector3(-0.48, top - 0.2, hz + 0.055), Vector3(-0.28, top - 0.2, hz + 0.055), 0.01, "iron_bar", 8)
	kit.grease = 0.0
	# On top: a hammer, a coil of rope, a chisel, an iron block and a tray of nails.
	kit.forged([Vector3(0.2, top + 0.02, 0.16), Vector3(0.34, top + 0.024, 0.11), Vector3(0.5, top + 0.02, 0.06)], [Vector2(0.016, 0.014), Vector2(0.013, 0.012), Vector2(0.015, 0.013)], Y, "oak_beam", 0.7)
	kit.bar(Vector3(0.475, top + 0.032, -0.02), Vector3(0.525, top + 0.032, 0.14), 0.05, 0.055, Y, "iron_plate", 0.002)
	for i in 3:
		kit.turned(Vector3(-0.12 + i * 0.006, top + 0.018 + i * 0.03, -0.14 + i * 0.008), Y, [Vector2(-0.016, 0.1), Vector2(0, 0.084), Vector2(0.016, 0.1), Vector2(0, 0.118), Vector2(-0.016, 0.1)], "rope", 18, 0.003)
	kit.bar(Vector3(0.02, top + 0.014, 0.2), Vector3(0.1, top + 0.014, 0.25), 0.026, 0.024, Y, "oak_beam", 0.002)
	kit.bar(Vector3(0.1, top + 0.01, 0.25), Vector3(0.21, top + 0.006, 0.32), 0.024, 0.009, Y, "iron_ingot", 0.0)
	kit.bar(Vector3(0.43, top + 0.045, -0.25), Vector3(0.62, top + 0.045, -0.25), 0.13, 0.09, Y, "iron_plate", 0.003)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-0.62, top + 0.03, -0.1 + side * 0.09), Vector3(-0.38, top + 0.03, -0.1 + side * 0.09), 0.06, 0.014, Z, "oak_board", 0.002)
		kit.bar(Vector3(-0.5 + side * 0.12, top + 0.03, -0.19), Vector3(-0.5 + side * 0.12, top + 0.03, -0.01), 0.06, 0.014, X, "oak_board", 0.002)
	for i in 12:
		var at := Vector3(-0.5 + kit._luck.randf_range(-0.09, 0.07), top + 0.014 + i * 0.002, -0.1 + kit._luck.randf_range(-0.06, 0.06))
		kit.bar(at, at + Basis(Y, i * 2.1) * X * 0.05, 0.006, 0.006, Y, "iron_bar", 0.0)
	# On the shelf: short timbers and a cog waiting to be fitted.
	for i in 3:
		kit.bar(Vector3(-0.55, -hy + 0.31, -0.18 + i * 0.1), Vector3(-0.05 + i * 0.05, -hy + 0.31, -0.2 + i * 0.11), 0.075, 0.07, Y, "oak_beam", 0.005, "oak_end")
	kit.cog(Vector3(0.36, -hy + 0.3, 0.02), Y, 0.16, 0.04, 14)


## A charcoal kiln: split logs burning slowly under a dome of cracked clay, with vents round its foot.
static func _kiln(kit: Worn, size: Vector3) -> void:
	var low: float = -size.y * 0.5
	for i in 15:
		var angle := (i + 0.5) * TAU / 15
		if absf(wrapf(angle, -PI, PI)) < 0.45:
			continue
		var out := Vector3(sin(angle), 0, cos(angle))
		kit.stone(out * 0.5 + Y * (low + 0.065), Vector3(0.108, 0.08, 0.075), "loose_rock", 0.5, 0.13, Basis(Y, angle), 3)
	kit.soot = 0.16
	kit.turned(Vector3(0, low + 0.03, 0), Y, [Vector2(0, 0.5), Vector2(0.14, 0.525), Vector2(0.34, 0.52), Vector2(0.54, 0.475), Vector2(0.72, 0.39), Vector2(0.86, 0.285), Vector2(0.95, 0.19)], "earth", 30, 0.011)
	kit.soot = 0.8
	kit.turned(Vector3(0, low + 0.93, 0), Y, [Vector2(0, 0.2), Vector2(0.05, 0.19), Vector2(0.24, 0.135), Vector2(0.26, 0.155), Vector2(0.31, 0.155), Vector2(0.31, 0.11), Vector2(0.1, 0.1)], "earth", 20, 0.006)
	# Withies and iron hold the clay together.
	kit.soot = 0.1
	kit.hoop(Vector3(0, low + 0.42, 0), Y, 0.545, 0.05, 0.02, "iron_bar", 30)
	kit.hoop(Vector3(0, low + 0.8, 0), Y, 0.375, 0.045, 0.02, "iron_bar", 26)
	for i in 10:
		var angle := (i + 0.5) * TAU / 10
		var out := Vector3(sin(angle), 0, cos(angle))
		kit.rivet(out * 0.544 + Y * (low + 0.42), out, "iron_bar", 0.016)
		kit.bar(out * 0.548 + Y * (low + 0.42), out * 0.38 + Y * (low + 0.8), 0.036, 0.012, out + Y * 0.5, "iron_bar", 0.002)
		# The vents, black with smoke.
		if absf(wrapf(angle, -PI, PI)) > 0.5:
			kit.soot = 1.0
			kit.turned(out * 0.5 + Y * (low + 0.235), out, [Vector2(0, 0.0), Vector2(0.03, 0.03), Vector2(0.042, 0.05), Vector2(0.02, 0.066)], "earth", 9, 0.003)
			kit.soot = 0.1
	# The mouth, framed in stone, with the logs showing their ends.
	kit.soot = 0.45
	for side: float in [-1.0, 1.0]:
		kit.stone(Vector3(side * 0.235, low + 0.15, 0.5), Vector3(0.062, 0.15, 0.09), "cut_stone", 0.7, 0.07, Basis.IDENTITY, 4)
	kit.stone(Vector3(0, low + 0.35, 0.49), Vector3(0.3, 0.062, 0.1), "cut_stone", 0.7, 0.07, Basis.IDENTITY, 4)
	kit.soot = 1.0
	kit.bar(Vector3(-0.18, low + 0.15, 0.47), Vector3(0.18, low + 0.15, 0.47), 0.3, 0.02, Z, "earth", 0.0)
	for row in 3:
		for i in 4 - row % 2:
			var at := Vector3((i - 1.5 + 0.5 * (row % 2)) * 0.088, low + 0.055 + row * 0.08, 0)
			kit.soot = 0.35 + 0.3 * kit._luck.randf()
			kit.bar(at + Z * 0.43, at + Z * kit._luck.randf_range(0.51, 0.55), 0.078, 0.07, Basis(Z, kit._luck.randf_range(-0.3, 0.3)) * Y, "oak_beam", 0.012, "oak_end")
	for i in 7:
		kit.stone(Vector3(kit._luck.randf_range(-0.15, 0.15), low + 0.09 + (i % 3) * 0.08, 0.49), Vector3(0.026, 0.024, 0.03), "embers", 0.3, 0.2, Basis(Y, i * 1.1), 2)
	kit.soot = 0.0


static func _anvil(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	kit.turned(Vector3(0, -hy, 0), Y, [Vector2(0, 0.32), Vector2(0.08, 0.28), Vector2(0.46, 0.26), Vector2(0.46, 0.0)], "oak_beam", 14, 0.015)
	kit.turned(Vector3(0, -hy + 0.44, 0), Y, [Vector2(0, 0.25), Vector2(0.02, 0.25), Vector2(0.02, 0.0)], "oak_end", 14, 0.008)
	kit.hoop(Vector3(0, -hy + 0.16, 0), Y, 0.28, 0.05, 0.018, "iron_bar", 14)
	kit.hoop(Vector3(0, -hy + 0.38, 0), Y, 0.27, 0.05, 0.018, "iron_bar", 14)
	# Forged horned anvil seated on stump.
	kit.bar(Vector3(-0.22, 0.06, 0), Vector3(0.22, 0.06, 0), 0.26, 0.10, Y, "iron_plate", 0.006)
	kit.bar(Vector3(-0.14, 0.18, 0), Vector3(0.14, 0.18, 0), 0.18, 0.14, Y, "iron_bar", 0.006)
	kit.bar(Vector3(-0.28, 0.32, 0), Vector3(0.26, 0.32, 0), 0.22, 0.14, Y, "iron_plate", 0.004)
	kit.turned(Vector3(0.24, 0.31, 0), X, [Vector2(0, 0.09), Vector2(0.14, 0.055), Vector2(0.24, 0.012)], "iron_bar", 10)
	kit.bar(Vector3(-0.44, 0.34, 0), Vector3(-0.26, 0.32, 0), 0.18, 0.10, Y, "iron_plate", 0.004)


static func _sawmill(kit: Shapes, size: Vector3) -> void:
	var hx: float = size.x * 0.5 - 0.08
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5 - 0.08
	for x: float in [-hx + 0.08, hx - 0.08]:
		for z: float in [-hz + 0.08, hz - 0.08]:
			kit.bar(Vector3(x, -hy, z), Vector3(x, -0.05, z), 0.12, 0.12, X, "oak_beam", 0.008, "oak_end")
	for z: float in [-hz + 0.12, hz - 0.12]:
		kit.bar(Vector3(-hx, -0.02, z), Vector3(hx, -0.02, z), 0.12, 0.12, Y, "oak_beam", 0.008, "oak_end")
	for x: float in [-0.46, 0.46]:
		kit.pipe(Vector3(x, 0.02, -hz + 0.08), Vector3(x, 0.02, hz - 0.08), 0.04, "iron_bar", 10)
	# Log resting on the carriage.
	kit.turned(Vector3(-0.62, 0.22, -0.18), X, [Vector2(0, 0.16), Vector2(1.24, 0.15)], "oak_beam", 10, 0.012)
	# Circular toothed saw blade spinning on transverse shaft.
	kit.turned(Vector3(0.0, 0.08, 0.06), Z, [Vector2(-0.02, 0.38), Vector2(0.02, 0.38), Vector2(0.02, 0.06)], "iron_plate", 18)
	kit.hoop(Vector3(0.0, 0.08, 0.06), Z, 0.39, 0.03, 0.02, "brass", 16)
	kit.pipe(Vector3(0.0, 0.08, -0.45), Vector3(0.0, 0.08, 0.45), 0.035, "iron_bar", 10)


static func _trip_hammer(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	# Stone anvil block at left (-X) with glowing billet.
	kit.stone(Vector3(-0.36, -hy + 0.22, 0.0), Vector3(0.28, 0.22, 0.28), "loose_rock", 0.7, 0.08)
	kit.bar(Vector3(-0.50, -hy + 0.48, 0.0), Vector3(-0.22, -hy + 0.48, 0.0), 0.24, 0.08, Y, "iron_plate", 0.004)
	kit.bar(Vector3(-0.42, -hy + 0.55, 0.0), Vector3(-0.30, -hy + 0.55, 0.0), 0.12, 0.05, Y, "embers", 0.003)
	# Heavy A-frame pivot posts.
	for z: float in [-0.30, 0.30]:
		kit.bar(Vector3(0.02, -hy, z), Vector3(0.10, 0.22, z), 0.12, 0.12, X, "oak_beam", 0.008, "oak_end")
		kit.bar(Vector3(0.32, -hy, z), Vector3(0.12, 0.22, z), 0.12, 0.12, X, "oak_beam", 0.008, "oak_end")
	# Helve lever arm + iron hammer head.
	kit.bar(Vector3(-0.42, 0.28, 0.0), Vector3(0.54, 0.06, 0.0), 0.14, 0.14, Y, "oak_beam", 0.008, "oak_end")
	kit.bar(Vector3(-0.38, 0.04, 0.0), Vector3(-0.38, 0.42, 0.0), 0.22, 0.22, X, "iron_plate", 0.006)
	# Cam drum at right (+X).
	kit.turned(Vector3(0.46, -0.22, -0.24), Z, [Vector2(0, 0.22), Vector2(0.48, 0.22)], "oak_beam", 12)
	kit.pipe(Vector3(0.46, -0.22, -0.40), Vector3(0.46, -0.22, 0.40), 0.045, "iron_bar", 10)
	kit.hoop(Vector3(0.46, -0.22, 0.0), Z, 0.24, 0.06, 0.02, "iron_bar", 12)


static func _ladder(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	var rx: float = size.x * 0.5 - 0.08
	for sx: float in [-rx, rx]:
		kit.bar(Vector3(sx, -hy + 0.02, 0.0), Vector3(sx, hy - 0.02, 0.0), 0.11, 0.11, Z, "oak_beam", 0.008, "oak_end")
	var rungs: int = maxi(3, roundi(size.y / 0.36))
	for i in rungs:
		var ry: float = lerpf(-hy + 0.20, hy - 0.20, float(i) / float(maxi(1, rungs - 1)))
		kit.bar(Vector3(-rx + 0.02, ry, 0.02), Vector3(rx - 0.02, ry, 0.02), 0.075, 0.065, Y, "oak_board", 0.004, "oak_end")
		for sx: float in [-rx, rx]:
			kit.hoop(Vector3(sx, ry, 0.0), Y, 0.068, 0.045, 0.015, "rope", 8)


static func _stairs(kit: Shapes, size: Vector3) -> void:
	var hx: float = size.x * 0.5 - 0.10
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	for sx: float in [-hx, hx]:
		kit.bar(Vector3(sx, -hy + 0.08, hz - 0.12), Vector3(sx, hy - 0.08, -hz + 0.12), 0.12, 0.14, X, "oak_beam", 0.008, "oak_end")
	for i in 6:
		var f: float = float(i) / 5.0
		var sy: float = lerpf(-hy + 0.18, hy - 0.06, f)
		var sz_pos: float = lerpf(hz - 0.18, -hz + 0.18, f)
		kit.bar(Vector3(-hx - 0.02, sy, sz_pos), Vector3(hx + 0.02, sy, sz_pos), 0.28, 0.06, Y, "oak_board", 0.005, "oak_end")
		for sx: float in [-hx + 0.06, hx - 0.06]:
			kit.rivet(Vector3(sx, sy + 0.032, sz_pos), Y, "iron_bar", 0.012)


static func _guardrail(kit: Shapes, size: Vector3) -> void:
	var hx: float = size.x * 0.5 - 0.08
	var hy: float = size.y * 0.5
	var posts: int = maxi(2, ceili(size.x / 1.5) + 1)
	for i in posts:
		var px: float = lerpf(-hx, hx, float(i) / float(posts - 1))
		kit.bar(Vector3(px, -hy, 0.0), Vector3(px, hy - 0.04, 0.0), 0.10, 0.10, Z, "oak_beam", 0.006, "oak_end")
	kit.bar(Vector3(-hx - 0.02, hy - 0.07, 0.0), Vector3(hx + 0.02, hy - 0.07, 0.0), 0.12, 0.08, Y, "oak_board", 0.005, "oak_end")
	kit.bar(Vector3(-hx - 0.02, 0.0, 0.0), Vector3(hx + 0.02, 0.0, 0.0), 0.08, 0.06, Y, "oak_board", 0.004, "oak_end")
	for px: float in [-hx, hx]:
		kit.rivet(Vector3(px, hy - 0.07, 0.062), Z, "iron_bar", 0.014)


static func _slime_pad(kit: Shapes, size: Vector3) -> void:
	var hx: float = size.x * 0.5 - 0.08
	var hz: float = size.z * 0.5 - 0.08
	for z: float in [-hz, hz]:
		kit.bar(Vector3(-hx, -0.07, z), Vector3(hx, -0.07, z), 0.12, 0.12, Y, "oak_beam", 0.008, "oak_end")
	for x: float in [-hx, hx]:
		kit.bar(Vector3(x, -0.07, -hz), Vector3(x, -0.07, hz), 0.12, 0.12, Y, "oak_beam", 0.008, "oak_end")
	kit.stone(Vector3(0.0, 0.01, 0.0), Vector3(hx - 0.06, 0.11, hz - 0.06), "grass", 0.28, 0.22, Basis.IDENTITY, 4)
	kit.hoop(Vector3(0.0, 0.02, 0.0), Y, minf(hx, hz) - 0.14, 0.05, 0.03, "rope", 14)


static func _camp_bell(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	for sx: float in [-0.34, 0.34]:
		kit.bar(Vector3(sx, -hy, 0.0), Vector3(sx, hy - 0.14, 0.0), 0.12, 0.12, Z, "oak_beam", 0.008, "oak_end")
		kit.bar(Vector3(sx * 0.85, -hy + 0.06, -0.34), Vector3(sx * 0.85, -hy + 0.06, 0.34), 0.10, 0.10, Y, "oak_beam", 0.006, "oak_end")
	kit.bar(Vector3(-0.42, hy - 0.10, 0.0), Vector3(0.42, hy - 0.10, 0.0), 0.14, 0.14, Y, "oak_beam", 0.008, "oak_end")
	kit.pipe(Vector3(0.0, hy - 0.14, 0.0), Vector3(0.0, hy - 0.30, 0.0), 0.025, "iron_bar", 8)
	kit.turned(Vector3(0.0, hy - 0.66, 0.0), Y, [Vector2(0.0, 0.24), Vector2(0.06, 0.20), Vector2(0.24, 0.15), Vector2(0.36, 0.09), Vector2(0.40, 0.0)], "brass", 16)
	kit.pipe(Vector3(0.0, hy - 0.66, 0.0), Vector3(0.0, hy - 0.92, 0.0), 0.015, "rope", 6)


static func _soup_cauldron(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	for i in 7:
		var ang: float = i * TAU / 7.0
		kit.stone(Vector3(cos(ang) * 0.38, -hy + 0.10, sin(ang) * 0.38), Vector3(0.11, 0.09, 0.10), "loose_rock", 0.4, 0.18, Basis(Y, ang), 3)
	kit.turned(Vector3(0.0, -hy + 0.04, 0.0), Y, [Vector2(0.0, 0.24), Vector2(0.08, 0.20), Vector2(0.12, 0.0)], "embers", 12)
	for i in 3:
		var ang: float = i * TAU / 3.0
		kit.pipe(Vector3(cos(ang) * 0.46, -hy, sin(ang) * 0.46), Vector3(0.0, hy - 0.06, 0.0), 0.028, "iron_bar", 8)
	kit.turned(Vector3(0.0, -hy + 0.26, 0.0), Y, [Vector2(0.0, 0.18), Vector2(0.12, 0.34), Vector2(0.30, 0.36), Vector2(0.44, 0.32), Vector2(0.48, 0.35), Vector2(0.48, 0.28)], "iron_plate", 16)
	kit.bar(Vector3(0.0, -hy + 0.56, 0.0), Vector3(0.28, hy - 0.12, 0.14), 0.04, 0.04, Y, "oak_board", 0.004, "oak_end")


static func _windmill_tower(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	kit.bar(Vector3(-0.62, -hy + 0.12, 0.0), Vector3(0.62, -hy + 0.12, 0.0), 1.24, 0.24, Y, "cut_stone", 0.015)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.bar(Vector3(sx * 0.52, -hy + 0.22, sz * 0.52), Vector3(sx * 0.22, 0.62, sz * 0.22), 0.12, 0.12, Y, "oak_beam", 0.01, "oak_end")
	kit.bar(Vector3(-0.30, 0.60, 0.0), Vector3(0.30, 0.60, 0.0), 0.60, 0.28, Y, "oak_board", 0.006, "oak_end")
	kit.pipe(Vector3(0.0, 0.52, -0.20), Vector3(0.0, 0.52, 0.52), 0.075, "iron_bar", 12)


static func _windmill_sails(kit: Shapes, hub: Vector3) -> void:
	kit.turned(hub - Z * 0.05, Z, [Vector2(0.0, 0.12), Vector2(0.14, 0.10)], "brass", 12)
	for i in 4:
		var ang: float = i * TAU / 4.0
		var dir := Vector3(cos(ang), sin(ang), 0.0)
		var side := Vector3(-sin(ang), cos(ang), 0.0)
		kit.bar(hub + dir * 0.08, hub + dir * 0.72, 0.045, 0.045, Z, "oak_beam", 0.004, "oak_end")
		kit.bar(hub + dir * 0.22 + side * 0.11, hub + dir * 0.70 + side * 0.11, 0.20, 0.022, Z, "canvas", 0.005)


static func _pump(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	kit.bar(Vector3(-0.44, -hy + 0.06, 0.0), Vector3(0.44, -hy + 0.06, 0.0), 0.88, 0.12, Y, "iron_plate", 0.004)
	kit.turned(Vector3(-0.14, -hy + 0.12, 0.0), Y, [Vector2(0.0, 0.22), Vector2(0.10, 0.24), Vector2(0.62, 0.22), Vector2(0.68, 0.16)], "copper_plate", 16)
	kit.hoop(Vector3(-0.14, -hy + 0.34, 0.0), Y, 0.23, 0.05, 0.015, "brass", 16)
	kit.turned(Vector3(-0.14, -hy + 0.78, 0.0), Y, [Vector2(0.0, 0.14), Vector2(0.16, 0.12), Vector2(0.22, 0.04)], "brass", 14)
	kit.bar(Vector3(-0.34, hy - 0.16, 0.0), Vector3(0.36, hy - 0.24, 0.0), 0.10, 0.08, Z, "oak_beam", 0.006, "oak_end")
	kit.pipe(Vector3(0.05, -0.05, -0.22), Vector3(0.46, -0.05, -0.22), 0.045, "iron_bar", 10)
	kit.pipe(Vector3(0.08, -0.10, 0.0), Vector3(0.46, -0.10, 0.0), 0.10, "copper_plate", 12)


static func _water_pipe(kit: Shapes, size: Vector3) -> void:
	var hx: float = size.x * 0.5
	kit.pipe(Vector3(-hx + 0.03, 0.0, 0.0), Vector3(hx - 0.03, 0.0, 0.0), 0.11, "copper_plate", 16)
	for sx: float in [-1.0, 1.0]:
		kit.hoop(Vector3(sx * (hx - 0.06), 0.0, 0.0), X, 0.135, 0.07, 0.035, "brass", 16)
	kit.hoop(Vector3(0.0, 0.0, 0.0), X, 0.128, 0.06, 0.024, "iron_bar", 14)
	for sx: float in [-0.45, 0.45]:
		kit.bar(Vector3(sx * size.x * 0.5, -0.14, -0.13), Vector3(sx * size.x * 0.5, -0.14, 0.13), 0.08, 0.07, Y, "oak_beam", 0.004, "oak_end")


static func _steam_engine(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	# Brick firebox base with glowing grate.
	kit.bar(Vector3(-0.66, -hy + 0.24, 0.0), Vector3(0.24, -hy + 0.24, 0.0), 0.96, 0.48, Y, "furnace_brick", 0.006)
	kit.bar(Vector3(-0.52, -hy + 0.20, 0.46), Vector3(-0.10, -hy + 0.20, 0.46), 0.08, 0.22, Y, "embers", 0.003)
	# Riveted horizontal copper boiler drum.
	kit.turned(Vector3(-0.64, 0.10, 0.0), X, [Vector2(0.0, 0.08), Vector2(0.08, 0.38), Vector2(0.84, 0.38), Vector2(0.92, 0.08)], "copper_plate", 20)
	for bx: float in [-0.44, -0.18, 0.08]:
		kit.hoop(Vector3(bx, 0.10, 0.0), X, 0.39, 0.04, 0.015, "brass", 20)
	# Steam dome, whistle, and iron smokestack.
	kit.turned(Vector3(-0.14, 0.44, 0.0), Y, [Vector2(0.0, 0.14), Vector2(0.18, 0.12), Vector2(0.24, 0.05)], "brass", 14)
	kit.pipe(Vector3(-0.50, 0.38, 0.0), Vector3(-0.50, hy - 0.04, 0.0), 0.095, "iron_bar", 14)
	kit.hoop(Vector3(-0.50, hy - 0.08, 0.0), Y, 0.12, 0.05, 0.025, "iron_plate", 14)
	# Side flywheel housing on +X (fits within +/- 0.80 m).
	kit.bar(Vector3(0.24, -hy + 0.08, 0.0), Vector3(0.68, -hy + 0.08, 0.0), 0.78, 0.16, Y, "iron_plate", 0.004)
	kit.hoop(Vector3(0.44, -0.02, 0.0), Z, 0.35, 0.10, 0.06, "iron_plate", 20)
	kit.pipe(Vector3(0.44, -0.02, -0.30), Vector3(0.44, -0.02, 0.30), 0.055, "iron_bar", 12)


static func _cam_hammer(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	kit.bar(Vector3(-0.62, -hy + 0.16, 0.0), Vector3(0.62, -hy + 0.16, 0.0), 1.04, 0.32, Y, "cut_stone", 0.012)
	for sx: float in [-0.46, 0.46]:
		kit.bar(Vector3(sx, -hy + 0.30, -0.22), Vector3(sx, hy - 0.10, -0.22), 0.14, 0.14, Z, "oak_beam", 0.01, "oak_end")
	kit.bar(Vector3(-0.56, hy - 0.12, -0.22), Vector3(0.56, hy - 0.12, -0.22), 0.18, 0.14, Y, "oak_beam", 0.008, "oak_end")
	kit.bar(Vector3(-0.24, -hy + 0.44, 0.08), Vector3(0.24, -hy + 0.44, 0.08), 0.56, 0.24, Y, "iron_plate", 0.004)
	kit.bar(Vector3(-0.20, 0.12, 0.08), Vector3(0.20, 0.12, 0.08), 0.44, 0.40, Y, "iron_plate", 0.004)
	kit.pipe(Vector3(-0.62, 0.36, -0.22), Vector3(0.62, 0.36, -0.22), 0.06, "iron_bar", 12)
	kit.bar(Vector3(-0.08, 0.36, -0.22), Vector3(-0.08, 0.12, 0.10), 0.09, 0.07, Y, "oak_beam", 0.005, "oak_end")


static func _crushing_rollers(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	for sx: float in [-0.52, 0.52]:
		kit.bar(Vector3(sx, -hy + 0.08, -0.44), Vector3(sx, -hy + 0.08, 0.44), 0.14, 0.14, Y, "oak_beam", 0.008, "oak_end")
		kit.bar(Vector3(sx, -hy + 0.12, 0.0), Vector3(sx, hy - 0.18, 0.0), 0.88, 0.14, X, "oak_board", 0.008, "oak_end")
	for rz: float in [-0.20, 0.20]:
		kit.pipe(Vector3(-0.46, -0.02, rz), Vector3(0.46, -0.02, rz), 0.18, "iron_plate", 18)
		kit.hoop(Vector3(-0.22, -0.02, rz), X, 0.195, 0.05, 0.02, "iron_bar", 16)
		kit.hoop(Vector3(0.22, -0.02, rz), X, 0.195, 0.05, 0.02, "iron_bar", 16)
	kit.bar(Vector3(-0.48, hy - 0.14, 0.0), Vector3(0.48, hy - 0.14, 0.0), 0.84, 0.18, Y, "oak_board", 0.006, "oak_end")


static func _bellows(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	kit.bar(Vector3(-0.44, -hy + 0.08, 0.0), Vector3(0.40, -hy + 0.08, 0.0), 0.72, 0.10, Y, "oak_beam", 0.006, "oak_end")
	kit.bar(Vector3(-0.36, -0.10, 0.0), Vector3(0.26, -0.16, 0.0), 0.62, 0.08, Y, "oak_board", 0.005, "oak_end")
	kit.bar(Vector3(-0.36, 0.22, 0.0), Vector3(0.26, 0.06, 0.0), 0.62, 0.08, Y, "oak_board", 0.005, "oak_end")
	for i in 3:
		var ly: float = -0.04 + float(i) * 0.085
		kit.bar(Vector3(-0.30, ly, 0.0), Vector3(0.22, ly - 0.04, 0.0), 0.54, 0.065, Y, "leather", 0.004)
	kit.pipe(Vector3(0.24, -0.08, 0.0), Vector3(0.50, -0.08, 0.0), 0.085, "copper_plate", 12)
	kit.hoop(Vector3(0.46, -0.08, 0.0), X, 0.095, 0.05, 0.02, "brass", 12)


static func _blast_furnace(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	kit.bar(Vector3(-0.68, -hy + 0.12, 0.0), Vector3(0.68, -hy + 0.12, 0.0), 1.36, 0.24, Y, "cut_stone", 0.01)
	kit.turned(Vector3(0.0, -hy + 0.24, 0.0), Y, [Vector2(0.0, 0.62), Vector2(0.55, 0.58), Vector2(1.25, 0.42), Vector2(1.62, 0.36), Vector2(1.62, 0.24)], "furnace_brick", 16, 0.008)
	for by: float in [-hy + 0.45, -hy + 0.90, -hy + 1.35]:
		var r: float = lerpf(0.60, 0.40, (by + hy - 0.24) / 1.4)
		kit.hoop(Vector3(0.0, by, 0.0), Y, r, 0.06, 0.022, "iron_bar", 16)
	kit.bar(Vector3(-0.18, -hy + 0.40, 0.56), Vector3(0.18, -hy + 0.40, 0.56), 0.10, 0.26, Y, "embers", 0.004)
	kit.pipe(Vector3(0.0, -hy + 0.32, 0.54), Vector3(0.0, -hy + 0.24, 0.72), 0.07, "iron_plate", 10)


static func _runic_relay(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	kit.bar(Vector3(-0.24, -hy + 0.08, 0.0), Vector3(0.24, -hy + 0.08, 0.0), 0.48, 0.16, Y, "cut_stone", 0.008)
	kit.turned(Vector3(0.0, -hy + 0.16, 0.0), Y, [Vector2(0.0, 0.12), Vector2(0.32, 0.09), Vector2(0.46, 0.13)], "rune_stone", 8, 0.004)
	kit.turned(Vector3(0.0, 0.06, 0.0), Y, [Vector2(0.0, 0.06), Vector2(0.16, 0.14), Vector2(0.34, 0.02)], "crystal_raw", 6, 0.005)
	kit.hoop(Vector3(0.0, 0.06, 0.0), Y, 0.18, 0.04, 0.018, "brass", 14)


## The footing under a track. The sleepers and irons are laid over it in rails_view.gd.
static func _rail(kit: Shapes) -> void:
	for z: float in [-0.18, 0.18]:
		kit.bar(Vector3(-0.3, -0.055, z), Vector3(0.3, -0.055, z), 0.2, 0.09, Y, "oak_beam", 0.01, "oak_end")
	for z: float in [-0.18, 0.18]:
		kit.bar(Vector3(-0.07, 0.0, z), Vector3(0.07, 0.0, z), 0.1, 0.03, Y, "iron_plate", 0.0)
		for x: float in [-0.05, 0.05]:
			kit.rivet(Vector3(x, 0.014, z), Y, "iron_bar", 0.018)


## A flat bed to build on, 1.6 by 1.1 m, with its top at the top of the part.
static func _cart_bed(kit: Shapes) -> void:
	for i in 8:
		var x := -0.7 + i * 0.2
		kit.bar(Vector3(x, 0.27, -0.53), Vector3(x, 0.27, 0.53), 0.19, 0.055, Y, "oak_board", 0.006, "oak_end")
	for z: float in [-0.49, 0.49]:
		kit.bar(Vector3(-0.8, 0.19, z), Vector3(0.8, 0.19, z), 0.11, 0.11, Y, "oak_beam", 0.006, "oak_end")
		for x: float in [-0.72, 0.72]:
			kit.bar(Vector3(x - 0.07, 0.2, z * 1.13), Vector3(x + 0.07, 0.2, z * 1.13), 0.16, 0.015, Z, "iron_plate", 0.0)
			for side: float in [-0.04, 0.04]:
				kit.rivet(Vector3(x + side, 0.2, z * 1.14), Z * signf(z), "iron_bar", 0.016)
	for x: float in [-0.75, 0.75]:
		kit.bar(Vector3(x, 0.19, -0.44), Vector3(x, 0.19, 0.44), 0.1, 0.11, Y, "oak_beam", 0.006, "oak_end")
		# A hook for the winch's rope at each end.
		kit.hoop(Vector3(x * 1.07, 0.16, 0), Z, 0.05, 0.025, 0.018, "iron_bar", 14)


## The frame that holds the axles. `low` is how high the rails are.
static func _cart_truck(kit: Shapes, low: float) -> void:
	for z: float in [-0.43, 0.43]:
		kit.bar(Vector3(-0.64, low + 0.24, z), Vector3(0.64, low + 0.24, z), 0.07, 0.08, Y, "iron_plate", 0.002)
		for x: float in [-0.5, 0.5]:
			kit.bar(Vector3(x, low + 0.1, z), Vector3(x, low + 0.25, z), 0.12, 0.08, Z, "iron_plate", 0.002)
			kit.turned(Vector3(x, low + 0.17, z), Z * signf(z), [Vector2(0.03, 0.05), Vector2(0.065, 0.045), Vector2(0.075, 0)], "brass", 14)
		kit.bar(Vector3(0, low + 0.28, z), Vector3(0, low + 0.44, z), 0.16, 0.07, Z, "oak_beam", 0.004, "oak_end")


## Two spoked wheels on an axle along z, with their flanges inside the rails.
static func _cart_axle(kit: Shapes, at: Vector3) -> void:
	kit.pipe(at - Z * 0.42, at + Z * 0.42, 0.026, "iron_bar")
	for side: float in [-1.0, 1.0]:
		var hub := at + Z * side * 0.33
		kit.hoop(hub, Z, 0.17, 0.065, 0.03, "iron_plate", 24)
		kit.hoop(hub - Z * side * 0.045, Z, 0.195, 0.02, 0.05, "iron_plate", 24)
		kit.turned(hub - Z * 0.04, Z, [Vector2(0, 0), Vector2(0, 0.05), Vector2(0.08, 0.05), Vector2(0.08, 0)], "iron_bar", 14)
		for i in 6:
			var out := Basis(Z, i * TAU / 6) * X
			kit.bar(hub + out * 0.03, hub + out * 0.15, 0.035, 0.022, Z, "iron_bar", 0.0)


## A squat post beside the track, with an iron slide for its jaws. The track is toward -z.
static func _dock_post(kit: Shapes) -> void:
	kit.bar(Vector3(-0.25, -0.35, 0), Vector3(0.25, -0.35, 0), 0.4, 0.1, Y, "oak_beam", 0.01, "oak_end")
	for x: float in [-0.17, 0.17]:
		kit.bar(Vector3(x, -0.32, 0.04), Vector3(x, 0.22, 0.04), 0.12, 0.14, X, "oak_beam", 0.008, "oak_end")
		kit.bar(Vector3(x, -0.3, 0.16), Vector3(x, -0.02, 0.1), 0.08, 0.07, X, "oak_beam", 0.005, "oak_end")
		kit.hoop(Vector3(x, 0.17, 0.04), Y, 0.1, 0.04, 0.015, "iron_plate", 4)
	kit.bar(Vector3(-0.25, 0.25, 0.04), Vector3(0.25, 0.25, 0.04), 0.17, 0.07, Y, "oak_beam", 0.008, "oak_end")
	kit.bar(Vector3(0, 0.05, -0.1), Vector3(0, 0.05, 0.17), 0.2, 0.05, Y, "iron_plate", 0.002)
	# A brass bell, as a cart's stop should have.
	kit.turned(Vector3(0, 0.285, 0.04), Y, [Vector2(0, 0.075), Vector2(0.02, 0.06), Vector2(0.07, 0.045), Vector2(0.1, 0.015), Vector2(0.11, 0)], "brass", 16)


## The sliding iron bar with a claw at each end. View.gd pushes it at the cart's frame.
static func _dock_jaws(kit: Shapes) -> void:
	kit.bar(Vector3(0, 0.1, -0.1), Vector3(0, 0.1, 0.18), 0.09, 0.05, Y, "iron_bar", 0.002)
	kit.bar(Vector3(-0.26, 0.1, -0.11), Vector3(0.26, 0.1, -0.11), 0.05, 0.08, Y, "iron_plate", 0.002)
	for x: float in [-0.24, 0.24]:
		kit.bar(Vector3(x, 0.1, -0.1), Vector3(x * 0.9, 0.1, -0.21), 0.05, 0.08, Y, "iron_plate", 0.002)
		kit.rivet(Vector3(x, 0.145, -0.11), Y, "brass", 0.022)
	kit.turned(Vector3(0, 0.1, 0.17), Z, [Vector2(0, 0), Vector2(0, 0.05), Vector2(0.04, 0.05), Vector2(0.04, 0)], "brass", 14)


## A plank bed on two long beams, with a driver's bench let into the front (+x).
static func _hauler_bed(kit: Shapes) -> void:
	for z: float in [-0.36, 0.36]:
		kit.bar(Vector3(-1.38, 0.2, z), Vector3(1.38, 0.2, z), 0.12, 0.14, Y, "oak_beam", 0.008, "oak_end")
		for x: float in [-1.0, 1.0]:
			# Leaf springs under the beams.
			for i in 3:
				kit.bar(Vector3(x - 0.26 + i * 0.07, 0.115 - i * 0.022, z), Vector3(x + 0.26 - i * 0.07, 0.115 - i * 0.022, z), 0.07, 0.018, Y, "iron_plate", 0.0)
		for x: float in [-1.33, -0.5, 0.5, 1.3]:
			kit.band(Vector3(x, 0.2, z), X, Y, 0.12, 0.14, 0.05)
		for x: float in [-1.0, 1.0]:
			for i: float in [-0.2, 0.2]:
				kit.nut(Vector3(x + i, 0.06, z), -Y, 0.011)
	# The cargo bed, up to where the driver sits.
	for i in 9:
		var x := -1.28 + i * 0.2
		kit.bar(Vector3(x, 0.31, -0.74), Vector3(x, 0.31, 0.74), 0.19, 0.07, Y, "oak_board", 0.006, "oak_end")
		if i % 2 == 0:
			for z: float in [-0.36, 0.36]:
				kit.rivet(Vector3(x, 0.347, z), Y, "iron_bar", 0.016)
	for z: float in [-0.72, 0.72]:
		kit.bar(Vector3(-1.38, 0.25, z), Vector3(0.42, 0.25, z), 0.05, 0.05, Y, "iron_plate", 0.002)
	# The bench, and the footboard in front of it.
	kit.bar(Vector3(0.58, 0.315, -0.44), Vector3(0.58, 0.315, 0.44), 0.26, 0.06, Y, "oak_beam", 0.012, "oak_end")
	kit.bar(Vector3(0.58, 0.345, -0.28), Vector3(0.58, 0.345, 0.28), 0.22, 0.02, Y, "leather", 0.004)
	for x: float in [0.95, 1.12, 1.29]:
		kit.bar(Vector3(x, 0.285, -0.44), Vector3(x, 0.285, 0.44), 0.15, 0.04, Y, "oak_board", 0.006, "oak_end")
	kit.bar(Vector3(1.39, 0.27, -0.46), Vector3(1.39, 0.27, 0.46), 0.03, 0.12, Y, "iron_plate", 0.002)
	# The crank that the driver pedals, and the strap that takes it to the back axle.
	kit.pipe(Vector3(0.82, 0.24, -0.34), Vector3(0.82, 0.24, 0.34), 0.022, "iron_bar")
	kit.turned(Vector3(0.82, 0.24, -0.05), Z, [Vector2(0, 0), Vector2(0, 0.1), Vector2(0.03, 0.1), Vector2(0.03, 0)], "brass", 18)


static func _hauler_axle(kit: Shapes, at: Vector3) -> void:
	kit.bar(at - Z * 0.5, at + Z * 0.5, 0.11, 0.1, Y, "oak_beam", 0.006, "oak_end")
	kit.pipe(at - Z * 0.68, at + Z * 0.68, 0.026, "iron_bar")
	for z: float in [-0.36, 0.36]:
		kit.bar(at + Vector3(0, 0.03, z), at + Vector3(0, 0.15, z), 0.09, 0.09, X, "iron_plate", 0.002)


## A spoked wooden wheel about z, with an iron tyre.
static func _hauler_wheel(kit: Shapes, at: Vector3) -> void:
	kit.hoop(at, Z, 0.28, 0.1, 0.02, "iron_plate", 28)
	kit.hoop(at, Z, 0.262, 0.085, 0.055, "oak_board", 28)
	kit.turned(at - Z * 0.07, Z, [Vector2(0, 0), Vector2(0, 0.06), Vector2(0.02, 0.075), Vector2(0.12, 0.075), Vector2(0.14, 0.06), Vector2(0.14, 0)], "oak_beam", 16, 0.003)
	for side: float in [-1.0, 1.0]:
		kit.hoop(at + Z * side * 0.055, Z, 0.08, 0.018, 0.012, "brass", 16)
		kit.nut(at + Z * side * 0.07, Z * side, 0.018)
		for i in 8:
			var out := Basis(Z, (i + 0.5) * TAU / 8) * X
			kit.rivet(at + out * 0.238 + Z * side * 0.042, Z * side, "iron_bar", 0.011)
	for i in 8:
		var out := Basis(Z, i * TAU / 8) * X
		kit.bar(at + out * 0.06, at + out * 0.22, 0.04, 0.035, Z, "oak_beam", 0.003, "oak_end")


## The column and bar that the driver steers with. It turns with the front axle.
static func _hauler_handlebar(kit: Shapes) -> void:
	kit.pipe(Vector3(0, 0, 0), Vector3(0, 0.62, 0), 0.026, "iron_bar")
	kit.pipe(Vector3(0, 0.6, 0), Vector3(-0.14, 0.8, 0), 0.024, "iron_bar")
	kit.pipe(Vector3(-0.14, 0.8, -0.26), Vector3(-0.14, 0.8, 0.26), 0.02, "iron_bar")
	for side: float in [-1.0, 1.0]:
		kit.pipe(Vector3(-0.14, 0.8, side * 0.2), Vector3(-0.14, 0.8, side * 0.33), 0.03, "leather", 12)
	kit.turned(Vector3(0, 0.58, 0), Y, [Vector2(0, 0.026), Vector2(0.01, 0.045), Vector2(0.05, 0.045), Vector2(0.06, 0.026)], "brass", 14)


static func _bench(kit: Shapes, size: Vector3) -> void:
	var half := size / 2
	for i in 4:
		kit.bar(Vector3(-half.x, half.y - 0.05, -half.z + 0.125 + i * 0.25), Vector3(half.x, half.y - 0.05, -half.z + 0.125 + i * 0.25), 0.244, 0.09, Y, "oak_board", 0.008, "oak_end")
	for x: float in [-half.x + 0.18, half.x - 0.18]:
		for z: float in [-half.z + 0.14, half.z - 0.14]:
			kit.bar(Vector3(x, -half.y, z), Vector3(x, half.y - 0.09, z), 0.14, 0.14, X, "oak_beam", 0.012, "oak_end")
		kit.bar(Vector3(x, -0.22, -half.z + 0.1), Vector3(x, -0.22, half.z - 0.1), 0.1, 0.08, Y, "oak_beam", 0.008, "oak_end")
	kit.bar(Vector3(-half.x + 0.1, -0.2, 0), Vector3(half.x - 0.1, -0.2, 0), 0.5, 0.04, Y, "oak_board", 0.006, "oak_end")
	# A vice, a hammer and a few rivets left lying about.
	kit.bar(Vector3(0.55, half.y + 0.06, 0.3), Vector3(0.83, half.y + 0.06, 0.3), 0.07, 0.12, Y, "iron_plate", 0.002)
	kit.bar(Vector3(0.55, half.y + 0.06, 0.41), Vector3(0.83, half.y + 0.06, 0.41), 0.05, 0.12, Y, "iron_plate", 0.002)
	kit.pipe(Vector3(0.69, half.y + 0.05, 0.2), Vector3(0.69, half.y + 0.05, 0.56), 0.017, "iron_bar")
	kit.pipe(Vector3(0.6, half.y + 0.05, 0.54), Vector3(0.78, half.y + 0.05, 0.54), 0.01, "iron_bar")
	kit.bar(Vector3(-0.5, half.y + 0.02, 0.1), Vector3(-0.12, half.y + 0.02, 0.22), 0.03, 0.035, Y, "oak_board", 0.002, "oak_end")
	kit.bar(Vector3(-0.15, half.y + 0.035, 0.13), Vector3(-0.1, half.y + 0.035, 0.31), 0.06, 0.06, Y, "iron_bar", 0.002)
	for i in 5:
		kit.rivet(Vector3(0.1 + kit._luck.randf() * 0.3, half.y - 0.002, -0.2 + kit._luck.randf() * 0.3), Y)


## A silk cocoon slung between dead branches.
static func _web(kit: Shapes, size: Vector3) -> void:
	var half := size / 2
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 0.3, -half.y, side * 0.12)
		var knee := Vector3(side * 0.37, 0.05, 0.0)
		var tip := Vector3(side * 0.18, half.y, side * 0.08)
		kit.turned(foot, knee - foot, [Vector2(0, 0.055), Vector2(foot.distance_to(knee) + 0.02, 0.038)], "oak_beam", 9, 0.008)
		kit.turned(knee, tip - knee, [Vector2(0, 0.04), Vector2(knee.distance_to(tip), 0.012), Vector2(knee.distance_to(tip) + 0.01, 0)], "oak_beam", 9, 0.005)
		kit.turned(knee, Vector3(side * 0.1, 0.5, 0.4), [Vector2(0, 0.025), Vector2(0.3, 0.005)], "oak_beam", 7, 0.003)
	kit.turned(Vector3(0, -0.34, 0), Y, [Vector2(0, 0), Vector2(0.03, 0.08), Vector2(0.12, 0.16), Vector2(0.27, 0.2), Vector2(0.45, 0.17), Vector2(0.6, 0.09), Vector2(0.72, 0.03), Vector2(0.8, 0)], "spider_silk", 18, 0.012)
	for i in 16:
		var angle := i * 2.4
		var high := -0.28 + i * 0.045
		var end := Vector3(signf(cos(angle)) * lerpf(0.31, 0.37, kit._luck.randf()), high + kit._luck.randf_range(-0.2, 0.25), sin(angle) * 0.05)
		kit.pipe(Vector3(cos(angle) * 0.15, high, sin(angle) * 0.15), end, 0.0035, "spider_silk", 4)


## Goods on a belt.
static func cargo(kind: String) -> Mesh:
	if not _made.has(kind):
		var kit := Worn.new(7)
		if kind == "iron_ingot":
			kit.bar(Vector3(-0.15, 0.05, 0), Vector3(0.15, 0.05, 0), 0.12, 0.08, Y, kind, 0.006)
			kit.bar(Vector3(-0.16, 0.02, 0), Vector3(0.16, 0.02, 0), 0.15, 0.04, Y, kind, 0.006)
		elif kind == "steel_ingot":
			kit.bar(Vector3(-0.16, 0.055, 0), Vector3(0.16, 0.055, 0), 0.13, 0.085, Y, "iron_plate", 0.004)
			kit.bar(Vector3(-0.17, 0.02, 0), Vector3(0.17, 0.02, 0), 0.16, 0.04, Y, "iron_plate", 0.004)
		elif not preload("res://art/goods_models.gd").build(kit, kind):
			kit.stone(Vector3(0, 0.1, 0), Vector3(0.16, 0.12, 0.14), kind, 0.3, 0.16)
			kit.stone(Vector3(0.14, 0.06, 0.08), Vector3(0.07, 0.06, 0.06), kind, 0.3, 0.16)
		_made[kind] = kit.build()
	return _made[kind]


## Some metres of belt, rope or rod along z, from the origin, all in one piece.
static func run(kind: String, long := 1) -> Mesh:
	var key := ["run", kind, long]
	if not _made.has(key):
		var kit := Worn.new(3)
		for i in long:
			kit.here.origin = Z * i
			_metre(kit, kind)
		_made[key] = kit.build(-INF, 0)
	return _made[key]


static func _metre(kit: Worn, kind: String) -> void:
	match kind:
		"trough": FlapGate.trough(kit)
		"pull_rod": kit.pipe(Vector3.ZERO, Z, 0.014, "iron_bar", 8)
		"driveshaft":
			kit.turned(Vector3.ZERO, Z, [Vector2(0, 0.04), Vector2(1, 0.04)], "oak_beam", 8)
			for side: float in [-1.0, 1.0]:
				kit.bar(Y * side * 0.04, Y * side * 0.04 + Z, 0.022, 0.02, Y, "brass", 0.0)
		"rail_iron":
			# A strap of iron on a thin oak stringer, as on early wagonways.
			kit.bar(Vector3(0, -0.07, 0), Vector3(0, -0.07, 1), 0.075, 0.07, Y, "oak_beam", 0.003)
			kit.bar(Vector3(0, -0.018, 0), Vector3(0, -0.018, 1), 0.055, 0.036, Y, "iron_plate", 0.0)
			for z: float in [0.25, 0.75]:
				kit.rivet(Vector3(0, -0.002, z), Y, "iron_bar", 0.012)
		"rod": kit.pipe(Vector3.ZERO, Z, 0.03, "iron_bar", 10)
		"strap":
			# Two thicknesses of leather, stitched along both sides.
			kit.bar(Vector3.ZERO, Z, 0.072, 0.013, Y, "leather", 0.0)
			for side: float in [-1.0, 1.0]:
				for i in 8:
					kit.bar(Vector3(side * 0.028, 0.007, (i + 0.2) / 8), Vector3(side * 0.028, 0.007, (i + 0.75) / 8), 0.005, 0.004, Y, "oak_beam", 0.0)
		_: kit.turned(Vector3.ZERO, Z, [Vector2(0, 0.022), Vector2(1, 0.022)], kind, 10)


## Small fittings that belts, ropes and hinges need: "belt_wheel" turns about x, "lace" joins
## the ends of a belt and shows that it runs, "hook" hangs from a rope, "bolt" locks a hinge.
static func fitting(kind: String) -> Mesh:
	if not _made.has(kind):
		_made[kind] = baked("fitting_" + kind, _fitting.bind(kind))
	return _made[kind]


## Every one of those.
const FITTINGS := ["belt_wheel", "lace", "rail_tie", "rail_leg", "hauler_wheel", "hauler_axle", "hauler_steering", "cart_truck", "cart_axle", "hook", "rod_end",
	"yoke", "bolt", "signal_post", "signal_arm", "signal_lamp", "gauge_dial", "gauge_needle", "belt_frame", "belt_slats", "belt_drum", "belt_end", "belt_leg", "belt_trough"]


static func _fitting(kind: String) -> Mesh:
	var kit := Worn.new(5)
	BeltModels.build(kit, kind)
	match kind:
		"belt_wheel":
			# Built up of oak cheeks on an iron-bound hub, with a groove worn smooth by the belt.
			kit.turned(-X * 0.05, X, [Vector2(0, 0.045), Vector2(0, 0.148), Vector2(0.008, 0.158), Vector2(0.016, 0.158), Vector2(0.02, 0.138), Vector2(0.08, 0.138), Vector2(0.084, 0.158), Vector2(0.092, 0.158), Vector2(0.1, 0.148), Vector2(0.1, 0.045)], "oak_board", 24, 0.0015)
			for side: float in [-1.0, 1.0]:
				for i in 4:
					var out := Basis(X, (i + 0.25) * TAU / 4) * Y
					kit.strap(out * 0.04 + X * side * 0.054, out * 0.14 + X * side * 0.054, 0.032, X * side, 2, "iron_bar", 0.008)
				kit.hoop(X * side * 0.054, X, 0.152, 0.008, 0.016, "iron_bar", 24)
			kit.grease = 0.6
			kit.turned(-X * 0.07, X, [Vector2(0, 0), Vector2(0, 0.04), Vector2(0.01, 0.048), Vector2(0.13, 0.048), Vector2(0.14, 0.04), Vector2(0.14, 0)], "iron_plate", 14)
			kit.pipe(-X * 0.09, X * 0.09, 0.02, "iron_bar", 10)
			kit.grease = 0.0
		"lace":
			# Rawhide stitches where the ends of the belt meet.
			for i in 4:
				var x := (i - 1.5) * 0.017
				kit.bar(Vector3(x - 0.004, 0.009, -0.03), Vector3(x + 0.004, 0.009, 0.03), 0.007, 0.006, Y, "rope", 0.0)
			kit.bar(Vector3(-0.036, 0.0085, 0), Vector3(0.036, 0.0085, 0), 0.006, 0.005, Y, "leather", 0.0)
		"rail_tie":
			kit.bar(Vector3(-0.58, -0.14, 0), Vector3(0.58, -0.14, 0), 0.17, 0.09, Y, "oak_beam", 0.012, "oak_end")
			for x: float in [-0.33, 0.33]:
				kit.bar(Vector3(x - 0.075, -0.088, 0), Vector3(x + 0.075, -0.088, 0), 0.09, 0.014, Y, "iron_bar", 0.0)
				for side: float in [-0.058, 0.058]:
					kit.rivet(Vector3(x + side, -0.08, 0), Y, "iron_bar", 0.016)
		"rail_leg":
			# One metre tall, hanging from the origin. Stretched to reach the ground.
			kit.bar(Vector3(0, 0, 0), Vector3(0, -1, 0), 0.13, 0.13, X, "oak_beam", 0.006, "oak_end")
		"hauler_wheel": _hauler_wheel(kit, Vector3.ZERO)
		"hauler_axle": _hauler_axle(kit, Vector3.ZERO)
		"hauler_steering":
			_hauler_axle(kit, Vector3.ZERO)
			_hauler_handlebar(kit)
		"cart_truck": _cart_truck(kit, 0.0)
		"cart_axle": _cart_axle(kit, Vector3.ZERO)
		"hook":
			kit.turned(-Y * 0.07, Y, [Vector2(0, 0), Vector2(0, 0.05), Vector2(0.1, 0.05), Vector2(0.14, 0.02)], "iron_bar", 14)
		"rod_end":
			kit.pipe(-X * 0.03, X * 0.03, 0.032, "brass", 12)
		"yoke":
			for side: float in [-1.0, 1.0]:
				kit.bar(Vector3(side * 0.1, 0, -0.02), Vector3(side * 0.1, 0, 0.14), 0.05, 0.02, X, "iron_bar", 0.0)
			kit.bar(Vector3(-0.11, 0, 0.14), Vector3(0.11, 0, 0.14), 0.05, 0.03, Z, "iron_bar", 0.0)
			kit.pipe(Z * 0.14, Z * 0.22, 0.055, "iron_bar", 12)
		"bolt":
			kit.bar(Vector3(-0.17, 0.085, 0), Vector3(0.17, 0.085, 0), 0.07, 0.035, Y, "brass", 0.0)
			for x: float in [-0.12, 0.12]:
				kit.bar(Vector3(x, 0.08, -0.06), Vector3(x, 0.08, -0.06 + 0.12), 0.03, 0.07, Y, "iron_bar", 0.0)
		"signal_post":
			kit.pipe(Vector3(0, -0.04, 0), Vector3(0, 0.40, 0), 0.016, "iron_bar", 8)
			kit.turned(Vector3(0, -0.01, 0), Y, [Vector2(0, 0), Vector2(0, 0.05), Vector2(0.02, 0.05), Vector2(0.03, 0.02)], "iron_bar", 10)
			kit.hoop(Vector3(0, 0.45, 0), Y, 0.046, 0.012, 0.012, "iron_bar", 10)
			kit.turned(Vector3(0, 0.50, 0), Y, [Vector2(0, 0), Vector2(0, 0.06), Vector2(0.035, 0.0)], "iron_bar", 10)
		"signal_arm":
			# Painted canvas on a batten, so it stands out from both stone and sky.
			kit.bar(Vector3(-0.06, 0, 0), Vector3(0.36, 0, 0), 0.03, 0.018, Y, "iron_bar", 0.0)
			kit.bar(Vector3(0.10, 0, 0.012), Vector3(0.38, 0, 0.012), 0.13, 0.012, Z, "canvas", 0.0)
			kit.bar(Vector3(0.20, 0, 0.012), Vector3(0.27, 0, 0.012), 0.132, 0.02, Z, "iron_bar", 0.0)
		"signal_lamp":
			kit.turned(Vector3(0, -0.04, 0), Y, [Vector2(0, 0), Vector2(0, 0.034), Vector2(0.04, 0.042), Vector2(0.08, 0.034), Vector2(0.085, 0)], "brass", 12)
		"gauge_dial":
			kit.turned(-Z * 0.02, Z, [Vector2(0, 0.0), Vector2(0, 0.13), Vector2(0.035, 0.13), Vector2(0.04, 0.115), Vector2(0.04, 0.0)], "brass", 20)
			kit.hoop(Vector3(0, 0, 0.018), Z, 0.125, 0.014, 0.016, "iron_bar", 20)
			for ang_deg: float in [-110.0, 0.0, 110.0]:
				var rad := deg_to_rad(ang_deg)
				kit.rivet(Vector3(sin(rad) * 0.095, cos(rad) * 0.095, 0.022), Z, "iron_bar", 0.01)
		"gauge_needle":
			kit.bar(Vector3(0, -0.015, 0.026), Vector3(0, 0.095, 0.026), 0.016, 0.008, Z, "iron_bar", 0.0)
			kit.rivet(Vector3(0, 0, 0.028), Z, "copper_plate", 0.016)
	return kit.build()


## Decorative goblin worksite props built with the shared materials and Shapes kit.
static func prop(kind: String) -> Mesh:
	var key := "prop:" + kind
	if not _made.has(key):
		var kit := Worn.new(11)
		match kind:
			"crate":
				for y: float in [0.05, 0.55]:
					kit.bar(Vector3(-0.28, y, 0), Vector3(0.28, y, 0), 0.56, 0.08, Y, "oak_planks", 0.002)
				for x: float in [-0.25, 0.25]:
					for z: float in [-0.25, 0.25]:
						kit.bar(Vector3(x, 0.05, z), Vector3(x, 0.55, z), 0.08, 0.08, X, "oak_board")
				for side: float in [-0.26, 0.26]:
					kit.bar(Vector3(side, 0.06, -0.26), Vector3(side, 0.54, 0.26), 0.07, 0.03, Y, "oak_board")
			"barrel":
				var profile: Array[Vector2] = [Vector2(0, 0.24), Vector2(0.05, 0.28), Vector2(0.38, 0.34), Vector2(0.7, 0.28), Vector2(0.75, 0.24)]
				kit.turned(Vector3.ZERO, Y, profile, "oak_board", 16, 0.004)
				for h: float in [0.16, 0.58]:
					kit.hoop(Vector3(0, h, 0), Y, 0.32, 0.04, 0.018, "iron_bar", 16)
			"lantern":
				kit.bar(Vector3.ZERO, Vector3(0, 1.35, 0), 0.09, 0.09, Z, "oak_board")
				kit.bar(Vector3(0, 1.3, 0), Vector3(0.35, 1.3, 0), 0.07, 0.07, Y, "oak_board")
				kit.pipe(Vector3(0.32, 1.05, 0), Vector3(0.32, 1.28, 0), 0.015, "iron_bar", 8)
				kit.turned(Vector3(0.32, 0.85, 0), Y, [Vector2(0, 0.08), Vector2(0.16, 0.1), Vector2(0.2, 0.04)], "embers", 8)
				kit.turned(Vector3(0.32, 1.03, 0), Y, [Vector2(0, 0.12), Vector2(0.05, 0.02)], "iron_bar", 8)
			"sign":
				kit.bar(Vector3(0, 0, 0), Vector3(0, 1.35, 0), 0.10, 0.10, Z, "oak_beam", 0.008, "oak_end")
				for py: float in [0.92, 1.18]:
					kit.bar(Vector3(-0.68, py, 0.06), Vector3(0.68, py, 0.06), 0.05, 0.25, Y, "oak_planks", 0.006, "oak_end")
				for rx: float in [-0.52, 0.52]:
					for ry: float in [0.92, 1.18]:
						kit.rivet(Vector3(rx, ry, 0.086), Z, "iron_bar", 0.012)
			"ruined_gear":
				_gear(kit, Vector3(0, 0.08, 0), Y, 0.55, 0.12, 12)
				kit.pipe(Vector3(0, 0, 0), Vector3(0, 0.25, 0), 0.07, "iron_bar", 10)
			"ruined_machine":
				for y: float in [0.06, 0.86]:
					for z: float in [-0.36, 0.36]:
						kit.bar(Vector3(-0.52, y, z), Vector3(0.52, y, z), 0.09, 0.09, Y, "oak_board")
				for x: float in [-0.48, 0.48]:
					for z: float in [-0.36, 0.36]:
						kit.bar(Vector3(x, 0.06, z), Vector3(x, 0.86, z), 0.09, 0.09, X, "oak_board")
				kit.bar(Vector3(-0.5, 0.2, -0.35), Vector3(0.5, 0.85, 0.35), 0.09, 0.09, Y, "oak_planks")
				_gear(kit, Vector3(0.58, 0.5, 0), X, 0.32, 0.08, 10)
				kit.pipe(Vector3(-0.6, 0.5, 0), Vector3(0.65, 0.5, 0), 0.05, "iron_bar", 10)
			"stone_wall":
				for course in 4:
					var y: float = 0.2 + course * 0.38
					var x: float = -1.8
					var row_i: int = 0
					while x < 1.78:
						var w: float = minf(kit._luck.randf_range(0.52, 0.92), 1.8 - x)
						var mat_name: String = "cut_stone" if (course + row_i) % 3 != 0 else "loose_rock"
						kit.stone(Vector3(x + w * 0.5, y, 0.0), Vector3(w * 0.49, 0.195, 0.36), mat_name, 0.82, 0.06)
						x += w
						row_i += 1
				kit.bar(Vector3(-1.85, 1.68, 0.0), Vector3(1.85, 1.68, 0.0), 0.78, 0.14, Y, "oak_beam", 0.012, "oak_end")
			"scaffold":
				for x: float in [-1.1, 1.1]:
					for z: float in [-0.55, 0.55]:
						kit.bar(Vector3(x, -0.2, z), Vector3(x, 3.6, z), 0.14, 0.14, X, "oak_beam", 0.014, "oak_end")
				for y: float in [1.4, 2.9]:
					for z: float in [-0.55, 0.55]:
						kit.bar(Vector3(-1.25, y, z), Vector3(1.25, y, z), 0.12, 0.12, Y, "oak_beam", 0.012, "oak_end")
					for bi in 4:
						var bz: float = -0.45 + bi * 0.3
						kit.bar(Vector3(-1.25, y + 0.09, bz), Vector3(1.25, y + 0.09, bz), 0.25, 0.05, Y, "oak_board", 0.008, "oak_end")
					kit.bar(Vector3(-1.08, y - 1.35, 0.58), Vector3(1.08, y - 0.05, 0.58), 0.09, 0.07, Z, "oak_beam", 0.01)
					kit.bar(Vector3(1.08, y - 1.35, -0.58), Vector3(-1.08, y - 0.05, -0.58), 0.09, 0.07, Z, "oak_beam", 0.01)
					for x: float in [-1.1, 1.1]:
						kit.hoop(Vector3(x, y, 0.55), Y, 0.11, 0.08, 0.025, "rope", 10)
						kit.hoop(Vector3(x, y, -0.55), Y, 0.11, 0.08, 0.025, "rope", 10)
			"banner":
				kit.bar(Vector3(0, -0.1, 0), Vector3(0, 3.2, 0), 0.11, 0.11, Z, "oak_beam", 0.014, "oak_end")
				kit.bar(Vector3(-0.55, 2.95, 0.08), Vector3(0.55, 2.95, 0.08), 0.07, 0.07, Y, "oak_beam", 0.01, "oak_end")
				kit.hoop(Vector3(0, 2.95, 0.03), Z, 0.09, 0.06, 0.02, "rope", 10)
			"brazier_pot":
				for i in 3:
					var ang: float = i * TAU / 3.0
					var foot := Vector3(cos(ang) * 0.52, 0.0, sin(ang) * 0.52)
					kit.pipe(foot, Vector3(0, 1.48, 0), 0.028, "iron_bar", 8)
				kit.turned(Vector3(0, 0.08, 0), Y, [Vector2(0, 0.28), Vector2(0.08, 0.34), Vector2(0.14, 0.32), Vector2(0.14, 0.0)], "embers", 14, 0.01)
				for i in 7:
					var ang: float = i * TAU / 7.0
					kit.stone(Vector3(cos(ang) * 0.36, 0.09, sin(ang) * 0.36), Vector3(0.11, 0.09, 0.1), "loose_rock", 0.4, 0.18, Basis(Y, ang), 3)
				kit.pipe(Vector3(0, 0.96, 0), Vector3(0, 1.45, 0), 0.016, "iron_bar", 6)
				kit.turned(Vector3(0, 0.48, 0), Y, [Vector2(0, 0.14), Vector2(0.06, 0.26), Vector2(0.2, 0.32), Vector2(0.38, 0.29), Vector2(0.46, 0.31), Vector2(0.46, 0.26), Vector2(0.38, 0.24)], "iron_plate", 18, 0.004)
				kit.hoop(Vector3(0, 0.68, 0), Y, 0.33, 0.04, 0.015, "iron_bar", 18)
			"chop_stump":
				kit.turned(Vector3(0, -0.05, 0), Y, [Vector2(0, 0.48), Vector2(0.14, 0.40), Vector2(0.45, 0.35), Vector2(0.56, 0.36), Vector2(0.56, 0.0)], "oak_beam", 16, 0.024)
				kit.turned(Vector3(0, 0.49, 0), Y, [Vector2(0, 0.34), Vector2(0.03, 0.34), Vector2(0.03, 0.0)], "oak_end", 16, 0.012)
			"rubble_pile":
				for i in 9:
					var ang: float = i * 2.3
					var dist: float = 0.12 + (i % 3) * 0.26
					var sz := Vector3(kit._luck.randf_range(0.18, 0.34), kit._luck.randf_range(0.12, 0.26), kit._luck.randf_range(0.16, 0.30))
					kit.stone(Vector3(cos(ang) * dist, sz.y * 0.55, sin(ang) * dist), sz, "loose_rock", 0.45, 0.2, Basis(Vector3(1, i, 0.5).normalized(), ang), 3)
				kit.bar(Vector3(-0.55, 0.18, 0.25), Vector3(0.48, 0.42, -0.18), 0.13, 0.12, Y, "oak_beam", 0.015, "oak_end")
			"river_boulders":
				for i in 6:
					var ang: float = i * 1.15
					var dist: float = 0.3 + i * 0.24
					var r: float = kit._luck.randf_range(0.32, 0.68)
					kit.stone(Vector3(cos(ang) * dist, r * 0.35, sin(ang) * dist * 0.7), Vector3(r, r * 0.62, r * 0.85), "loose_rock", 0.3, 0.22, Basis(Y, ang), 4)
			"incident_board", "order_board":
				for x: float in [-0.66, 0.66]:
					kit.bar(Vector3(x, -0.05, 0), Vector3(x, 1.90, 0), 0.11, 0.11, Z, "oak_beam", 0.012, "oak_end")
				kit.bar(Vector3(-0.84, 1.88, 0.04), Vector3(0.84, 1.88, 0.04), 0.16, 0.10, Y, "oak_beam", 0.010, "oak_end")
				for py: float in [1.10, 1.36, 1.62]:
					kit.bar(Vector3(-0.78, py, 0.06), Vector3(0.78, py, 0.06), 0.05, 0.25, Y, "oak_planks", 0.006, "oak_end")
				for rx: float in [-0.62, 0.62]:
					for ry: float in [1.06, 1.66]:
						kit.bar(Vector3(rx, ry, 0.088), Vector3(rx + (-0.09 if rx > 0 else 0.09), ry, 0.088), 0.04, 0.014, Z, "iron_bar", 0.0)
						kit.rivet(Vector3(rx, ry, 0.094), Z, "iron_bar", 0.013)
				if kind == "order_board":  # A letter from each buyer, none of them straight.
					for sheet: Array in [[-0.46, 1.26, -0.05], [0.02, 1.22, 0.03], [0.47, 1.27, 0.06]]:
						var lean := Vector3(sin(sheet[2]), cos(sheet[2]), 0) * 0.17
						var pinned := Vector3(sheet[0], sheet[1], 0.094)
						kit.bar(pinned - lean, pinned + lean, 0.26, 0.008, Z, "canvas", 0.0)
						kit.rivet(pinned + lean * 0.82 + Z * 0.006, Z, "iron_bar", 0.011)
			"distant_castle":
				# A ruined keep on its ridge: broken towers, a fallen wall and old repairs in oak.
				var luck := kit._luck
				# Courses of blocks laid along a line, as high as `tops` says at each point.
				var wall := func(from: Vector3, to: Vector3, tops: Array, deep: float) -> void:
					var length := from.distance_to(to)
					var along := (to - from) / length
					var turn := Basis(along, Vector3.UP, along.cross(Vector3.UP))
					var count := int(ceil(length / 1.7))
					for i in count:
						var f := (i + 0.5) / count * (tops.size() - 1)
						var top: float = lerpf(tops[int(f)], tops[mini(int(f) + 1, tops.size() - 1)], f - int(f)) + luck.randf_range(-0.9, 0.9)
						var y := 0.0
						while y < top:
							var out := luck.randf_range(-0.12, 0.12)
							kit.stone(from + along * (i + 0.5) * length / count + Vector3.UP * (y + 0.55) + turn.z * out, Vector3(length / count * 0.54, 0.6, deep / 2.0), "cut_stone", 0.9, 0.06, turn, 2)
							y += 1.08
				wall.call(Vector3(-6.5, 0, 4.0), Vector3(6.5, 0, 4.0), [12.0, 13.5, 8.0, 4.5, 10.5, 11.0], 2.0)
				wall.call(Vector3(-6.5, 0, -4.0), Vector3(6.5, 0, -4.0), [13.0, 14.0, 12.5, 13.0], 2.0)
				wall.call(Vector3(-6.5, 0, -4.0), Vector3(-6.5, 0, 4.0), [13.5, 12.0], 2.0)
				wall.call(Vector3(6.5, 0, -4.0), Vector3(6.5, 0, 4.0), [13.0, 9.0, 11.0], 2.0)
				wall.call(Vector3(9.0, 0, 0.5), Vector3(17.0, 0, -2.0), [7.0, 6.0, 2.5, 4.0, 1.0], 1.6)
				wall.call(Vector3(-9.0, 0, -0.5), Vector3(-15.0, 0, 3.0), [6.0, 5.0, 3.0], 1.6)
				# One tower stands, roofless and jagged. The other has fallen to half its height.
				for tower: Array in [[Vector3(-8.0, 0, -1.0), 2.7, 20.0], [Vector3(8.0, 0, 1.0), 2.9, 12.0]]:
					var at: Vector3 = tower[0]
					var radius: float = tower[1]
					var high: float = tower[2]
					kit.turned(at, Y, [Vector2(0, radius * 1.12), Vector2(1.5, radius), Vector2(high * 0.75, radius * 0.9), Vector2(high * 0.75, 0.0)], "cut_stone", 12, 0.12)
					for i in 11:
						var turn := TAU * i / 11.0
						var rise := high * 0.25 * clampf(0.5 + 0.6 * sin(turn + at.x) + luck.randf_range(-0.25, 0.25), 0.1, 1.0)
						kit.stone(at + Vector3(cos(turn) * radius * 0.72, high * 0.75 + rise / 2.0, sin(turn) * radius * 0.72), Vector3(0.85, rise / 2.0 + 0.3, 0.5), "cut_stone", 0.85, 0.1, Basis(Y, PI / 2.0 - turn), 2)
					# Dark window slits.
					for i in 3:
						kit.bar(at + Vector3(0, 4.0 + i * high * 0.2, radius * 0.9), at + Vector3(0, 5.4 + i * high * 0.2, radius * 0.9), 0.5, 0.35, Z, "iron_bar", 0.0)
				# Fallen blocks about the foot.
				for i in 40:
					var at := Vector3(luck.randf_range(-16, 17), 0.3, luck.randf_range(4.5, 8.0))
					var size := luck.randf_range(0.4, 1.4)
					kit.stone(at, Vector3(size, size * 0.6, size * 0.8), "loose_rock", 0.6, 0.18, Basis(Vector3(1, i % 3, 0.5).normalized(), i), 2)
				# Somebody has been shoring the breach up with timber.
				for x: float in [-2.5, 0.0, 2.5]:
					kit.bar(Vector3(x, 0, 5.6), Vector3(x, 8.5, 5.6), 0.45, 0.45, Z, "oak_beam", 0.06, "oak_end")
					kit.bar(Vector3(x, 0, 8.5), Vector3(x, 6.0, 5.6), 0.35, 0.35, Y, "oak_beam", 0.04, "oak_end")
				for y: float in [4.2, 8.2]:
					kit.bar(Vector3(-3.4, y, 5.8), Vector3(3.4, y, 5.8), 0.3, 0.3, Y, "oak_beam", 0.04, "oak_end")
					kit.bar(Vector3(-3.0, y + 0.25, 5.3), Vector3(3.0, y + 0.25, 5.3), 1.3, 0.14, Y, "oak_planks", 0.03, "oak_end")
			"travel_arch":
				for side: float in [-1.0, 1.0]:
					kit.bar(Vector3(side * 1.15, -0.05, 0.0), Vector3(side * 1.15, 2.75, 0.0), 0.24, 0.24, Z, "oak_beam", 0.015, "oak_end")
					kit.bar(Vector3(side * 1.10, 2.15, 0.0), Vector3(side * 0.55, 2.68, 0.0), 0.14, 0.14, Z, "oak_beam", 0.01)
					kit.hoop(Vector3(side * 1.15, 2.62, 0.0), Y, 0.16, 0.08, 0.02, "iron_bar", 8)
				kit.bar(Vector3(-1.42, 2.75, 0.0), Vector3(1.42, 2.75, 0.0), 0.26, 0.24, Y, "oak_beam", 0.016, "oak_end")
				kit.bar(Vector3(-0.92, 3.16, 0.08), Vector3(0.92, 3.16, 0.08), 0.07, 0.52, Y, "oak_planks", 0.008, "oak_end")
				kit.pipe(Vector3(0.0, 2.38, 0.0), Vector3(0.0, 2.64, 0.0), 0.016, "iron_bar", 8)
				kit.turned(Vector3(0.0, 2.18, 0.0), Y, [Vector2(0, 0.07), Vector2(0.05, 0.11), Vector2(0.16, 0.09), Vector2(0.20, 0.0)], "embers", 10)
				kit.turned(Vector3(0.0, 2.36, 0.0), Y, [Vector2(0, 0.13), Vector2(0.06, 0.02)], "brass", 10)
			"scrap_stick":
				kit.bar(Vector3(-0.34, 0.05, -0.08), Vector3(0.32, 0.07, 0.10), 0.055, 0.050, Y, "oak_beam", 0.008, "oak_end")
				kit.bar(Vector3(-0.24, 0.06, 0.14), Vector3(0.28, 0.11, -0.12), 0.048, 0.044, Y, "oak_beam", 0.008, "oak_end")
				kit.bar(Vector3(-0.18, 0.04, -0.18), Vector3(0.20, 0.06, 0.18), 0.040, 0.038, Y, "oak_beam", 0.006, "oak_end")
			"scrap_flint":
				kit.stone(Vector3(-0.12, 0.09, -0.05), Vector3(0.14, 0.10, 0.12), "loose_rock", 0.45, 0.22, Basis.IDENTITY, 3)
				kit.stone(Vector3(0.13, 0.07, 0.08), Vector3(0.11, 0.08, 0.10), "cut_stone", 0.50, 0.20, Basis(Y, 0.8), 3)
				kit.stone(Vector3(0.0, 0.06, -0.16), Vector3(0.09, 0.07, 0.08), "loose_rock", 0.40, 0.24, Basis(Y, 1.7), 3)
			"scrap_fiber":
				for i in 5:
					var ang: float = i * TAU / 5.0
					var base := Vector3(cos(ang) * 0.08, 0.0, sin(ang) * 0.08)
					var tip := Vector3(cos(ang) * 0.22, 0.34 + float(i % 2) * 0.08, sin(ang) * 0.22)
					kit.bar(base, tip, 0.045, 0.025, Y, "rope", 0.005)
				kit.hoop(Vector3(0, 0.07, 0), Y, 0.11, 0.05, 0.015, "rope", 10)
			"scrap_pitch":
				kit.bar(Vector3(-0.22, 0.05, 0.0), Vector3(0.22, 0.08, 0.04), 0.10, 0.06, Y, "oak_beam", 0.008, "oak_end")
				kit.stone(Vector3(-0.04, 0.11, 0.02), Vector3(0.10, 0.08, 0.09), "brass", 0.25, 0.24, Basis.IDENTITY, 3)
				kit.stone(Vector3(0.10, 0.09, -0.05), Vector3(0.08, 0.06, 0.07), "embers", 0.25, 0.22, Basis.IDENTITY, 3)
			"rag_chute_canopy":
				kit.bar(Vector3(-0.78, 0.0, 0.0), Vector3(0.78, 0.0, 0.0), 0.06, 0.06, Y, "oak_beam", 0.006, "oak_end")
				kit.bar(Vector3(-0.82, 0.16, 0.0), Vector3(0.82, 0.16, 0.0), 1.05, 0.04, Y, "canvas", 0.008)
				for side: float in [-1.0, 1.0]:
					kit.pipe(Vector3(side * 0.72, 0.14, -0.42), Vector3(side * 0.28, -0.62, 0.0), 0.012, "rope", 6)
					kit.pipe(Vector3(side * 0.72, 0.14, 0.42), Vector3(side * 0.28, -0.62, 0.0), 0.012, "rope", 6)
		_made[key] = kit.build()
	return _made[key]


## First-person hand tool items: weathered forged goblin craftsmanship.
static func tool(kind: String) -> Mesh:
	var key := "tool:" + kind
	if not _made.has(key):
		_made[key] = baked("tool_" + kind, _tool.bind(kind))
	return _made[key]


## Two iron strips that hold a tool's head to its handle.
static func _langets(kit: Worn) -> void:
	for side: float in [-1.0, 1.0]:
		kit.strap(Vector3(side * 0.02, 0.245, 0), Vector3(side * 0.022, 0.135, 0), 0.022, X * side, 2, "iron_bar", 0.005)


## Rope crossed round the head of a tool made in a hurry.
static func _lashing(kit: Worn) -> void:
	for side: float in [-1.0, 1.0]:
		kit.here = Transform3D(Basis(X, side * 0.7), Vector3(0, 0.255, 0))
		kit.coil(Vector3(0, -0.02, 0), Vector3(0, 0.02, 0), 0.047, 0.0055, "rope", 14)
	kit.here = Transform3D.IDENTITY
	kit.coil(Vector3(0, 0.18, 0), Vector3(0, 0.215, 0), 0.025, 0.0055, "rope", 12)


const TOOLS := ["dig", "fill", "level", "ramp", "build", "axe", "dig_crude", "fill_crude", "axe_crude", "mallet", "torch_item"]


static func _tool(kind: String) -> Mesh:
	var kit := Worn.new(17 + hash(kind))
	# The handle: along y, 4 cm thick where hands hold it, and the same for every tool.
	if kind.ends_with("_crude"):
		kit.forged([Vector3(0.004, -0.31, 0), Vector3(-0.003, -0.12, 0.004), Vector3(0.003, 0.08, -0.003), Vector3(0, 0.3, 0)], [Vector2(0.023, 0.021), Vector2(0.02, 0.019), Vector2(0.021, 0.02), Vector2(0.022, 0.021)], Z, "oak_bark", 0.9)
	else:
		kit.forged([Vector3(0, -0.325, 0.004), Vector3(0, -0.305, 0.004), Vector3(0, -0.26, 0), Vector3(0, -0.1, -0.003), Vector3(0, 0.1, 0.002), Vector3(0, 0.22, 0), Vector3(0, 0.31, 0)],
				[Vector2(0.018, 0.022), Vector2(0.023, 0.028), Vector2(0.021, 0.024), Vector2(0.0195, 0.021), Vector2(0.0195, 0.021), Vector2(0.018, 0.022), Vector2(0.016, 0.021)], Z, "oak_beam", 0.75)
		# A strip of leather wound round the grip and tied off.
		kit.coil(Vector3(0, -0.165, 0), Vector3(0, -0.01, 0), 0.0225, 0.0042, "leather", 12)
		kit.coil(Vector3(0, -0.18, 0), Vector3(0, -0.166, 0), 0.0235, 0.0035, "rope", 12)
		kit.coil(Vector3(0, -0.008, 0), Vector3(0, 0.006, 0), 0.0235, 0.0035, "rope", 12)
	match kind:
		"dig":
			# A forged pick: a long point in front (-z), a chisel behind, and an eye the handle is wedged into.
			kit.forged([Vector3(0, 0.258, 0.055), Vector3(0, 0.264, 0.03), Vector3(0, 0.264, -0.03), Vector3(0, 0.258, -0.055)], [Vector2(0.024, 0.026), Vector2(0.035, 0.032), Vector2(0.035, 0.032), Vector2(0.024, 0.026)], Y, "iron_plate", 0.4)
			kit.forged([Vector3(0, 0.26, -0.05), Vector3(0, 0.25, -0.12), Vector3(0, 0.222, -0.2), Vector3(0, 0.18, -0.27), Vector3(0, 0.137, -0.325), Vector3(0, 0.125, -0.338)],
					[Vector2(0.022, 0.024), Vector2(0.019, 0.02), Vector2(0.016, 0.017), Vector2(0.012, 0.013), Vector2(0.006, 0.006), Vector2(0.002, 0.002)], Y, "iron_plate", 0.5, 0.0, 0.0, 1.0)
			kit.forged([Vector3(0, 0.26, 0.05), Vector3(0, 0.248, 0.12), Vector3(0, 0.222, 0.185), Vector3(0, 0.185, 0.235), Vector3(0, 0.172, 0.25)],
					[Vector2(0.022, 0.024), Vector2(0.02, 0.019), Vector2(0.025, 0.013), Vector2(0.033, 0.006), Vector2(0.035, 0.0015)], Y, "iron_plate", 0.45, 0.0, 0.0, 1.0)
			_langets(kit)
			kit.bar(Vector3(0, 0.3, -0.016), Vector3(0, 0.318, -0.016), 0.022, 0.007, Z, "iron_ingot", 0.0)
		"fill":
			# A beaten blade, dished towards the front (-z), on a riveted socket.
			kit.forged([Vector3(0, 0.15, 0), Vector3(0, 0.2, 0), Vector3(0, 0.29, -0.006), Vector3(0, 0.34, -0.014)], [Vector2(0.024, 0.026), Vector2(0.026, 0.028), Vector2(0.027, 0.023), Vector2(0.02, 0.008)], Z, "iron_plate", 0.8)
			kit.forged([Vector3(0, 0.275, -0.016), Vector3(0, 0.285, -0.018), Vector3(0, 0.34, -0.022), Vector3(0, 0.4, -0.026), Vector3(0, 0.455, -0.03), Vector3(0, 0.495, -0.034), Vector3(0, 0.515, -0.037)],
					[Vector2(0.092, 0.004), Vector2(0.101, 0.0045), Vector2(0.105, 0.004), Vector2(0.104, 0.0038), Vector2(0.098, 0.0032), Vector2(0.084, 0.0025), Vector2(0.07, 0.001)], Z, "iron_plate", 0.35, 0.045, -0.03, 1.0)
			for side: float in [-1.0, 1.0]:
				# The rolled treads that a boot pushes on.
				kit.pipe(Vector3(side * 0.03, 0.279, -0.016), Vector3(side * 0.1, 0.281, -0.04), 0.0085, "iron_bar", 8)
				for y: float in [0.185, 0.245]:
					kit.rivet(Vector3(side * 0.025, y, 0), X * side, "iron_bar", 0.008)
		"level":
			kit.bar(Vector3(-0.27, 0.27, 0), Vector3(0.27, 0.27, 0), 0.048, 0.044, Y, "iron_bar", 0.003)
			for x: float in [-0.22, -0.11, 0.0, 0.11, 0.22]:
				kit.forged([Vector3(x, 0.28, 0.005), Vector3(x, 0.26, -0.035), Vector3(x, 0.19, -0.065), Vector3(x, 0.125, -0.075)], [Vector2(0.012, 0.011), Vector2(0.011, 0.01), Vector2(0.009, 0.008), Vector2(0.004, 0.003)], X, "iron_bar", 0.6, 0.0, 0.0, 1.0)
			kit.bar(Vector3(-0.18, 0.27, 0.0), Vector3(0.0, 0.16, 0.0), 0.022, 0.018, Z, "iron_bar", 0.0)
			kit.bar(Vector3(0.18, 0.27, 0.0), Vector3(0.0, 0.16, 0.0), 0.022, 0.018, Z, "iron_bar", 0.0)
		"ramp":
			kit.bar(Vector3(0, 0.27, -0.16), Vector3(0, 0.27, 0.16), 0.145, 0.145, Y, "oak_beam", 0.008, "oak_end")
			for z: float in [-0.14, 0.0, 0.14]:
				kit.hoop(Vector3(0, 0.27, z), Z, 0.082, 0.034, 0.015, "iron_bar", 12)
			kit.rivet(Vector3(0.085, 0.27, 0.14), X, "brass", 0.012)
		"build":
			# A heavy wrench: a fixed jaw over a sliding one, both open to the front (-z), and a brass screw to set it.
			kit.forged([Vector3(0, 0.16, 0), Vector3(0, 0.2, 0), Vector3(0, 0.27, 0.004), Vector3(0, 0.31, 0.0)], [Vector2(0.022, 0.024), Vector2(0.027, 0.032), Vector2(0.029, 0.04), Vector2(0.027, 0.03)], Z, "iron_plate", 0.45)
			kit.forged([Vector3(0, 0.3, 0.045), Vector3(0, 0.306, 0), Vector3(0, 0.305, -0.07), Vector3(0, 0.292, -0.13), Vector3(0, 0.276, -0.165)], [Vector2(0.024, 0.02), Vector2(0.031, 0.027), Vector2(0.03, 0.023), Vector2(0.027, 0.02), Vector2(0.024, 0.011)], Y, "iron_plate", 0.4, 0.0, 0.0, 0.8)
			kit.forged([Vector3(0, 0.2, 0.03), Vector3(0, 0.198, -0.04), Vector3(0, 0.2, -0.1), Vector3(0, 0.208, -0.15)], [Vector2(0.026, 0.018), Vector2(0.029, 0.021), Vector2(0.027, 0.017), Vector2(0.024, 0.009)], Y, "iron_bar", 0.4, 0.0, 0.0, 0.8)
			kit.turned(Vector3(0, 0.235, 0.055), Y, [Vector2(0, 0.012), Vector2(0.002, 0.024), Vector2(0.026, 0.024), Vector2(0.028, 0.0)], "brass", 12)
			for side: float in [-1.0, 1.0]:
				kit.rivet(Vector3(side * 0.028, 0.25, 0), X * side, "iron_bar", 0.011)
		"axe":
			# A bearded felling axe: a square poll behind (+z), and a wide bright edge in front (-z).
			kit.forged([Vector3(0, 0.258, 0.06), Vector3(0, 0.258, 0.05), Vector3(0, 0.258, 0.0), Vector3(0, 0.256, -0.05), Vector3(0, 0.25, -0.11), Vector3(0, 0.236, -0.17), Vector3(0, 0.226, -0.22), Vector3(0, 0.22, -0.255), Vector3(0, 0.219, -0.264)],
					[Vector2(0.028, 0.024), Vector2(0.034, 0.029), Vector2(0.035, 0.031), Vector2(0.032, 0.022), Vector2(0.04, 0.013), Vector2(0.066, 0.009), Vector2(0.095, 0.006), Vector2(0.113, 0.0028), Vector2(0.116, 0.0008)], X, "iron_plate", 0.4, 0.05, 0.0, 1.0)
			_langets(kit)
			kit.bar(Vector3(0, 0.298, 0), Vector3(0, 0.318, 0), 0.007, 0.03, Z, "iron_ingot", 0.0)
		"dig_crude":
			# A flint point, chipped to shape and tied to a stick.
			kit.forged([Vector3(0, 0.255, 0.09), Vector3(0, 0.262, 0.05), Vector3(0, 0.262, -0.05), Vector3(0, 0.25, -0.15), Vector3(0, 0.222, -0.24), Vector3(0, 0.205, -0.275)],
					[Vector2(0.02, 0.018), Vector2(0.036, 0.034), Vector2(0.04, 0.036), Vector2(0.033, 0.029), Vector2(0.016, 0.014), Vector2(0.003, 0.003)], Y, "cut_stone", 0.85, 0.0, 0.0, 1.0)
			_lashing(kit)
		"fill_crude":
			kit.forged([Vector3(0, 0.2, -0.014), Vector3(0, 0.23, -0.017), Vector3(0, 0.34, -0.022), Vector3(0, 0.45, -0.03), Vector3(0, 0.5, -0.035)],
					[Vector2(0.06, 0.012), Vector2(0.09, 0.013), Vector2(0.095, 0.012), Vector2(0.085, 0.009), Vector2(0.06, 0.003)], Z, "oak_board", 0.4, 0.03, -0.014, 0.7)
			for y: float in [0.235, 0.285]:
				kit.coil(Vector3(0, y - 0.014, -0.006), Vector3(0, y + 0.014, -0.006), 0.03, 0.0055, "rope", 12)
		"axe_crude":
			kit.forged([Vector3(0, 0.25, 0.07), Vector3(0, 0.25, 0.03), Vector3(0, 0.25, -0.04), Vector3(0, 0.244, -0.12), Vector3(0, 0.238, -0.18), Vector3(0, 0.236, -0.2)],
					[Vector2(0.026, 0.02), Vector2(0.04, 0.032), Vector2(0.05, 0.034), Vector2(0.066, 0.024), Vector2(0.08, 0.01), Vector2(0.082, 0.002)], X, "cut_stone", 0.75, 0.04, 0.0, 1.0)
			_lashing(kit)
		"mallet":
			# A block of oak, bound with leather, with the handle wedged through it.
			kit.bar(Vector3(0, 0.26, -0.15), Vector3(0, 0.26, 0.15), 0.126, 0.13, Y, "oak_beam", 0.008, "oak_end")
			for z: float in [-0.1, 0.1]:
				kit.band(Vector3(0, 0.26, z), Z, Y, 0.126, 0.13, 0.034, "leather")
			kit.bar(Vector3(0, 0.3, 0), Vector3(0, 0.338, 0), 0.03, 0.034, Z, "oak_beam", 0.002, "oak_end")
		"torch_item":
			kit.hoop(Vector3(0, 0.24, 0), Y, 0.055, 0.08, 0.022, "rope", 10)
			kit.turned(Vector3(0, 0.26, 0), Y, [Vector2(0, 0.055), Vector2(0.08, 0.085), Vector2(0.18, 0.045), Vector2(0.24, 0.0)], "embers", 10, 0.012)
	return kit.build()


## Soft low-poly organic puff mesh for smoke, steam and waterfall mist particles.
static func smoke_puff() -> Mesh:
	var key := "fx:smoke_puff"
	if not _made.has(key):
		var kit := Worn.new(911)
		kit.stone(Vector3.ZERO, Vector3(0.28, 0.22, 0.26), "canvas", 0.05, 0.25, Basis.IDENTITY, 3)
		_made[key] = kit.build()
	return _made[key]
