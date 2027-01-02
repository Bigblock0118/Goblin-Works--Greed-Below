class_name Leftovers
## Things people left where they used them: a card game, a cold supper, a bag half packed. Each scene is
## drawn round the spot it lies on, seen from +Z. A place's scenes share one mesh, which is drawn
## only from close by and has no shadow pass of its own past a few steps.
##
##   Leftovers.dress(parent, [["cards", Vector3(2, 0, 1), 30.0], ...])

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const FAR := 55.0

## Things that need another tint than the ruins' weathered one.
const TINTS := {
	"canvas": ["canvas", Color(0.50, 0.46, 0.38)], "clay_ground": ["clay_ground", Color(0.42, 0.34, 0.28)],
	"leather": ["leather", Color(0.55, 0.47, 0.40)], "brass": ["brass", Color(0.85, 0.74, 0.52)],
	"quarry_rock": ["quarry_rock", Color(0.32, 0.32, 0.31)], "red_cloth": ["red_cloth", Color(0.26, 0.16, 0.14)],
}

static var _tinted: Dictionary = {}

var kit: Shapes
var pose := Transform3D.IDENTITY
var solid: Array = []
var luck: RandomNumberGenerator


## Lays scenes out as [name, where, yaw in degrees], all in the parent's own space.
static func dress(parent: Node3D, scenes: Array, salt := 1) -> void:
	var made := draw(scenes, salt)
	var look := MeshInstance3D.new()
	look.name = "Leftovers"
	look.mesh = made.mesh
	look.visibility_range_end = FAR + made.mesh.get_aabb().size.length() / 2.0
	parent.add_child(look)
	if made.solid.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "LeftoversBody"
	body.set_meta("tag", "scenery")
	for box: Array in made.solid:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box[1]
		shape.transform = box[0]
		body.add_child(shape)
	parent.add_child(body)


static func draw(scenes: Array, salt := 1) -> Dictionary:
	var made := Leftovers.new()
	made.kit = Shapes.new(salt)
	made.luck = made.kit._luck
	for scene: Array in scenes:
		made.pose = Transform3D(Basis(Y, deg_to_rad(scene[2])), scene[1])
		made.call("_" + scene[0])
	var names := made.kit._tools.keys()
	var mesh := Ruins._aged(made.kit)
	for i in names.size():
		if TINTS.has(names[i]):
			mesh.surface_set_material(i, _tint(names[i]))
	return {"mesh": mesh, "solid": made.solid}


static func _tint(name: String) -> Material:
	if not _tinted.has(name):
		var worn: BaseMaterial3D = Art.material(TINTS[name][0]).duplicate()
		worn.albedo_color = TINTS[name][1]
		_tinted[name] = worn
	return _tinted[name]


# --- Pieces, all in the scene's own space -----------------------------------------------------------

func _bar(from: Vector3, to: Vector3, wide: float, thick: float, up: Vector3, name := "oak_board", crooked := 0.0) -> void:
	kit.bar(pose * from, pose * to, wide, thick, pose.basis * up, name, crooked, "oak_end" if name.begins_with("oak") else "")


func _turn(from: Vector3, axis: Vector3, profile: Array[Vector2], name: String, sides := 10, crooked := 0.0) -> void:
	kit.turned(pose * from, pose.basis * axis, profile, name, sides, crooked)


func _lump(at: Vector3, half: Vector3, name: String, boxy := 0.4, bumpy := 0.15, yaw := 0.0, detail := 2) -> void:
	kit.stone(pose * at, half, name, boxy, bumpy, pose.basis * Basis(Y, yaw), detail)


func _stop(at: Vector3, size: Vector3) -> void:
	solid.append([pose * Transform3D(Basis.IDENTITY, at), size])


func _mug(at: Vector3, over := false) -> void:
	var up := Y if not over else (X + Z * 0.6).normalized()
	var spot := at if not over else at + Y * 0.045
	_turn(spot, up, [Vector2(0, 0), Vector2(0, 0.045), Vector2(0.11, 0.048), Vector2(0.11, 0.04), Vector2(0.02, 0.036), Vector2(0.02, 0)], "oak_board", 9)
	_bar(spot + up * 0.025 + Z.cross(up).normalized() * 0.07, spot + up * 0.09 + Z.cross(up).normalized() * 0.07, 0.015, 0.015, Z, "oak_beam")


