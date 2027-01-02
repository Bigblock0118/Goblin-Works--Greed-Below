extends SceneTree
## One picture from where a player would stand, then quit. Flags after "--":
## --out=<file.png> --feet=x,y,z --look=x,y,z [--time=0.45] [--frames=160] [--hud]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var flags := {"time": "0.45", "frames": "160"}
	for arg in OS.get_cmdline_user_args():
		flags[arg.trim_prefix("--").get_slice("=", 0)] = arg.get_slice("=", 1) if "=" in arg else "yes"
	if not (flags.has("out") and flags.has("feet") and flags.has("look")):
		printerr("Needs --out=, --feet= and --look=.")
		quit(1)
		return
	var game: Node = load("res://main.tscn").instantiate()
	game.look_path = "user://shot_goblin.json"
	root.add_child(game)
	await process_frame
	game.start_sandbox_game()
	game.world.save_path = "user://shot_save.json"
	var player: CharacterBody3D = game.player
	player.set_physics_process(false)
	var feet := _point(flags.feet)
	var way: Vector3 = _point(flags.look) - (feet + Vector3.UP * player.STAND_EYE)
	var frames := int(flags.frames)
	var waited := 0
	while waited < frames or not game.warm_up.is_done():
		# Drawing is the slow part without a graphics card, so draw only the last few frames.
		# Needs --fixed-fps 60. Remove if the game gets GPU particles.
		RenderingServer.render_loop_enabled = waited >= frames - 5 or not game.warm_up.is_done()
		player.position = feet
		player.velocity = Vector3.ZERO
		player.rotation.y = atan2(-way.x, -way.z)
		player.camera.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())
		game.time_of_day = float(flags.time)
		game.builder.hud.visible = flags.has("hud")
		await process_frame
		waited += 1
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(flags.out)
	print("Saved %s" % flags.out if error == OK else "Could not save %s (%d)" % [flags.out, error])
	quit(0 if error == OK else 1)


func _point(text: String) -> Vector3:
	var n := text.split_floats(",")
	return Vector3(n[0], n[1], n[2])
