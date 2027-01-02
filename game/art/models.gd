class_name Models
## What each part looks like. Every model fits the box that the rules give the part,
## so collision and building stay the same. To use a model made elsewhere instead,
## save it as res://art/models/<kind>.glb at the same size.

const FILE := "res://art/models/%s.glb"
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

static var _made: Dictionary = {}


static func part(kind: String, size: Vector3, silk := false) -> Mesh:
	var key := [kind, size, silk]
	if not _made.has(key):
		_made[key] = _imported(kind) if ResourceLoader.exists(FILE % kind) else _model(kind, size, silk)
	return _made[key]


## A 1.3 m goblin, standing on the origin and facing -Z as the player does. `kind` is from GoblinBody.KINDS.
static func goblin(kind := GoblinBody.PLAIN) -> Mesh:
	if not _made.has(kind):
		_made[kind] = _imported(kind)
	return _made[kind]


static func has(kind: String) -> bool:
	return ResourceLoader.exists(FILE % kind) or kind in ["beam", "deck", "hinge", "ram", "winch", "wheel", "miner", "crusher", "smelter", "chest", "bin", "pulley", "clutch", "sheave", "gear", "bevel", "shaft", "joint", "lever", "trip", "governor", "linkage", "timer", "torch", "post_lantern", "work_lamp", "hopper", "chute", "slat_belt", "tipper", "workbench", "kiln", "anvil", "sawmill", "trip_hammer", "ladder", "stairs", "guardrail", "slime_pad", "camp_bell", "soup_cauldron", "windmill", "pump", "water_pipe", "steam_engine", "cam_hammer", "crushing_rollers", "bellows", "blast_furnace", "runic_relay", "rail", "cart", "dock", "hauler"]


static func _imported(kind: String) -> Mesh:
	var scene: Node = load(FILE % kind).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = found[0].mesh if not found.is_empty() else null
	scene.free()
	return mesh


static func _model(kind: String, size: Vector3, silk: bool) -> Mesh:
	var kit := Shapes.new(hash(kind) + int(size.x * 10.0) + int(size.z * 100.0))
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
	return kit.build()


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
	if kind == "hauler":
		if not _made.has("hauler_bed"):
			var frame := Shapes.new(hash(kind))
			_hauler_bed(frame)
			_made.hauler_bed = frame.build()
		return [_made.hauler_bed, null]  # Its wheels are in hauler_view.gd.
	if kind == "cart":
		if not _made.has("cart_bed"):
			var bed := Shapes.new(hash(kind))
			_cart_bed(bed)
			_made.cart_bed = bed.build()
		return [_made.cart_bed, null]  # Its wheels are in rails_view.gd.
	if not kind in ["winch", "clutch", "lever", "trip", "linkage", "timer", "windmill", "dock"] or ResourceLoader.exists(FILE % kind):
		return []
	var key := ["halves", kind, silk, size]
	if not _made.has(key):
		var still := Shapes.new(hash(kind))
		var moving := Shapes.new(hash(kind) + 1)
		if kind == "winch":
			_winch_frame(still)
			_winch_drum(moving, "spider_silk" if silk else "rope")
		elif kind == "clutch":
			_clutch_frame(still)
			_clutch_lever(moving)
		elif kind == "dock":
			_dock_post(still)
			_dock_jaws(moving)
		elif kind == "windmill":
			_windmill_tower(still, size)
			_windmill_sails(moving, Vector3.ZERO)
		else:
			_logic_frame(still, kind)
			_logic_arm(moving, kind)
		_made[key] = [still.build(), moving.build()]
	return _made[key]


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


static func _winch_frame(kit: Shapes) -> void:
	for z: float in [-0.25, 0.25]:
		kit.bar(Vector3(-0.3, -0.255, z), Vector3(0.3, -0.255, z), 0.09, 0.09, Y, "oak_beam", 0.006, "oak_end")
		kit.bar(Vector3(-0.22, -0.22, z), Vector3(-0.02, 0.27, z), 0.07, 0.08, X, "oak_beam", 0.005, "oak_end")
		kit.bar(Vector3(0.22, -0.22, z), Vector3(0.02, 0.27, z), 0.07, 0.08, X, "oak_beam", 0.005, "oak_end")
		kit.turned(Vector3(0, 0.02, z - 0.045), Z, [Vector2(0, 0), Vector2(0, 0.075), Vector2(0.09, 0.075), Vector2(0.09, 0)], "iron_plate", 16)
	for x: float in [-0.24, 0.24]:
		kit.bar(Vector3(x, -0.25, -0.29), Vector3(x, -0.25, 0.29), 0.08, 0.07, Y, "oak_beam", 0.005, "oak_end")


## Everything on a winch that turns about z, through (0, 0.02, 0), with a crank on each end.
static func _winch_drum(kit: Shapes, rope: String) -> void:
	kit.pipe(Vector3(0, 0.02, -0.33), Vector3(0, 0.02, 0.33), 0.028, "iron_bar")
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(0, 0.02, side * 0.32), Vector3(0, 0.02 + side * 0.2, side * 0.32), 0.045, 0.02, Z, "iron_bar", 0.0)
		kit.pipe(Vector3(0, 0.02 + side * 0.19, side * 0.32), Vector3(0, 0.02 + side * 0.19, side * 0.45), 0.02, "oak_board")
	# Turns of rope, with each coil standing proud of the last.
	var coils: Array[Vector2] = [Vector2(0, 0.06)]
	for i in 9:
		coils.append_array([Vector2(0.002 + i * 0.033, 0.145), Vector2(0.011 + i * 0.033, 0.158), Vector2(0.022 + i * 0.033, 0.158), Vector2(0.031 + i * 0.033, 0.145)])
	coils.append(Vector2(0.3, 0.06))
	kit.turned(Vector3(0, 0.02, -0.15), Z, coils, rope, 28)
	for z: float in [-0.17, 0.15]:
		kit.turned(Vector3(0, 0.02, z), Z, [Vector2(0, 0), Vector2(0, 0.2), Vector2(0.025, 0.2), Vector2(0.025, 0)], "oak_board", 24, 0.003)
		kit.hoop(Vector3(0, 0.02, z + 0.0125), Z, 0.206, 0.028, 0.008, "iron_bar", 24)
	_gear(kit, Vector3(0, 0.02, 0.2), Z, 0.15, 0.025, 16)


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


