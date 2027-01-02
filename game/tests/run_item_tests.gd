extends SceneTree
## Every good has its own model, small enough for a belt and cheap enough to draw by the dozen.
##   godot --headless --path game --script res://tests/run_item_tests.gd

var _failed := 0


func _initialize() -> void:
	var seen := {}
	for item: String in Items.ALL:
		var mesh := Items.mesh(item) as ArrayMesh
		var count := mesh.get_surface_count()
		_check(count > 0, "%s has a model" % item)
		var points := 0
		for i in count:
			points += mesh.surface_get_array_len(i)
		var size := mesh.get_aabb().size
		var key := "%d %s" % [points, size.snappedf(0.001)]
		var material := ""
		for i in count:
			material += mesh.surface_get_material(i).resource_path
		_check(not seen.has(key + material), "%s does not look like %s" % [item, seen.get(key + material, "")])
		seen[key + material] = item
		_check(maxf(size.x, size.z) <= 0.45 and size.y <= 0.35, "%s fits a belt, at %s" % [item, size])
		_check(mesh.get_aabb().position.y > -0.03, "%s stands on the ground" % item)
	var cargo := preload("res://cargo.gd")
	for code: int in cargo.MODELS:
		var carried: String = cargo.model(code)
		var mesh := Models.cargo(carried) as ArrayMesh
		var points := 0
		for i in mesh.get_surface_count():
			points += mesh.surface_get_array_len(i)
		_check(points / 3 <= 1200, "%s is cheap on a belt: %d triangles" % [carried, points / 3])
	var piles := {}
	for item: String in Items.SCRAPS:
		_check(item in Items.ALL, "the %s pile is a known item" % item)
		piles[item] = true
	_check(piles.size() == 12, "each of the twelve kinds of scrap has its own pile")
	print("RESULT: PASS" if _failed == 0 else "RESULT: FAIL (%d)" % _failed)
	quit(0 if _failed == 0 else 1)


func _check(good: bool, what: String) -> void:
	print(("ok " if good else "FAIL ") + what)
	if not good:
		_failed += 1
