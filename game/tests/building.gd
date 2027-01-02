extends RefCounted
## Building by hand: which way a part faces, how it lines up, rows, and taking things away.

const World := preload("res://world.gd")


static func run_all(suite: SceneTree) -> void:
	print("-- Building by hand")
	var game: Node3D = load("res://main.tscn").instantiate()
	game.world.save_path = "user://test_building.json"
	game.look_path = "user://test_building_look.json"
	# Games left over from other checks share the physics space.
	var apart := SubViewport.new()
	apart.own_world_3d = true
	suite.root.add_child(apart)
	apart.add_child(game)
	await suite.frames(30)
	var b = game.builder
	var w: World = game.world
	var at := func(feet: Vector3, look: Vector3) -> void:
		game.player.position = feet
		game.player.velocity = Vector3.ZERO
		await suite.frames(2)
		var way: Vector3 = look - game.player.camera.global_position
		game.player.rotation.y = atan2(-way.x, -way.z)
		game.player.camera.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())
		await suite.frames(3)
	var clear := func() -> void:
		if not w.ids().is_empty():
			w.execute({"c": "remove", "ids": Array(w.ids())})
		await suite.frames(3)

	# A beam runs away from the player, a machine shows its front.
	b.hold("beam")
	await at.call(Vector3(0, 0.05, 6), Vector3(0, 0, 3))
	suite.check(posmod(b.yaw, 180) == 90, "a beam runs away from the player (%d)" % b.yaw)
	await at.call(Vector3(-4, 0.05, 4), Vector3(-1, 0, 4))
	suite.check(posmod(b.yaw, 180) == 0, "and turns with them (%d)" % b.yaw)
	b.hold("smelter")
	await at.call(Vector3(-4, 0.05, 4), Vector3(-1, 0, 4))
	suite.check((Basis(Vector3.UP, deg_to_rad(b.yaw)) * Vector3.BACK).dot(Vector3.LEFT) > 0.99, "a smelter's mouth faces the player")
	b._turn(15)
	var turned: int = b.yaw
	await at.call(Vector3(0, 0.05, 7), Vector3(0, 0, 4))
	suite.check(b.yaw == turned, "a part that was turned by hand stays as it is")

	# Against a deck that stands askew.
	w.execute({"c": "place", "k": "deck", "p": Vector3(0, 0.075, 3), "yaw": 30})
	var deck: int = w.last_id
	var frame: Transform3D = w.pose(deck)
	b.hold("deck")
	await at.call(Vector3(0, 0.05, 6.5), frame * Vector3(0.1, 0.07, 0.8))
	b.try_place()
	suite.check(w.ids().size() == 2 and w.pose(w.last_id).origin.distance_to(frame * Vector3(0, 0, 2)) < 0.01 and posmod(int(w.part(w.last_id).yaw) - 30, 90) == 0, "a deck carries on from the edge of one that stands askew (%s)" % b.message)
	b.hold("beam")
	b.upright = true
	await at.call(Vector3(0, 0.25, 6.5), frame * Vector3(-0.85, 0.07, 0.1))
	b.try_place()
	var post: int = w.last_id
	var foot: Vector3 = frame.affine_inverse() * w.pose(post).origin
	suite.check(w.part(post).k == "beam" and absf(foot.x + 0.9) < 0.01 and absf(foot.z) < 0.01, "a post slides flush with the deck's edge and centres itself (%s %s)" % [foot, b.message])
	await at.call(Vector3(0, 0.25, 6.5), w.pose(post).origin + Vector3(0, 1.3, 0.1))
	b.try_place()
	suite.check(w.pose(w.last_id).origin.distance_to(w.pose(post).origin + Vector3.UP * 3.0) < 0.01, "another post goes on top of it (%s)" % b.message)
	await clear.call()

	# End to end, seen from the side.
	w.execute({"c": "place", "k": "slat_belt", "p": Vector3(0, 0.4, 3), "yaw": 0})
	b.hold("slat_belt")
	await at.call(Vector3(1.3, 0.05, 6), Vector3(1.4, 0.45, 3.3))
	b.try_place()
	suite.check(w.part(w.last_id).yaw == 0 and w.pose(w.last_id).origin.distance_to(Vector3(3, 0.4, 3)) < 0.01, "a belt carries on from the end of another (%s, %s)" % [b.candidate, b.message])
	await clear.call()

	# A row, by holding left click and looking along it.
	b.hold("deck")
	await at.call(Vector3(0, 0.05, 7.5), Vector3(0, 0, 5))
	b._start_row()
	await suite.frames(2)
	b._let_go_of_row()
	suite.check(w.ids().size() == 1, "a click builds one deck (%s)" % b.message)
	await clear.call()
	await at.call(Vector3(0, 0.05, 7.5), Vector3(-3, 0, 5))
	b._start_row()
	await at.call(Vector3(0, 0.05, 7.5), Vector3(3, 0, 5))
	suite.check(b._zoop_places.size() == 4, "dragging shows a row (%d, %s)" % [b._zoop_places.size(), b._zoop_stop])
	b._let_go_of_row()
	suite.check(w.ids().size() == 4, "and letting go builds it (%s)" % b.message)
	b.press(KEY_Z, true)
	suite.check(w.ids().is_empty(), "one undo takes back the row")
	await at.call(Vector3(0, 0.05, 7.5), Vector3(-3, 0, 5))
	b._start_row()
	await at.call(Vector3(0, 0.05, 7.5), Vector3(3, 0, 5))
	b._give_up()
	b._let_go_of_row()
	suite.check(w.ids().is_empty() and not b._zoop_active, "right click gives up on a row")

	# Out past the edge of the deck underfoot, over nothing.
	w.execute({"c": "place", "k": "deck", "p": Vector3(0, 4, 3), "yaw": 0})
	await suite.frames(3)
	b.hold("deck")
	await at.call(Vector3(0, 4.1, 3.2), Vector3(0, 4, 1.2))
	b.try_place()
	suite.check(w.ids().size() == 2 and w.pose(w.last_id).origin.distance_to(Vector3(0, 4, 1)) < 0.01, "a deck goes on past the edge underfoot (%s, %s, standing at %s)" % [w.pose(w.last_id).origin, b.message, game.player.position])
	await at.call(Vector3(0, 4.1, 3.2), Vector3(0, 4, -0.8))
	b.try_place()
	suite.check(w.ids().size() == 3 and w.pose(w.last_id).origin.distance_to(Vector3(0, 4, -1)) < 0.01, "and another past that one (%s)" % b.message)

	# Taking apart is a mode of its own.
	await at.call(Vector3(0, 4.1, 3.2), Vector3(0, 4.07, 1))
	b._give_up()
	suite.check(w.ids().size() == 3 and b.message.begins_with("Press X"), "right click takes nothing down in build mode, and says what does")
	b.press(KEY_X)
	await suite.frames(3)
	suite.check(b.apart and not b.build_mode and b._ghosts.get_child_count() == 1 and b.aim_text().contains("Left click"), "X marks what would come down (%s)" % b.aim_text())
	b._take_away()
	suite.check(w.ids().size() == 2, "and a click takes it down (%s)" % b.message)
	b.press(KEY_Z, true)
	suite.check(w.ids().size() == 3, "undo puts it back")
	b.press(KEY_B)
	suite.check(b.build_mode and not b.apart, "B goes back to building")
	await clear.call()

	# The part in hand says what it will join, and can be copied from one that is there.
	w.execute({"c": "place", "k": "smelter", "p": Vector3(0, 0.5, 2), "yaw": 0})
	b.hold("crusher")
	b.message = ""
	await at.call(Vector3(-2, 0.05, 6), Vector3(-2, 0, 3))
	await suite.frames(12)
	suite.check(b.hint_text().contains("press F on it to connect it to the smelter"), "the screen says what a crusher could be connected to (%s)" % b.hint_text())
	b.hold("beam")
	var long: float = b.length
	await at.call(Vector3(0, 0.05, 5), Vector3(0, 0.5, 2))
	b.press(KEY_BRACKETRIGHT)
	suite.check(b.length == long + 0.5, "the beam in hand grows while pointing at a machine")
	w.execute({"c": "place", "k": "beam", "p": Vector3(4, 0.1, 3), "yaw": 45, "len": 2.0})
	b._hold_one_like(w.last_id)
	suite.check(b.kind == "beam" and b.length == 2.0 and b.yaw == 45, "middle click holds another just like it")
	await clear.call()

	# Belts are run by hand.
	w.execute({"c": "place", "k": "smelter", "p": Vector3(1.5, 0.6, 2), "yaw": 0})
	var smelter: int = w.last_id
	b.hold("crusher")
	await at.call(Vector3(-1.5, 0.05, 6), Vector3(-1.5, 0, 2.8))
	b.try_place()
	var crusher: int = w.last_id
	suite.check(w.part(crusher).k == "crusher" and w.part(crusher).to == 0, "a crusher beside a smelter is not connected by itself")
	suite.check(b.message.contains("Press F on it to connect it to the smelter"), "but the screen says how (%s)" % b.message)
	b.build_mode = false
	await at.call(Vector3(-1.5, 0.05, 6), w.pose(crusher).origin)
	b.press(KEY_F)
	await at.call(Vector3(0, 0.05, 6), Vector3(0, 0, 4.5))
	suite.check(b.link_from == crusher and smelter in b._find_partners() and b._ghosts.get_child_count() > 0, "a belt hangs from it and the smelter glows")
	suite.check(b.aim_text().contains("of 25 m"), "and the screen gives its length (%s)" % b.aim_text())
	b._let_go_of_link()
	suite.check(b.link_from == crusher, "letting go of F over nothing keeps the belt in hand")
	await at.call(Vector3(0, 0.05, 6), w.pose(smelter).origin)
	b._link_since = Time.get_ticks_msec() - 1000
	b._let_go_of_link()
	suite.check(w.part(crusher).to == smelter and b.link_from == 0, "holding F and letting go on the smelter connects them (%s)" % b.message)
	await at.call(Vector3(-1.5, 0.05, 6), w.pose(crusher).origin)
	w.execute({"c": "place", "k": "wheel", "p": Vector3(-5, 1.2, -4), "yaw": 0})
	var wheel: int = w.last_id
	w.execute({"c": "link", "from": wheel, "to": crusher})
	var gated: Dictionary = w.data.duplicate(true)
	gated.gated = true
	gated.belts_paid = true
	gated.fittings = 20
	var paid := World.new()
	paid.restore(gated)
	suite.check(int(paid.back_from_cut(wheel, crusher).fittings) == 1 and int(paid.back_from([crusher]).fittings) == int(GoblinFactory.part_cost_of({"k": "crusher"}, true).fittings) + 1, "the belt's fitting comes back, and with the machine too (%s, %s)" % [paid.back_from_cut(wheel, crusher), paid.back_from([crusher])])
	b.press(KEY_X)
	var gap := w.pose(crusher).origin.lerp(w.pose(smelter).origin, 0.5) + Vector3.UP * 0.5
	await at.call(gap + Vector3(0, 0, 3.5) + Vector3.DOWN * 0.6, gap)
	suite.check(b.apart_run.get("what", "") == "conveyor" and b.aim_text().contains("conveyor from the crusher to the smelter"), "a conveyor can be aimed at (%s)" % b.aim_text())
	b._take_away()
	suite.check(w.part(crusher).to == 0 and w.part(crusher).from == wheel and w.ids().size() == 3, "a click takes off that one only (%s)" % b.message)
	b.press(KEY_X)
	suite.check(not b.apart, "X again ends it")
	w.execute({"c": "remove", "ids": [wheel]})
	b.build_mode = true
	await at.call(Vector3(-1.5, 0.05, 6), w.pose(crusher).origin)
	b.press(KEY_C, true)
	b.press(KEY_V, true)
	suite.check(b.stamping and b.kind == "crusher", "Ctrl+C copies what is aimed at and Ctrl+V takes the copy in hand (%s)" % b.message)
	b.press(KEY_V)
	suite.check(b.bp_mirror, "V mirrors a copy")
	b.press(KEY_V)
	b.hold("beam")
	w.execute({"c": "place", "k": "smelter", "p": Vector3(-1.5, 0.6, -28), "yaw": 0})
	suite.check(w.link_problem(crusher, w.last_id) != "", "a belt that is too long says why (%s)" % w.link_problem(crusher, w.last_id))
	await clear.call()
	await _sharing(suite, b, w)
	await suite.frames(40)
	w.execute({"c": "place", "k": "crusher", "p": Vector3(0, 0.75, 3), "yaw": 0})
	var landing: int = w.last_id
	await suite.frames(3)
	var body: Node3D = game.view.nodes[landing]
	var shown: Node3D = body.get_children().filter(func(one: Node) -> bool: return one is MeshInstance3D)[0]
	var high := shown.position.y
	await suite.frames(30)
	suite.check(high > shown.position.y + 0.01 and absf(shown.position.y) < 0.001 and body.position.is_equal_approx(Vector3(0, 0.75, 3)), "a part drops into place, and its body never moves (%.3f)" % high)
	apart.queue_free()
	await suite.frames(2)


