class_name Works
## Old goblin-built works that stand about the quarry and the valley: hoists, mine mouths,
## walkways and tents. Scenery with solid collision, kept off the quarry face, the rim, the
## brook and the yard floor, where players build.

const Geo := preload("res://geo.gd")

static var _made: Dictionary = {}


## Stands every work of the quarry, or of the open valley if `site` is empty. Returns their lamps.
## `great` is whether there is room for the great works (GreatWorks.stands()).
static func raise(parent: Node3D, site: String, height: Callable, great := true) -> Array[OmniLight3D]:
	var lamps: Array[OmniLight3D] = []
	var o := Geo.origin("quarry")
	if site == "quarry":
		_soil(parent, [["hoist", o + Vector3(-22.6, 0, 1.0), 6.0], ["tent", o + Vector3(-5.6, 0, 26.0), 7.0], ["timber", o + Vector3(-11.5, 0, 25.0), 5.0], ["hoist", o + Vector3(24.5, 0, 2.0), 6.0]], height)
		_stand(parent, "hoist", o + Vector3(-24.9, 0.35, 1.0), 0.0, lamps)
		_stand(parent, "mine", o + Vector3(-28.9, 5.35, -4.2), 0.0, lamps)
		_stand(parent, "walk", o + Vector3(-26.9, 5.4, 4.4), 0.0, lamps)
		_stand(parent, "mine", o + Vector3(-28.9, 5.35, 13.0), 0.0, lamps)
		_stand(parent, "tent", o + Vector3(-7.0, 0.0, 23.8), 130.0, lamps)
		_stand(parent, "timber", o + Vector3(-11.5, 0.0, 25.0), 20.0, lamps)
		_stand(parent, "hoist", o + Vector3(27.0, 10.2, 2.0), 180.0, lamps)
		if great:
			var tall := GreatWorks.new(lamps)
			tall.position = o + GreatWorks.AT
			parent.add_child(tall)
	elif site == "":
		for spot: Array in [
				["tent", Vector3(112, 0, 56), -140.0], ["timber", Vector3(106, 0, 55), 15.0],
				["crane", Vector3(252, 0, 58), 30.0], ["timber", Vector3(258, 0, 55), 80.0],
				["tent", Vector3(64, 0, -74), 120.0], ["crane", Vector3(182, 0, -206), -60.0],
				["tent", Vector3(210, 0, 128), -80.0], ["crane", Vector3(366, 0, -120), 200.0],
				["timber", Vector3(372, 0, -96), 40.0]]:
			var at: Vector3 = spot[1]
			at.y = height.call(at.x, at.z) - 0.05
			_stand(parent, spot[0], at, spot[2], lamps)
			_soil(parent, [[spot[0], at, 7.0]], height)
	return lamps


## The ground that the people who work here have spoiled, as [what stands there, where, how wide].
static func _soil(parent: Node3D, spots: Array, height: Callable) -> void:
	if not height.is_valid():
		return  # There is no land to mark.
	for spot: Array in spots:
		Grime.trodden(parent, spot[1], spot[2], height)
		if spot[0] in ["hoist", "crane"]:
			var at: Vector3 = spot[1] + Vector3(0.6, 0, 0.8)
			at.y = height.call(at.x, at.z)
			parent.add_child(Grime.mark(Grime.Kind.OIL, at, 2.6, 2.0, at.x))


static func _stand(parent: Node3D, kind: String, at: Vector3, yaw: float, lamps: Array[OmniLight3D]) -> void:
	var body := StaticBody3D.new()
	body.name = "Work"
	body.set_meta("tag", "scenery")
	body.position = at
	body.rotation_degrees.y = yaw
	var look := MeshInstance3D.new()
	look.mesh = mesh(kind)
	look.visibility_range_end = 420.0
	body.add_child(look)
	for box: Array in _solid(kind):
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box[1]
		shape.position = box[0]
		body.add_child(shape)
	for spot: Array in _lamps(kind):
		var hung := MeshInstance3D.new()
		hung.mesh = Models.fitting("hung_lantern")
		hung.position = spot[3]
		hung.visibility_range_end = 160.0
		body.add_child(hung)
		var lamp := OmniLight3D.new()
		lamp.position = spot[0]
		lamp.light_color = Color(1.0, 0.68, 0.40)
		lamp.light_energy = spot[1]
		lamp.omni_range = spot[2]
		lamp.light_volumetric_fog_energy = 0.6
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 60.0
		lamp.distance_fade_length = 15.0
		lamp.set_meta("base_energy", lamp.light_energy)
		body.add_child(lamp)
		lamps.append(lamp)
	parent.add_child(body)