func _bowl(at: Vector3, full := false) -> void:
	_turn(at, Y, [Vector2(0, 0), Vector2(0, 0.04), Vector2(0.05, 0.10), Vector2(0.05, 0.09), Vector2(0.012, 0.035), Vector2(0.012, 0)], "clay_ground", 11)
	if full:
		_turn(at + Y * 0.035, Y, [Vector2(0, 0.078), Vector2(0.002, 0)], "leather", 11)


func _bottle(at: Vector3, fallen := false) -> void:
	var way := Y if not fallen else (X + Z * luck.randf_range(-0.9, 0.9)).normalized()
	_turn(at + (Y * 0.05 if fallen else Vector3.ZERO), way, [Vector2(0, 0), Vector2(0, 0.05), Vector2(0.15, 0.052), Vector2(0.2, 0.02), Vector2(0.27, 0.018), Vector2(0.27, 0)], "copper_plate", 9)


func _candle(at: Vector3, tall := 0.05) -> void:
	_turn(at, Y, [Vector2(0, 0), Vector2(0, 0.055), Vector2(0.012, 0.05), Vector2(0.014, 0.02), Vector2(tall, 0.018), Vector2(tall + 0.004, 0)], "canvas", 8, 0.004)
	_bar(at + Y * tall, at + Y * (tall + 0.02) + X * 0.005, 0.005, 0.005, Z, "charcoal")


func _coins(at: Vector3, count: int) -> void:
	_turn(at, Y, [Vector2(0, 0.024), Vector2(count * 0.007, 0.024), Vector2(count * 0.007, 0)], "brass", 9, 0.002)


func _paper(at: Vector3, yaw: float, wide := 0.14, long := 0.19) -> void:
	var way := Basis(Y, yaw) * Z
	_bar(at - way * long / 2.0, at + way * long / 2.0, wide, 0.004, Y, "canvas")


func _book(at: Vector3, yaw: float) -> void:
	var turn := Basis(Y, yaw)
	for side: float in [-1.0, 1.0]:
		_bar(at + turn * Vector3(side * 0.085, 0.01, -0.12), at + turn * Vector3(side * 0.085, 0.01, 0.12), 0.17, 0.014, Y, "leather")
		_bar(at + turn * Vector3(side * 0.08, 0.025, -0.11), at + turn * Vector3(side * 0.08, 0.025, 0.11), 0.155, 0.02, Y + turn * X * side * 0.12, "canvas")


func _boot(at: Vector3, yaw: float, fallen := false) -> void:
	var turn := Basis(Y, yaw) * (Basis(Z, PI / 2.0) if fallen else Basis.IDENTITY)
	var spot := at + (Y * 0.055 if fallen else Vector3.ZERO)
	_bar(spot + turn * Vector3(0, 0.045, -0.06), spot + turn * Vector3(0, 0.04, 0.16), 0.1, 0.085, turn * Y, "leather", 0.006)
	_turn(spot + turn * Vector3(0, 0.07, -0.03), turn * Y, [Vector2(0, 0.055), Vector2(0.15, 0.068), Vector2(0.15, 0.05), Vector2(0.02, 0.04)], "leather", 9, 0.006)


## A goblin never goes without one, so a hat on its own means something happened.
func _hat(at: Vector3, tip := 0.2, name := "leather") -> void:
	var up := (Y + X * tip).normalized()
	_turn(at, up, [Vector2(0, 0.21), Vector2(0.012, 0.215), Vector2(0.03, 0.13), Vector2(0.12, 0.115), Vector2(0.17, 0.06), Vector2(0.19, 0)], name, 14, 0.012)
	_turn(at + up * 0.03, up, [Vector2(0, 0.134), Vector2(0.03, 0.127)], "red_cloth", 14)


func _sack(at: Vector3, size := 0.24, name := "canvas") -> void:
	_lump(at + Y * size * 0.75, Vector3(size * 0.9, size * 0.8, size * 0.75), name, 0.35, 0.16, luck.randf() * 3.0, 3)
	_turn(at + Y * size * 1.45, Y + X * 0.2, [Vector2(0, size * 0.2), Vector2(size * 0.12, size * 0.14), Vector2(size * 0.4, size * 0.34), Vector2(size * 0.35, 0)], name, 9, 0.02)