## A waterwheel that turns about z.
static func _wheel(kit: Shapes) -> void:
	var spokes := 8
	kit.turned(-Z * 0.25, Z, [Vector2(0, 0), Vector2(0, 0.05), Vector2(0.03, 0.055), Vector2(0.47, 0.055), Vector2(0.5, 0.05), Vector2(0.5, 0)], "iron_bar", 16)
	kit.turned(-Z * 0.21, Z, [Vector2(0, 0.05), Vector2(0, 0.13), Vector2(0.02, 0.14), Vector2(0.4, 0.14), Vector2(0.42, 0.13), Vector2(0.42, 0.05)], "oak_beam", 16, 0.003)
	for z: float in [-0.18, 0.18]:
		kit.hoop(Vector3(0, 0, z), Z, 0.15, 0.04, 0.015, "copper_plate")
		for i in spokes:
			var angle := i * TAU / spokes
			var out := Vector3(cos(angle), sin(angle), 0)
			var to := Z * z
			kit.bar(out * 0.12 + to, out * 0.64 + to, 0.065, 0.05, Z, "oak_beam", 0.005, "oak_end")
			# The rim is made of curved boards, butted together over each spoke.
			var next := Vector3(cos(angle + TAU / spokes), sin(angle + TAU / spokes), 0)
			var mid := (out + next).normalized()
			kit.bar(out * 0.615 + to, mid * 0.625 + to, 0.05, 0.1, mid, "oak_board", 0.003)
			kit.bar(mid * 0.625 + to, next * 0.615 + to, 0.05, 0.1, mid, "oak_board", 0.003)
			kit.rivet(out * 0.6 + to + Z * signf(z) * 0.026, Z * signf(z), "iron_bar", 0.016)
			kit.rivet(mid * 0.61 + to + Z * signf(z) * 0.026, Z * signf(z), "iron_bar", 0.016)
	# Paddles across both rims.
	for i in 16:
		var angle := (i + 0.5) * TAU / 16
		var out := Vector3(cos(angle), sin(angle), 0)
		kit.bar(out * 0.66 - Z * 0.24, out * 0.66 + Z * 0.24, 0.16, 0.022, out.cross(Z), "oak_board", 0.004, "oak_end")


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


static func _crusher(kit: Shapes) -> void:
	# A dry-stone plinth in two courses.
	for course in 2:
		for side in 4:
			for i in 2:
				var along := -0.24 + i * 0.5 + (0.0 if course == 0 else -0.06 + i * 0.05)
				var turn := Basis(Y, side * PI / 2)
				kit.stone(turn * Vector3(along, -0.41 + course * 0.17, 0.39), Vector3(0.235, 0.085, 0.1), "loose_rock", 0.75, 0.09, turn)
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.2, 0.2]:
			kit.bar(Vector3(x, -0.18, z), Vector3(x, 0.22, z), 0.1, 0.09, X, "oak_beam", 0.007, "oak_end")
		kit.bar(Vector3(x, 0.03, -0.36), Vector3(x, 0.03, 0.36), 0.09, 0.14, Y, "iron_plate", 0.003)
	for z: float in [-0.145, 0.145]:
		kit.pipe(Vector3(-0.49, 0.03, z), Vector3(0.49, 0.03, z), 0.035, "iron_bar")
		kit.turned(Vector3(-0.35, 0.03, z), X, [Vector2(0, 0), Vector2(0, 0.12), Vector2(0.7, 0.12), Vector2(0.7, 0)], "iron_ingot", 20)
		for i in 9:
			for j in 7:
				var angle := (i + (j % 2) * 0.5) * TAU / 9
				var out := Vector3(0, cos(angle), sin(angle))
				kit.turned(Vector3(-0.3 + j * 0.1, 0.03, z) + out * 0.115, out, [Vector2(0, 0.022), Vector2(0.026, 0.008), Vector2(0.028, 0)], "iron_bar", 5)
	_gear(kit, Vector3(0.465, 0.03, -0.145), X, 0.125, 0.04, 12)
	_gear(kit, Vector3(0.465, 0.03, 0.145), X, 0.125, 0.04, 12)
	# A funnel of boards that feeds the rollers.
	for side in 4:
		var turn := Basis(Y, side * PI / 2)
		for i in 4:
			var low := -0.15 + i * 0.1
			var high := -0.33 + i * 0.22
			kit.bar(turn * Vector3(low, 0.17, 0.2), turn * Vector3(high, 0.48, 0.4), 0.2, 0.025 + i % 2 * 0.008, turn * Vector3(0, 0.5, -1), "oak_board", 0.003, "oak_end")
		kit.bar(turn * Vector3(-0.41, 0.42, 0.395), turn * Vector3(0.41, 0.42, 0.395), 0.05, 0.02, turn * Z, "iron_bar", 0.0)


