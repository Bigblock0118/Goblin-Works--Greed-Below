extends RefCounted
## Walks the whole valley with the player's own keys, through the land as the game makes it.
## Called from run_tests.gd. Nothing carries the player from one area to the next, so a gap in
## the ground, a wall across a road or a reset in a cave stops the walk and fails it.

const Haulers := preload("res://tests/haulers.gd")
const Geo := preload("res://geo.gd")
const PATIENCE := 3.0  # Seconds without getting nearer before the walk counts as stuck.

## Each walk starts at its first place. A name is an area that counts as reached there.
const WALKS := [
	[
		["yard", Vector3(0, 0.1, 2)], ["", Vector3(8.5, 0, -4)], ["", Vector3(12.6, 0, -8)], ["", Vector3(16.5, 0, -7)],
		["", Vector3(21, 0, -7)], ["", Vector3(50, 0, -7)], ["", Vector3(70, 0, 45)], ["", Vector3(205, 0, 50)],
		["quarry", Vector3(200, 0, 12)], ["", Vector3(205, 0, 50)], ["", Vector3(198, -7, 120)], ["", Vector3(178, -13.7, 194)],
		["", Vector3(172, -13.7, 217)], ["", Vector3(168, -13.4, 231)], ["marsh", Vector3(160, -13.4, 240)], ["", Vector3(168, -13.4, 231)], ["", Vector3(178, -13.7, 196)], ["", Vector3(212, -13.7, 185)], ["", Vector3(286, -13.7, 185)],
		["", Vector3(336, -46, 118)], ["cavern", Vector3(366, -46, 92)], ["", Vector3(388, -46, 62)], ["", Vector3(498, -62, -140)],
		["", Vector3(512, -62, -152)],
	],
	[
		["quarry", Vector3(200, 0.1, 12)], ["", Vector3(205, 0, 50)], ["", Vector3(245, 0, 46)], ["", Vector3(292, 0, 36)], ["", Vector3(367, 0, 24)],
		["grove", Vector3(400, 0, 10)], ["", Vector3(367, 0, 24)], ["", Vector3(292, 0, 36)], ["", Vector3(284, 3, 66)],
		["", Vector3(298, 8, 88)], ["", Vector3(320, 8, 88)], ["", Vector3(298, 8, 88)], ["", Vector3(284, 3, 66)], ["", Vector3(292, 0, 36)],
		["", Vector3(245, 0, 46)], ["", Vector3(270, 4, -20)], ["", Vector3(380, 16, -110)], ["", Vector3(383, 18, -138)], ["", Vector3(388, 18, -152)], ["", Vector3(450, 18, -152)], ["", Vector3(478, 24, -150)],
		["workshop", Vector3(508, 24, -145)], ["", Vector3(478, 24, -150)], ["", Vector3(450, 18, -152)], ["", Vector3(388, 18, -152)], ["", Vector3(383, 18, -138)], ["", Vector3(380, 16, -110)],
		["", Vector3(270, 30, -190)], ["", Vector3(169, 36, -212)], ["", Vector3(169, 36, -224)], ["", Vector3(169, 48, -292)], ["", Vector3(162, 48, -293)],
		["", Vector3(162, 48, -254)], ["mountain", Vector3(125, 48, -250)], ["", Vector3(78, 48, -252)], ["", Vector3(78, 64, -300)], ["", Vector3(90, 64, -298)],
		["", Vector3(78, 64, -300)], ["", Vector3(78, 48, -252)], ["", Vector3(162, 48, -254)], ["", Vector3(162, 48, -293)], ["", Vector3(169, 48, -292)],
		["", Vector3(169, 36, -212)], ["", Vector3(100, 24, -150)], ["", Vector3(52, 8, -70)], ["", Vector3(50, 0, -7)], ["yard", Vector3(21, 0, -7)],
	],
	# Out of the gorge again, up the old mine slope.
	[
		["gorge", Vector3(440, -31.5, -88)], ["", Vector3(414, -32, -100)], ["", Vector3(407.5, -32, -152)], ["", Vector3(414, -32, -230)], ["", Vector3(402, -30.4, -230)], ["", Vector3(312, 12, -230)],
		["", Vector3(304, 12, -230)], ["the mountain road", Vector3(270, 30, -190)],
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
	await _bridge(suite, game)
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
	await _woods(suite, game)
	suite.root.remove_child(space)
	space.queue_free()
	await suite.frames(2)


## The woods keep off the roads and the first building grounds, and their trees can be felled.
static func _woods(suite: SceneTree, game: Node3D) -> void:
	var world: RefCounted = game.world
	var forest: Forest = game.view._forest
	suite.check(Forest._ids.size() > 6000, "the valley is wooded (%d trees)" % Forest._ids.size())
	var roads := Geo.trails().filter(func(t: Dictionary) -> bool: return t.way == Geo.Way.PATH)
	var blocking := 0
	for at in Forest._places:
		var flat := Vector2(at.x, at.z)
		for road: Dictionary in roads:
			if Geometry2D.get_closest_point_to_segment(flat, Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z)).distance_to(flat) < road.width / 2.0 + 0.5:
				blocking += 1
		for spot: Array in Forest.OPEN:
			if Vector2(spot[0], spot[1]).distance_to(flat) < spot[2]:
				blocking += 1
	suite.check(blocking == 0, "no tree stands on a road or an open building ground (%d do)" % blocking)
	var found: Dictionary = {}
	for x in range(-440, 900, 20):
		for z in range(-630, 630, 20):
			var biome := Biomes.at(x, z)
			found[biome] = found.get(biome, 0) + 1
	suite.check(found.size() == Biomes.NAMES.size() - 1 and found.values().min() > 80, "eleven biomes lie under the sky, each of a good size (%s)" % found)
	suite.check(Biomes.at(0, 0) == Biomes.MEADOW and Biomes.at(200, 0) == Biomes.MEADOW, "the camp and the quarry lie in the meadows")
	for pool: Vector4 in HotPools.POOLS:
		var bed: float = world.land_top(pool.x, pool.z)
		var bank: float = world.land_top(pool.x + pool.w + 1.5, pool.z)
		suite.check(bed < pool.y - 0.6 and bank > pool.y - 0.35, "the hot pool at (%d, %d) is a bowl (%.1f in %.1f)" % [pool.x, pool.z, bed, bank])
	for field in Geo.fields():
		var lowest := INF
		var highest := -INF
		for i in 35:
			var high: float = world.land_top(field.x - 12.0 + (i % 7) * 4.0, field.z - 6.0 + int(i / 7.0) * 3.0)
			lowest = minf(lowest, high)
			highest = maxf(highest, high)
		suite.check(highest - lowest < 1.0 and absf(highest - field.y) < 1.0, "the seam at (%d, %d) has level ground to build on (%.1f to %.1f)" % [field.x, field.z, lowest, highest])
		for at in Forest._places:
			if Vector2(at.x, at.z).distance_to(Vector2(field.x, field.z)) < 12.0:
				suite.check(false, "a tree stands on that ground (%s)" % at)
	var heather := 0
	for i in 400:
		var spot := Vector3(260 + (i % 20) * 5.3, 36, -470 + int(i / 20.0) * 5.3)
		heather += int(BiomePlants.pick(Biomes.MOOR, spot, 1.0, 1.0) == Undergrowth.Kind.HEATHER)
	suite.check(heather > 60 and heather < 300, "heather lies over the moor in patches (%d of 400 spots)" % heather)
	suite.check(BiomePlants.pick(Biomes.MEADOW, Vector3(3, 0, 4), 1.0, 1.0) == -1, "and the camp meadow keeps its own growth")
	for ruin in Ruins.PLACES:
		var spot := Vector2(ruin.at.x, ruin.at.z)
		var near := INF
		for road: Dictionary in roads:
			near = minf(near, Geometry2D.get_closest_point_to_segment(spot, Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z)).distance_to(spot) - road.width / 2.0)
		var uneven := 0.0
		for i in 8:
			var foot := spot + Vector2.from_angle(TAU * i / 8.0) * 5.0
			uneven = maxf(uneven, absf(world.land_top(foot.x, foot.y) - world.land_top(spot.x, spot.y)))
		suite.check(near > ruin.clear - 1.0 and (uneven < 1.3 or ruin.has("level")), "the ruined %s stands on firm ground, %.0f m off the road" % [ruin.kind, near])
		suite.check(Ruins.look(ruin.kind).solid.size() > 4, "and can be walked into")
	for place in Signs.PLACES:
		var near := INF
		for road: Dictionary in roads:
			near = minf(near, Geometry2D.get_closest_point_to_segment(Vector2(place.at.x, place.at.z), Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z)).distance_to(Vector2(place.at.x, place.at.z)) - road.width / 2.0)
		if near < 0.3:
			suite.check(false, "the sign at %s stands in the road (%.1f m)" % [place.at, near])
	for place in Crossing.PLACES:
		var near := INF
		for road: Dictionary in roads:
			near = minf(near, Geometry2D.get_closest_point_to_segment(place.at, Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z)).distance_to(place.at) - road.width / 2.0)
		suite.check(near > minf(place.room.x, place.room.y) / 2.0 - 0.6, "the old %s stands clear of the road (%.1f m)" % [place.kind, near])
	var foot := Crossing.bents(world.land_top)
	for i in foot.size():
		for road: Dictionary in roads:
			if Geometry2D.get_closest_point_to_segment(Vector2(foot[i].x, foot[i].z), Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z)).distance_to(Vector2(foot[i].x, foot[i].z)) < road.width / 2.0 + 1.0:
				suite.check(false, "a leg of the tramway stands in the road at %s" % foot[i])
	var left := LeftBehind.spots(world.land_top)
	var wanted := LeftBehind.OUTSIDE.size()
	for kind: String in LeftBehind.RUINS:
		wanted += LeftBehind.RUINS[kind].size()
	suite.check(left.size() == wanted, "everything left behind found a level place (%d of %d)" % [left.size(), wanted])
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = 0.5
	for scene in left:
		for tree in Forest._places:
			if Vector2(tree.x - scene[1].x, tree.z - scene[1].z).length() < 1.6:
				suite.check(false, "a tree stands in the %s at %s" % [scene[0], scene[1]])
		ball.transform.origin = scene[1] + Vector3.UP * 0.9
		for hit: Dictionary in game.get_world_3d().direct_space_state.intersect_shape(ball):
			if hit.collider.name != "LeftoversBody":
				suite.check(false, "the %s at %s stands in %s" % [scene[0], scene[1], hit.collider])
	var aside: Array[Vector2] = []
	for rocks in Roadside.ROCKS:
		aside.append(rocks[0])
	for snag in Roadside.SNAGS:
		aside.append(snag[0])
	for wall in Roadside.WALLS:
		for i in wall.size() - 1:
			for k in 8:
				aside.append((wall[i] as Vector2).lerp(wall[i + 1], k / 7.0))
	for spot in aside:
		for road: Dictionary in roads:
			if Geometry2D.get_closest_point_to_segment(spot, Vector2(road.from.x, road.from.z), Vector2(road.to.x, road.to.z)).distance_to(spot) < road.width / 2.0 + 0.5:
				suite.check(false, "something by the roadside at %s stands in the road" % spot)
	await _village(suite, game)
	var blank := ""
	for place in Signs.PLACES:
		for words: String in place.ways.map(func(way: Array) -> String: return way[0]) + place.get("note", []):
			for letter in words.replace(" ", ""):
				var shape: ArrayMesh = Signs._glyph(letter)[0]
				if shape == null or shape.surface_get_array_len(0) < 6:
					blank += letter
	suite.check(blank == "", "every letter on the signs can be drawn (not: %s)" % blank)
	suite.check(game.find_children("*", "Label3D", true, false).is_empty(), "writing in the world is painted on, and takes the light")
	var finds: Finds = game.view._ground.get_node("Finds")
	var lost := 0
	for pile in finds._piles:
		if finds._piles.find(pile) < Ruins.PLACES.size() * 2:
			lost += int(not pile.global_position.is_finite() or absf(world.land_top(pile.global_position.x, pile.global_position.z) - pile.global_position.y) > 0.3)
	suite.check(finds._piles.size() == Ruins.PLACES.size() * 2 + Crossing.FINDS.size() and lost == 0, "two crates lie open on the ground by every ruin (%d out of place)" % lost)
	for i in range(1, finds._piles.size()):
		if finds._piles[i].global_position.distance_to(finds._piles[i - 1].global_position) < 4.0:
			suite.check(false, "crates %d and %d stand in each other" % [i - 1, i])
	suite.check((finds._piles[-1].get_meta("sids") as Array)[-1] < 200, "their numbers stay clear of the camp's")
	var pile: StaticBody3D = finds._piles[0]
	for sid: int in pile.get_meta("sids"):
		suite.check(world.execute({"c": "gather", "scrap": sid, "kind": 0, "p": pile.global_position}) == "", "its sticks can be taken")
	finds._refresh()
	suite.check(not pile.visible, "and then that crate is empty")
	var id := Forest._ids[0]
	var at := Forest._places[0]
	forest.follow(at)
	suite.check(forest._near.has(id) and forest._near[id].get_meta("tag") == "tree:%d" % id, "a tree close by is a real one")
	var wood: int = world.stock().wood
	for blow in 4:
		suite.check(world.execute({"c": "strike_tree", "tree": id, "p": at}) == "", "the axe bites")
	forest.follow(at)
	suite.check(world.tree_felled(id) and world.stock().wood == wood + 6 and forest._near[id].get_meta("tag") == "stump", "four blows fell it for 6 timber")
	world.execute({"c": "undo"})
	forest.follow(at)
	suite.check(not world.tree_felled(id) and world.stock().wood == wood and forest._near[id].get_meta("tag") == "tree:%d" % id, "undo puts it back")
	suite.check("No tree" in world.execute({"c": "strike_tree", "tree": 500, "p": at}), "there is no tree without a number of its own")