func _rolled(at: Vector3, yaw: float, open: bool, name := "red_cloth") -> void:
	var turn := Basis(Y, yaw)
	if open:
		_lump(at + Y * 0.035, Vector3(0.33, 0.035, 0.78), name, 0.75, 0.09, yaw, 3)
		_lump(at + turn * Vector3(0, 0.1, -0.62), Vector3(0.22, 0.07, 0.14), "canvas", 0.4, 0.14, yaw, 2)
		_lump(at + turn * Vector3(0.1, 0.075, 0.3), Vector3(0.3, 0.05, 0.36), "leather", 0.5, 0.16, yaw + 0.25, 3)
	else:
		_turn(at + turn * Vector3(-0.32, 0.11, 0), turn * X, [Vector2(0, 0), Vector2(0, 0.1), Vector2(0.32, 0.115), Vector2(0.64, 0.1), Vector2(0.64, 0)], name, 10, 0.012)


func _pack(at: Vector3, yaw: float) -> void:
	var turn := Basis(Y, yaw)
	_lump(at + Y * 0.2, Vector3(0.19, 0.21, 0.13), "leather", 0.55, 0.1, yaw, 3)
	_lump(at + turn * Vector3(0, 0.14, 0.14), Vector3(0.12, 0.09, 0.05), "leather", 0.6, 0.1, yaw, 2)
	_bar(at + turn * Vector3(0, 0.4, -0.1), at + turn * Vector3(0, 0.52, -0.26), 0.32, 0.02, turn * Z, "leather", 0.01)
	_bar(at + turn * Vector3(0.02, 0.4, 0.05), at + turn * Vector3(0.05, 0.22, 0.17), 0.2, 0.02, turn * Z, "canvas", 0.015)  # A shirt sleeve, out over the side.


func _tool(at: Vector3, lean: Vector3, head: String) -> void:
	var top := at + lean
	_bar(at, top, 0.035, 0.035, Z, "oak_beam", 0.005)
	var way := lean.normalized()
	var side := way.cross(Z if absf(way.z) < 0.8 else X).normalized()
	match head:
		"pick":
			_bar(top - way * 0.03 - side * 0.02, top - way * 0.1 - side * 0.27, 0.035, 0.045, way, "iron_bar")
			_bar(top - way * 0.03 + side * 0.02, top - way * 0.1 + side * 0.25, 0.035, 0.045, way, "iron_bar")
		"shovel":
			_bar(top - way * 0.02, top + way * 0.25, 0.2, 0.018, side.cross(way), "iron_plate", 0.006)
		"hammer":
			_bar(top - side * 0.1, top + side * 0.1, 0.08, 0.08, way, "iron_bar")


func _log(from: Vector3, to: Vector3, thick := 0.14) -> void:
	var long := from.distance_to(to)
	_turn(from, to - from, [Vector2(0, 0), Vector2(0, thick), Vector2(long, thick * 0.9), Vector2(long, 0)], "oak_bark", 9, 0.02)


func _case(at: Vector3, size := Vector3(0.7, 0.45, 0.5), yaw := 0.0) -> void:
	var turn := Basis(Y, yaw)
	for side: float in [-1.0, 1.0]:
		for row in 2:
			var high := size.y * (0.25 + row * 0.5)
			_bar(at + turn * Vector3(-size.x / 2, high, side * size.z / 2), at + turn * Vector3(size.x / 2, high, side * size.z / 2), size.y * 0.47, 0.025, turn * Z, "oak_board")
			_bar(at + turn * Vector3(side * size.x / 2, high, -size.z / 2), at + turn * Vector3(side * size.x / 2, high, size.z / 2), size.y * 0.47, 0.025, turn * X, "oak_board")
	for i in 3:
		_bar(at + turn * Vector3(-size.x / 2 - 0.02, size.y, (i - 1) * size.z * 0.335), at + turn * Vector3(size.x / 2 + 0.02, size.y, (i - 1) * size.z * 0.335), size.z * 0.325, 0.025, Y, "oak_planks")
	_stop(at + Y * size.y / 2.0, size)


func _stool(at: Vector3, fallen := false) -> void:
	var turn := Basis(X, 1.45) * Basis(Y, 0.4) if fallen else Basis.IDENTITY
	var spot := at + (Y * 0.17 if fallen else Vector3.ZERO)
	_turn(spot + turn * (Y * 0.34), turn * Y, [Vector2(0, 0), Vector2(0, 0.17), Vector2(0.045, 0.16), Vector2(0.045, 0)], "oak_end", 9)
	for i in 3:
		var out := X.rotated(Y, i * TAU / 3.0)
		_bar(spot + turn * (out * 0.17), spot + turn * (out * 0.1 + Y * 0.35), 0.04, 0.04, turn * Z, "oak_beam")


