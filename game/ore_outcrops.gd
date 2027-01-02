class_name OreOutcrops
## Ore that stands out of the ground at the head of each open seam, so that it can be seen from a way
## off. It keeps to the west edge, out of the way of miners and of the level ground to the east.

const Geo := preload("res://geo.gd")


static func build(parent: Node3D, height: Callable) -> void:
	for seam in Geo.SEAMS:
		if seam.site != "":
			continue
		var luck := RandomNumberGenerator.new()
		luck.seed = hash(seam.name)
		var ore := Models.cargo(Geo.ORES[seam.kind].model)
		var reach: float = ore.get_aabb().get_longest_axis_size()
		for i in 9:
			# Three big lumps in a broken row, and smaller ones that fell from them.
			var big := i < 3
			var size := luck.randf_range(1.9, 3.3) if big else luck.randf_range(0.35, 0.9)
			var at := Vector3(seam.from.x + luck.randf_range(-1.6, 0.4), 0, lerpf(seam.from.z, seam.to.z, (i + 0.5) / 3.0) + luck.randf_range(-0.8, 0.8))
			if not big:
				at = Vector3(seam.from.x + luck.randf_range(-3.0, 3.0), 0, luck.randf_range(seam.from.z - 1.0, seam.to.z + 1.0))
			at.y = height.call(at.x, at.z)
			var body := StaticBody3D.new()
			body.name = "Outcrop"
			body.set_meta("tag", "scenery")
			body.position = at
			body.basis = Basis.from_euler(Vector3(luck.randf_range(-0.5, 0.5), luck.randf() * TAU, luck.randf_range(-0.5, 0.5)))
			var look := MeshInstance3D.new()
			look.mesh = ore
			look.scale = Vector3(1.0, luck.randf_range(0.9, 1.35), 1.0) * size / reach
			Undergrowth.softly(look, 260.0 if big else 70.0, 15.0 if big else 6.0)
			body.add_child(look)
			if big:
				var shape := CollisionShape3D.new()
				shape.shape = SphereShape3D.new()
				shape.shape.radius = size * 0.42
				shape.position.y = size * 0.25
				body.add_child(shape)
			parent.add_child(body)
