extends RefCounted
## The joining bench: what players read and do, the goblin who works it, and what a save and a guest keep.
## Call run_all() with the test runner, which has check() and new_world().

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const Cargo := preload("res://cargo.gd")
const BenchView := preload("res://bench_view.gd")
const TICK := 1.0 / 60.0


static func run_all(t: SceneTree) -> void:
	print("-- Joining bench")
	var w: World = t.new_world()
	var at := Geo.origin("quarry") + Vector3(0, 0, 4)
	w.execute({"c": "place", "k": "joining_bench", "p": at + Vector3(0, 0.56, 0)})
	var bench: int = w.get_last_id()
	t.check(w.part(bench).k == "joining_bench", "a bench can be placed")
	t.check(Cargo.bench_key(w, bench) == "E   put in 1 plank", "it takes planks by hand first (%s)" % Cargo.bench_key(w, bench))
	for i in 2:
		t.check(w.execute({"c": "feed", "id": bench}) == "", "a plank goes in")
	t.check("iron fittings 0/6" in "\n".join(Cargo.lines(w, bench)) and "planks 2/6" in "\n".join(Cargo.lines(w, bench)), "the panel says what is in each tray (%s)" % [Cargo.lines(w, bench)])
	w.step(TICK)
	t.check(str(w.state(bench).status) == "waiting for fittings", "and what it waits for (%s)" % w.state(bench).status)

	var data: Dictionary = w.data.duplicate(true)
	data.state[str(bench) if data.state.has(str(bench)) else bench].merge({"hold": [6, 4, 0], "out": 0}, true)
	t.check(w.restore(data), "a loaded bench")
	w.step(TICK)
	t.check(str(w.machine_state(bench)) == "Powered", "works without a belt (%s)" % w.state(bench).status)
	var lying := BenchView.goods(w.bench(bench), w.state(bench), true)
	t.check(lying.size() == 11 and lying.filter(func(g: Array) -> bool: return g[0] == 14).size() == 6, "what is in the trays can be seen, and the piece being made")
	var size: Vector3 = World.KINDS.joining_bench.size
	t.check(lying.all(func(g: Array) -> bool: return absf(g[1].origin.x) < size.x / 2 and absf(g[1].origin.z) < size.z / 2), "and none of it lies beside the bench")
	var guest: World = t.new_world()
	t.check(guest.restore(w.data) and guest.bench(bench) == w.bench(bench), "a guest sees the same trays")
	for i in int(25.0 / TICK):
		w.step(TICK)
	t.check(int(w.stock().frames) == 2 and w.state(bench).hold == [2, 0, 0], "two frames come out (%s, %s)" % [w.stock().frames, w.state(bench).hold])
	t.check(w.save_game(), "the game saves")
	var again: World = t.new_world()
	t.check(again.load_game() and int(again.stock().frames) == 2, "a save keeps the frames")

	_hands(t)
	_old_save(t)


static func _hands(t: SceneTree) -> void:
	for kind: String in MachineHands.POSTS:
		t.check(World.KINDS.has(kind), "%s is a machine" % kind)
		for post: Dictionary in MachineHands.POSTS[kind]:
			t.check(post.work in GoblinJobs.JOBS and post.outfit in GoblinOutfit.KINDS, "its goblin has a job and clothes")
			t.check(MachineHands.job(post, "Powered", 0.0) == post.work and MachineHands.job(post, "Idle", 1.0) == "wait" and MachineHands.job(post, "Idle", 100.0) == "doze", "it works, waits, and naps when nothing comes")
	var body := Node3D.new()
	t.root.add_child(body)
	MachineHands.step(body, 3, "joining_bench", "Powered", Vector3(200, 0, 0), 0.1)
	t.check(body.get_child_count() == 0, "a goblin nobody is near is not made")
	MachineHands.step(body, 3, "joining_bench", "Powered", Vector3.ZERO, 0.1)
	var hand: Goblin = body.get_node("Hand0")
	t.check(hand.visible and hand.job == "hammer", "one that is near hammers away")
	MachineHands.step(body, 3, "joining_bench", "Idle", Vector3(200, 0, 0), 0.1)
	t.check(not hand.visible and not hand.can_process(), "and costs nothing once everybody has left")
	body.free()


## Carts and haulers did not need frames before there were any.
static func _old_save(t: SceneTree) -> void:
	var w: World = t.new_world()
	w.execute({"c": "start_campaign"})
	var old: Dictionary = w.data.duplicate(true)
	old.erase("frames")
	t.check(w.restore(old) and int(w.components_left().frames) == 0, "a save without frames loads with none")
	old.merge({"wood": 50, "fittings": 20, "frames": 2}, true)
	w.restore(old)
	var at := Geo.origin("quarry") + Vector3(0, 0, 4)
	for kit: int in preload("res://unlocks.gd").GROUPS:
		old.kits[str(kit)] = true
	w.restore(old)
	var rails_say := ""
	for x: float in [0.0, 2.0]:
		rails_say += w.execute({"c": "place", "k": "rail", "p": at + Vector3(x, World.KINDS.rail.size.y / 2, 0)})
	var rail: int = w.get_last_id()
	var why := w.execute({"c": "place", "k": "cart", "on": rail, "p": w.pose(rail).origin})
	t.check(w.part(w.get_last_id()).get("k", "") == "cart" and int(w.components_left().frames) == 1, "a cart takes a frame (%s%s)" % [rails_say, why])
	old = w.data.duplicate(true)
	old.erase("frames")
	t.check(w.restore(old) and int(w.components_left().frames) == 0, "a cart from before frames owes none (%s)" % [w.components_left()])