func _bucket(at: Vector3, fallen := false) -> void:
	_turn(at + (Y * 0.13 if fallen else Vector3.ZERO), Y if not fallen else (X + Z * 0.4).normalized(), [Vector2(0, 0), Vector2(0, 0.11), Vector2(0.27, 0.15), Vector2(0.27, 0.135), Vector2(0.03, 0.1), Vector2(0.03, 0)], "oak_board", 12)
	if not fallen:
		kit.hoop(pose * (at + Y * 0.2), pose.basis * Y, 0.147, 0.03, 0.01, "iron_plate", 12)


func _rope(at: Vector3) -> void:
	for i in 3:
		kit.hoop(pose * (at + Y * (0.02 + i * 0.033) + X * 0.01 * i), pose.basis * (Y + X * 0.06 * i), 0.2 - i * 0.012, 0.035, 0.035, "rope", 14)


func _ring(at: Vector3, size := 0.42) -> void:
	for i in 9:
		var out := X.rotated(Y, TAU * i / 9.0 + luck.randf() * 0.2)
		_lump(at + out * size + Y * 0.04, Vector3(0.13, 0.1, 0.1) * luck.randf_range(0.8, 1.2), "quarry_rock", 0.4, 0.16, luck.randf() * 3.0)
	for i in 7:
		var out := X.rotated(Y, luck.randf() * TAU) * luck.randf_range(0.0, size * 0.6)
		_lump(at + out + Y * 0.02, Vector3(0.07, 0.04, 0.05), "charcoal", 0.4, 0.2, luck.randf() * 3.0)
	for i in 3:
		var out := X.rotated(Y, i * 2.1 + 0.3)
		_bar(at + out * size * 0.8 + Y * 0.03, at - out * size * 0.1 + Y * 0.1, 0.06, 0.06, Y, "charcoal", 0.01)


# --- The scenes -----------------------------------------------------------------------------------

## Four hands dealt and nobody folded. The one at the back was holding five aces.
func _cards() -> void:
	_case(Vector3.ZERO, Vector3(0.8, 0.42, 0.62))
	_stool(Vector3(0, 0, 0.72))
	_stool(Vector3(-0.78, 0, 0.05))
	_stool(Vector3(0.95, 0, -0.1), true)
	_stool(Vector3(0.05, 0, -0.72))
	for hand in 4:
		var out := Z.rotated(Y, hand * PI / 2.0)
		for i in 5 if hand == 2 else 4:
			_paper(Vector3(out.x * 0.28, 0.436 + i * 0.003, out.z * 0.2) + out.cross(Y) * (i - 1.5) * 0.04, atan2(out.x, out.z) + (i - 1.5) * 0.16, 0.06, 0.09)
	for i in 5:
		_coins(Vector3(luck.randf_range(-0.09, 0.09), 0.434, luck.randf_range(-0.07, 0.07)), 2 + i)
	_mug(Vector3(0.33, 0.434, 0.2))
	_mug(Vector3(-0.33, 0.434, -0.2), true)
	_candle(Vector3(0.14, 0.434, -0.16), 0.03)


## Supper for ten. Nine bowls are scraped clean and one has a spoonful left in it, for the deep.
func _supper() -> void:
	for i in 10:
		var at := Vector3(-0.95 + (i % 5) * 0.47, 0, 0.17 if i < 5 else -0.17)
		_bowl(at, i == 7)
		_bar(at + Vector3(0.02, 0.05, 0.02), at + Vector3(0.15, 0.085, 0.07), 0.018, 0.01, Y, "oak_end")
	_turn(Vector3(0.3, 0, 0), Y, [Vector2(0, 0), Vector2(0, 0.1), Vector2(0.03, 0.14), Vector2(0.14, 0.15), Vector2(0.16, 0.135), Vector2(0.05, 0.12), Vector2(0.05, 0)], "iron_plate", 12, 0.008)
	_mug(Vector3(-0.72, 0, -0.02), true)
	_mug(Vector3(0.7, 0, 0.0))
	_candle(Vector3(-0.3, 0, 0), 0.02)


