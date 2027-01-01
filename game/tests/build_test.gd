extends SceneTree
## godot --headless --path game --script res://tests/build_test.gd
## Without --headless, add "-- --shot <file.png>" to also capture the yard.

const BuildModel := preload("res://build_model.gd")
const PATH := "user://test_build.json"

var failures := 0


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func frames(count: int = 3) -> void:
	for i in count:
		await physics_frame


func _run() -> void:
	var yard: Node3D = load("res://main.tscn").instantiate()
	root.add_child(yard)
	await frames(30)
	var model: BuildModel = yard.model
	var builder = yard.builder
	var start := BuildModel.START_TIMBER

	yard.player.camera.rotation.x = -0.4
	await frames()
	var first: int = builder.try_place()
	check(first != 0 and model.timber_left() == start - 2, "place a deck on the ground and pay for it")
	check(is_equal_approx(model.parts[first].position.y, 0.075), "deck rests flush on the ground")
	await frames()
	var second: int = builder.try_place()
	check(second != 0 and model.parts[second].position.y > 0.2, "second deck stacks on the first")
	await frames()
	check(builder.try_remove() and model.timber_left() == start - 2, "remove the aimed part and get a refund")
	check(model.undo() and model.parts.size() == 2, "undo the removal")
	check(model.redo() and model.parts.size() == 1, "redo the removal")

	yard.player.camera.rotation.x = -1.5
	await frames()
	builder.aim()
	check(not builder.can_place, "cannot build inside the player")
	yard.player.camera.rotation.x = 1.0
	await frames()
	check(builder.try_place() == 0, "cannot build with nothing in reach")

	var post := {"kind": "beam", "position": Vector3(1.25, 1.5, -3.0), "yaw": 45, "upright": true}
	model.place(post)
	var before: Array = model.parts.values()
	check(model.save_to(PATH) and model.save_to(PATH), "save, then save over it")
	model.place(post)
	check(model.load_from(PATH), "load")
	check(model.parts.values() == before, "reload gives the same parts and transforms")
	check(yard._nodes.size() == model.parts.size(), "world matches the model after loading")

	var broken := FileAccess.open(PATH, FileAccess.WRITE)
	broken.store_string("{\"version\": 1, \"parts\": [{\"kind\": \"gold\"}]}")
	broken.close()
	check(not model.load_from(PATH) and model.parts.values() == before, "damaged save is refused")
	DirAccess.remove_absolute(PATH)

	var placed := 0
	while model.place(post) != 0:
		placed += 1
	check(model.timber_left() == 0 and placed > 0, "building stops when the timber runs out")

	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--shot":
		await _shot(yard, args[1])
	print("RESULT: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)


func _shot(yard: Node3D, file: String) -> void:
	var model: BuildModel = yard.model
	while model.undo():
		pass
	for part: Array in [["deck", Vector3(-3, 1.925, -8), 0, false], ["deck", Vector3(-1, 1.925, -8), 0, false],
			["beam", Vector3(-2, 1.5, -6.9), 0, true], ["beam", Vector3(0, 1.5, -6.9), 0, true]]:
		model.place({"kind": part[0], "position": part[1], "yaw": part[2], "upright": part[3]})
	yard.player.position = Vector3(1, 0.1, 0)
	yard.player.rotation.y = 0.25
	yard.player.camera.rotation.x = -0.12
	await frames(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