## Collision, as [middle, size]. Only what somebody would bump into or stand on.
static func _solid(kind: String) -> Array:
	match kind:
		"hoist":
			return [[Vector3(-1.1, 8, -1.1), Vector3(0.4, 16, 0.4)], [Vector3(1.1, 8, -1.1), Vector3(0.4, 16, 0.4)],
					[Vector3(-1.1, 8, 1.1), Vector3(0.4, 16, 0.4)], [Vector3(1.1, 8, 1.1), Vector3(0.4, 16, 0.4)], [Vector3(0, 9.0, 0), Vector3(2.9, 0.16, 2.9)]]
		"mine":
			return [[Vector3(0.2, 1.4, -1.75), Vector3(2.0, 2.8, 0.45)], [Vector3(0.2, 1.4, 1.75), Vector3(2.0, 2.8, 0.45)], [Vector3(-0.4, 1.4, 0), Vector3(0.5, 2.8, 3.2)], [Vector3(0.2, 2.95, 0), Vector3(2.2, 0.35, 4.0)]]
		"walk":
			return [[Vector3(0, 0.05, 0), Vector3(1.6, 0.14, 12.0)], [Vector3(0.78, 0.6, 0), Vector3(0.1, 1.0, 12.0)]]
		"tent":
			return [[Vector3(0, 1.0, 0), Vector3(3.0, 2.0, 0.3)], [Vector3(-1.2, 0.5, 0), Vector3(0.5, 1.0, 3.2)], [Vector3(1.2, 0.5, 0), Vector3(0.5, 1.0, 3.2)]]
		"timber":
			return [[Vector3(0, 0.45, 0), Vector3(3.4, 0.9, 1.5)]]
		"crane":
			return [[Vector3(0, 3.5, 0), Vector3(0.7, 7.0, 0.7)], [Vector3(0, 0.3, 0), Vector3(3.0, 0.6, 3.0)]]
	return []


## Lamps, as [where the light is, brightness, reach, what the lantern hangs from].
static func _lamps(kind: String) -> Array:
	match kind:
		"hoist":
			return [[Vector3(1.4, 9.82, 1.9), 1.6, 7.0, Vector3(1.4, 10.25, 1.9)]]
		"mine":
			return [[Vector3(0.55, 1.9, 0.0), 3.4, 8.0, Vector3(0.95, 2.66, 0.9)]]
		"walk":
			return [[Vector3(1.08, 1.54, -2.0), 1.3, 6.0, Vector3(1.08, 1.96, -2.0)]]
		"tent":
			return [[Vector3(0, 1.55, 1.2), 2.2, 7.5, Vector3(0, 2.34, 1.75)]]  # Canvas lit from inside shows far across the valley.
	return []


static func mesh(kind: String) -> Mesh:
	if not _made.has(kind):
		var kit := Shapes.new(hash(kind) % 1000)
		match kind:
			"hoist": _hoist(kit)
			"mine": _mine(kit)
			"walk": _walk(kit)
			"tent": _tent(kit)
			"timber": _timber(kit)
			"crane": _crane(kit)
		var names := kit._tools.keys()
		_made[kind] = kit.build()
		if kind == "tent":  # Years of soot and rain. Clean canvas shows as a bright box across the valley.
			var grey: BaseMaterial3D = Art.material("canvas").duplicate()
			grey.albedo_color = Color(0.27, 0.27, 0.25)
			_made[kind].surface_set_material(names.find("canvas"), grey)
	return _made[kind]


## A beam whose ends are never quite where they should be.
static func _beam(kit: Shapes, from: Vector3, to: Vector3, wide := 0.2, name := "oak_beam") -> void:
	var off := func() -> Vector3: return Vector3(kit._luck.randf_range(-1, 1), kit._luck.randf_range(-1, 1), kit._luck.randf_range(-1, 1)) * wide * 0.18
	var up := Vector3.UP if absf((to - from).normalized().y) < 0.9 else Vector3.RIGHT
	kit.bar(from + off.call(), to + off.call(), wide * kit._luck.randf_range(0.88, 1.12), wide * kit._luck.randf_range(0.88, 1.12), up, name, 0.0, "oak_end")


