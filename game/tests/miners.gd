extends RefCounted
## What a player can see about a miner: where it goes, where the ore comes out and why it stands still.
## Call run_all() with the test runner, which has check() and new_world().

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const MinerHelp := preload("res://miner_help.gd")


static func run_all(t: SceneTree) -> void:
	var w: World = t.new_world()
	var o := Geo.origin("quarry")
	var spot := func(at: Vector3) -> Dictionary: return {"k": "miner", "p": o + at}
	t.check(w.place_problem(spot.call(Vector3(0, 0.5, 2))) == "", "a miner can go on the ore")
	t.check(w.place_problem(spot.call(Vector3(14, 0.5, 14))) == "No ore here.", "a miner in hand is refused off the ore")
	t.check(MinerHelp.nearest(w, o + Vector3(14, 0.5, 2), 0.0) == "Nearest ore: Iron Seam, 7 m to your left.", "it says where the ore is (%s)" % MinerHelp.nearest(w, o + Vector3(14, 0.5, 2), 0.0))
	t.check(MinerHelp.nearest(w, o + Vector3(14, 0.5, 2), PI / 2.0).ends_with("ahead."), "and which way that is once the player turns")

	var name_of := func(id: int) -> String: return str(w.part(id).k)
	w.execute({"c": "place", "k": "miner", "p": o + Vector3(0, 0.5, 2)})
	var miner := w.get_last_id()
	w.step(1.0 / 60.0)
	t.check("waterwheel" in MinerHelp.lines(w, miner, name_of, 0.0)[0], "a miner that nothing turns asks for a belt")
	w.execute({"c": "place", "k": "wheel", "p": o + Vector3(3, 0.75, 2)})
	if w.part(miner).from == 0:
		w.execute({"c": "link", "from": w.get_last_id(), "to": miner})
	var body := Node3D.new()
	t.root.add_child(body)
	body.global_position = w.pose(miner).origin
	MinerView.add(body)
	for i in 60 * 30:
		w.step(1.0 / 60.0)
	MinerView.step(body, w, miner, 0.1)
	t.check(_waiting(body) == 4, "ore that nothing takes lies in the spout")
	t.check(MinerHelp.lines(w, miner, name_of, 0.0)[0].begins_with("Its spout is full, and nothing takes the ore. Put a crusher"), "and the miner says what to build")
	w.execute({"c": "place", "k": "crusher", "p": o + Vector3(0, 0.75, 6)})
	if w.part(miner).to == 0:
		w.execute({"c": "link", "from": miner, "to": w.get_last_id()})
	for i in 60:
		MinerView.step(body, w, miner, 0.1)
	t.check(_waiting(body) == 0, "the belt takes it")
	t.check(body.get_node("Spout").global_basis.z.dot(Vector3.BACK) < -0.99, "the spout points at the crusher")
	body.free()
	ways_out(t)


static func _waiting(body: Node3D) -> int:
	return body.get_node("Spout").get_children().filter(func(lump: Node3D) -> bool: return lump.visible).size()


## The way out is a fall from the chute onto the belt, whichever way the next machine lies.
static func ways_out(t: SceneTree) -> void:
	var down := Ports.way_out("miner", Vector3.ZERO, Vector3.RIGHT, 0.5)
	t.check(down.size() == 3 and down[0].y > down[1].y and down[1].y > down[2].y and down[2].x > down[1].x, "ore slides down the chute and drops onto the belt")
	t.check(Ports.way_out("beam", Vector3.ZERO, Vector3.RIGHT, 0.5).is_empty(), "what makes nothing has no chute")
