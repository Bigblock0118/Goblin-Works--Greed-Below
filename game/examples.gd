extends RefCounted
## Editable starter designs, built with the same commands a player uses.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")


static func _put(w: World, kind: String, at: Vector3, extra := {}) -> int:
	var command := {"c": "place", "k": kind, "p": at}
	command.merge(extra)
	var problem := w.execute(command)
	if problem != "":
		push_warning("Example could not place %s: %s" % [kind, problem])
		return 0
	var id := w.last_id
	w.wire_up(id)
	return id


static func _link(w: World, from: int, to: int) -> void:
	var problem := w.execute({"c": "link", "from": from, "to": to})
	if problem != "":
		push_warning("Example link failed: " + problem)


static func drawbridge(w: World) -> Dictionary:
	var deck := _put(w, "deck", Vector3(-1.75, 2.075, -8), {"len": 4.5})
	var hinge := _put(w, "hinge", Vector3(-4.08, 2.075, -8))
	var ram := _put(w, "ram", Vector3(-5, 2.5, -6.6))
	var wheel := _put(w, "wheel", Vector3(-8, 2.75, -9))
	_link(w, hinge, deck)
	_link(w, ram, hinge)
	_link(w, wheel, ram)
	w.execute({"c": "lock", "id": hinge})  # Set free, for the ram to move.
	return {"deck": deck, "hinge": hinge, "ram": ram, "wheel": wheel}


static func has_bridge(w: World) -> bool:
	return w.place_problem({"k": "hinge", "p": Vector3(-4.08, 2.075, -8)}) != ""


## A lift that runs by itself at two speeds. A lever shifts its gearbox, which is two pairs of
## gears with a clutch each, and trip plates at the top and bottom send it back.
static func gearbox(w: World) -> Dictionary:
	var o := Vector3(6, 1.25, -1)
	var out := {}
	out.wheel = _put(w, "wheel", o)
	_put(w, "shaft", o + Vector3(0, 0, 2.25), {"yaw": 90, "len": 4.0})
	out.output = _put(w, "shaft", o + Vector3(2, 0, 3), {"yaw": 90, "len": 4.0})
	var clutches: Array[int] = []
	for pair: Array in [[1.25, 1.0, 1.0], [3.25, 0.5, 1.5]]:
		_put(w, "gear", o + Vector3(0, 0, pair[0]), {"len": pair[1]})
		_put(w, "gear", o + Vector3(1, 0, pair[0]), {"len": pair[2]})
		clutches.append(_put(w, "clutch", o + Vector3(1, 0, pair[0] + 0.35), {"yaw": 90}))
		_put(w, "gear", o + Vector3(1, 0, pair[0] + 0.7))
		_put(w, "gear", o + Vector3(2, 0, pair[0] + 0.7))
	out.clutches = clutches
	out.lever = _put(w, "lever", Vector3(9.5, 0.35, 1.5))
	var other := _put(w, "linkage", Vector3(9.5, 0.2, 3))
	w.execute({"c": "adjust", "id": other, "dir": 1})
	w.execute({"c": "adjust", "id": other, "dir": 1})
	_link(w, out.lever, clutches[0])
	_link(w, out.lever, other)
	_link(w, other, clutches[1])
	for post: Vector3 in [Vector3(0, 0, 0.75), Vector3(0, 0, 4.1), Vector3(2, 0, 1.3), Vector3(2, 0, 4.7)]:
		_put(w, "beam", Vector3(o.x + post.x, 0.59, o.z + post.z), {"up": true, "len": 1.18})
	for z: float in [1.6, 3.6]:
		_put(w, "beam", Vector3(7, 0.47, o.z + z), {"up": true, "len": 0.94})
	# The lift, hung from an arm on a mast.
	_put(w, "beam", Vector3(8, 0.47, 4.45), {"up": true, "len": 0.94})
	out.winch = _put(w, "winch", Vector3(8, 1.25, 4.45))
	_put(w, "beam", Vector3(10.5, 3.5, 6.5), {"up": true, "len": 7.0})
	_put(w, "beam", Vector3(9.2, 7.1, 6.5), {"len": 3.0})
	out.deck = _put(w, "deck", Vector3(8, 0.075, 6.5))
	out.sheave = _put(w, "sheave", Vector3(8, 6.8, 6.5))
	_link(w, out.winch, out.sheave)
	_link(w, out.sheave, out.deck)
	var flip := _put(w, "linkage", Vector3(10, 1.5, 5))
	for i in 3:
		w.execute({"c": "adjust", "id": flip, "dir": 1})
	for y: float in [0.1, 0.075 + w.part(out.winch).set]:
		_link(w, _put(w, "trip", Vector3(9.3, y, 6.5)), flip)
	_link(w, flip, out.winch)
	return out


