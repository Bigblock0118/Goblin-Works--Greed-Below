extends RefCounted
## The weather: never sudden, and dry under a roof. Called from run_valley_tests.gd.


static func run_all(suite: SceneTree) -> void:
	print("-- Weather")
	var seen := {}
	var wettest := 0.0
	var jump := 0.0
	var twice := false
	var total := true
	for spell in 200:
		var kind := Weather.kind_of(spell)
		seen[kind] = int(seen.get(kind, 0)) + 1
		twice = twice or (spell > 0 and kind == Weather.Kind.RAIN and Weather.kind_of(spell - 1) == kind)
	for i in 6000:
		var sum := 0.0
		for kind: int in Weather.Kind.values():
			sum += Weather.much(kind, i)
			jump = maxf(jump, absf(Weather.much(kind, i + 1.0) - Weather.much(kind, i)))
		total = total and is_equal_approx(sum, 1.0)
		wettest = maxf(wettest, absf(Weather.soaked(i + 1.0) - Weather.soaked(i)))
	suite.check(Weather.much(Weather.Kind.FAIR, 0.0) == 1.0 and Weather.soaked(0.0) == 0.0, "A new world starts dry and fair")
	suite.check(seen.size() == 4 and not twice, "Every kind of weather comes, and rain never twice running: %s" % seen)
	suite.check(int(seen[Weather.Kind.RAIN]) < 60, "Most of the time it is dry")
	suite.check(total and jump < 0.04 and wettest < 0.04, "Weather and wet ground change slowly")

	Weather.clock = 0.0
	for title: String in ["clear", "mist", "rain", "fair"]:
		Weather.choose(title)
		Weather.go_on(500.0)
		suite.check(Weather.much(Weather.Kind[title.to_upper()]) == 1.0, "%s can be chosen, and stays" % title)
	Weather.choose("")
	var was := Weather.clock
	Weather.go_on(1.0)
	suite.check(Weather.clock == was + 1.0, "then the weather goes on by itself")
	Weather.clock = 0.0

	var place := SubViewport.new()
	place.own_world_3d = true
	suite.root.add_child(place)
	for box: Array in [[Vector3(0, -0.5, 0), Vector3(60, 1, 60)], [Vector3(4, 3, 4), Vector3(4, 0.2, 4)]]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box[1]
		body.add_child(shape)
		body.position = box[0]
		place.add_child(body)
	var rain := Rain.new()
	place.add_child(rain)
	await suite.physics_frame
	await suite.physics_frame
	rain.fall(0.0, false, Vector3(0, 1.6, 0), 0.1)
	suite.check(not rain.visible, "Dry weather draws no rain")
	rain.fall(1.0, false, Vector3(0, 1.6, 0), 0.1)
	suite.check(rain.visible and absf(rain.roof_at(4.5, 4.5) - 3.1) < 0.01 and absf(rain.roof_at(-4.5, 4.5)) < 0.01, "Rain lands on the roof and not under it")
	suite.check(not Rain.roofed, "the open valley has no roof")
	rain.fall(1.0, false, Vector3(4.5, 1.6, 4.5), 0.1)
	suite.check(Rain.roofed, "and under a roof the rain sounds like it")
	Rain.roofed = false
	place.queue_free()

	var ears: Node3D = preload("res://audio/places.gd").new()
	suite.root.add_child(ears)
	ears.rain = 1.0
	for i in 600:
		ears.update(0.1, "yard", false, Vector3.ZERO, 1.0)
		if ears.beds.has("rain"):
			break
		await suite.physics_frame
	suite.check(ears.beds.has("rain"), "rain can be heard")
	ears.update(0.1, "cave", false, Vector3.ZERO, 1.0)
	for i in 60:
		ears.update(0.1, "cave", false, Vector3.ZERO, 1.0)
	suite.check(not ears.beds.has("rain"), "but not in a cave")
	ears.stop()
	ears.free()