## Crosses the gorge as a player would: oak is too weak, strapped oak reaches the old pier, and
## steel reaches the far side. Until then nobody gets over.
## In at the doors of Third Crew's village and up to the tramway, on a player's own feet.
static func _village(suite: SceneTree, game: Node3D) -> void:
	var bunks := Crossing.stand("bunkhouse", game.world.land_top)
	var tower := Crossing.stand("weigh_house", game.world.land_top)
	var cook := Crossing.stand("cookhouse", game.world.land_top)
	var store := Crossing.stand("store", game.world.land_top)
	for route: Array in [
		["into the bunkhouse", bunks, [Vector3(-2.6, -0.1, 8.0), Vector3(-2.6, 0, 1.2), Vector3(3.9, 0, -0.6)]],
		["into the cookhouse", cook, [Vector3(1.4, 0, 6.0), Vector3(1.4, 0, 0.3)]],
		["into the store", store, [Vector3(0.6, 0, 5.0), Vector3(0.6, 0, 0.9)]],
		["up the weigh tower and out along the tramway", tower, [Vector3(6.5, -3.4, -2.95), Vector3(-0.9, 0, -2.95), Vector3(-1.1, 0, -1.0), Vector3(-0.6, 0, 0.6), Vector3(0, 0, 3.2), Vector3(-0.8, -0.3, 9.0)]],
	]:
		var spots: Array = route[2]
		var player: CharacterBody3D = game.player
		player.position = route[1] * (spots[0] as Vector3) + Vector3.UP * 0.9
		player.velocity = Vector3.ZERO
		await suite.frames(20)
		var got := true
		for i in range(1, spots.size()):
			var goal: Vector3 = route[1] * (spots[i] as Vector3)
			_press(KEY_W, true)
			for tick in 600:
				var away := goal - player.global_position
				player.rotation.y = atan2(-away.x, -away.z)
				if Vector2(away.x, away.z).length() < 0.35:
					break
				await suite.physics_frame
			got = got and Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z).length() < 0.6 and absf(player.global_position.y - goal.y) < 0.9
			if not got:
				break
		_press(KEY_W, false)
		suite.check(got, "a player can walk %s (%s)" % [route[0], route[1].affine_inverse() * player.global_position])


