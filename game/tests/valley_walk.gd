extends RefCounted
## Walks the whole valley with the player's own keys, through the land as the game makes it.
## Called from run_tests.gd. Nothing carries the player from one area to the next, so a gap in
## the ground, a wall across a road or a reset in a cave stops the walk and fails it.

const Geo := preload("res://geo.gd")
const PATIENCE := 3.0  # Seconds without getting nearer before the walk counts as stuck.

## Each walk starts at its first place. A name is an area that counts as reached there.
const WALKS := [
	[
		["yard", Vector3(0, 0.1, 2)], ["", Vector3(8.5, 0, -4)], ["", Vector3(12.6, 0, -8)], ["", Vector3(16.5, 0, -7)],
		["", Vector3(21, 0, -7)], ["", Vector3(50, 0, -7)], ["", Vector3(70, 0, 45)], ["", Vector3(205, 0, 50)],
		["quarry", Vector3(200, 0, 12)], ["", Vector3(205, 0, 50)], ["", Vector3(198, -7, 120)], ["", Vector3(178, -14.5, 194)],
		["", Vector3(172, -14.5, 217)], ["", Vector3(168, -13.4, 231)], ["marsh", Vector3(160, -13.4, 240)], ["", Vector3(168, -13.4, 231)], ["", Vector3(178, -14.5, 196)], ["", Vector3(212, -15, 185)], ["", Vector3(286, -16, 185)],
		["", Vector3(336, -46, 118)], ["cavern", Vector3(366, -46, 92)], ["", Vector3(388, -46, 62)], ["", Vector3(498, -62, -140)],
		["", Vector3(512, -62, -152)],
	],
	[
		["quarry", Vector3(200, 0.1, 12)], ["", Vector3(205, 0, 50)], ["", Vector3(245, 0, 46)], ["", Vector3(292, 0, 36)], ["", Vector3(367, 0, 24)],
		["grove", Vector3(400, 0, 10)], ["", Vector3(367, 0, 24)], ["", Vector3(292, 0, 36)], ["", Vector3(284, 3, 66)],
		["", Vector3(298, 8, 88)], ["", Vector3(320, 8, 88)], ["", Vector3(298, 8, 88)], ["", Vector3(284, 3, 66)], ["", Vector3(292, 0, 36)],
		["", Vector3(245, 0, 46)], ["", Vector3(270, 4, -20)], ["", Vector3(380, 16, -110)], ["", Vector3(440, 18, -150)], ["", Vector3(478, 24, -150)],
		["workshop", Vector3(508, 24, -145)], ["", Vector3(478, 24, -150)], ["", Vector3(440, 18, -150)], ["", Vector3(380, 16, -110)],
		["", Vector3(270, 30, -190)], ["", Vector3(169, 36, -212)], ["", Vector3(169, 36, -224)], ["", Vector3(169, 48, -292)], ["", Vector3(162, 48, -293)],
		["", Vector3(162, 48, -254)], ["mountain", Vector3(125, 48, -250)], ["", Vector3(78, 48, -252)], ["", Vector3(78, 64, -300)], ["", Vector3(90, 64, -298)],
		["", Vector3(78, 64, -300)], ["", Vector3(78, 48, -252)], ["", Vector3(162, 48, -254)], ["", Vector3(162, 48, -293)], ["", Vector3(169, 48, -292)],
		["", Vector3(169, 36, -212)], ["", Vector3(100, 24, -150)], ["", Vector3(52, 8, -70)], ["", Vector3(50, 0, -7)], ["yard", Vector3(21, 0, -7)],
	],
]