static func _strap(kit: Shapes, at: Vector3, size: Vector3) -> void:
	kit.bar(at - Vector3(0, size.y / 2, 0), at + Vector3(0, size.y / 2, 0), size.x, size.z, Vector3.BACK, "iron_bar", 0.0)


static func _planks(kit: Shapes, from: Vector3, run: Vector3, across: Vector3, count: int, name := "oak_board") -> void:
	for i in count:
		var at := from + run * (i + 0.5) / count
		var wide := run.length() / count * kit._luck.randf_range(0.82, 0.95)
		var poke := kit._luck.randf_range(-0.10, 0.10)
		var lift := Vector3.UP * kit._luck.randf_range(-0.012, 0.012)
		var normal := run.cross(across).normalized()
		kit.bar(at - across * (0.5 + poke * 0.3) + lift, at + across * (0.5 - poke * 0.3) + lift, wide, 0.05, normal, name, 0.0, "oak_end")


static func _hoist(kit: Shapes) -> void:
	var tall := 16.0
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_beam(kit, Vector3(x * 1.3, -1.2, z * 1.3), Vector3(x, tall * 0.5, z), 0.34)
			_beam(kit, Vector3(x, tall * 0.5 - 0.5, z), Vector3(x * 0.9, tall, z * 0.9), 0.30)
	var floors := [0.9, 3.5, 6.2, 9.0, 11.6, 14.0, 15.9]
	for i in floors.size():
		var y: float = floors[i]
		for side: float in [-1.0, 1.0]:
			_beam(kit, Vector3(-1.45, y, side * 1.15), Vector3(1.45, y, side * 1.15), 0.22)
			_beam(kit, Vector3(side * 1.15, y + 0.2, -1.45), Vector3(side * 1.15, y + 0.2, 1.45), 0.22)
			for other: float in [-1.0, 1.0]:
				_strap(kit, Vector3(side * 1.08, y + 0.1, other * 1.28), Vector3(0.38, 0.42, 0.03))
			if i < floors.size() - 1:
				var next: float = floors[i + 1]
				var way := side if i % 2 == 0 else -side
				_beam(kit, Vector3(-way, y + 0.2, side * 1.2), Vector3(way, next, side * 1.2), 0.16)
				_beam(kit, Vector3(side * 1.2, y + 0.2, way), Vector3(side * 1.2, next, -way), 0.16)
	# A landing with a rail half way up, and a winch on it.
	_planks(kit, Vector3(-1.5, 9.35, 0), Vector3(3.0, 0, 0), Vector3(0, 0, 3.3), 11)
	for z: float in [-1.6, 1.6]:
		for x: float in [-1.4, 0.0, 1.4]:
			_beam(kit, Vector3(x, 9.3, z), Vector3(x, 10.4, z), 0.10)
		_beam(kit, Vector3(-1.55, 10.25, z), Vector3(1.55, 10.25, z), 0.09)
		_beam(kit, Vector3(-1.55, 9.85, z), Vector3(1.55, 9.85, z), 0.07)
	_beam(kit, Vector3(1.4, 10.29, 1.45), Vector3(1.4, 10.29, 2.0), 0.08)
	# The jib reaches out over the brook, with its wheel, rope and a crate of ore.
	_beam(kit, Vector3(-2.6, 15.6, 0), Vector3(4.6, 16.1, 0), 0.34)
	_beam(kit, Vector3(1.0, 13.2, 0), Vector3(3.6, 15.9, 0), 0.22)
	_beam(kit, Vector3(0, 16.0, 0), Vector3(0, 17.6, 0), 0.24)
	kit.pipe(Vector3(0, 17.4, 0), Vector3(4.4, 16.2, 0), 0.025, "rope", 6)
	kit.pipe(Vector3(0, 17.4, 0), Vector3(-2.5, 15.7, 0), 0.025, "rope", 6)
	kit.turned(Vector3(4.15, 15.6, -0.09), Vector3.BACK, [Vector2(0, 0.0), Vector2(0, 0.42), Vector2(0.05, 0.42), Vector2(0.09, 0.34), Vector2(0.13, 0.42), Vector2(0.18, 0.42), Vector2(0.18, 0.0)], "iron_plate", 18)
	kit.pipe(Vector3(4.5, 9.0, 0), Vector3(4.5, 15.6, 0), 0.03, "rope", 6)
	kit.pipe(Vector3(3.8, 15.5, 0), Vector3(1.0, 10.1, 0), 0.03, "rope", 6)
	var crate := Vector3(4.5, 7.3, 0)
	for z: float in [-0.62, 0.62]:
		_planks(kit, crate + Vector3(0, -0.45, z), Vector3(0, 0.95, 0), Vector3(1.35, 0, 0), 4)
	for x: float in [-0.62, 0.62]:
		_planks(kit, crate + Vector3(x, -0.45, 0), Vector3(0, 0.95, 0), Vector3(0, 0, 1.25), 4)
		for z: float in [-0.64, 0.64]:
			_strap(kit, crate + Vector3(x * 1.04, 0, z), Vector3(0.10, 1.05, 0.10))
			kit.pipe(crate + Vector3(x, 0.5, z), crate + Vector3(0, 1.75, 0), 0.02, "rope", 6)
	_planks(kit, crate + Vector3(-0.6, -0.45, 0), Vector3(1.2, 0, 0), Vector3(0, 0, 1.2), 5)
	for i in 9:
		kit.stone(crate + Vector3(kit._luck.randf_range(-0.38, 0.38), 0.45, kit._luck.randf_range(-0.38, 0.38)), Vector3.ONE * kit._luck.randf_range(0.16, 0.28), "iron_ore", 0.4, 0.2, Basis.IDENTITY, 3)
	# A winch drum at the foot, and a scrap of red awning.
	kit.turned(Vector3(-0.7, 10.1, 0), Vector3.RIGHT, [Vector2(0, 0.0), Vector2(0, 0.42), Vector2(0.08, 0.42), Vector2(0.08, 0.27), Vector2(1.3, 0.27), Vector2(1.3, 0.42), Vector2(1.38, 0.42), Vector2(1.38, 0.0)], "rope", 16)
	_cloth(kit, Vector3(-1.5, 12.0, 1.25), Vector3(3.0, 0, 0), Vector3(0, -0.5, 1.3), "red_cloth")


