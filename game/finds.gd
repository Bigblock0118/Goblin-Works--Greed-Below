class_name Finds
extends Node3D
## Small things worth walking out for: a split crate or two by each ruin, with something from that
## region in it. Each is taken once, by the same rule as the piles round the camp.

## Ruin -> two crates, each as [the kind of scrap, how many]. Kinds are in builder.gd's SCRAP_NAMES.
const HOLDS := {
	"wind_tower": [[0, 5], [2, 5]], "hall": [[6, 4], [7, 3]],
	"lookout": [[0, 5], [3, 4]], "last_oak": [[3, 5], [2, 4]],
	"piers": [[2, 5], [5, 4]], "cave_in": [[8, 5], [1, 5]],
	"scrapyard": [[6, 5], [7, 4]], "kilns": [[8, 5], [5, 5]],
	"bathhouse": [[9, 5], [5, 4]], "vault": [[11, 4], [10, 3]],
	"aqueduct": [[9, 5], [1, 4]], "relay": [[10, 3], [6, 4]],
}
const World := preload("res://world.gd")
const FIRST := 74  # Scrap numbers from here to 199 are for the valley. A save remembers the ones taken.
const MODELS: Array[String] = ["scrap_stick", "scrap_flint", "scrap_fiber", "scrap_pitch", "scrap_pitch", "scrap_flint", "scrap_flint", "scrap_pitch", "scrap_flint", "scrap_flint", "scrap_flint", "scrap_flint"]

## More signs for where the outer roads part, as in view.gd: [where, facing, words].
const SIGNS: Array[Array] = [
	[Vector3(74.5, 0, 50.5), 90.0, "HOT SPRINGS, west\nQUARRY, east"],
	[Vector3(29, 0, 69), 90.0, "BURNT WOOD, south\nNobody did it"],
	[Vector3(-192, 0, 34.5), 90.0, "BLACK PINEWOOD\nStay on the road"],
	[Vector3(-334, 0, -124), 45.0, "SNOWFIELDS, north\nBring two socks"],
	[Vector3(-14.5, 0, 262), 0.0, "STEAMFIELDS, west\nIt is meant to smell"],
	[Vector3(116.5, 0, 417), 0.0, "CHARCOAL WORKS, east\nClosed. Very closed"],
	[Vector3(283, 0, -242), 0.0, "HIGH MOOR, north\nHold on to your hat"],
	[Vector3(614.5, 0, -218), 90.0, "RUST CANYONS\nMind the scrap"],
]

var world: World
var _piles: Array[StaticBody3D] = []
var _wait: float = 0.0


func _init(of_world: World) -> void:
	world = of_world
	name = "Finds"


func _ready() -> void:
	var number := FIRST
	for place in Ruins.PLACES:
		for i in 2:
			var hold: Array = HOLDS[place.kind][i]
			_crate(_free_spot(place, i), hold[0], range(number, number + hold[1]))
			number += hold[1]
	_refresh()


func _process(delta: float) -> void:
	_wait += delta
	if _wait > 0.25:
		_wait = 0.0
		_refresh()


func _refresh() -> void:
	for pile in _piles:
		var taken: bool = pile.get_meta("sids").all(func(sid: int) -> bool: return world.scrap_gathered(sid))
		if pile.visible == taken:
			pile.visible = not taken
			(pile.get_child(0) as CollisionShape3D).disabled = taken


## The nearest level, dry and open ground to a ruin, on one side of it or the other.
func _free_spot(place: Dictionary, which: int) -> Vector3:
	var turn := Basis(Vector3.UP, deg_to_rad(place.yaw))
	var floor_y: float = place.get("level", world.land_top(place.at.x, place.at.z))
	for step in 10:
		for turned in 16:
			var out := Vector3.BACK.rotated(Vector3.UP, 0.5 + which * 2.4 + turned * TAU / 16.0) * (2.5 + step)
			var at: Vector3 = place.at + turn * out
			at.y = world.land_top(at.x, at.z)
			var level := absf(at.y - floor_y) < 0.9 and absf(world.land_top(at.x + 0.7, at.z) - at.y) < 0.25 and absf(world.land_top(at.x, at.z + 0.7) - at.y) < 0.25
			var apart := _piles.is_empty() or _piles[-1].global_position.distance_to(at) > 4.0
			if level and apart and _open(Ruins.look(place.kind).solid, out):
				return at
	return Vector3.INF


static func _open(solid: Array, at: Vector3) -> bool:
	for box: Array in solid:
		var inside: Vector3 = (box[2] as Basis).inverse() * (at + Vector3.UP * 0.4 - box[0])
		var reach: Vector3 = (box[1] as Vector3) / 2.0 + Vector3.ONE * 0.9
		if absf(inside.x) < reach.x and absf(inside.y) < reach.y and absf(inside.z) < reach.z:
			return false
	return true


func _crate(at: Vector3, kind: int, sids: Array) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees.y = float(sids[0] * 37)
	var crate := MeshInstance3D.new()
	crate.mesh = Ruins.look("crate").mesh
	Undergrowth.softly(crate, 90.0, 6.0)
	holder.add_child(crate)
	var pile := StaticBody3D.new()
	pile.collision_layer = 2  # Aimed at, but never walked into.
	pile.set_meta("sids", sids)
	pile.set_meta("tag", "scrap:%d:%d" % [kind, sids[0]])
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1.3, 0.8, 1.0)
	shape.position.y = 0.35
	pile.add_child(shape)
	for i in 3:
		var bit := MeshInstance3D.new()
		bit.mesh = Models.prop(MODELS[kind])
		bit.position = [Vector3(-0.22, 0.1, 0), Vector3(0.24, 0.1, 0.06), Vector3(0.02, 0.2, -0.02)][i]
		bit.rotation_degrees.y = i * 65.0
		Undergrowth.softly(bit, 60.0, 5.0)
		pile.add_child(bit)
	holder.add_child(pile)
	add_child(holder)
	_piles.append(pile)
