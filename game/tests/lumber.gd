extends RefCounted
## Checks for lumberjack camps in the real valley: where their trees go, what a player sees and reads,
## and what a save and a guest keep. Call run_all() with the test runner.
## The rules alone are checked in ../../factory/rules/tests/lumber.rs.

const Cargo := preload("res://cargo.gd")
const World := preload("res://world.gd")
const TICK := 1.0 / 60.0
const AT := Vector3(104, 0, 14)


static func run_all(t: SceneTree) -> void:
	print("-- Lumberjack camps")
	_what_it_says(t)
	_growing(t)
	_in_the_valley(t)


static func _what_it_says(t: SceneTree) -> void:
	t.check(CampView.room_says(8) == "Room for 8 of 8 trees: 12 timber a minute.", "a camp with room says what it makes (%s)" % CampView.room_says(8))
	t.check(CampView.room_says(5).begins_with("Room for 5 of 8 trees: 7.5 timber a minute. Clear ground"), "and a cramped one how to get more")
	t.check(CampView.room_says(0).begins_with("No room"), "and one with no room says so")
	t.check(Models.has("lumber_camp"), "it has a model")
	t.check(Unlocks.GROUPS[GoblinFactory.part_kit("lumber_camp")].parts.contains("Lumberjack Camp"), "its kit names it")


static func _growing(t: SceneTree) -> void:
	t.check(CampView.growth(1, 1, 0.0, 8) == 0.0, "a felled tree starts again from nothing")
	t.check(CampView.growth(1, 8, 0.0, 8) == 1.0, "and is full grown by the time its turn comes")
	var steady := true
	for turn in 8:
		var was := -1.0
		for i in 80:  # From the moment it is felled to the moment it is felled again.
			var now := CampView.growth(turn, turn + i / 10, (i % 10) / 10.0, 8)
			steady = steady and now >= was
			was = now
	t.check(steady, "trees only ever grow between two fellings")


static func _in_the_valley(t: SceneTree) -> void:
	var w: World = t.new_world()
	var spot := Vector3(AT.x, w.land_top(AT.x, AT.z) + 1.1, AT.z)
	var shown := w.stand_at(World.base_of({"k": "lumber_camp", "p": [spot.x, spot.y, spot.z]}))
	var problem := w.execute({"c": "place", "k": "lumber_camp", "p": spot})
	var id := w.get_last_id()
	var stand := w.camp_stand(id)
	t.check(problem == "" and stand.size() == 8, "a camp on the open ground has all its trees (%s %d)" % [problem, stand.size()])
	t.check(stand == shown, "the preview shows the trees that the camp then has")
	var on_ground := stand.all(func(tree: Array) -> bool: return absf(tree[1].y - w.land_top(tree[1].x, tree[1].z)) < 0.4)
	t.check(on_ground, "they stand on the ground")

	var body := Node3D.new()
	t.root.add_child(body)
	body.global_transform = w.pose(id)
	CampView.add(body)
	var woods := [JSON.stringify(w.data.get("trees")), JSON.stringify(w.data.get("tree_hits"))]
	var blows := [0, 0]
	var before := CampView.heard
	CampView.heard = func(_at: Vector3, felled: bool) -> void: blows[int(felled)] += 1
	var timber := w.timber_left()
	for i in 60 * 62:
		w.step(TICK)
		if i % 4 == 0:
			CampView.step(body, w, id, TICK * 4, spot)
	CampView.heard = before
	t.check(w.timber_left() - timber == 12, "it cuts 12 timber in a minute (%d)" % (w.timber_left() - timber))
	t.check(woods == [JSON.stringify(w.data.get("trees")), JSON.stringify(w.data.get("tree_hits"))], "and leaves the valley's own trees alone")
	t.check(blows[1] == 4 and blows[0] > 0, "the axes are heard, and every tree that falls (%s)" % [blows])
	var camp: CampView = body.get_node("Camp")
	t.check(camp._crew.size() == 2 and camp._trees.size() == 8, "two goblins work among eight trees")
	var strayed := camp._crew.any(func(who: Dictionary) -> bool: return who.goblin.global_position.distance_to(spot) > 10.0)
	t.check(not strayed, "and stay near the camp")

	t.check("\n".join(Cargo.lines(w, id)).contains("timber"), "the panel says what it makes (%s)" % [Cargo.lines(w, id)])
	var twin: World = t.new_world()
	t.check(twin.restore(w.data.duplicate(true)) and twin.state(id).made == w.state(id).made and is_equal_approx(twin.state(id).t, w.state(id).t), "a save or a guest has the same tree half cut")
	t.check(twin.camp_stand(id) == stand, "in the same stand")
	body.free()