## Whoever slept here took what they could reach.
func _flight() -> void:
	_rolled(Vector3(-0.35, 0, 0), 0.15, true)
	_pack(Vector3(0.42, 0, -0.2), 0.4)
	_boot(Vector3(0.35, 0, 0.45), 0.5)
	_bottle(Vector3(0.75, 0, 0.3), true)
	_candle(Vector3(0.1, 0, -0.65), 0.06)
	for i in 3:
		_coins(Vector3(0.6 + i * 0.13, 0, 0.1 + i * 0.16 * (i % 2)), 1)


## A bed for the one who came last, rolled up and never slept in.
func _roll() -> void:
	_rolled(Vector3.ZERO, 0.3, false)
	_pack(Vector3(0.6, 0, 0.05), -0.3)


## A fire gone out, with the lid off the pot. One bowl stands apart from the rest, still full.
func _fire() -> void:
	_ring(Vector3.ZERO)
	for i in 3:
		_bar(X.rotated(Y, i * TAU / 3.0 + 0.5) * 0.5, Vector3(0, 1.0, 0), 0.04, 0.04, Z, "oak_beam", 0.01)
	_bar(Vector3(0, 0.98, 0), Vector3(0, 0.42, 0), 0.015, 0.015, Z, "rope")
	_turn(Vector3(0, 0.18, 0), Y, [Vector2(0, 0), Vector2(0.01, 0.12), Vector2(0.1, 0.19), Vector2(0.22, 0.17), Vector2(0.23, 0.18), Vector2(0.23, 0.16), Vector2(0.05, 0.1), Vector2(0.05, 0)], "iron_plate", 13, 0.012)
	_log(Vector3(-0.75, 0.12, 0.95), Vector3(0.65, 0.14, 1.15))
	_log(Vector3(-1.2, 0.13, -0.75), Vector3(-1.1, 0.12, 0.45))
	_stop(Vector3(0, 0.13, 1.05), Vector3(1.4, 0.26, 0.3))
	_stop(Vector3(-1.15, 0.13, -0.15), Vector3(0.3, 0.26, 1.2))
	_stop(Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.7))
	_bowl(Vector3(0.3, 0, 0.8))
	_bowl(Vector3(-0.8, 0, 0.3))
	_bowl(Vector3(1.15, 0, -0.5), true)
	_mug(Vector3(-0.35, 0, 0.75), true)
	_rolled(Vector3(0.95, 0, -1.0), 0.5, false)
	_bottle(Vector3(-0.85, 0, -0.5), true)


## Two sets of books. The thin one was for the buyers.
func _ledgers() -> void:
	_book(Vector3(-0.2, 0, 0.03), 0.1)
	_bar(Vector3(0.28, 0.03, -0.12), Vector3(0.28, 0.03, 0.12), 0.18, 0.055, Y, "leather")
	_bar(Vector3(0.3, 0.07, -0.1), Vector3(0.27, 0.07, 0.12), 0.16, 0.025, Y, "leather")
	_turn(Vector3(0.05, 0, -0.2), Y, [Vector2(0, 0), Vector2(0, 0.03), Vector2(0.04, 0.03), Vector2(0.05, 0.015), Vector2(0.05, 0)], "charcoal", 8)
	_bar(Vector3(0.05, 0.03, -0.2), Vector3(0.12, 0.2, -0.24), 0.02, 0.004, Z, "canvas")
	for i in 4:
		_coins(Vector3(-0.5 - (i % 2) * 0.06, 0, -0.12 + i * 0.06), 9 - i * 2)
	_paper(Vector3(0.0, 0.0, 0.3), 0.5)
	_candle(Vector3(-0.35, 0, -0.22), 0.07)


## A boot half mended, and its owner gone in the other one.
func _cobbler() -> void:
	_stool(Vector3(-0.1, 0, -0.15))
	_case(Vector3(0.5, 0, 0.0), Vector3(0.5, 0.34, 0.4), 0.2)
	_boot(Vector3(0.45, 0.35, 0.02), 0.6, true)
	_tool(Vector3(0.62, 0.36, -0.1), Vector3(0.03, 0.02, 0.2), "hammer")
	for i in 4:
		_lump(Vector3(0.1 + luck.randf() * 0.4, 0.01, 0.35 + luck.randf() * 0.25), Vector3(0.08, 0.008, 0.06), "leather", 0.3, 0.25, luck.randf() * 3.0)
	_mug(Vector3(-0.4, 0, 0.15))


