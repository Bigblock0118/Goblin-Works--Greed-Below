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
	return w.last_id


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


## Route B: a powered belt carries ore straight up to the rim.
static func ramp(w: World) -> Dictionary:
	var out := _top_line(w, 6)
	out.miner = _put(w, "miner", Geo.origin("quarry") + Vector3(6, 0.5, 6))
	_put(w, "wheel", Geo.origin("quarry") + Vector3(9, 0.75, 7), {"yaw": 90})
	_link(w, out.miner, out.crusher)
	return out