## A timbered opening in the rock with lamplight inside. It faces +x and is set into the cliff.
static func _mine(kit: Shapes) -> void:
	var back := -0.25
	kit.stone(Vector3(back - 0.3, 1.3, 0), Vector3(0.35, 1.5, 1.6), "charcoal", 0.9, 0.05)
	for z: float in [-1.0, 1.0]:
		for depth: float in [0.15, 1.15]:
			_beam(kit, Vector3(depth, -0.6, z * 1.75), Vector3(depth, 2.75, z * 1.5), 0.32)
		_planks(kit, Vector3(back, 0.0, z * 1.72), Vector3(0, 2.6, 0), Vector3(1.5, 0, 0), 8)
		_beam(kit, Vector3(1.2, 1.9, z * 1.55), Vector3(1.2, 2.75, z * 0.8), 0.18)
		_strap(kit, Vector3(1.32, 2.6, z * 1.5), Vector3(0.36, 0.5, 0.05))
		# Rock heaped against the sides, so that it looks dug into the cliff.
		for i in 7:
			var size := kit._luck.randf_range(0.35, 0.8)
			kit.stone(Vector3(kit._luck.randf_range(-0.2, 0.7), kit._luck.randf_range(0.0, 3.0), z * kit._luck.randf_range(2.0, 2.7)), Vector3(size * 0.8, size, size), "loose_rock", 0.4, 0.25, Basis.from_euler(Vector3(i, i * 2.0, i * 0.7)), 4)
	for depth: float in [0.15, 1.15]:
		_beam(kit, Vector3(depth, 2.85, -2.1), Vector3(depth, 2.95, 2.1), 0.36)
	_planks(kit, Vector3(back, 3.12, 0), Vector3(1.8, -0.1, 0), Vector3(0, 0, 4.3), 7)
	for i in 6:
		var size := kit._luck.randf_range(0.35, 0.7)
		kit.stone(Vector3(kit._luck.randf_range(-0.2, 0.5), 3.4, (i - 2.5) * 0.75), Vector3(size, size * 0.7, size), "loose_rock", 0.4, 0.25, Basis.from_euler(Vector3(i, i * 2.0, i)), 4)
	# Rails run out of the dark, and ore has spilled beside them.
	for z: float in [-0.4, 0.4]:
		kit.bar(Vector3(back, 0.14, z), Vector3(2.0, 0.10, z), 0.07, 0.09, Vector3.UP, "iron_bar", 0.0)
	for i in 5:
		_beam(kit, Vector3(back + 0.3 + i * 0.42, 0.04, -0.7), Vector3(back + 0.3 + i * 0.42, 0.04, 0.7), 0.14)
	for i in 8:
		kit.stone(Vector3(kit._luck.randf_range(0.8, 2.0), 0.1, kit._luck.randf_range(0.8, 1.6)), Vector3.ONE * kit._luck.randf_range(0.08, 0.2), "iron_ore", 0.4, 0.2, Basis.IDENTITY, 3)


