extends RefCounted
## The dirt that work leaves. Called from run_tests.gd.


static func run_all(suite: SceneTree) -> void:
	print("-- Dirt on the ground")
	var near := true
	for kind in Grime.Kind.size():
		var mark := Grime.mark(kind, Vector3.ZERO, 2.0)
		near = near and mark.distance_fade_enabled and mark.distance_fade_begin + mark.distance_fade_length <= Grime.SEEN and (mark.cull_mask & Water.LAYER) == 0
		mark.free()
	suite.check(near, "marks fade out before they cost much, and never lie on water")
	var smelter := Node3D.new()
	Grime.under(smelter, "smelter", 1.0)
	suite.check(smelter.get_child_count() == 1 and is_equal_approx(smelter.get_child(0).position.y, -0.5), "soot lies at a smelter's foot, and goes when it goes")
	smelter.free()
	var deck := Node3D.new()
	Grime.under(deck, "deck", 0.1)
	suite.check(deck.get_child_count() == 0, "a plain floor leaves no dirt")
	deck.free()