## Tools set down for a minute, a long time ago.
func _tools() -> void:
	_case(Vector3(0, 0, -0.1), Vector3(0.8, 0.5, 0.5), 0.1)
	_tool(Vector3(-0.55, 0, 0.25), Vector3(0.2, 0.9, -0.28), "pick")
	_tool(Vector3(-0.2, 0, 0.4), Vector3(0.1, 0.88, -0.35), "pick")
	_tool(Vector3(0.25, 0.9, 0.2), Vector3(0.1, -0.68, 0.2), "shovel")
	_hat(Vector3(0.12, 0.515, -0.1), 0.12, "iron_plate")
	_bucket(Vector3(0.75, 0, 0.15))
	for i in 5:
		_lump(Vector3(0.72 + luck.randf() * 0.08, 0.27, 0.12 + luck.randf() * 0.1), Vector3.ONE * 0.06, "iron_ore", 0.4, 0.2, i)
	_rope(Vector3(0.15, 0, 0.55))


## Wash day.
func _wash() -> void:
	_turn(Vector3(0, 0, 0), Y, [Vector2(0, 0), Vector2(0, 0.34), Vector2(0.34, 0.4), Vector2(0.34, 0.37), Vector2(0.2, 0.35), Vector2(0.2, 0)], "oak_board", 14)
	kit.hoop(pose * (Y * 0.24), pose.basis * Y, 0.395, 0.04, 0.012, "iron_plate", 14)
	_bar(Vector3(-0.05, 0.2, 0.05), Vector3(0.1, 0.62, -0.32), 0.26, 0.025, Z, "oak_planks")
	_lump(Vector3(0.1, 0.24, 0.15), Vector3(0.2, 0.06, 0.14), "canvas", 0.3, 0.25, 0.4, 3)
	_bar(Vector3(0.25, 0.35, 0.28), Vector3(0.32, 0.08, 0.44), 0.18, 0.02, X, "red_cloth", 0.01)
	_bucket(Vector3(0.75, 0, 0.1), true)
	_sack(Vector3(-0.7, 0, -0.1), 0.24)
	_stop(Vector3(0, 0.17, 0), Vector3(0.75, 0.34, 0.75))


## A goblin without a hat gets flattened. Somebody brought this one back, and stacked stones under it.
func _cairn() -> void:
	for course in 5:
		var size := 0.36 - course * 0.055
		for i in maxi(1, 6 - course):
			var out := X.rotated(Y, TAU * i / maxi(1, 6 - course) + course) * size * (0.0 if course == 5 else 0.9)
			_lump(out + Y * (0.07 + course * 0.15), Vector3(0.2, 0.1, 0.16) * (1.0 - course * 0.08), "quarry_rock", 0.45, 0.14, luck.randf() * 3.0)
	_bar(Vector3(0, 0.4, 0), Vector3(0.05, 1.05, 0), 0.05, 0.05, Z, "oak_beam", 0.01)
	_hat(Vector3(0.05, 1.0, 0), 0.25)
	_mug(Vector3(0.12, 0, 0.55))
	_boot(Vector3(-0.22, 0, 0.5), 0.2)
	_boot(Vector3(-0.08, 0, 0.52), -0.1)
	_coins(Vector3(0.3, 0, 0.5), 3)
	_stop(Vector3(0, 0.4, 0), Vector3(0.7, 0.8, 0.7))


## The watch kept a barrel for company.
func _watch() -> void:
	_turn(Vector3(0, 0, -0.1), Y, [Vector2(0, 0), Vector2(0, 0.25), Vector2(0.36, 0.315), Vector2(0.72, 0.25), Vector2(0.72, 0.22), Vector2(0.67, 0.22), Vector2(0.67, 0)], "oak_board", 13)
	for high: float in [0.14, 0.58]:
		kit.hoop(pose * Vector3(0, high, -0.1), pose.basis * Y, 0.287, 0.05, 0.012, "iron_plate", 13)
	_mug(Vector3(0.05, 0.67, -0.12))
	_stool(Vector3(0.55, 0, 0.1))
	_rolled(Vector3(-0.85, 0, 0.0), 0.1, true, "canvas")
	for i in 4:
		_bottle(Vector3(0.3 + i * 0.13, 0, -0.45 + (i % 2) * 0.07), i == 3)
	_tool(Vector3(-0.3, 0, 0.2), Vector3(0.05, 0.95, -0.32), "pick")
	_stop(Vector3(0, 0.36, -0.1), Vector3(0.56, 0.72, 0.56))


