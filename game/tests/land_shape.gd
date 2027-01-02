## The land has no ruled edges: no site stands in the valley as a square, and rims rise and dip.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")


static func run_all(suite: SceneTree) -> void:
	print("-- Land shape")
	var world: World = suite.new_world()
	for name: String in ["yard", "quarry", "grove"]:
		var o := Geo.origin(name)
		var heights: Array[float] = []
		for x in range(-32, 33, 4):  # Along the site's old straight north edge.
			heights.append(world.land_top(o.x + x, -37.0))
		suite.check(heights.max() - heights.min() > 1.5, "the hill north of the %s rises and dips (%.1f to %.1f m)" % [name, heights.min(), heights.max()])
	var quarry := Geo.origin("quarry")
	var feet: Array[float] = []
	for z in range(-6, 18, 3):  # Where the east wall is 3 m high.
		var x := 17.0
		while x < 34.0 and world.land_top(quarry.x + x, z) < 3.0:
			x += 0.25
		feet.append(x)
	suite.check(feet.max() - feet.min() > 2.0, "the quarry's east wall winds in and out (%.1f to %.1f)" % [feet.min(), feet.max()])
	var level := true
	for x in range(-10, 9):
		for z in range(-19, -11):
			level = level and absf(world.land_top(quarry.x + x, z) - 12.0) < 0.1
	suite.check(level, "the rim where lifts unload is still level, 12 m up")
	var dry := true
	for z in range(-32, -13, 2):
		dry = dry and world.land_top(quarry.x - 20.2, z) < 11.3
	for z in range(-6, 34, 2):
		dry = dry and world.land_top(quarry.x - 20.2, z) < -0.5
	suite.check(dry, "nothing fills the brook's bed, above the falls or below")
