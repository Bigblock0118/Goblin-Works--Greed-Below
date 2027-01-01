extends Node
## Runs every GW-003 check that needs no graphics card.

const Player := preload("res://player.gd")
const Frame := preload("res://frame.gd")
const Ground := preload("res://ground.gd")
const Net := preload("res://net.gd")
const PORT := 24611

var ground: Node3D
var failed := 0


func _ready() -> void:
	ground = get_parent().ground
	await shapes()
	await timing()
	anchors()
	crumbs()
	saving()
	await borders()
	await coop()
	machines()
	far_land()
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	get_tree().quit(1 if failed else 0)


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	failed += 0 if ok else 1


func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Typical, 95th percentile and worst.
func spread(times: Array[float]) -> Array[float]:
	times.sort()
	return [times[times.size() / 2], times[mini(times.size() - 1, times.size() * 95 / 100)], times[-1]]


func fresh() -> void:
	ground.land.restore(PackedByteArray())
	ground.build(Vector3i(-4, -2, -4), Vector3i(4, 2, 4))


func shapes() -> void:
	print("-- 1 shapes")
	var from := Vector3(-13, 0, -9)
	var to := Vector3(13, 12, -21)
	var run := Vector2(to.x - from.x, to.z - from.z).length()
	ground.apply(TrialLand.grade(from, to, 3.0))
	for y in 13:
		ground.apply(TrialLand.carve(Vector3(-22, 12.5 - y, -22), 2.3))
	var clear := true
	for y in 11:
		clear = clear and not ground.land.touches(Transform3D(Basis.IDENTITY, Vector3(-22, 1.0 + y, -22)), Vector3(1.4, 0.5, 1.4))
	check(clear and ground.land.distance(Vector3(-25.5, 6, -22)) < 0.0, "a shaft goes 12 m down with its walls standing")
	var player := Player.new()
	player.position = from + Vector3(0, 0.6, 0)
	player.walk = Vector3.ZERO
	add_child(player)
	await ticks(30)
	player.walk = Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	var air := 0
	var count := int(run / Player.SPEED * 90.0)  # Slopes slow a goblin down.
	for i in count:
		await ticks(1)
		air += 0 if player.is_on_floor() else 1
		if Vector2(player.position.x - from.x, player.position.z - from.z).length() > run - 0.5:
			break
	check(player.position.y > 11.5 and air == 0, "goblin walks up a %.0f degree ramp to %.1f m (%d ticks off the ground)" % [rad_to_deg(atan(12.0 / run)), player.position.y, air])
	player.queue_free()


## The longest tick of a dig, which covers the land, its picture and its collision, including
## the physics step that first uses them. The time an empty tick takes is left out.
func longest_tick(tool: PackedByteArray, spread_out: bool, rest: float) -> Array:
	var began := Time.get_ticks_usec()
	var done: Dictionary = ground.apply(tool, spread_out)
	var longest := 0.0
	var count := 0
	while count == 0 or not ground.waiting.is_empty():
		await ticks(1)
		count += 1
		var now := Time.get_ticks_usec()
		longest = maxf(longest, (now - began) / 1000.0 - rest)
		began = now
	await ticks(1)
	longest = maxf(longest, (Time.get_ticks_usec() - began) / 1000.0 - rest)
	return [longest, done.chunks.size(), count]


func timing() -> void:
	print("-- 2 speed")
	for spread_out: bool in [false, true]:
		fresh()
		await ticks(5)
		var idle: Array[float] = []
		for i in 60:
			var began := Time.get_ticks_usec()
			await ticks(1)
			idle.append((Time.get_ticks_usec() - began) / 1000.0)
		var rest := spread(idle)[0]
		var luck := RandomNumberGenerator.new()
		luck.seed = 3
		var times: Array[float] = []
		var eight: Array[float] = []
		for i in 400:
			var at := Vector3(luck.randf_range(-28, 28), 0, luck.randf_range(-8, 28))
			at.y = 3.0 - ground.land.ground_below(at + Vector3.UP * 3.0, 15.0)
			var took := await longest_tick(TrialLand.carve(at, 1.0), spread_out, rest)
			times.append(took[0])
			if took[1] == 8:
				eight.append(took[0])
		var all := spread(times)
		var most := spread(eight)
		var text := "1 m scoops: typical %.1f, 95%% under %.1f, worst %.1f ms. Where eight chunks meet: %.1f, %.1f, %.1f ms" % (all + most)
		if spread_out:
			check(most[1] <= 6.0, "spread over ticks, " + text)
		else:
			print("      all in one tick, " + text)
		if spread_out:
			for big: Array in [["a 6 m wide pad", TrialLand.flatten(Vector3(10, 0, 10), 3.0)], ["a 12 m high ramp", TrialLand.grade(Vector3(-13, 0, -9), Vector3(13, 12, -21), 3.0)]]:
				var took := await longest_tick(big[1], true, rest)
				check(took[0] <= 6.0, "%s over %d chunks: longest tick %.1f ms, done in %d ticks" % [big[0], took[1], took[0], took[2]])