static func _smelter(kit: Shapes) -> void:
	for i in 9:
		var angle := i * TAU / 9
		var out := Vector3(cos(angle), 0, sin(angle))
		kit.stone(out * 0.37 - Y * 0.42, Vector3(0.11, 0.08, 0.145), "loose_rock", 0.6, 0.1, Basis(Y, -angle))
	# A bottle-shaped brick furnace.
	kit.turned(Vector3(0, -0.42, 0), Y, [Vector2(0, 0.41), Vector2(0.3, 0.42), Vector2(0.45, 0.37), Vector2(0.58, 0.27), Vector2(0.68, 0.19), Vector2(0.9, 0.16), Vector2(0.9, 0.11), Vector2(0.7, 0.1)], "furnace_brick", 32, 0.006)
	kit.hoop(Vector3(0, -0.08, 0), Y, 0.432, 0.055, 0.03, "iron_bar", 32)
	kit.hoop(Vector3(0, 0.25, 0), Y, 0.2, 0.05, 0.02, "iron_bar", 24)
	for i in 10:
		var out := Vector3(cos(i * TAU / 10), 0, sin(i * TAU / 10))
		kit.rivet(Vector3(0, -0.08, 0) + out * 0.43, out)
	# The fire mouth, ringed with stones.
	kit.turned(Vector3(0, -0.24, 0.385), Z, [Vector2(0, 0.14), Vector2(0.035, 0.12), Vector2(0.025, 0)], "embers", 18)
	for i in 9:
		var angle := PI * (i / 8.0 * 1.25 - 0.125)
		var out := Vector3(cos(angle), sin(angle), 0)
		kit.stone(Vector3(0, -0.24, 0.425) + out * 0.155, Vector3(0.032, 0.035, 0.05), "loose_rock", 0.6, 0.1, Basis(Z, angle - PI / 2), 3)
	kit.bar(Vector3(-0.17, -0.4, 0.44), Vector3(0.17, -0.4, 0.44), 0.11, 0.05, Y, "iron_plate", 0.002)
	kit.turned(Vector3(0, 0.42, 0), Y, [Vector2(0, 0.17), Vector2(0, 0.2), Vector2(0.06, 0.19), Vector2(0.06, 0.12)], "copper_plate", 24)


static func _chest(kit: Shapes, size: Vector3) -> void:
	var half := size / 2
	var lid := half.y - 0.3
	for side in 4:
		var turn := Basis(Y, side * PI / 2)
		for i in 2:
			var y := -half.y + 0.06 + (lid + half.y - 0.06) * (i + 0.5) / 2
			kit.bar(turn * Vector3(-half.x + 0.05, y, half.z - 0.07), turn * Vector3(half.x - 0.05, y, half.z - 0.07), (lid + half.y - 0.06) / 2 - 0.006, 0.05, turn * Z, "oak_board", 0.005, "oak_end")
		kit.bar(turn * Vector3(half.x - 0.06, -half.y, half.z - 0.06), turn * Vector3(half.x - 0.06, lid, half.z - 0.06), 0.1, 0.1, turn * Z, "iron_bar", 0.003)
	kit.bar(Vector3(-half.x + 0.06, -half.y + 0.09, 0), Vector3(half.x - 0.06, -half.y + 0.09, 0), size.z - 0.12, 0.03, Y, "oak_board", 0.003)
	# A barrel-topped lid of boards, bound with brass.
	var staves := 9
	var point := func(i: float, out: float) -> Vector3:
		var angle: float = PI * i / staves
		return Vector3(0, lid + sin(angle) * (0.27 + out), cos(angle) * (half.z - 0.04 + out))
	for i in staves:
		var middle: Vector3 = (point.call(i, 0.0) + point.call(i + 1, 0.0)) / 2
		var wide: float = point.call(i, 0.0).distance_to(point.call(i + 1, 0.0))
		var out: Vector3 = (point.call(i + 1, 0.0) - point.call(i, 0.0)).cross(X)
		if out.y < 0.0 and middle.y > lid + 0.1:
			out = -out
		kit.bar(middle - X * (half.x - 0.03), middle + X * (half.x - 0.03), wide + 0.006, 0.035, out, "oak_board", 0.004, "oak_end")
		for x: float in [-0.34, 0.0, 0.34]:
			kit.bar(point.call(i, 0.022) + X * x, point.call(i + 1, 0.022) + X * x, 0.07, 0.012, out, "brass", 0.0)
			kit.rivet(middle + X * x + (middle - Vector3(0, lid, 0)).normalized() * 0.028, middle - Vector3(0, lid, 0), "brass", 0.012)
	for x: float in [-half.x + 0.04, half.x - 0.04]:
		for i in 3:
			var high := 0.05 + i * 0.085
			var reach := sqrt(maxf(0.0, 1.0 - pow(high / 0.27, 2.0))) * (half.z - 0.06)
			kit.bar(Vector3(x, lid + high - 0.01, -reach), Vector3(x, lid + high - 0.01, reach), 0.1, 0.03, X, "oak_board", 0.003)
	kit.bar(Vector3(0, lid - 0.12, half.z - 0.025), Vector3(0, lid + 0.04, half.z - 0.025), 0.14, 0.03, Z, "brass", 0.002)
	kit.turned(Vector3(0, lid - 0.05, half.z - 0.012), Z, [Vector2(0, 0.03), Vector2(0.012, 0.025), Vector2(0.004, 0.012), Vector2(0.002, 0)], "iron_bar", 12)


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


## U-shaped gravity chute lined with battered iron (fits len x 0.35 x 0.6).
static func _chute(kit: Shapes, size: Vector3) -> void:
	var hx := maxf(size.x * 0.5 - 0.03, 0.15)
	kit.bar(Vector3(-hx, -0.11, 0), Vector3(hx, -0.11, 0), 0.42, 0.04, Y, "iron_plate", 0.003)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-hx, 0.01, side * 0.23), Vector3(hx, 0.01, side * 0.23), 0.055, 0.22, Y, "oak_board", 0.004, "oak_end")
	var straps := maxi(2, roundi(size.x / 1.1) + 1)
	for i in straps:
		var x := lerpf(-hx + 0.06, hx - 0.06, float(i) / float(maxi(1, straps - 1)))
		kit.bar(Vector3(x, -0.14, -0.26), Vector3(x, -0.14, 0.26), 0.05, 0.03, Y, "iron_bar")


