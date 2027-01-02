class_name Roadside
## Middle-sized things between the places: boulders, dead trees, broken field walls and what stood along
## the dwarves' road before the goblins drove carts over it. They break up bare ground and lead the eye on.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

## Groups of boulders, as [x and z, how far the group spreads, how many].
const ROCKS: Array[Array] = [
	[Vector2(158, 42), 4.0, 4], [Vector2(172.5, 64), 2.4, 2], [Vector2(184.5, 100), 4.5, 5], [Vector2(189, 121), 3.0, 3],
	[Vector2(243, 33), 3.5, 4], [Vector2(281, 27), 4.5, 5], [Vector2(276, 50), 3.5, 4], [Vector2(303, 44.5), 4.0, 4],
	[Vector2(216, 118), 5.0, 5], [Vector2(206, 146), 3.0, 3], [Vector2(126, 41), 3.5, 3], [Vector2(279, 74), 3.0, 3],
]
## Dead trees, as [x and z, how tall]. A minus sign means it has come down.
const SNAGS: Array[Array] = [
	[Vector2(186.5, 110), 7.5], [Vector2(189.5, 92), -7.0], [Vector2(165, 43.5), 6.0], [Vector2(294.5, 49), 8.0], [Vector2(272, 29), -8.5],
	[Vector2(219.5, 126), 6.5], [Vector2(240, 37.5), 5.0], [Vector2(212, 152), -7.5], [Vector2(134, 42.5), 7.0], [Vector2(307, 27), 6.5],
]
## Broken walls of field stone that follow the ground.
const WALLS: Array[Array] = [
	[Vector2(118, 54.5), Vector2(134, 56), Vector2(150, 55), Vector2(168, 52.5)],
	[Vector2(252, 50), Vector2(266, 44.5), Vector2(282, 43)],
	[Vector2(258, 34.6), Vector2(264, 32.6), Vector2(276, 31)],
	[Vector2(186, 126), Vector2(188.5, 138), Vector2(188, 152)],
]
## What is left of the dwarves' road: gateposts to each side of it, as [x and z of the road, its heading in degrees].
const GATES: Array[Array] = [[Vector2(271.5, 37.5), 94.0], [Vector2(152, 60.9), 102.0]]


## Lines and spots that trees keep off, as [from, to, how far].
static func kept_open() -> Array[Array]:
	var out: Array[Array] = []
	for rocks in ROCKS:
		out.append([rocks[0], rocks[0], rocks[1] + 1.0])
	for snag in SNAGS:
		out.append([snag[0], snag[0], 3.0])
	for wall in WALLS:
		for i in wall.size() - 1:
			out.append([wall[i], wall[i + 1], 1.5])
	for gate in GATES:
		out.append([gate[0], gate[0], 8.0])
	return out


static func build(parent: Node3D, height: Callable) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 91
	for rocks in ROCKS:
		for i in rocks[2]:
			var size := luck.randf_range(0.95, 1.45) if i == 0 else luck.randf_range(0.35, 0.8)
			var out: Vector2 = Vector2.from_angle(luck.randf() * TAU) * (0.0 if i == 0 else luck.randf_range(0.55, 1.0) * rocks[1])
			var spot: Vector2 = rocks[0] + out
			var boulder := Rocks.boulder([2, 0, 3, 1][(i + int(spot.x)) % 4], size)
			boulder.set_meta("tag", "scenery")
			# Sunk in, as things are that have lain there since the ice.
			var at := Vector3(spot.x, 0, spot.y)
			boulder.position = Vector3(spot.x, Footing.low(at, size * 1.3, height) + size * 0.14, spot.y)
			boulder.rotation = Vector3(luck.randf_range(-0.18, 0.18), luck.randf() * TAU, luck.randf_range(-0.18, 0.18))
			(boulder.get_child(0) as MeshInstance3D).visibility_range_end = 320.0
			parent.add_child(boulder)
	for snag in SNAGS:
		_stand(parent, "snag", Vector3(snag[0].x, height.call(snag[0].x, snag[0].y), snag[0].y), func(kit: Shapes, made: Dictionary) -> void:
			_snag(kit, made, snag, height))
	for wall in WALLS:
		var middle: Vector2 = wall[0]
		var origin := Vector3(middle.x, height.call(middle.x, middle.y), middle.y)
		_stand(parent, "wall", origin, func(kit: Shapes, made: Dictionary) -> void:
			for i in wall.size() - 1:
				_wall(kit, made, wall[i], wall[i + 1], origin, height))
	for gate in GATES:
		var origin := Vector3(gate[0].x, height.call(gate[0].x, gate[0].y), gate[0].y)
		_stand(parent, "gate", origin, func(kit: Shapes, made: Dictionary) -> void:
			_gate(kit, made, origin, gate[1], height))


