class_name BiomePlants
## The plants that only some biomes have: heather on the moor, reeds in the marsh, thorn in the dry
## places and toadstools under old trees. Undergrowth strews them with everything else.

const Kind := Undergrowth.Kind


## What grows at a spot of this biome in place of the usual growth, or -1. `luck` is the spot's own number.
static func pick(biome: int, at: Vector3, up: float, grassy: float) -> int:
	if up < 0.72:
		return -1
	var luck := Undergrowth._hash(at * 6.3)
	var drift := Land.noise_at(at * 0.55 + Vector3(11, 0, 71)) + Land.noise_at(at * 1.9) * 0.4
	match biome:
		Biomes.MOOR:
			# Great mats with sheep-width paths between them.
			if drift > -0.12 and luck < 0.34 + clampf(drift, 0.0, 0.5) * 0.5:
				return Kind.HEATHER
		Biomes.MARSH:
			if at.y < -13.2 and at.y > -14.6 and drift > 0.0 and luck < 0.30:
				return Kind.REEDS
			if grassy > 0.3 and luck > 0.985:
				return Kind.TOADSTOOL
		Biomes.OAKWOOD, Biomes.PINEWOOD:
			if luck > 0.982 and drift > -0.1:
				return Kind.TOADSTOOL
			if luck < 0.05 and drift > 0.1:
				return Kind.FERN
		Biomes.CANYON:
			if luck < 0.035 and drift > -0.1:
				return Kind.THORN
		Biomes.BURNT:
			if luck < 0.018:
				return Kind.THORN
		Biomes.STEAM:
			if luck < 0.012:
				return Kind.THORN
		Biomes.SNOW:
			if luck < 0.012:
				return Kind.THORN
	return -1


static func size_of(kind: int, luck: float) -> float:
	match kind:
		Kind.HEATHER: return 0.75 + luck * 0.75
		Kind.THORN: return 0.5 + luck * luck * 1.1
		Kind.REEDS: return 0.75 + luck * 0.5
	return 0.7 + luck * 0.5


## A low springy cushion of sprigs with dusty bloom along their tips. There are thousands of these on
## the moor, so each sprig is as few triangles as it can be, and `far` ones are a handful of big flecks.
static func heather(far_off := false) -> Mesh:
	var luck := _dice(21)
	var tool := _begin()
	for i in 13 if far_off else 44:
		var out := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU)
		var far := sqrt(luck.randf())
		var tall := lerpf(0.30, 0.13, far * far) * luck.randf_range(0.8, 1.15)
		var lean := out * tall * (0.15 + far)
		var foot := out * far * 0.42
		var shade := luck.randf()
		if far_off:
			_bud(tool, foot, out, tall * 1.1, 0.055, 0.75, shade, 0.85)
			continue
		_bud(tool, foot, lean.normalized(), tall * 0.9, 0.012, 0.3, shade * 0.5, 0.0)
		for k in 4:
			var f := 0.42 + k * 0.155
			_bud(tool, Undergrowth._up_blade(foot, lean, tall, f), out.rotated(Vector3.UP, k * 2.4), 0.052 * (1.35 - f * 0.6), 0.0125, f, shade, 1.0)
	return _done(tool, Color(0.050, 0.056, 0.032), Color(0.120, 0.125, 0.065), Color(0.240, 0.128, 0.182), 0.03)


## Stiff stems higher than a goblin, some with a dark seed head.
static func reeds() -> Mesh:
	var luck := _dice(22)
	var tool := _begin()
	for i in 16:
		var out := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU)
		var foot := out * sqrt(luck.randf()) * 0.36
		var tall := luck.randf_range(0.6, 1.3)
		var lean := out * tall * luck.randf_range(0.03, 0.24)
		var shade := luck.randf()
		Undergrowth._blade(tool, foot, lean, tall, 0.0065, shade * 0.8, 0.25 if shade > 0.6 else 0.0)
		if i % 4 == 0:
			for k in 2:
				_bud(tool, Undergrowth._up_blade(foot, lean, tall, 0.84), out.rotated(Vector3.UP, k * PI / 2.0) * 0.08, 0.17, 0.012, 0.3, shade, 1.0)
	return _done(tool, Color(0.070, 0.082, 0.040), Color(0.230, 0.235, 0.120), Color(0.26, 0.20, 0.11), 0.16)


## A dead-looking bush of bare forking twigs.
static func thorn() -> Mesh:
	var luck := _dice(23)
	var tool := _begin()
	for i in 13:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + luck.randf())
		var tall := luck.randf_range(0.35, 0.8)
		var lean := out * luck.randf_range(0.15, 0.6)
		var shade := luck.randf() * 0.6
		Undergrowth._blade(tool, out * 0.05, lean, tall, 0.011, shade, 0.0)
		for k in 4:
			var from := Undergrowth._up_blade(out * 0.05, lean, tall, 0.35 + k * 0.16)
			var way := (out.rotated(Vector3.UP, 1.1 if k % 2 else -1.1) + Vector3.UP * luck.randf_range(0.2, 0.9)).normalized()
			Undergrowth._blade(tool, from, way * 0.16, 0.12 + luck.randf() * 0.12, 0.005, shade, 0.0)
	return _done(tool, Color(0.045, 0.036, 0.028), Color(0.150, 0.118, 0.085), Color(0.17, 0.13, 0.09), 0.02)


## A few brown caps of different sizes.
static func toadstool() -> Mesh:
	var luck := _dice(24)
	var kit := Shapes.new(24)
	for i in 5:
		var at := Vector3(luck.randf_range(-0.16, 0.16), 0.0, luck.randf_range(-0.16, 0.16))
		var tall := luck.randf_range(0.07, 0.17)
		var wide := tall * luck.randf_range(0.42, 0.62)
		kit.turned(at, Vector3(luck.randf_range(-0.2, 0.2), 1, luck.randf_range(-0.2, 0.2)), [Vector2(0, tall * 0.13), Vector2(tall * 0.75, tall * 0.09), Vector2(tall * 0.72, wide * 0.95), Vector2(tall * 0.8, wide), Vector2(tall * 0.98, wide * 0.6), Vector2(tall * 1.04, 0)], "leather", 9)
	return kit.build()


static func _dice(seed_by: int) -> RandomNumberGenerator:
	var luck := RandomNumberGenerator.new()
	luck.seed = seed_by
	return luck


static func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _done(tool: SurfaceTool, root: Color, tip: Color, bloom: Color, bend: float) -> Mesh:
	var mesh := tool.commit()
	var look := Undergrowth._look(root, tip, bend)
	look.set_shader_parameter("dry", bloom)
	mesh.surface_set_material(0, look)
	return mesh


## One flower or seed: a small upright lozenge.
static func _bud(tool: SurfaceTool, at: Vector3, out: Vector3, long: float, wide: float, f: float, shade: float, bloom: float) -> void:
	var way := (out * 0.7 + Vector3.UP).normalized()
	var side := way.cross(out).normalized() * wide
	var belly := at + way * long * 0.5
	for corner: Vector3 in [at, belly + side, belly - side, at + way * long, belly - side, belly + side]:
		tool.set_normal((Vector3.UP + out * 0.4).normalized())
		tool.set_color(Color(f, shade, bloom))
		tool.add_vertex(corner)