static func _top_line(w: World, x: float) -> Dictionary:
	var o := Geo.origin("quarry")
	var crusher := _put(w, "crusher", o + Vector3(x, 12.5, -11))
	var smelter := _put(w, "smelter", o + Vector3(x, 12.5, -12.5))
	var chest := _put(w, "chest", o + Vector3(x, 12.4, -14))
	var wheel := _put(w, "wheel", o + Vector3(0, 12.75, -14))
	_link(w, crusher, smelter)
	_link(w, smelter, chest)
	return {"crusher": crusher, "smelter": smelter, "chest": chest, "wheel": wheel}


## Route A: a winch lift carries a bin of ore up the cliff.
static func lift(w: World) -> Dictionary:
	var o := Geo.origin("quarry")
	var out := _top_line(w, -4)
	out.miner = _put(w, "miner", o + Vector3(-6.2, 0.5, -8.9))
	out.deck = _put(w, "deck", o + Vector3(-4, 0.075, -8.9))
	out.bin = _put(w, "bin", o + Vector3(-4.4, 0.55, -8.9), {"on": out.deck})
	# A mast at the edge of the cliff holds a rope pulley over the lift.
	_put(w, "beam", o + Vector3(-4, 13.25, -10.3), {"up": true, "len": 2.5})
	_put(w, "beam", o + Vector3(-4, 14.6, -9.5), {"yaw": 90, "len": 2.0})
	out.sheave = _put(w, "sheave", o + Vector3(-4, 14.3, -8.9))
	out.winch = _put(w, "winch", o + Vector3(-1.6, 12.3, -11.5), {"yaw": 270})
	out.clutch = _put(w, "clutch", o + Vector3(-0.8, 12.3, -13))
	_put(w, "wheel", o + Vector3(-7.2, 0.75, -6.5), {"yaw": 90})
	_link(w, out.winch, out.sheave)
	_link(w, out.sheave, out.deck)
	_link(w, out.wheel, out.clutch)
	_link(w, out.clutch, out.winch)
	_link(w, out.miner, out.bin)
	_link(w, out.bin, out.crusher)
	return out


static func has_lift(w: World) -> bool:
	return w.place_problem({"k": "miner", "p": Geo.origin("quarry") + Vector3(-6.2, 0.5, -8.9)}) != ""


## Route B: a powered belt carries ore straight up to the rim.
static func ramp(w: World) -> Dictionary:
	var out := _top_line(w, 6)
	out.miner = _put(w, "miner", Geo.origin("quarry") + Vector3(6, 0.5, 6))
	_put(w, "wheel", Geo.origin("quarry") + Vector3(9, 0.75, 7), {"yaw": 90})
	_link(w, out.miner, out.crusher)
	return out


## Route C: pit crushing into a multi-cargo lift bin, dumping via tipper, hopper, gravity chute and powered slat belt.
static func chute_relay(w: World) -> Dictionary:
	var o := Geo.origin("quarry")
	var out := {}
	out.miner = _put(w, "miner", o + Vector3(0.0, 0.5, -8.9))
	out.crusher = _put(w, "crusher", o + Vector3(1.6, 0.5, -8.9))
	out.pit_wheel = _put(w, "wheel", o + Vector3(-1.2, 0.75, -6.5), {"yaw": 90})
	out.deck = _put(w, "deck", o + Vector3(3.6, 0.075, -8.9))
	out.bin = _put(w, "bin", o + Vector3(3.2, 0.55, -8.9), {"on": out.deck})
	_put(w, "beam", o + Vector3(3.6, 13.25, -10.3), {"up": true, "len": 2.5})
	_put(w, "beam", o + Vector3(3.6, 14.6, -9.5), {"yaw": 90, "len": 2.0})
	out.sheave = _put(w, "sheave", o + Vector3(3.6, 14.3, -8.9))
	out.winch = _put(w, "winch", o + Vector3(6.0, 12.3, -11.5), {"yaw": 270})
	out.clutch = _put(w, "clutch", o + Vector3(6.8, 12.3, -13.0))
	out.wheel = _put(w, "wheel", o + Vector3(7.6, 12.75, -14.0))
	var tipper_pad := _put(w, "beam", o + Vector3(3.2, 12.1, -11.1), {"len": 1.0})
	out.tipper = _put(w, "tipper", o + Vector3(3.2, 12.55, -11.1), {"on": tipper_pad})
	var hopper_pad := _put(w, "beam", o + Vector3(3.2, 12.1, -12.4), {"len": 1.0})
	out.hopper = _put(w, "hopper", o + Vector3(3.2, 12.6, -12.4), {"on": hopper_pad})
	var chute_pad := _put(w, "beam", o + Vector3(3.2, 12.1, -13.8), {"len": 1.0})
	out.chute = _put(w, "chute", o + Vector3(3.2, 12.375, -13.8), {"on": chute_pad, "yaw": 90, "len": 1.2})
	out.smelter = _put(w, "smelter", o + Vector3(3.2, 12.5, -15.3))
	out.slat_belt = _put(w, "slat_belt", o + Vector3(3.2, 12.175, -17.0), {"yaw": 90, "len": 1.8})
	out.chest = _put(w, "chest", o + Vector3(3.2, 12.4, -18.8))
	_link(w, out.winch, out.sheave)
	_link(w, out.sheave, out.deck)
	_link(w, out.wheel, out.clutch)
	_link(w, out.clutch, out.winch)
	_link(w, out.wheel, out.slat_belt)
	_link(w, out.miner, out.crusher)
	_link(w, out.crusher, out.bin)
	_link(w, out.bin, out.tipper)
	_link(w, out.tipper, out.hopper)
	_link(w, out.hopper, out.chute)
	_link(w, out.chute, out.smelter)
	_link(w, out.smelter, out.slat_belt)
	_link(w, out.slat_belt, out.chest)
	return out