static func _stand(parent: Node3D, title: String, origin: Vector3, draw: Callable) -> void:
	var kit := Shapes.new(int(absf(origin.x * 3.0 + origin.z)))
	var made := {"solid": []}
	draw.call(kit, made)
	Crossing._finish(kit, null, made)
	Crossing._raise(parent, title, made, Transform3D(Basis.IDENTITY, origin))


## A tree that died on its feet, or the same one after the wind had it.
static func _snag(kit: Shapes, made: Dictionary, snag: Array, height: Callable) -> void:
	var luck := kit._luck
	var tall: float = absf(snag[1])
	var down: bool = snag[1] < 0.0
	var heading := Vector3.RIGHT.rotated(Y, luck.randf() * TAU)
	var way := (heading * luck.randf_range(0.05, 0.16) + Y).normalized()
	var from := Y * -0.4
	if down:
		var end: float = height.call(snag[0].x + heading.x * tall, snag[0].y + heading.z * tall) - height.call(snag[0].x, snag[0].y)
		from = heading * 0.9 + Y * 0.3
		way = (heading * tall + Y * (end + 0.1)).normalized()
		# The stump it broke from.
		kit.turned(Y * -0.4, Y, [Vector2(0, 0.55), Vector2(0.4, 0.42), Vector2(1.0, 0.36), Vector2(1.15, 0.2), Vector2(0.9, 0.0)], "oak_bark", 10, 0.06)
		Ruins._block(made, Y * 0.3, Vector3(0.7, 0.8, 0.7))
	var thick := tall * 0.052
	var at := from
	var bend := way
	for i in 5:  # The trunk, a little off true at every joint.
		var next := at + bend * tall / 5.0
		var low := thick * (1.0 - i * 0.17)
		var long := at.distance_to(next)
		kit.turned(at, next - at, [Vector2(0, low * (1.35 if i == 0 and not down else 1.0)), Vector2(long * 0.3, low * 0.98), Vector2(long + 0.03, low * 0.82), Vector2(long + (0.35 if i == 4 else 0.03), 0.0)], "oak_bark", 9, 0.035)
		Ruins._block_beam(made, at, next, low * 1.7)
		if i > 0:
			for k in 2:
				var side := bend.cross(Y if down else X).normalized().rotated(bend, luck.randf() * TAU)
				if down and side.y < -0.2:
					side.y = -side.y
				var root := at.lerp(next, luck.randf_range(0.2, 0.9))
				var reach := tall * luck.randf_range(0.1, 0.26) * (1.15 - i * 0.12)
				var elbow := root + (side + bend * 0.35).normalized() * reach * 0.55
				var tip := elbow + (side * 0.6 + bend * 0.5 + Y * luck.randf_range(-0.1, 0.5)).normalized() * reach * 0.6
				kit.turned(root, elbow - root, [Vector2(0, low * 0.4), Vector2(root.distance_to(elbow), low * 0.25)], "oak_bark", 6, 0.01)
				kit.turned(elbow, tip - elbow, [Vector2(0, low * 0.25), Vector2(elbow.distance_to(tip), 0.01)], "oak_bark", 5, 0.008)
				if luck.randf() < 0.6:
					var twig := elbow + (side.cross(bend) * 0.6 + side * 0.5 + Y * 0.3).normalized() * reach * 0.4
					kit.turned(elbow, twig - elbow, [Vector2(0, low * 0.17), Vector2(elbow.distance_to(twig), 0.006)], "oak_bark", 5, 0.005)
		at = next
		bend = (bend + Vector3(luck.randf_range(-0.12, 0.12), luck.randf_range(-0.03, 0.03), luck.randf_range(-0.12, 0.12)) * (0.4 if down else 1.0)).normalized()