## A goblin sat down to copy a dwarf wheel in oak. Three tries, each further from it than the last.
func _copyist() -> void:
	_case(Vector3.ZERO, Vector3(0.95, 0.4, 0.6))
	Ruins._cog(kit, pose * Vector3(-0.25, 0.45, 0), pose.basis * Y, 0.17, 0.05, 16, 4, "brass")
	Ruins._cog(kit, pose * Vector3(0.22, 0.45, 0.06), pose.basis * Y, 0.17, 0.06, 9, 3, "oak_board")
	Ruins._cog(kit, pose * Vector3(0.75, 0.22, 0.25), pose.basis * (X + Y * 0.35).normalized(), 0.2, 0.06, 7, 2, "oak_board")
	Ruins._cog(kit, pose * Vector3(-0.72, 0.035, 0.35), pose.basis * Y, 0.2, 0.06, 5, 2, "oak_planks", 4.6)
	for i in 4:
		_paper(Vector3(-0.05 + luck.randf_range(-0.4, 0.4), 0.416 + i * 0.002 if i < 2 else 0.006, 0.2 if i < 2 else 0.6 + i * 0.08), luck.randf() * 3.0)
	_tool(Vector3(0.0, 0.43, -0.2), Vector3(0.24, 0.0, 0.05), "hammer")
	for i in 9:
		_bar(Vector3(luck.randf_range(-0.5, 0.7), 0.01, luck.randf_range(0.35, 0.7)), Vector3(luck.randf_range(-0.5, 0.7), 0.02, luck.randf_range(0.35, 0.7)), 0.03, 0.008, Y, "oak_end")
	_candle(Vector3(0.05, 0.415, -0.05), 0.02)
	_stool(Vector3(-0.1, 0, -0.62))


## Nothing biting but something down there is well fed: the basket is all bones.
func _angler() -> void:
	_stool(Vector3(0, 0, -0.25))
	_bar(Vector3(0.3, -0.1, 0.1), Vector3(0.32, 0.45, 0.25), 0.035, 0.035, Z, "oak_beam")
	_bar(Vector3(0.25, 0.1, -0.4), Vector3(0.36, 1.1, 1.6), 0.025, 0.025, X, "oak_beam", 0.02)
	kit.pipe(pose * Vector3(0.36, 1.1, 1.6), pose * Vector3(0.38, -0.3, 1.75), 0.004, "rope", 4)
	_turn(Vector3(-0.45, 0, 0), Y, [Vector2(0, 0), Vector2(0, 0.17), Vector2(0.2, 0.21), Vector2(0.2, 0.19), Vector2(0.06, 0.16), Vector2(0.06, 0)], "rope", 12)
	for i in 3:
		var at := Vector3(-0.45 + (i - 1) * 0.1, 0.16 if i < 2 else 0.01, 0.02 if i < 2 else 0.4)
		_bar(at - Z * 0.12, at + Z * 0.12, 0.012, 0.012, Y, "canvas")
		for k in 5:
			_bar(at + Vector3(-0.045, 0.004, -0.08 + k * 0.035), at + Vector3(0.045, 0.004, -0.08 + k * 0.035), 0.008, 0.008, Y, "canvas")
		_lump(at + Z * 0.14, Vector3(0.03, 0.02, 0.035), "canvas", 0.3, 0.1)
	_mug(Vector3(0.25, 0, -0.5))


## They tried to get in. Then they tried a longer bar.
func _pry() -> void:
	_bar(Vector3(-0.7, 0.03, 0.1), Vector3(0.2, 0.03, 0.35), 0.045, 0.045, Y, "iron_bar")
	_bar(Vector3(0.2, 0.03, 0.35), Vector3(0.5, 0.16, 0.2), 0.045, 0.045, Y, "iron_bar")
	_bar(Vector3(-0.5, 0.03, 0.5), Vector3(0.45, 0.03, 0.62), 0.05, 0.05, Y, "iron_bar")
	_bar(Vector3(0.6, 0.03, 0.72), Vector3(0.85, 0.05, 0.9), 0.05, 0.05, Y, "iron_bar")
	_log(Vector3(-1.0, 0.16, -0.3), Vector3(1.2, 0.2, -0.45), 0.15)
	_stop(Vector3(0.1, 0.16, -0.37), Vector3(2.1, 0.32, 0.3))
	_tool(Vector3(0.9, 0.0, 0.1), Vector3(0.25, 0.75, -0.5), "hammer")
	_hat(Vector3(-0.55, 0.0, 0.95), 0.0)
	_rope(Vector3(-0.95, 0, 0.55))
	_mug(Vector3(0.3, 0.0, 0.95), true)