## Powered slat-belt conveyor frame with end rollers and oak slats (fits len x 0.35 x 0.7).
static func _slat_belt(kit: Shapes, size: Vector3) -> void:
	var hx := maxf(size.x * 0.5 - 0.04, 0.2)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(-hx, 0.0, side * 0.28), Vector3(hx, 0.0, side * 0.28), 0.06, 0.20, Y, "oak_beam", 0.004, "oak_end")
	for end_x: float in [-hx + 0.10, hx - 0.10]:
		kit.turned(Vector3(end_x, 0.0, -0.26), Z, [Vector2(0, 0.095), Vector2(0.52, 0.095)], "iron_bar", 14)
	kit.bar(Vector3(-hx + 0.08, 0.05, 0), Vector3(hx - 0.08, 0.05, 0), 0.46, 0.03, Y, "leather", 0.0)
	var slats := maxi(3, roundi(size.x / 0.35))
	for i in slats:
		var x := lerpf(-hx + 0.12, hx - 0.12, float(i) / float(maxi(1, slats - 1)))
		kit.bar(Vector3(x, 0.085, -0.22), Vector3(x, 0.085, 0.22), 0.055, 0.025, Y, "oak_board", 0.002)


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
		var kit := Shapes.new(hash(name))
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


static func _workbench(kit: Shapes, size: Vector3) -> void:
	var hx: float = size.x * 0.5 - 0.08
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5 - 0.06
	for i in 4:
		var pz: float = lerpf(-hz + 0.08, hz - 0.08, float(i) / 3.0)
		kit.bar(Vector3(-hx, hy - 0.12, pz), Vector3(hx, hy - 0.12, pz), 0.18, 0.07, Y, "oak_board", 0.006, "oak_end")
	for x: float in [-hx + 0.10, hx - 0.10]:
		for z: float in [-hz + 0.10, hz - 0.10]:
			kit.bar(Vector3(x, -hy, z), Vector3(x, hy - 0.14, z), 0.10, 0.10, X, "oak_beam", 0.008, "oak_end")
		kit.bar(Vector3(x, -hy + 0.20, -hz + 0.08), Vector3(x, -hy + 0.20, hz - 0.08), 0.08, 0.07, Y, "oak_beam", 0.006, "oak_end")
	kit.bar(Vector3(-hx + 0.12, -hy + 0.22, 0.0), Vector3(hx - 0.12, -hy + 0.22, 0.0), 0.36, 0.04, Y, "oak_board", 0.004, "oak_end")
	kit.hoop(Vector3(-0.34, hy - 0.05, 0.0), Y, 0.14, 0.06, 0.03, "rope", 12)
	kit.bar(Vector3(0.28, hy - 0.05, -0.05), Vector3(0.56, hy - 0.05, 0.06), 0.03, 0.03, Y, "oak_beam", 0.004, "oak_end")
	kit.stone(Vector3(0.54, hy - 0.03, 0.08), Vector3(0.06, 0.05, 0.09), "loose_rock", 0.3, 0.18, Basis.IDENTITY, 3)


static func _kiln(kit: Shapes, size: Vector3) -> void:
	var hy: float = size.y * 0.5
	kit.turned(Vector3(0, -hy, 0), Y, [
		Vector2(0.0, 0.56), Vector2(0.18, 0.57), Vector2(0.56, 0.52),
		Vector2(0.88, 0.38), Vector2(1.12, 0.20), Vector2(1.26, 0.16), Vector2(1.26, 0.09), Vector2(1.10, 0.09),
	], "loose_rock", 14, 0.025)
	kit.hoop(Vector3(0, -hy + 0.34, 0), Y, 0.55, 0.06, 0.022, "iron_bar", 14)
	kit.bar(Vector3(-0.22, -hy + 0.14, 0.44), Vector3(0.22, -hy + 0.14, 0.44), 0.18, 0.26, Y, "cut_stone", 0.01)
	kit.turned(Vector3(0, -hy + 0.04, 0.48), Y, [Vector2(0.0, 0.11), Vector2(0.18, 0.09), Vector2(0.22, 0.0)], "embers", 10)
	kit.hoop(Vector3(0, hy - 0.08, 0), Y, 0.18, 0.06, 0.022, "iron_bar", 12)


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
		var kit := Shapes.new(7)
		if kind == "iron_ingot":
			kit.bar(Vector3(-0.15, 0.05, 0), Vector3(0.15, 0.05, 0), 0.12, 0.08, Y, kind, 0.006)
			kit.bar(Vector3(-0.16, 0.02, 0), Vector3(0.16, 0.02, 0), 0.15, 0.04, Y, kind, 0.006)
		elif kind == "steel_ingot":
			kit.bar(Vector3(-0.16, 0.055, 0), Vector3(0.16, 0.055, 0), 0.13, 0.085, Y, "iron_plate", 0.004)
			kit.bar(Vector3(-0.17, 0.02, 0), Vector3(0.17, 0.02, 0), 0.16, 0.04, Y, "iron_plate", 0.004)
		else:
			kit.stone(Vector3(0, 0.1, 0), Vector3(0.16, 0.12, 0.14), kind, 0.3, 0.16)
			kit.stone(Vector3(0.14, 0.06, 0.08), Vector3(0.07, 0.06, 0.06), kind, 0.3, 0.16)
		_made[kind] = kit.build()
	return _made[kind]


## One metre of belt, rope or rod along z, from the origin. Lay lengths of it end to end.
static func run(kind: String) -> Mesh:
	if not _made.has(kind):
		var kit := Shapes.new(3)
		match kind:
			"belt":
				kit.bar(Vector3(0, 0, 0), Vector3(0, 0, 1), 0.34, 0.018, Y, "leather", 0.0)
				for x: float in [-0.2, 0.2]:
					kit.bar(Vector3(x, -0.02, 0), Vector3(x, -0.02, 1), 0.045, 0.11, Y, "oak_board", 0.003)
				for z: float in [0.17, 0.5, 0.83]:
					kit.pipe(Vector3(-0.2, -0.035, z), Vector3(0.2, -0.035, z), 0.025, "iron_bar", 10)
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
			"strap": kit.bar(Vector3.ZERO, Z, 0.07, 0.014, Y, "leather", 0.0)
			_: kit.turned(Vector3.ZERO, Z, [Vector2(0, 0.022), Vector2(1, 0.022)], kind, 10)
		_made[kind] = kit.build()
	return _made[kind]


