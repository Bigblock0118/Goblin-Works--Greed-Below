extends RefCounted
## Checks the eyelids: every body has them set up, and a goblin blinks by itself.


static func run_all(tests: Object) -> void:
	print("-- Blinking")
	for kind: String in GoblinBody.KINDS:
		var goblin := Goblin.new()
		GoblinLook.dress(goblin, GoblinLook.plain().merged({"body": kind}, true))
		(tests as SceneTree).root.add_child(goblin)
		var lids := goblin.body.material_override as ShaderMaterial
		tests.check(lids.get_shader_parameter("eye_size") != null and goblin.body.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0 != 0,
				"%s has eyes that can close" % kind)
		var shut := 0.0
		for i in 400:
			goblin._process(1.0 / 60.0)
			shut = maxf(shut, float(lids.get_shader_parameter("blink")))
		tests.check(shut > 0.7, "%s blinks within a few seconds (%.2f)" % [kind, shut])
		var far := 0.0
		var places: PackedFloat32Array = goblin.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
		for i in range(3, places.size(), 4):
			far = maxf(far, places[i])
		tests.check(is_equal_approx(far, 1.0), "%s has fingertips for its nails" % kind)
		goblin.free()
