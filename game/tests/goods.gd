extends RefCounted
## Fuel and timber on belts: what players read, what is drawn, and what a save and a guest keep.
## Call run_all() with the test runner, which has check() and new_world().

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Cargo := preload("res://cargo.gd")
const TICK := 1.0 / 60.0


static func run_all(t: SceneTree) -> void:
	for cargo: int in Cargo.MODELS:
		var box: AABB = Models.cargo(Cargo.model(cargo)).get_aabb()
		t.check(box.size.x < 0.5 and box.size.z < 0.5 and box.position.y > -0.03 and box.size.y > 0.02, "%s sits on a belt (%s)" % [Cargo.model(cargo), box])

	var w: World = t.new_world()
	var at := Geo.origin("quarry")
	var kiln := _place(w, "kiln", at + Vector3(0, 0.65, 2))
	var smelter := _place(w, "smelter", at + Vector3(4, 0.5, 2))
	t.check(w.part(kiln).to == 0, "a new kiln fills the shared stock")
	t.check(Cargo.lines(w, kiln)[0].begins_with("Puts charcoal in your stock. Press L"), "and says so")
	t.check(w.execute({"c": "link", "from": kiln, "to": smelter}) == "" and Cargo.lines(w, kiln).is_empty(), "a player can send its charcoal to a smelter")
	var wheel := _place(w, "wheel", at + Vector3(0, 0.75, 6))
	if w.part(kiln).from == 0:
		t.check(w.execute({"c": "link", "from": wheel, "to": kiln}) == "", "a wheel turns the kiln's belt")
	t.check(w.execute({"c": "feed", "id": kiln}) == "", "the kiln takes timber")
	t.check(w.out_cargo(kiln) == 8, "its belt carries charcoal")
	var before: int = w.stock().charcoal
	for i in int(20.0 / TICK):
		w.step(TICK)
	t.check(w.stock().charcoal == before and w.state(smelter).hold == [2, 0, 0], "both pieces reach the smelter (%s, %s)" % [w.state(smelter).hold, w.state(kiln).status])
	t.check(Cargo.lines(w, smelter) == ["Beside it: 2 charcoal. It uses this before your stock"], "the smelter says what it has")

	var guest: World = t.new_world()
	guest.restore(w.data)
	t.check(guest.state(smelter).hold == [2, 0, 0], "a guest sees the same fuel")
	t.check(w.save_game(), "the game saves")
	var again: World = t.new_world()
	t.check(again.load_game() and again.state(smelter).hold == [2, 0, 0], "a save keeps the fuel")
	var old: Dictionary = w.data.duplicate(true)
	for id: Variant in old.state:
		old.state[id].erase("hold")
	t.check(again.restore(old) and again.state(smelter).hold == [0, 0, 0], "a save from before this loads")

	var hopper := _place(w, "hopper", at + Vector3(0, 2.0, -4))
	var mill := _place(w, "sawmill", at + Vector3(0, 0.55, -4))
	t.check(w.part(hopper).to == smelter and w.hand_cargo(hopper) == 8, "a hopper over a smelter takes charcoal")
	w.execute({"c": "link", "from": hopper, "to": mill})
	t.check(Cargo.load_key(w, hopper).begins_with("E   load 1 timber (0/"), "one that feeds a sawmill takes timber (%s)" % Cargo.load_key(w, hopper))

	_gate(t)
	_ores(t)


## Each seam on the real map, and a miner that gets the right thing from each.
static func _ores(t: SceneTree) -> void:
	var w: World = t.new_world()
	for seam in Geo.seams():
		var middle: Vector3 = (seam.from + seam.to) / 2.0
		t.check(w.seam_at(middle).get("cargo", -1) == seam.cargo, "%s gives %s" % [seam.name, Cargo.NAMES[seam.cargo]])
		if seam.cargo == 0:
			continue
		var top: float = w.land_top(middle.x, middle.z)
		w.execute({"c": "place", "k": "miner", "p": Vector3(middle.x, top + 0.5, middle.z)})
		t.check(not w.seam_at(w.pose(w.get_last_id()).origin).is_empty(), "a miner can stand on it (the ground is at %.1f m, the seam goes up to %.1f)" % [top, seam.to.y])


## A flap gate that takes coal out of a mixed chute.
static func _gate(t: SceneTree) -> void:
	var w: World = t.new_world()
	var at := Geo.origin("quarry") + Vector3(0, 0, 4)
	var gate := _place(w, "flap_gate", at + Vector3(0, 1.4, 0))
	var left := _place(w, "chest", at + Vector3(-1.5, 0.4, 0))
	var right := _place(w, "chest", at + Vector3(1.5, 0.4, 0))
	t.check(w.part(gate).to == left and w.part(gate).alt == right, "a gate links the two chests beside it")
	var chute := _place(w, "chute", at + Vector3(0, 2.5, 0))
	var data: Dictionary = w.data.duplicate(true)
	data.state[str(chute) if data.state.has(str(chute)) else chute].merge({"in": 3, "cargo": 2, "line": [2, 9, 2]}, true)
	t.check(w.restore(data) and Array(w.loads(chute)) == [2, 9, 2], "a save keeps what is on a mixed chute")
	for i in 11:
		w.execute({"c": "adjust", "id": gate, "dir": 1})
	var said := "\n".join(Cargo.gate_lines(w, gate, func(id: int) -> String: return "#%d" % id))
	t.check(said == "First outlet: #%d. Second: #%d\nIt sends coal to the first outlet, the rest to the second" % [left, right], "the panel says what it sorts (%s)" % said)
	for i in int(5.0 / TICK):
		w.step(TICK)
	t.check(w.state(left).in == 1 and w.state(left).cargo == 9 and w.state(right).in == 2, "coal goes one way and ingots the other")


static func _place(w: World, kind: String, at: Vector3) -> int:
	w.execute({"c": "place", "k": kind, "p": at})
	return w.get_last_id()