## Small fittings that belts, ropes and hinges need: "belt_wheel" turns about x, "lace" joins
## the ends of a belt and shows that it runs, "hook" hangs from a rope, "bolt" locks a hinge.
static func fitting(kind: String) -> Mesh:
	if not _made.has(kind):
		var kit := Shapes.new(5)
		match kind:
			"belt_wheel":
				kit.turned(-X * 0.05, X, [Vector2(0, 0.03), Vector2(0, 0.16), Vector2(0.012, 0.16), Vector2(0.014, 0.14), Vector2(0.086, 0.14), Vector2(0.088, 0.16), Vector2(0.1, 0.16), Vector2(0.1, 0.03)], "oak_board", 24)
				for i in 4:
					var out := Basis(X, i * TAU / 4) * Y
					for side: float in [-1.0, 1.0]:
						kit.rivet(out * 0.09 + X * side * 0.05, X * side, "brass", 0.022)
				kit.pipe(-X * 0.08, X * 0.08, 0.025, "iron_bar")
			"lace": kit.bar(-Z * 0.05, Z * 0.05, 0.075, 0.024, Y, "brass", 0.0)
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
				kit.bar(Vector3(0.10, 0, 0.012), Vector3(0.36, 0, 0.012), 0.11, 0.012, Y, "canvas", 0.0)
				kit.bar(Vector3(0.20, 0, 0.016), Vector3(0.27, 0, 0.016), 0.112, 0.014, Y, "iron_bar", 0.0)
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
		_made[kind] = kit.build()
	return _made[kind]