func anchors() -> void:
	print("-- 3 supports")
	fresh()
	var frame := Frame.new()
	frame.land = ground.land
	add_child(frame)
	check(frame.place(Vector3(8, 1.2, 8)) and frame.state == &"idle", "four legs reach uneven ground")
	for i in 4:
		var foot: Vector3 = frame.position + Frame.LEGS[i] + Vector3.DOWN * frame.feet[i]
		ground.apply(TrialLand.carve(foot, 0.9))
		frame.check()
		if i == 1:
			check(frame.state == &"braced_warning", "digging under two legs gives a warning")
	check(frame.state == &"unanchored_paused" and frame.cargo == 3, "digging under all four pauses the lift and keeps its cargo")
	frame.queue_free()


func crumbs() -> void:
	print("-- 4 loose rock")
	var counts: Array[int] = []
	for i in 2:
		fresh()
		ground.crumbs = 0
		for y in 5:
			ground.apply(TrialLand.fill(Vector3(10, y * 0.8, 15), 0.7))
		ground.apply(TrialLand.carve(Vector3(10, 0.3, 15), 1.3))
		counts.append(ground.crumbs)
	check(counts[0] > 0 and counts[0] == counts[1] and ground.land.distance(Vector3(10, 3.2, 15)) > 0.0, "a pillar cut at its foot falls apart (%d samples), the same every time" % counts[0])


func tunnel(land: TrialLand) -> void:
	for i in 200:
		var wander := Vector3(sin(i * 1.7), sin(i * 2.3), sin(i * 3.1)) * 0.3
		land.apply(TrialLand.carve(wander + Vector3(-25 + fmod(i * 0.5, 50.0), 2.0 - i * 0.05, -20 + 8 * floori(i / 100.0)), 1.5))


func saving() -> void:
	print("-- 5 saving")
	var land := TrialLand.quarry()
	tunnel(land)
	var save := land.save()
	var packed := save.compress(FileAccess.COMPRESSION_ZSTD)
	var other := TrialLand.quarry()
	check(other.restore(packed.decompress(save.size(), FileAccess.COMPRESSION_ZSTD)) and other.checksum() == land.checksum(), "100 m of tunnel reloads exactly: %d chunks, %d KB, %d KB compressed" % [land.changed().size(), save.size() / 1024, packed.size() / 1024])


func borders() -> void:
	print("-- 6 chunk borders")
	fresh()
	var done: Dictionary = ground.apply(TrialLand.carve(Vector3(0, -0.3, 0), 2.5))
	await ticks(2)
	var space := ground.get_world_3d().direct_space_state
	var missed := 0
	var off: Array[float] = []
	for x in range(-60, 61):
		for z in range(-60, 61):
			var from := Vector3(x * 0.04 + 0.001, 3, z * 0.04 + 0.001)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 10))
			if hit.is_empty():
				missed += 1
			else:
				off.append(absf(ground.land.distance(hit.position)) * 1000.0)
	check(done.chunks.size() == 8 and missed == 0, "a pit across %d chunks has no holes in its collision (14,641 rays)" % done.chunks.size())
	var s := spread(off)
	check(s[1] < 50.0, "the machines' rules and the collision agree: typical %.0f mm apart, 95%% under %.0f, worst %.0f at a sharp edge" % s)