## Designs as files: one goes out and comes back the same, and a stranger's can do no harm.
static func _sharing(suite: SceneTree, b: Node3D, w: World) -> void:
	const Files := preload("res://design_files.gd")
	const Examples := preload("res://examples.gd")
	var folder := "user://test_designs"
	for build: Callable in [Examples.drawbridge, Examples.gearbox]:
		build.call(w)
		suite.check(w.execute({"c": "blueprint", "name": "sent", "ids": Array(w.ids())}) == "", "an example is copied")
		var parts: Array = w.data.blueprints["sent"]
		var path := Files.write("My mill: no. 1/2", parts, folder)
		suite.check(path.get_file() == "My mill no 12.json", "a design is written to a file with a plain name (%s)" % path)
		var got := Files.read(path)
		suite.check(b.designs._alike(got.get("parts", []), parts), "and comes back the same (%s)" % got.get("problem", ""))
		suite.check(w.execute({"c": "bring_blueprint", "name": "back", "parts": got.parts}) == "", "the rules take it in")
		w.execute({"c": "remove", "ids": Array(w.ids())})
	b.designs = preload("res://designs.gd").new()
	b.designs.path = "user://test_shelf.json"
	var shelf: Dictionary = b.designs.shelf()
	var file := folder.path_join("My mill no 12.json")
	var real: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	shelf.erase("My mill no 12")
	b.build_mode = true
	b.take_in(PackedStringArray([ProjectSettings.globalize_path(file)]))
	suite.check(b.stamping and b.blueprint == "My mill no 12", "a file dropped on the window is taken in hand (%s)" % b.message)
	b.take_in(PackedStringArray([ProjectSettings.globalize_path(file)]))
	suite.check(b.blueprint == "My mill no 12", "the same file twice is one design")
	b.hold("beam")
	var tries := {
		"no design": {"hello": 1}, "no parts": {Files.MARK: 1, "parts": []}, "a part that is a word": {Files.MARK: 1, "parts": ["beam"]},
		"an unknown part": {Files.MARK: 1, "parts": [{"k": "nonsense", "p": [0, 0, 0]}]}, "a part with no place": {Files.MARK: 1, "parts": [{"k": "beam", "p": [0, "x", 0]}]},
		"a part far off": {Files.MARK: 1, "parts": [{"k": "beam", "p": [0, 1e300, 0]}]},
	}
	for what: String in tries:
		var bad := folder.path_join("bad.json")
		FileAccess.open(bad, FileAccess.WRITE).store_string(JSON.stringify(tries[what]))
		suite.check(Files.read(bad).has("problem"), "%s is refused (%s)" % [what, Files.read(bad).get("problem", "")])
	real.parts[0]["tier"] = 3
	real.parts[0]["silk"] = true
	real.parts[0]["evil"] = "res://main.gd"
	FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(real))
	var cleaned: Dictionary = Files.read(file).parts[0]
	suite.check(cleaned.tier == 0 and not cleaned.silk and not cleaned.has("evil"), "what a design should not have is left out")
	DirAccess.remove_absolute(b.designs.path)
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	await suite.frames(2)