## Decorative goblin worksite props built with the shared materials and Shapes kit.
static func prop(kind: String) -> Mesh:
	var key := "prop:" + kind
	if not _made.has(key):
		var kit := Shapes.new(11)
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
			"incident_board":
				for x: float in [-0.66, 0.66]:
					kit.bar(Vector3(x, -0.05, 0), Vector3(x, 1.90, 0), 0.11, 0.11, Z, "oak_beam", 0.012, "oak_end")
				kit.bar(Vector3(-0.84, 1.88, 0.04), Vector3(0.84, 1.88, 0.04), 0.16, 0.10, Y, "oak_beam", 0.010, "oak_end")
				for py: float in [1.10, 1.36, 1.62]:
					kit.bar(Vector3(-0.78, py, 0.06), Vector3(0.78, py, 0.06), 0.05, 0.25, Y, "oak_planks", 0.006, "oak_end")
				for rx: float in [-0.62, 0.62]:
					for ry: float in [1.06, 1.66]:
						kit.bar(Vector3(rx, ry, 0.088), Vector3(rx + (-0.09 if rx > 0 else 0.09), ry, 0.088), 0.04, 0.014, Z, "iron_bar", 0.0)
						kit.rivet(Vector3(rx, ry, 0.094), Z, "iron_bar", 0.013)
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
		var kit := Shapes.new(17 + hash(kind))
		# Crooked oak haft with swelled pommel, leather grip wrap and brass collar.
		kit.bar(Vector3(0, -0.28, 0), Vector3(0, 0.28, 0), 0.042, 0.042, Z, "oak_beam", 0.007, "oak_end")
		kit.turned(Vector3(0, -0.32, 0), Y, [Vector2(0, 0.014), Vector2(0.02, 0.032), Vector2(0.055, 0.030), Vector2(0.075, 0.022)], "oak_beam", 10, 0.002)
		kit.hoop(Vector3(0, -0.10, 0), Y, 0.029, 0.14, 0.006, "leather", 12)
		for ry: float in [-0.17, -0.03, 0.18]:
			kit.hoop(Vector3(0, ry, 0), Y, 0.032, 0.022, 0.007, "rope", 10)
		kit.hoop(Vector3(0, 0.22, 0), Y, 0.033, 0.045, 0.012, "brass", 12)
		match kind:
			"dig":
				# Forged curved double-ended pickaxe: primary long spike points forward (-Z).
				kit.bar(Vector3(0, 0.26, -0.06), Vector3(0, 0.26, 0.06), 0.078, 0.072, Y, "iron_plate", 0.003)
				kit.bar(Vector3(0, 0.25, -0.05), Vector3(0, 0.22, -0.19), 0.058, 0.046, X, "iron_bar", 0.003)
				kit.bar(Vector3(0, 0.22, -0.19), Vector3(0, 0.14, -0.31), 0.032, 0.024, X, "iron_bar", 0.002)
				kit.bar(Vector3(0, 0.25, 0.05), Vector3(0, 0.22, 0.16), 0.054, 0.040, X, "iron_bar", 0.003)
				kit.bar(Vector3(0, 0.22, 0.16), Vector3(0, 0.16, 0.24), 0.044, 0.018, X, "iron_bar", 0.002)
				kit.rivet(Vector3(0.039, 0.26, 0.0), X, "brass", 0.012)
				kit.rivet(Vector3(-0.039, 0.26, 0.0), -X, "brass", 0.012)
			"fill":
				# Dished iron shovel scoop concave forward (-Z).
				kit.bar(Vector3(0, 0.23, 0), Vector3(0, 0.32, -0.018), 0.072, 0.042, Z, "iron_plate", 0.002)
				kit.bar(Vector3(0, 0.29, -0.018), Vector3(0, 0.51, -0.036), 0.21, 0.022, Z, "iron_plate", 0.003)
				kit.bar(Vector3(-0.098, 0.30, -0.026), Vector3(-0.092, 0.49, -0.055), 0.024, 0.032, Z, "iron_bar", 0.002)
				kit.bar(Vector3(0.098, 0.30, -0.026), Vector3(0.092, 0.49, -0.055), 0.024, 0.032, Z, "iron_bar", 0.002)
				kit.bar(Vector3(-0.07, 0.50, -0.036), Vector3(0.07, 0.50, -0.036), 0.03, 0.022, Y, "iron_bar", 0.002)
				for rx: float in [-0.045, 0.045]:
					kit.rivet(Vector3(rx, 0.34, -0.032), -Z, "brass", 0.010)
			"level":
				kit.bar(Vector3(-0.27, 0.27, 0), Vector3(0.27, 0.27, 0), 0.048, 0.044, Y, "iron_bar", 0.003)
				for x: float in [-0.22, -0.11, 0.0, 0.11, 0.22]:
					kit.bar(Vector3(x, 0.27, 0), Vector3(x, 0.13, -0.08), 0.022, 0.020, Y, "iron_bar", 0.002)
				kit.bar(Vector3(-0.18, 0.27, 0.0), Vector3(0.0, 0.16, 0.0), 0.022, 0.018, Z, "iron_bar", 0.0)
				kit.bar(Vector3(0.18, 0.27, 0.0), Vector3(0.0, 0.16, 0.0), 0.022, 0.018, Z, "iron_bar", 0.0)
			"ramp":
				kit.bar(Vector3(0, 0.27, -0.16), Vector3(0, 0.27, 0.16), 0.145, 0.145, Y, "oak_beam", 0.008, "oak_end")
				for z: float in [-0.14, 0.0, 0.14]:
					kit.hoop(Vector3(0, 0.27, z), Z, 0.082, 0.034, 0.015, "iron_bar", 12)
				kit.rivet(Vector3(0.085, 0.27, 0.14), X, "brass", 0.012)
			"build":
				# Heavy goblin jaw-wrench with open jaws pointing forward (-Z) and brass adjuster behind (+Z).
				kit.bar(Vector3(0, 0.24, 0.09), Vector3(0, 0.24, -0.11), 0.078, 0.088, Y, "iron_plate", 0.003)
				kit.bar(Vector3(0, 0.29, -0.04), Vector3(0, 0.30, -0.18), 0.055, 0.036, Y, "iron_bar", 0.002)
				kit.bar(Vector3(0, 0.19, -0.06), Vector3(0, 0.19, -0.17), 0.055, 0.032, Y, "iron_bar", 0.002)
				kit.turned(Vector3(0, 0.21, 0.04), Y, [Vector2(0, 0.024), Vector2(0.06, 0.024), Vector2(0.06, 0.0)], "brass", 10)
			"axe":
				# Flared bearded chopping axe: poll behind (+Z), sharp cutting blade forward (-Z).
				kit.bar(Vector3(0, 0.26, 0.06), Vector3(0, 0.26, -0.06), 0.068, 0.068, Y, "iron_plate", 0.003)
				kit.bar(Vector3(0, 0.25, -0.05), Vector3(0, 0.23, -0.20), 0.038, 0.14, Y, "iron_bar", 0.003)
				kit.bar(Vector3(0, 0.22, -0.18), Vector3(0, 0.20, -0.26), 0.018, 0.22, Y, "iron_plate", 0.002)
				kit.bar(Vector3(0, 0.20, -0.25), Vector3(0, 0.19, -0.275), 0.010, 0.235, Y, "brass", 0.001)
			"dig_crude":
				kit.stone(Vector3(0, 0.26, -0.11), Vector3(0.05, 0.045, 0.16), "loose_rock", 0.35, 0.22, Basis.IDENTITY, 3)
				kit.stone(Vector3(0, 0.25, 0.08), Vector3(0.048, 0.042, 0.09), "loose_rock", 0.35, 0.20, Basis.IDENTITY, 3)
				kit.hoop(Vector3(0, 0.25, 0.0), X, 0.065, 0.04, 0.014, "rope", 10)
			"fill_crude":
				kit.bar(Vector3(0, 0.22, 0), Vector3(0, 0.49, -0.03), 0.19, 0.028, Z, "oak_board", 0.008, "oak_end")
				kit.hoop(Vector3(0, 0.24, 0), Y, 0.038, 0.04, 0.012, "rope", 10)
			"axe_crude":
				kit.stone(Vector3(0, 0.25, -0.12), Vector3(0.035, 0.095, 0.12), "loose_rock", 0.3, 0.22, Basis.IDENTITY, 3)
				kit.hoop(Vector3(0, 0.25, -0.01), X, 0.068, 0.042, 0.014, "rope", 10)
			"mallet":
				kit.bar(Vector3(0, 0.26, -0.14), Vector3(0, 0.26, 0.14), 0.13, 0.13, Y, "oak_beam", 0.01, "oak_end")
				kit.hoop(Vector3(0, 0.26, -0.10), Z, 0.072, 0.026, 0.012, "rope", 10)
				kit.hoop(Vector3(0, 0.26, 0.10), Z, 0.072, 0.026, 0.012, "rope", 10)
			"torch_item":
				kit.hoop(Vector3(0, 0.24, 0), Y, 0.055, 0.08, 0.022, "rope", 10)
				kit.turned(Vector3(0, 0.26, 0), Y, [Vector2(0, 0.055), Vector2(0.08, 0.085), Vector2(0.18, 0.045), Vector2(0.24, 0.0)], "embers", 10, 0.012)
		_made[key] = kit.build()
	return _made[key]


## Organic flared tree stump with root buttresses.
static func tree_stump(variant := 0) -> Mesh:
	var key := "tree_stump:%d" % variant
	if not _made.has(key):
		var kit := Shapes.new(301 + variant * 17)
		kit.turned(Vector3(0, -0.08, 0), Y, [Vector2(0, 0.56), Vector2(0.14, 0.42), Vector2(0.38, 0.34), Vector2(0.56, 0.35), Vector2(0.56, 0.0)], "oak_beam", 14, 0.028)
		kit.turned(Vector3(0, 0.47, 0), Y, [Vector2(0, 0.33), Vector2(0.02, 0.33), Vector2(0.02, 0.0)], "oak_end", 14, 0.012)
		for i in 4:
			var ang: float = i * TAU / 4.0 + kit._luck.randf_range(-0.35, 0.35)
			var out := Vector3(cos(ang), 0, sin(ang))
			kit.bar(out * 0.26 + Vector3(0, 0.24, 0), out * 0.72 + Vector3(0, -0.06, 0), 0.18, 0.16, Y, "oak_beam", 0.02, "oak_end")
		_made[key] = kit.build()
	return _made[key]


