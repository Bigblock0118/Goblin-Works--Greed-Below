extends RefCounted
## Plays with a player's own keys: walks with W, looks, presses, swings and clicks menu buttons.

var suite: SceneTree
var game: Node3D


func _init(in_suite: SceneTree, in_game: Node3D) -> void:
	suite = in_suite
	game = in_game


func hold(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func look(at: Vector3) -> void:
	var way: Vector3 = at - game.player.camera.global_position
	game.player.rotation.y = atan2(-way.x, -way.z)
	game.player.camera.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())


## Walks there, or sprints and jumps all the way. Steps round whatever stands in the way.
func walk(to: Vector3, near := 0.4, secs := 8.0, jumping := false) -> bool:
	hold(KEY_W, true)
	if jumping:
		hold(KEY_SHIFT, true)
	var there := false
	var last: Vector3 = game.player.position
	var dodge := 0
	var side := 1.2
	for i in int(secs * 60):
		var way: Vector3 = to - game.player.position
		if Vector2(way.x, way.z).length() < near:
			there = true
			break
		if not jumping and i % 15 == 14:
			if dodge <= 0 and game.player.position.distance_to(last) < 0.12:
				dodge = 30
				side = -side
			last = game.player.position
		dodge -= 1
		game.player.rotation.y = atan2(-way.x, -way.z) + (side if dodge > 0 else 0.0)
		if jumping and i % 20 in [8, 12]:
			hold(KEY_SPACE, i % 20 == 8)
		await suite.physics_frame
	for code: Key in [KEY_W, KEY_SHIFT, KEY_SPACE]:
		hold(code, false)
	await suite.frames(8)
	return there


func press(code: Key, at := Vector3.INF) -> void:
	if at.is_finite():
		look(at)
	await suite.frames(2)
	game.builder.press(code)
	await suite.frames(2)


## Left click with a hand tool.
func swing(at: Vector3) -> void:
	look(at)
	await suite.frames(1)
	game.builder.aim()
	game.builder._use_tool()
	await _swung()


## Right click with the spade.
func pour(at: Vector3) -> void:
	look(at)
	await suite.frames(1)
	game.builder.aim()
	game.builder._start_tool_swing("fill_place")
	await _swung()


func _swung() -> void:
	for i in 90:
		await suite.physics_frame
		if game.builder._swing <= 0.0:
			return


## Clicks a row in the crafting menu, or in the workbench if that is open already.
func craft(id: String, at_bench := false) -> void:
	if not at_bench:
		game.builder.press(KEY_C)
	_click(game.workbench_menu._craft_rows, func(row: Dictionary) -> bool: return str(row.rec.id) == id)
	game.workbench_menu.close()
	await suite.frames(2)


func unlock(kit: int) -> void:
	_click(game.workbench_menu._kit_rows, func(row: Dictionary) -> bool: return int(row.kit.id) == kit)
	game.workbench_menu.close()
	await suite.frames(2)


## Picks a station in the crafting menu and sets it down by looking at the spot.
func build(kind: String, at: Vector3) -> void:
	game.builder.press(KEY_C)
	_click(game.workbench_menu._station_rows, func(row: Dictionary) -> bool: return str(row.k) == kind)
	if game.workbench_menu.is_open():
		game.workbench_menu.close()
	look(at)
	await suite.frames(4)
	game.builder.try_place()
	await suite.frames(4)


func _click(rows: Array, wanted: Callable) -> void:
	if not game.workbench_menu.is_open():
		return
	for row: Dictionary in rows:
		if wanted.call(row) and not row.btn.disabled:
			row.btn.pressed.emit()
			return


## Walks up to a machine, looks at it and presses a key.
func use(kind: String, code: Key) -> void:
	for id: int in game.world.ids():
		if game.world.part(id).k == kind:
			var at: Vector3 = game.world.pose(id).origin
			await walk(at, 1.7, 4.0)
			await press(code, at)
			return


## Holds T. There is no mouse to capture in a headless run, so this pushes as builder.gd does.
func crank(kind: String, secs: float) -> void:
	await use(kind, KEY_T)
	for i in int(secs * 4):
		game.send({"c": "work", "id": game.builder.aimed_id})
		await suite.frames(15)
