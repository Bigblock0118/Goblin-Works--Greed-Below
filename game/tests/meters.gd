extends RefCounted
## The last minute of each machine: what a player reads, and what guests get.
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