static func _foliage_material(kind: String) -> ShaderMaterial:
	var key := "mat:foliage:" + kind
	if not _made.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://art/foliage.gdshader")
		mat.set_shader_parameter("patches", load("res://art/textures/patches.jpg"))
		mat.set_shader_parameter("sprig", _sprig(kind))
		if kind == "pine":
			mat.set_shader_parameter("shade_color", Color(0.055, 0.085, 0.052))
			mat.set_shader_parameter("lit_color", Color(0.17, 0.22, 0.12))
		else:
			mat.set_shader_parameter("shade_color", Color(0.050, 0.072, 0.030))
			mat.set_shader_parameter("lit_color", Color(0.215, 0.245, 0.095))
		_made[key] = mat
	return _made[key]


static func _add_leaf_card(st: SurfaceTool, center: Vector3, normal_dir: Vector3, width: float, height: float, flex: float, shade: float, rng: RandomNumberGenerator) -> void:
	var n := normal_dir.normalized()
	var up := Vector3.UP if absf(n.y) < 0.92 else Vector3.RIGHT
	var right := up.cross(n).normalized().rotated(n, rng.randf_range(0.0, TAU))
	var fwd := n.cross(right).normalized()
	var hw := width * 0.5
	var hh := height * 0.5
	var p0 := center - right * hw - fwd * hh
	var p1 := center + right * hw - fwd * hh
	var p2 := center + right * hw + fwd * hh
	var p3 := center - right * hw + fwd * hh
	var col := Color(flex, shade, 0.0, 1.0)
	var verts: Array[Vector3] = [p0, p1, p2, p0, p2, p3]
	var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in 6:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])


## A spray of needles or leaves, drawn once: brightness in the color, its outline in the alpha.
## The stem runs from the left edge to the right.
static func _sprig(kind: String) -> ImageTexture:
	var key := "tex:sprig:" + kind
	if not _made.has(key):
		var size := 256
		var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.6, 0.6, 0.6, 0.0))
		var luck := RandomNumberGenerator.new()
		luck.seed = 97
		var dab := func(from: Vector2, to: Vector2, wide: float, light: float) -> void:
			var steps := maxi(1, int(from.distance_to(to)))
			for i in steps + 1:
				var f := float(i) / steps
				var at := from.lerp(to, f)
				var r := _sprig_width(kind, f, wide)
				for y in range(int(at.y - r), int(at.y + r) + 1):
					for x in range(int(at.x - r), int(at.x + r) + 1):
						if x >= 0 and y >= 0 and x < size and y < size and Vector2(x, y).distance_squared_to(at) <= r * r + 0.3:
							image.set_pixel(x, y, Color(light, light, light, 1.0))
		if kind == "pine":
			# Side twigs off one stem, shorter toward the tip, each thick with needles.
			for t in 13:
				var root := Vector2(14 + t * 17.5, 128)
				var reach := lerpf(104.0, 26.0, t / 12.0)
				for side: float in [-1.0, 1.0]:
					var end := root + Vector2(reach * 0.45, side * reach)
					for n in 26:
						var on := root.lerp(end, luck.randf())
						var needle := Vector2(luck.randf_range(0.2, 1.0), side * luck.randf_range(-0.5, 1.0)).normalized() * luck.randf_range(9.0, 17.0)
						dab.call(on, on + needle, 1.4, luck.randf_range(0.35, 1.0))
					dab.call(root, end, 1.6, 0.25)
			dab.call(Vector2(4, 128), Vector2(248, 128), 3.0, 0.2)
		else:
			for i in 130:  # Small leaves with gaps of sky between them.
				var at := Vector2(128, 128) + Vector2.from_angle(luck.randf() * TAU) * sqrt(luck.randf()) * 112.0
				var along := Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(6.0, 11.0)
				dab.call(at - along, at + along, 5.0, luck.randf_range(0.15, 1.0))
		image.generate_mipmaps()
		_made[key] = ImageTexture.create_from_image(image)
	return _made[key]


static func _sprig_width(kind: String, f: float, wide: float) -> float:
	return wide * maxf(0.2, sin(f * PI)) if kind == "oak" else wide


## A drooping conifer bough: two lengths of card from the trunk out to a hanging tip.
static func _add_bough(st: SurfaceTool, root: Vector3, out: Vector3, length: float, width: float, droop: float, roll: float, flex: float, shade: float) -> void:
	var side := out.cross(Vector3.UP).normalized().rotated(out, roll)
	var spine: Array[Vector3] = [root, root + out * length * 0.55 + Vector3.UP * (droop * 0.25), root + out * length + Vector3.DOWN * droop]
	var wides: Array[float] = [width * 0.7, width, width * 0.35]
	var up := side.cross(out).normalized()
	if up.y < 0.0:
		up = -up
	var normal := (up + out * 0.5).normalized()
	for i in 2:
		var u0 := i * 0.5
		var u1 := u0 + 0.5
		var corners: Array = [
			[spine[i] - side * wides[i] * 0.5, Vector2(u0, 0), i * 0.5], [spine[i + 1] - side * wides[i + 1] * 0.5, Vector2(u1, 0), (i + 1) * 0.5],
			[spine[i + 1] + side * wides[i + 1] * 0.5, Vector2(u1, 1), (i + 1) * 0.5], [spine[i] + side * wides[i] * 0.5, Vector2(u0, 1), i * 0.5]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(normal)
			st.set_color(Color(corners[k][2] * flex, shade, 0.0, 1.0))
			st.set_uv(corners[k][1])
			st.add_vertex(corners[k][0])


## Gnarled oak trunk, reaching limbs, and organic wind-swayed leaf card canopy.
static func oak_canopy(variant := 0) -> ArrayMesh:
	var key := "oak_canopy:%d" % variant
	if not _made.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 501 + variant * 31
		var kit := Shapes.new(501 + variant * 31)
		var lean := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22))
		var crown_base := Vector3(0, 3.0, 0) + lean
		kit.turned(Vector3(0, 0.35, 0), crown_base - Vector3(0, 0.35, 0), [Vector2(0, 0.36), Vector2(0.9, 0.29), Vector2(1.9, 0.25), Vector2(2.7, 0.20)], "oak_beam", 12, 0.024)
		var centers: Array[Vector3] = [crown_base + Vector3(0, 1.35, 0)]
		var limbs: int = 4
		for i in limbs:
			var ang: float = i * TAU / limbs + rng.randf_range(-0.35, 0.35)
			var reach: float = rng.randf_range(1.25, 1.85)
			var rise: float = rng.randf_range(0.75, 1.45)
			var tip := crown_base + Vector3(cos(ang) * reach, rise, sin(ang) * reach)
			kit.bar(crown_base + Vector3(0, -0.3, 0), tip, 0.20, 0.18, Y, "oak_beam", 0.022, "oak_end")
			centers.append(tip + Vector3(0, 0.35, 0))
		var mesh := kit.build()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var crown_origin := crown_base + Vector3(0, 1.0, 0)
		for c: Vector3 in centers:
			for j in 24:
				var off := Vector3(rng.randf_range(-0.95, 0.95), rng.randf_range(-0.48, 0.68), rng.randf_range(-0.95, 0.95))
				var at := c + off
				var nrm := (at - crown_origin).normalized()
				var sz := rng.randf_range(0.75, 1.25)
				_add_leaf_card(st, at, nrm, sz, sz * rng.randf_range(0.85, 1.15), clampf((at.y - 2.4) / 3.2, 0.2, 1.0), rng.randf(), rng)
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _foliage_material("oak"))
		_made[key] = mesh
	return _made[key]


