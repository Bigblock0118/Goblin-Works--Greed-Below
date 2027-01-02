class_name OreOutcrops
## Bedrock that breaks out of the ground at each open seam, so that it can be seen from a way off.
## It is drawn with the land's own material, so the seam's veins run from the ground up through it.
## It keeps to the west side, out of the way of miners and of the level ground to the east.

const Geo := preload("res://geo.gd")


static func build(parent: Node3D, height: Callable) -> void:
	for seam in Geo.SEAMS:
		if seam.site != "":
			continue
		var luck := RandomNumberGenerator.new()
		luck.seed = hash(seam.name)
		var kit := Shapes.new(int(luck.seed % 10000))
		# One way of lying for all the beds of one seam.
		var lie := Basis(Vector3(0.4, 0, 1).normalized(), luck.randf_range(0.22, 0.4))
		var body := StaticBody3D.new()
		body.name = "Outcrop"
		body.set_meta("tag", "scenery")
		for i in 3:
			var x: float = seam.from.x + luck.randf_range(1.0, 2.6)
			var z: float = lerpf(seam.from.z, seam.to.z, (i + 0.5) / 3.0) + luck.randf_range(-0.8, 0.8)
			var at := Vector3(x, height.call(x, z) - 0.15, z)
			var size := luck.randf_range(0.8, 1.4)
			var turn := Basis(Vector3.UP, luck.randf_range(-0.35, 0.35)) * lie
			# Broken beds, one on the next, each stepped back from the one below.
			for bed in 3:
				var shrink := 1.0 - bed * 0.24
				kit.stone(at + Vector3(bed * 0.22, bed * 0.38, -bed * 0.1) * size, Vector3(1.15, 0.28, 0.85) * size * shrink, "loose_rock",
						0.8, 0.13, turn * Basis(Vector3.UP, luck.randf_range(-0.3, 0.3)), 6)
			var shape := CollisionShape3D.new()
			shape.shape = SphereShape3D.new()
			shape.shape.radius = size * 0.95
			shape.position = at + Vector3.UP * size * 0.2
			body.add_child(shape)
		for i in 10:
			var x := luck.randf_range(seam.from.x, seam.from.x + 5.0)
			var z := luck.randf_range(seam.from.z - 0.5, seam.to.z + 0.5)
			var half := Vector3(1.0, 0.55, 0.8) * luck.randf_range(0.14, 0.38)
			# Sunk into the ground, as fallen rock beds itself.
			kit.stone(Vector3(x, height.call(x, z) + half.y * 0.25, z), half, "loose_rock", 0.65, 0.16,
					Basis(Vector3.UP, luck.randf() * TAU) * lie, 3)
		var look := MeshInstance3D.new()
		look.mesh = as_land(kit.build())
		Undergrowth.softly(look, 260.0, 15.0)
		body.add_child(look)
		parent.add_child(body)


## The same shape as bare rock of the land. Its corners are already where they lie in the world,
## which is what the land's shader reads. `carries` runs iron through it where no seam is.
static func as_land(shape: ArrayMesh, carries := false) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for i in shape.get_surface_count():
		var arrays := shape.surface_get_arrays(i)
		var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var kinds := PackedColorArray()
		kinds.resize(count)
		kinds.fill(Color(0, 1, 0, 0))
		var roof := PackedVector2Array()
		roof.resize(count)
		roof.fill(Vector2(0, 1.0 if carries else 0.0))  # Under the open sky.
		arrays[Mesh.ARRAY_COLOR] = kinds
		arrays[Mesh.ARRAY_TEX_UV] = roof
		arrays[Mesh.ARRAY_TANGENT] = null
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(i, Land.material())
	return mesh