## A mine railway from the quarry floor, out along the road and down to the marsh. Two miners fill
## two bins on the cart, and a winch hauls it there and back. A docking clamp stops it at a small
## smelter on the way, which takes one load, and the other goes on to the marsh.
static func railway(w: World) -> Dictionary:
	var o := Geo.origin("quarry")
	var out := {"rails": []}
	var turns: Array[Vector3] = [Vector3(203, 0, 7.5), Vector3(205, 0, 42), Vector3(205, 0, 51), Vector3(198, 0, 120), Vector3(178, 0, 196)]
	for i in turns.size() - 1:
		var run := turns[i + 1] - turns[i]
		var pieces := ceili(run.length() / 9.0)
		for j in range(0 if i == 0 else 1, pieces + 1):
			var at := turns[i] + run * (float(j) / pieces)
			at.y = w.land_top(at.x, at.z) + 0.1
			out.rails.append(_put(w, "rail", at))
	out.cart = _put(w, "cart", Vector3.ZERO, {"on": out.rails[0]})
	if out.cart == 0:
		return out
	var bed := w.pose(out.cart)
	out.bin = _put(w, "bin", bed * Vector3(-0.4, 0.7, 0), {"on": out.cart})
	out.second_bin = _put(w, "bin", bed * Vector3(0.4, 0.7, 0), {"on": out.cart})
	out.miner = _put(w, "miner", o + Vector3(5, 0.5, 6.5))
	out.second_miner = _put(w, "miner", o + Vector3(1, 0.5, 6.5))
	out.winch = _put(w, "winch", o + Vector3(6, 0.3, 9))
	out.wheel = _put(w, "wheel", o + Vector3(8.5, 0.75, 6))
	_link(w, out.miner, out.bin)
	_link(w, out.second_miner, out.second_bin)
	_link(w, out.wheel, out.winch)
	_link(w, out.wheel, out.miner)
	_link(w, out.wheel, out.second_miner)
	out.chest = _smelter_by(w, out.bin, w.pose(out.rails[-1]).origin)
	var stop: int = out.rails[10]
	var at := w.pose(stop).origin
	out.dock = _put(w, "dock", at + Vector3.RIGHT, {"on": stop})
	out.halfway_chest = _smelter_by(w, out.second_bin, at)
	return out


## A crusher, smelter and chest in a row beside a track, for what a bin brings there.
static func _smelter_by(w: World, bin: int, track: Vector3) -> int:
	var crusher := _on_ground(w, "crusher", track + Vector3(-2.2, 0, 0), 0.5)
	var smelter := _on_ground(w, "smelter", track + Vector3(-3.9, 0, 0), 0.5)
	var chest := _on_ground(w, "chest", track + Vector3(-5.6, 0, 0), 0.4)
	_link(w, _on_ground(w, "wheel", track + Vector3(-3, 0, 3), 0.75), crusher)
	_link(w, bin, crusher)
	_link(w, crusher, smelter)
	_link(w, smelter, chest)
	return chest


## Stands a machine on the highest ground under it, since roads slope.
static func _on_ground(w: World, kind: String, at: Vector3, up: float) -> int:
	var top := -INF
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.6, 0.6]:
			top = maxf(top, w.land_top(at.x + x, at.z + z))
	return _put(w, kind, Vector3(at.x, top + up, at.z))