## Tall cliffside conifer with slightly curved trunk and irregular asymmetric mountain boughs.
static func pine_tree(variant := 0) -> ArrayMesh:
	var key := "pine_tree:%d" % variant
	if not _made.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 701 + variant * 29
		var kit := Shapes.new(701 + variant * 29)
		var tall: float = rng.randf_range(6.6, 8.2)
		var lean_x: float = rng.randf_range(-0.28, 0.28)
		var lean_z: float = rng.randf_range(-0.28, 0.28)
		var trunk_axis := Vector3(lean_x, tall, lean_z).normalized()
		kit.turned(Vector3(0, -0.15, 0), trunk_axis, [Vector2(0, 0.36), Vector2(0.8, 0.26), Vector2(tall * 0.45, 0.18), Vector2(tall * 0.85, 0.08), Vector2(tall, 0.02)], "oak_beam", 10, 0.022)
		# Gnarled lower dead branch stubs.
		for si in 3:
			var sang: float = rng.randf_range(0.0, TAU)
			var sy: float = rng.randf_range(1.1, 2.2)
			var sroot: Vector3 = trunk_axis * sy
			kit.bar(sroot, sroot + Vector3(cos(sang) * 0.65, -0.12, sin(sang) * 0.65), 0.06, 0.05, Y, "oak_beam", 0.01, "oak_end")
		var mesh := kit.build()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Many uneven whorls of drooping boughs, thinning to a ragged spire.
		var whorls := 15
		var turn := 0.0
		for ti in whorls:
			var frac: float = float(ti) / float(whorls - 1)
			var base_y: float = lerpf(1.7, tall - 0.35, frac)
			var reach: float = lerpf(2.25, 0.46, pow(frac, 0.85))
			var boughs: int = 8 if ti < 10 else 6
			turn += 2.4
			for bi in boughs:
				if frac < 0.6 and rng.randf() < 0.12:  # Gaps where a bough has died.
					continue
				var ang: float = bi * TAU / boughs + turn + rng.randf_range(-0.35, 0.35)
				var out := Vector3(cos(ang), rng.randf_range(-0.05, 0.22), sin(ang)).normalized()
				var length: float = reach * rng.randf_range(0.7, 1.2)
				var root: Vector3 = trunk_axis * (base_y + rng.randf_range(-0.18, 0.18))
				_add_bough(st, root, out, length, length * rng.randf_range(0.75, 0.95), length * rng.randf_range(0.18, 0.42), rng.randf_range(-0.5, 0.5), lerpf(0.5, 1.0, frac), rng.randf())
		for i in 5:
			var ang: float = i * TAU / 5.0
			_add_bough(st, trunk_axis * (tall - 0.4), Vector3(cos(ang) * 0.35, 1.0, sin(ang) * 0.35).normalized(), 0.95, 0.42, 0.0, ang, 1.0, rng.randf())
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _foliage_material("pine"))
		_made[key] = mesh
	return _made[key]


## Soft low-poly organic puff mesh for smoke, steam and waterfall mist particles.
static func smoke_puff() -> Mesh:
	var key := "fx:smoke_puff"
	if not _made.has(key):
		var kit := Shapes.new(911)
		kit.stone(Vector3.ZERO, Vector3(0.28, 0.22, 0.26), "canvas", 0.05, 0.25, Basis.IDENTITY, 3)
		_made[key] = kit.build()
	return _made[key]


## Horizontal fallen oak log section ready to split into timber with the Axe.
static func fallen_log(variant := 0) -> Mesh:
	var key := "fallen_log:%d" % variant
	if not _made.has(key):
		var kit := Shapes.new(951 + variant * 19)
		kit.bar(Vector3(-0.76, 0.24, 0.0), Vector3(0.76, 0.24, 0.0), 0.44, 0.42, Y, "oak_beam", 0.025, "oak_end")
		kit.turned(Vector3(-0.22 + float(variant % 2) * 0.4, 0.36, 0.08), Vector3(0.2, 0.85, 0.45).normalized(), [Vector2(0, 0.095), Vector2(0.28, 0.055), Vector2(0.32, 0.0)], "oak_beam", 8, 0.01)
		if variant % 2 == 1:
			kit.turned(Vector3(0.32, 0.32, -0.10), Vector3(-0.35, 0.72, -0.6).normalized(), [Vector2(0, 0.08), Vector2(0.24, 0.045), Vector2(0.26, 0.0)], "oak_beam", 8, 0.01)
		_made[key] = kit.build()
	return _made[key]