## Five hats, and clothes for four.
func _bathers() -> void:
	for i in 5:
		_lump(Vector3(-0.9 + i * 0.45, 0.13, -0.1), Vector3(0.2, 0.14, 0.18), "quarry_rock", 0.7, 0.08, i * 0.3)
		_hat(Vector3(-0.9 + i * 0.45, 0.27, -0.1), 0.05 * (i - 2), "leather" if i % 2 else "iron_plate")
		if i != 3:
			_lump(Vector3(-0.9 + i * 0.45, 0.06, 0.28), Vector3(0.17, 0.06, 0.13), ["canvas", "red_cloth", "leather", "", "canvas"][i], 0.7, 0.12, i * 0.4, 3)
			_boot(Vector3(-0.96 + i * 0.45, 0, 0.55), luck.randf_range(-0.3, 0.3))
			_boot(Vector3(-0.82 + i * 0.45, 0, 0.56), luck.randf_range(-0.3, 0.3))
	_bucket(Vector3(1.25, 0, 0.3))


## A cart's axle went, and the crew took the ore in their arms.
func _breakdown() -> void:
	var tilt := Basis(Z, 0.26) * Basis(X, 0.05)
	for i in 4:
		_bar(Vector3(0, 0.42, 0) + tilt * Vector3(-0.42 + i * 0.28, 0, -0.95), Vector3(0, 0.42, 0) + tilt * Vector3(-0.42 + i * 0.28, 0, 0.95), 0.27, 0.05, tilt * Y, "oak_planks", 0.008)
	for side: float in [-1.0, 1.0]:
		for row in 2:
			_bar(Vector3(0, 0.42, 0) + tilt * Vector3(side * 0.56, 0.14 + row * 0.22, -0.95), Vector3(0, 0.42, 0) + tilt * Vector3(side * 0.58, 0.14 + row * 0.22, 0.95 - row * 0.3), 0.2, 0.035, tilt * X, "oak_board", 0.008)
		_bar(Vector3(0, 0.38, 0) + tilt * Vector3(side * 0.3, 0, 0.9), Vector3(side * 0.34, 0.08, 2.1), 0.07, 0.07, Y, "oak_beam", 0.01)
	_bar(Vector3(0, 0.36, 0) + tilt * X * -0.7, Vector3(0, 0.36, 0) + tilt * X * 0.55, 0.08, 0.08, Y, "oak_beam", 0.01)
	Ruins._cog(kit, pose * (Vector3(0, 0.36, 0) + tilt * X * 0.72), pose.basis * (tilt * X), 0.44, 0.07, 16, 7, "oak_beam")
	Ruins._cog(kit, pose * Vector3(-1.25, 0.06, 0.5), pose.basis * (Y + X * 0.08).normalized(), 0.44, 0.07, 16, 7, "oak_beam", 5.2)
	for i in 7:
		_lump(Vector3(-0.95 + luck.randf_range(-0.4, 0.3), 0.09, -0.5 + luck.randf_range(-0.5, 0.5)), Vector3.ONE * luck.randf_range(0.09, 0.17), "iron_ore", 0.4, 0.2, luck.randf() * 3.0)
	_sack(Vector3(0.95, 0, -0.9), 0.26)
	_rope(Vector3(1.0, 0, 0.8))
	_stop(Vector3(0, 0.45, 0), Vector3(1.3, 0.9, 1.95))


## The last load of charcoal, bagged for somebody who never came.
func _bagged() -> void:
	for spot: Vector3 in [Vector3(-0.5, 0, 0), Vector3(0.0, 0, 0.08), Vector3(0.5, 0, -0.03), Vector3(-0.25, 0.38, 0.02), Vector3(0.95, 0, 0.35)]:
		_sack(spot, 0.27)
	for i in 8:
		_lump(Vector3(1.0 + luck.randf_range(-0.2, 0.4), 0.03, 0.7 + luck.randf_range(-0.25, 0.25)), Vector3.ONE * 0.05, "charcoal", 0.5, 0.2, i)
	_tool(Vector3(-0.9, 0.9, 0.1), Vector3(-0.12, -0.68, 0.2), "shovel")
	_hat(Vector3(-0.95, 0, 0.6), 0.1)
	_stop(Vector3(0, 0.25, 0), Vector3(1.5, 0.5, 0.5))