static func _bridge(suite: SceneTree, game: Node3D) -> void:
	var world: RefCounted = game.world
	var lay := func(from: float, to: float, onto: int) -> String:
		return world.execute({"c": "place", "k": "deck", "p": Vector3((from + to) / 2.0, 17.935, -152), "yaw": 0, "up": false, "len": to - from, "wid": 4.0, "on": onto})
	var harden := func(id: int) -> String:
		return world.execute({"c": "retrofit", "id": id})
	suite.check("Too far" in lay.call(396.0, 404.0, 0), "oak does not reach 7 m over the gorge")
	suite.check(lay.call(394.6, 402.5, 0) == "", "oak reaches 5.5 m over the gorge")
	var first: int = world.last_id
	suite.check("Too far" in lay.call(402.5, 410.5, first), "oak does not reach the old pier")
	# Off the end of a bridge that is not finished is down, and not across.
	game.player.position = Vector3(390, 18.2, -152)
	game.player.velocity = Vector3.ZERO
	await suite.frames(10)
	game.player.rotation.y = -PI / 2.0
	_press(KEY_W, true)
	_press(KEY_SHIFT, true)
	await suite.frames(420)
	_press(KEY_W, false)
	_press(KEY_SHIFT, false)
	suite.check(game.player.position.y < -20.0 and game.player.position.x < 440.0, "the gorge stops whoever has no bridge (%s)" % game.player.position)
	suite.check(harden.call(first) == "" and lay.call(402.5, 410.5, first) == "", "strapped oak reaches the old pier")
	lay.call(413.0, 420.5, 0)
	var out: int = world.last_id
	suite.check(harden.call(out) == "" and lay.call(420.5, 428.5, out) == "", "strapped oak reaches out from the pier")
	var middle: int = world.last_id
	suite.check("holds up" in world.execute({"c": "remove", "ids": [out]}), "what holds the bridge up cannot be taken out")
	suite.check("Too far" in lay.call(428.5, 436.5, middle), "strapped oak does not cross the long gap")
	suite.check(harden.call(out) == "" and harden.call(middle) == "" and lay.call(428.5, 436.5, middle) == "" and lay.call(436.5, 444.5, world.last_id) == "", "steel crosses the long gap")
	# A hauler gets over it too.
	var near := Vector3(388, world.land_top(388, -152) + 0.35, -152)
	suite.check(world.execute({"c": "place", "k": "hauler", "p": near, "yaw": 0, "up": false, "on": 0}) == "", "a hauler stands before the bridge")
	var hauler: int = world.last_id
	var over: Array[Vector3] = [Vector3(420, 0, -152), Vector3(448, 0, -152)]
	suite.check(Haulers._drive(world, hauler, over), "a hauler drives over the bridge (%s, %s)" % [world.pose(hauler).origin, world.state(hauler).status])
	for i in 180:
		world.step(1.0 / 60.0)  # It rolls to a stop.
	suite.check(world.execute({"c": "safe_reset", "id": hauler}) == "" and world.execute({"c": "remove", "ids": [hauler]}) == "", "and is sent back out of the way")
	# The marsh is wet, and its banks keep the water in.
	var wet := ValleyWater.pond_cells(world, Geo.MARSH_WATER)
	var banks := Rect2(90, 170, 140, 126)
	suite.check(wet.size() > 1000 and wet.keys().all(func(cell: Vector2i) -> bool: return banks.has_point(Vector2(cell) * ValleyWater.CELL)), "the marsh holds its water (%d cells)" % wet.size())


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