func coop() -> void:
	print("-- 7 co-op")
	var nets: Array[Node] = []
	for i in 3:
		var holder := Node.new()
		holder.name = "Player%d" % i
		add_child(holder)
		get_tree().set_multiplayer(SceneMultiplayer.new(), holder.get_path())
		var net := Net.new()
		net.name = "Net"
		net.land = TrialLand.quarry()
		holder.add_child(net)
		nets.append(net)
	check(nets[0].host(PORT) == OK and nets[1].join(PORT) == OK, "host and guest start")
	for i in 200:
		await get_tree().process_frame
		if nets[1].ready_to_dig:
			break
		OS.delay_msec(5)
	var luck := RandomNumberGenerator.new()
	luck.seed = 9
	for i in 100:
		if i == 50:
			nets[2].join(PORT)
		# Both dig and fill the same few metres, so that the order matters.
		var spot := Vector3(luck.randf_range(-3, 3), luck.randf_range(-2, 1), luck.randf_range(-3, 3))
		nets[0].dig(TrialLand.carve(spot, 1.2))
		nets[1].dig(TrialLand.fill(spot + Vector3(0.5, 0, 0), 1.0))
		await get_tree().process_frame
		OS.delay_msec(4)
	for i in 100:
		await get_tree().process_frame
		OS.delay_msec(3)
	var sums := nets.map(func(net: Node) -> String: return net.land.checksum())
	check(nets[2].ready_to_dig and sums[0] == sums[1] and sums[0] == sums[2], "host, guest and a player who joined halfway have the same land")
	print("      %d bytes a dig, %.1f KB for the one who joined" % [nets[0].sent / 200, nets[0].snapshot / 1024.0])
	for net in nets:
		net.multiplayer.multiplayer_peer.close()


func machines() -> void:
	print("-- 8 machines")
	fresh()
	var land: TrialLand = ground.land
	ground.apply(TrialLand.flatten(Vector3(8, 0, 8), 5.0))
	var deck := Vector3(1.5, 0.075, 1.5) - Vector3.ONE * 0.02
	check(not land.touches(Transform3D(Basis.IDENTITY, Vector3(8, 0.075, 8)), deck), "a deck can lie on a flattened pad")
	check(land.touches(Transform3D(Basis.IDENTITY, Vector3(8, 3, -12)), deck), "a deck inside the cliff is refused")
	var belt := func(a: Vector3, b: Vector3) -> bool:
		return land.touches(Transform3D(Basis.looking_at(b - a), (a + b) / 2.0), Vector3(0.2, 0.05, a.distance_to(b) / 2.0))
	check(belt.call(Vector3(8, 1, 5), Vector3(8, 6, -20)) and not belt.call(Vector3(5, 1, 8), Vector3(11, 2, 8)), "a belt through the cliff is refused and one over the pad is not")
	# A shelf of rock hangs over a lift.
	ground.apply(TrialLand.carve(Vector3(0, 1.5, -14), 3.5))
	var at := Vector3(0, 1.0, -14)
	var ticks_up := 0
	while ticks_up < 600 and not land.touches(Transform3D(Basis.IDENTITY, at + Vector3.UP * 2.0 / 60.0), Vector3(1, 0.1, 1)):
		at.y += 2.0 / 60.0
		ticks_up += 1
	check(ticks_up > 10 and ticks_up < 200 and not land.touches(Transform3D(Basis.IDENTITY, at), Vector3(1, 0.1, 1)), "a rising lift stops under rock at %.1f m without entering it" % at.y)
	var began := Time.get_ticks_usec()
	for i in 1000:
		land.touches(Transform3D(Basis.IDENTITY, Vector3(5 + i % 6, 0.1, 8)), deck)
	print("      1,000 decks resting on the ground checked in %.2f ms" % ((Time.get_ticks_usec() - began) / 1000.0))


## Full detail for 64 m each way, then twice as coarse for each doubling of the distance.
func far_land() -> void:
	print("-- 9 far land")
	var land := TrialLand.hills()
	var before := Performance.get_monitor(Performance.MEMORY_STATIC)
	var kept: Array[ArrayMesh] = []
	var triangles := 0
	var total := Time.get_ticks_usec()
	for far in 4:
		var began := Time.get_ticks_usec()
		var here := 0
		for x in range(-8, 8):
			for z in range(-8, 8):
				if far > 0 and x >= -4 and x < 4 and z >= -4 and z < 4:
					continue
				for y in range(floori(-4.0 / (1 << far)), ceili(8.0 / (1 << far))):
					var arrays := land.surface(Vector3i(x, y, z), far)
					if not arrays.is_empty():
						var mesh := ArrayMesh.new()
						mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
						kept.append(mesh)
						here += arrays[Mesh.ARRAY_INDEX].size() / 3
		triangles += here
		print("      to %d m: %d triangles, %.0f ms to make" % [64 << far, here, (Time.get_ticks_usec() - began) / 1000.0])
	print("      1 km of land: %d meshes, %d triangles, %.0f MB, %.0f ms on one thread" % [kept.size(), triangles, (Performance.get_monitor(Performance.MEMORY_STATIC) - before) / 1048576.0, (Time.get_ticks_usec() - total) / 1000.0])
	check(triangles < 1000000, "1 km of land is under a million triangles")
