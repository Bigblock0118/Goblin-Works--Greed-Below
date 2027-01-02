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
	OutletView.add(body, "miner")
	for i in 60 * 30:
		w.step(1.0 / 60.0)
	OutletView.step(body, w, miner, 0.1)
	t.check(_waiting(body) == 4, "ore that nothing takes lies in the spout")
	t.check(MinerHelp.lines(w, miner, name_of, 0.0)[0].begins_with("Its spout is full, and nothing takes the ore. Put a crusher"), "and the miner says what to build")
	w.execute({"c": "place", "k": "crusher", "p": o + Vector3(0, 0.75, 6)})
	if w.part(miner).to == 0:
		w.execute({"c": "link", "from": miner, "to": w.get_last_id()})
	for i in 60:
		OutletView.step(body, w, miner, 0.1)
	t.check(_waiting(body) == 0, "the belt takes it")
	t.check(body.get_node("Spout").global_basis.z.dot(Vector3.BACK) < -0.99, "the spout points at the crusher")
	body.free()
	ways_out(t)


static func _waiting(body: Node3D) -> int:
	return body.get_node("Spout").get_children().filter(func(lump: Node3D) -> bool: return lump.visible).size()


## The way out is a fall from the chute onto the belt, whichever way the next machine lies, and the way
## in is from above.
static func ways_out(t: SceneTree) -> void:
	var wrong: Array = []
	for kind: String in Ports.OUT:
		for i in 12:
			var pose := Transform3D(Basis(Vector3.UP, 0.7), Vector3(3, 1, 2))
			var to := pose.origin + Basis(Vector3.UP, i * TAU / 12) * Vector3(0, 0, 4)
			var down := Ports.way_out(kind, pose, to)
			if down.size() != 3 or down[0].y <= down[1].y or down[1].y <= down[2].y:
				wrong.append("%s does not fall" % kind)
			elif down[2].y < pose.origin.y - World.KINDS[kind].size.y / 2.0:
				wrong.append("%s drops things into the ground" % kind)
			elif i % 3 == 0 and not kind in ["cam_hammer", "trip_hammer"] and (down[2] - pose.origin).dot(to - pose.origin) < 0.0:
				wrong.append("%s lets things out at the far side" % kind)
	t.check(wrong.is_empty(), "every machine's chute faces what it feeds, and drops onto the belt %s" % [wrong])
	t.check(Ports.way_out("beam", Transform3D.IDENTITY, Vector3.RIGHT).is_empty(), "what makes nothing has no chute")
	var bare: Array = []
	for kind: String in World.FEEDS:
		if not World.FEEDS[kind].is_empty() and not Ports.OUT.has(kind) and not kind in ["bin", "tipper", "chute", "slat_belt", "flap_gate"]:
			bare.append(kind)
	t.check(bare.is_empty(), "every machine that makes something has a chute %s" % [bare])
