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


static func _place(w: World, kind: String, at: Vector3) -> int:
	w.execute({"c": "place", "k": kind, "p": at})
	return w.get_last_id()
