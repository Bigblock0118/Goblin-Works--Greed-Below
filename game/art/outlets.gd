class_name Outlets
extends RefCounted
## The chutes that things leave machines by, and the funnels they go in by. Goblins paint the mouth of
## whatever lets things out red, so that the way out of a machine shows from far off. ports.gd says
## where they are. Each chute points along -z from its hub.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(kit: Worn, kind: String) -> void:
	var chute: Dictionary = Ports.OUT[kind]
	slide(kit, Vector3(0, chute.back.y, -chute.back.x), Vector3(0, chute.lip.y, -chute.lip.x), chute.wide)
	if kind == "miner":
		LaterModels.hood(kit)
	if chute.has("hatch"):
		_hatch(kit, chute)


## An iron plate between two boards, with a red mouth.
static func slide(kit: Worn, back: Vector3, lip: Vector3, wide: float) -> void:
	var half := wide / 2
	var along := (lip - back).normalized()
	kit.bar(back, lip, wide, 0.018, Y, "iron_plate", 0.001)
	for x: float in [-1.0, 1.0]:
		var aside := X * x * (half + 0.01)
		kit.bar(back + aside + Y * 0.045 - along * 0.08, lip + aside + Y * 0.045, 0.026, 0.12, Y, "oak_board", 0.003, "oak_end")
		kit.bar(lip - along * 0.17 + aside * 1.01 + Y * 0.047, lip + aside * 1.01 + Y * 0.047 - Z * 0.004, 0.032, 0.126, Y, "goblin_red_wood", 0.002)
		for f: float in [0.3, 0.6]:
			kit.nut(back.lerp(lip, f) + aside + X * x * 0.014 + Y * 0.045, X * x, 0.012)
	kit.bar(lip + Vector3(-half - 0.015, -0.01, 0.005), lip + Vector3(half + 0.015, -0.01, 0.005), 0.022, 0.03, Y, "goblin_red_wood", 0.002)


## The dark hole in a machine's wall that a chute starts from, framed in iron under a red lintel.
static func _hatch(kit: Worn, chute: Dictionary) -> void:
	var half: float = chute.wide / 2 + 0.03
	var out: float = -chute.hatch
	var f: float = (chute.hatch - chute.back.x) / (chute.lip.x - chute.back.x)
	var low: float = lerpf(chute.back.y, chute.lip.y, f)
	var high := low + 0.19
	kit.soot = 1.0
	kit.bar(Vector3(0, low, out + 0.07), Vector3(0, high, out + 0.07), half * 2, 0.15, Z, "earth", 0.0)
	kit.soot = 0.25
	for x: float in [-1.0, 1.0]:
		kit.bar(Vector3(x * half, low - 0.03, out + 0.05), Vector3(x * half, high + 0.02, out + 0.05), 0.035, 0.2, X * x, "iron_bar", 0.002, "", 1.0)
	kit.soot = 0.0
	kit.bar(Vector3(-half - 0.035, high + 0.02, out + 0.04), Vector3(half + 0.035, high + 0.02, out + 0.04), 0.22, 0.045, Y, "goblin_red_wood", 0.003)
	for x: float in [-1.0, 1.0]:
		kit.nut(Vector3(x * half, high + 0.02, out - 0.072), -Z, 0.012)


## A funnel that stands on a chest's lid while a belt feeds it.
static func intake(kit: Worn) -> void:
	LaterModels._funnel(kit, Vector3(0, -0.24, 0), 0.13, 0.25, 0.22, 3)