static func run_all(suite: SceneTree) -> void:
	print("-- Walking the whole valley")
	var game: Node3D = load("res://main.tscn").instantiate()
	game.look_path = "user://test_valley_look.json"
	game.world.save_path = "user://test_valley.json"
	# In a space of its own, because games from earlier tests may still stand in the shared one.
	var space := SubViewport.new()
	space.own_world_3d = true
	space.gui_disable_input = true
	suite.root.add_child(space)
	space.add_child(game)
	await suite.frames(3)
	var reached: Dictionary = {}
	for walk: Array in WALKS:
		await _walk(suite, game, walk, reached)
	_press(KEY_W, false)
	_press(KEY_SHIFT, false)
	for site: String in Geo.SITES:
		suite.check(reached.has(site), "the %s can be reached on foot" % site)

	# The vault and the cavern are deep, and standing in them is no fall out of the world.
	for deep: Vector3 in [Geo.SPAWNS[Geo.SITES.find("cavern")], Vector3(512, -61.5, -152)]:
		game.player.position = deep
		game.player.velocity = Vector3.ZERO
		await suite.frames(120)
		suite.check(game.player.position.distance_to(deep) < 1.0 and game.player.is_on_floor(), "stand in the cave at %s (%s)" % [deep, game.player.position])
	# Down the Roaring Sink: a long fall onto real ground.
	game.player.position = Vector3(360, 9, 88)
	await suite.frames(420)
	suite.check(game.player.is_on_floor() and absf(game.player.position.y + 46.0) < 1.0 and Geo.site_at(game.player.position) == "cavern", "jumping into the Roaring Sink lands in the cavern (%.1f m)" % game.player.position.y)
	# Somebody who really is outside the world comes back.
	game.player.position = Vector3(360, Geo.BEDROCK - 3.0, 88)
	await suite.frames(2)
	suite.check(game.player.position.y > Geo.BEDROCK, "falling out of the world brings you back")
	# Rock goes all the way down, and its top is known.
	var hollow := 0
	for x in range(-200, 640, 40):
		for z in range(-400, 440, 40):
			if game.world.land_distance(Vector3(x, -80, z)) >= 0.0:
				hollow += 1
	suite.check(hollow == 0, "solid rock lies under the whole valley (%d holes)" % hollow)
	suite.check(absf(game.world.land_top(200, 12)) < 0.1 and absf(game.world.land_top(360, 88) + 46.0) < 0.1 and absf(game.world.land_top(330, 60) - 8.0) < 0.1, "land_top finds the ground under open sky")
	suite.root.remove_child(space)
	space.queue_free()
	await suite.frames(2)


static func _clear_finds(holder: Node) -> void:
	for child in holder.get_children():
		var tag: String = child.get_meta("tag", "")
		if tag.begins_with("scrap:") or tag.begins_with("pickup:"):
			child.queue_free()


static func _press(code: Key, down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = down
	Input.parse_input_event(key)


static func _walk(suite: SceneTree, game: Node3D, walk: Array, reached: Dictionary) -> void:
	var player: CharacterBody3D = game.player
	player.position = walk[0][1]
	player.velocity = Vector3.ZERO
	await suite.frames(10)
	reached[walk[0][0]] = true
	_press(KEY_W, true)
	_press(KEY_SHIFT, true)
	for i in range(1, walk.size()):
		var goal: Vector3 = walk[i][1]
		var best := INF
		var waited := 0
		var last := player.position
		while true:
			var way := Vector2(goal.x - player.position.x, goal.z - player.position.z)
			if way.length() < 1.2:
				break
			if way.length() < best - 0.05:
				best = way.length()
				waited = 0
			waited += 1
			if waited > PATIENCE * 60.0 or player.position.distance_to(last) > 2.0:
				break
			last = player.position
			# Loose finds lie in the way until somebody picks them up, so pick them up.
			if waited % 20 == 10:
				_clear_finds(game.view._scenery)
			player.rotation.y = atan2(-way.x, -way.y)
			await suite.physics_frame
		var there := Vector2(goal.x - player.position.x, goal.z - player.position.z).length() < 1.2 and absf(player.position.y - goal.y) < 1.5
		if not there:
			var against: Array = []
			for n in player.get_slide_collision_count():
				var body := player.get_slide_collision(n).get_collider() as Node
				against.append("%s at %s" % [body.get_meta("tag", body.name), body.position] if body != null else "nothing")
			suite.check(false, "walk from %s to %s, stopped at %s against %s" % [walk[i - 1][1], goal, player.position, against])
			return
		if walk[i][0] != "":
			reached[walk[i][0]] = true
	suite.check(true, "walked from the %s to %s without a break" % [walk[0][0], walk[-1][1]])