## Field stones without mortar. It has come down in places, and lies where it fell.
static func _wall(kit: Shapes, made: Dictionary, from: Vector2, to: Vector2, origin: Vector3, height: Callable) -> void:
	var luck := kit._luck
	var long := from.distance_to(to)
	var along := (to - from) / long
	var side := Vector2(-along.y, along.x)
	var s := 0.0
	while s < long:
		var spot := from + along * s + side * sin(s * 0.37 + from.x) * 0.35
		var whole := 0.5 + 0.5 * sin(s * 0.55 + from.y) + luck.randf_range(-0.15, 0.15)
		var courses := 3 if whole > 0.6 else (2 if whole > 0.35 else (1 if whole > 0.12 else 0))
		var ground: float = height.call(spot.x, spot.y)
		for course in courses:
			var half := Vector3(luck.randf_range(0.24, 0.36), luck.randf_range(0.13, 0.17), luck.randf_range(0.2, 0.28))
			kit.stone(Vector3(spot.x, ground + 0.08 + course * 0.27, spot.y) - origin + Vector3(along.x, 0, along.y) * luck.randf_range(-0.08, 0.08), half, "quarry_rock", 0.6, 0.13, Basis(Y, -along.angle() + luck.randf_range(-0.18, 0.18)) * Basis(X, luck.randf_range(-0.08, 0.08)), 2)
		if courses < 2 and luck.randf() < 0.75:
			var off := spot + side * luck.randf_range(0.5, 1.4) * (1.0 if luck.randf() < 0.7 else -1.0)
			kit.stone(Vector3(off.x, height.call(off.x, off.y) + 0.06, off.y) - origin, Vector3(0.28, 0.15, 0.24), "quarry_rock", 0.5, 0.15, Basis(Y, luck.randf() * TAU), 2)
		s += 0.56
	var pieces := ceili(long / 3.0)
	for i in pieces:
		var a := from.lerp(to, float(i) / pieces)
		var b := from.lerp(to, float(i + 1) / pieces)
		var low := Vector3(a.x, height.call(a.x, a.y), a.y) - origin
		var high := Vector3(b.x, height.call(b.x, b.y), b.y) - origin
		if 0.5 + 0.5 * sin(a.distance_to(from) * 0.55 + from.y + 0.8) > 0.35:
			Ruins._block_beam(made, low + Y * 0.25, high + Y * 0.25, 0.6)


## Two dwarf gateposts. One still stands. The other lies in its drums across the verge, under a goblin's washing hook.
static func _gate(kit: Shapes, made: Dictionary, origin: Vector3, heading: float, height: Callable) -> void:
	var across := Vector3.BACK.rotated(Y, deg_to_rad(heading)).cross(Y).normalized()
	var along := across.cross(Y)
	var ground := func(at: Vector3) -> Vector3: return Vector3(at.x, height.call(origin.x + at.x, origin.z + at.z) - origin.y, at.z)
	var one: Vector3 = ground.call(across * 4.9)
	Ruins._pillar(kit, made, one - Y * 0.3, 6.4, 0.035, true)
	var two: Vector3 = ground.call(across * -4.9)
	Ruins._pillar(kit, made, two - Y * 0.3, 2.3, -0.05, false)
	for i in 4:
		var at: Vector3 = ground.call(across * (-5.6 - i * 1.15) + along * (0.9 + i * 0.5))
		var turn := Basis(Y, 0.3 * i + 0.2) * Basis(Z, 0.5 * i + 0.3) * Basis(X, 0.25 * i)
		Ruins._ashlar(kit, at + Y * 0.22, Vector3(0.56, 0.49, 0.56), turn)
		Ruins._block(made, at + Y * 0.22, Vector3(1.1, 0.96, 1.1), turn)
	# Flags of the old road, where no wheel has gone.
	for i in 16:
		var side := 1.0 if i % 2 else -1.0
		var at: Vector3 = ground.call(along * (i * 0.95 - 7.5) + across * side * (3.25 + kit._luck.randf_range(-0.2, 0.35)))
		Ruins._ashlar(kit, at - Y * 0.1, Vector3(0.62, 0.15, 0.45), Basis(Y, atan2(along.x, along.z) + kit._luck.randf_range(-0.12, 0.12)) * Basis(X, kit._luck.randf_range(-0.05, 0.05)) * Basis(Z, kit._luck.randf_range(-0.07, 0.07)))
