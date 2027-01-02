extends RefCounted
## The last minute of each machine: what a player reads, the dial on it, and what guests get.
## Call run_all() with the test runner, which has check() and new_world().

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Meters := preload("res://meters.gd")
const TICK := 1.0 / 60.0


static func run_all(t: SceneTree) -> void:
	var w: World = t.new_world()
	w.execute({"c": "place", "k": "miner", "p": Geo.origin("quarry") + Vector3(0, 0.5, 2)})
	var miner := w.get_last_id()
	w.execute({"c": "place", "k": "wheel", "p": Geo.origin("quarry") + Vector3(3, 0.75, 2)})
	if w.part(miner).from == 0:
		w.execute({"c": "link", "from": w.get_last_id(), "to": miner})
	t.check(Meters.lines(w.report(miner)).is_empty(), "a new machine has nothing to say yet")
	var guest: World = t.new_world()
	guest.restore(w.data)
	for i in int(72.0 / TICK):
		w.step(TICK)
		w.watch(TICK)
		if i % 10 == 0:
			guest.apply_net_delta({"states": {str(miner): w.state(miner)}})
		guest.watch(TICK)
	var said := "\n".join(Meters.lines(w.report(miner)))
	t.check(said.begins_with("Last minute: 2 made. At this speed it can make 12 a minute\nSpent ") and said.ends_with("with nowhere to put it"), "a full miner says what it made and why it stopped (%s)" % said)
	t.check(w.report(miner).doing == "blocked" and guest.report(miner).doing == "blocked", "a guest sees the same reason")
	t.check(guest.report(miner).made == w.report(miner).made, "a guest counts the same items (%s and %s)" % [guest.report(miner).made, w.report(miner).made])

	var body := Node3D.new()
	Meters.add(body, "miner", Vector3.ONE)
	for i in 120:
		Meters.show(body, w.report(miner), 1.0 / 30.0)
	t.check(body.get_node("Meter/Dial0/Needle").rotation_degrees.z > 60.0, "the needle sits low on a blocked machine")
	var working := {"seconds": 60.0, "made": 12, "best": 12.0, "makes": true, "doing": "working", "working": 60.0, "starved": 0.0, "blocked": 0.0, "unpowered": 0.0, "broken": 0.0}
	for i in 120:
		Meters.show(body, working, 1.0 / 30.0)
	t.check(body.get_node("Meter/Dial0/Needle").rotation_degrees.z < -105.0, "the needle goes right round at full pace")
	t.check(body.find_children("*", "Label3D", true, false).is_empty(), "nothing floats over it")
	body.free()