static func _walk(kit: Shapes) -> void:
	_planks(kit, Vector3(0, 0.08, -6.0), Vector3(0, 0, 12.0), Vector3(1.65, 0, 0), 38)
	for x: float in [-0.6, 0.6]:
		_beam(kit, Vector3(x, -0.06, -6.1), Vector3(x, -0.06, 6.1), 0.18)
	for i in 7:
		var z := -5.8 + i * 1.93
		_beam(kit, Vector3(0.82, -1.1, z), Vector3(0.80, 1.15, z), 0.13)
		_beam(kit, Vector3(0.82, -0.05, z), Vector3(1.0, -1.9, z), 0.16)
		if i < 6:
			kit.pipe(Vector3(0.82, 1.0, z), Vector3(0.84, 0.86, z + 0.97), 0.022, "rope", 6)
			kit.pipe(Vector3(0.84, 0.86, z + 0.97), Vector3(0.82, 1.0, z + 1.93), 0.022, "rope", 6)
			_beam(kit, Vector3(0.82, 0.55, z), Vector3(0.82, 0.55, z + 1.93), 0.07)
	_beam(kit, Vector3(0.85, 0.9, -2.0), Vector3(0.85, 2.1, -2.0), 0.10)
	_beam(kit, Vector3(0.78, 1.98, -2.0), Vector3(1.16, 2.0, -2.0), 0.07)


static func _tent(kit: Shapes) -> void:
	for z: float in [-1.7, 1.7]:
		for x: float in [-1.0, 1.0]:
			_beam(kit, Vector3(x * 1.75, -0.2, z), Vector3(-x * 0.25, 2.7, z), 0.11)
	# The ridge is a rope, and the canvas hangs in it.
	for i in 6:
		var high := func(k: int) -> Vector3: return Vector3(0, 2.44 - 0.34 * sin(k / 6.0 * PI), -2.1 + 0.7 * k)
		kit.pipe(high.call(i), high.call(i + 1), 0.03, "rope", 6)
	for side: float in [-1.0, 1.0]:
		_cloth(kit, Vector3(0, 2.45, -1.9), Vector3(0, 0, 3.8), Vector3(side * 1.75, -2.25, 0), "canvas", 0.34)
		# The back is laced shut, more or less.
		_cloth(kit, Vector3(side * 0.03, 2.35, -1.8), Vector3(side * 1.55, -2.0, 0.05), Vector3(side * 0.06, -2.2, 0.1), "canvas", 0.0, 0.0)
		for z: float in [-1.8, 1.8]:
			kit.pipe(Vector3(side * 1.7, 0.3, z), Vector3(side * 2.5, 0.0, z * 1.15), 0.015, "rope", 5)
	_cloth(kit, Vector3(0.50, 1.62, -0.9), Vector3(0, 0, 1.1), Vector3(0.62, -0.80, 0), "red_cloth")
	for i in 3:
		kit.turned(Vector3(-0.55 + i * 0.5, 0, 2.3 + (i % 2) * 0.35), Vector3.UP, [Vector2(0, 0.17), Vector2(0.05, 0.2), Vector2(0.28, 0.24), Vector2(0.52, 0.2), Vector2(0.55, 0.0)], "oak_board", 12, 0.004)


## Hanging cloth between an edge and a drop, sagging in the middle. Drawn from both sides.
static func _cloth(kit: Shapes, at: Vector3, run: Vector3, fall: Vector3, name: String, slump := 0.0, far := 1.0) -> void:
	var tool := kit._tool(name)
	var out := run.cross(fall).normalized()
	if out.y < 0.0:
		out = -out
	var place := func(u: float, v: float) -> Vector3:
		var ragged := 0.05 * sin(u * 23.0) * v
		return at + run * u + fall * (v + ragged) * lerpf(1.0, far, u) - Vector3.UP * slump * sin(u * PI) * (1.0 - v) - out * (sin(v * PI) * 0.10 + sin(u * PI * 3.0) * 0.03 * v)
	for i in 8:
		for j in 5:
			for face: float in [1.0, -1.0]:
				var corners: Array = []
				for step: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var u: float = step[0] / 8.0
					var v: float = step[1] / 5.0
					corners.append([place.call(u, v) + out * 0.006 * face, out * face, Vector2(u * run.length(), v * fall.length())])
				kit._quad(tool, corners[0], corners[1], corners[2], corners[3])


static func _timber(kit: Shapes) -> void:
	for layer: Array in [[0.24, 4], [0.64, 3], [1.02, 2]]:
		for i: int in layer[1]:
			var z: float = (i - (layer[1] - 1) / 2.0) * 0.44
			var shift := kit._luck.randf_range(-0.2, 0.2)
			kit.turned(Vector3(-1.6 + shift, layer[0], z), Vector3.RIGHT, [Vector2(0, 0.19), Vector2(3.1, 0.17)], "oak_beam", 10, 0.015)
			for end: Array in [[-1.6 + shift, -1.0], [1.5 + shift, 1.0]]:
				kit.turned(Vector3(end[0], layer[0], z), Vector3.RIGHT * end[1], [Vector2(0, 0.18), Vector2(0.006, 0.0)], "oak_end", 10)
	for x: float in [-1.1, 1.0]:
		_beam(kit, Vector3(x, -0.3, 1.0), Vector3(x, 1.2, 0.95), 0.11)
		_beam(kit, Vector3(x, -0.3, -1.0), Vector3(x, 1.2, -0.95), 0.11)


## A standing crane for the far hills: a mast on a cribbed foot, with a long jib and a hook.
static func _crane(kit: Shapes) -> void:
	for y in 3:
		for side: float in [-1.0, 1.0]:
			if y % 2 == 0:
				_beam(kit, Vector3(-1.5, 0.05 + y * 0.28, side), Vector3(1.5, 0.05 + y * 0.28, side), 0.30)
			else:
				_beam(kit, Vector3(side, 0.05 + y * 0.28, -1.5), Vector3(side, 0.05 + y * 0.28, 1.5), 0.30)
	_beam(kit, Vector3(0, -0.5, 0), Vector3(0, 8.4, 0), 0.46)
	for x: float in [-1.0, 1.0]:
		_beam(kit, Vector3(x * 1.3, 0.7, 0), Vector3(0, 4.2, 0), 0.24)
		_beam(kit, Vector3(0, 0.7, x * 1.3), Vector3(0, 4.2, 0), 0.24)
	_beam(kit, Vector3(-2.4, 6.3, 0), Vector3(6.2, 9.4, 0), 0.32)
	_beam(kit, Vector3(0, 4.9, 0), Vector3(2.9, 8.0, 0), 0.22)
	kit.pipe(Vector3(0, 8.3, 0), Vector3(6.0, 9.4, 0), 0.03, "rope", 6)
	kit.pipe(Vector3(0, 8.3, 0), Vector3(-2.3, 6.4, 0), 0.03, "rope", 6)
	kit.stone(Vector3(-2.2, 5.7, 0), Vector3(0.55, 0.5, 0.5), "loose_rock", 0.7, 0.12)
	kit.pipe(Vector3(6.0, 4.6, 0), Vector3(6.0, 9.2, 0), 0.03, "rope", 6)
	kit.stone(Vector3(6.0, 4.2, 0), Vector3(0.5, 0.4, 0.45), "cut_stone", 0.9, 0.04)
	kit.hoop(Vector3(6.0, 4.2, 0), Vector3.RIGHT, 0.62, 0.06, 0.03, "rope", 12)
	kit.turned(Vector3(-0.35, 1.9, 0.5), Vector3.RIGHT, [Vector2(0, 0.0), Vector2(0, 0.34), Vector2(0.07, 0.34), Vector2(0.07, 0.2), Vector2(0.63, 0.2), Vector2(0.63, 0.34), Vector2(0.7, 0.34), Vector2(0.7, 0.0)], "rope", 14)
	for y: float in [1.0, 2.9, 5.2, 7.6]:
		_strap(kit, Vector3(0, y, 0), Vector3(0.52, 0.16, 0.52))
