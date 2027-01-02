class_name RuinSites
## The smaller ruins of the valley, one small story each, built from the same pieces as those in ruins.gd.

const Y := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT


static func make(kind: String, kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	match kind:
		"lookout": _lookout(kit, made)
		"last_oak": _last_oak(kit, made)
		"piers": _piers(kit, made)
		"cave_in": _cave_in(kit, made)
		"scrapyard": _scrapyard(kit, fine, made)
		"crate": _crate(kit)
		"kilns": _kilns(kit, made)
		"bathhouse": _bathhouse(kit, fine, made)
		"vault": _vault(kit, fine, made)
		"aqueduct": _aqueduct(kit, made)
		"relay": _relay(kit, fine, made)


# --- Goblin ---------------------------------------------------------------------------------------

## A hut on stilts with every window on the side that faces the valley, and none toward the road.
static func _lookout(kit: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	var up := 5.2
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var from := Vector3(x * 2.7, -0.7, z * 2.5)
			var to := Vector3(x * 1.9 + 0.25, up + 3.0 + (0.5 if z < 0.0 else 0.0), z * 1.8)
			Works._beam(kit, from, to, 0.36)
			Ruins._block_beam(made, from, to, 0.36)
			Ruins._lashing(kit, from.lerp(to, 0.63), (to - from).normalized(), 0.26)
		Works._beam(kit, Vector3(x * 2.6, 0.8, 2.4), Vector3(x * 2.1, up - 0.3, -1.9), 0.18)
		Works._beam(kit, Vector3(x * -2.5, 0.9, x * 2.35), Vector3(x * 2.1, up - 0.4, x * 1.95), 0.18)
	Works._planks(kit, Vector3(-2.6, up, 0.35), Vector3(5.3, 0.06, 0), Vector3(0, 0, 5.4), 15, "oak_planks")
	Ruins._block(made, Vector3(0.05, up, 0.35), Vector3(5.3, 0.2, 5.4))
	# Three blind walls.
	for side: Array in [[Vector3(-1.9, up + 0.1, 0), Vector3(0, 0, 3.7)], [Vector3(2.25, up + 0.1, 0), Vector3(0, 0, 3.7)], [Vector3(0.2, up + 0.1, -1.85), Vector3(4.1, 0, 0)]]:
		Works._planks(kit, side[0], Vector3(0, 2.7, 0), side[1], 8, "oak_board")
		Ruins._block(made, side[0] + Y * 1.35, Vector3(maxf(side[1].x, 0.12), 2.7, maxf(side[1].z, 0.12)))
	# The fourth is nearly all window, no two alike.
	Works._planks(kit, Vector3(0.2, up + 0.1, 1.85), Vector3(0, 0.8, 0), Vector3(4.1, 0, 0), 3, "oak_board")
	Ruins._block(made, Vector3(0.2, up + 0.5, 1.85), Vector3(4.1, 0.8, 0.12))
	for i in 6:
		var x := -1.75 + i * 0.78
		Works._beam(kit, Vector3(x, up + 0.8, 1.88), Vector3(x + luck.randf_range(-0.12, 0.12), up + 2.8, 1.88), 0.13)
		if i < 5:
			Works._beam(kit, Vector3(x, up + 1.7 + luck.randf_range(-0.4, 0.5), 1.92), Vector3(x + 0.78, up + 1.7 + luck.randf_range(-0.4, 0.5), 1.92), 0.09)
	# A spyglass that came out of some dwarf machine, still pointed at the works below.
	kit.pipe(Vector3(0.1, up + 1.55, 1.1), Vector3(0.3, up + 1.35, 2.5), 0.085, "brass", 14)
	kit.pipe(Vector3(0.3, up + 1.35, 2.5), Vector3(0.38, up + 1.27, 3.05), 0.11, "brass", 14)
	Works._beam(kit, Vector3(0.15, up, 1.3), Vector3(0.18, up + 1.45, 1.5), 0.10)
	# Half a roof.
	for x: float in [-2.2, -0.9, 0.5, 1.8, 2.6]:
		Works._beam(kit, Vector3(x, up + 2.75, 2.6), Vector3(x, up + 3.7, -2.5), 0.14)
	for i in 9:
		if i in [5, 6, 8]:
			continue
		Works._planks(kit, Vector3(-2.5 + i * 0.6, up + 3.4, 0.0), Vector3(0.58, luck.randf_range(-0.05, 0.05), 0), Vector3(0, -0.95, 5.3), 2, "oak_planks")
	Works._planks(kit, Vector3(2.8, 0.1, 3.4), Vector3(1.9, 0.3, 0), Vector3(0.2, 0.5, 3.0), 6, "oak_planks")
	# The ladder, and a flag nobody answered.
	for x: float in [-0.3, 0.3]:
		Works._beam(kit, Vector3(x, -0.2, 4.6), Vector3(x, up + 0.7, 3.05), 0.10)
	for i in 12:
		if i != 4 and i != 7:
			var at := Vector3(0, -0.1, 4.57).lerp(Vector3(0, up + 0.3, 3.15), i / 12.0)
			Works._beam(kit, at - X * 0.38, at + X * 0.38, 0.06)
	Works._beam(kit, Vector3(-2.3, up + 2.6, -1.9), Vector3(-2.75, up + 7.0, -2.0), 0.12)
	Ruins._rag(kit, Vector3(-2.72, up + 6.8, -2.0), Vector3(-0.05, -1.1, 0), Vector3(-1.7, -0.25, 0.3), "red_cloth")


## Somebody felled everything for a furlong and then could not bring themselves to do the last one.
static func _last_oak(kit: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	made.extra.append([BiomeTrees.near(BiomeTrees.OAK), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.7), Vector3(0, -0.15, 0))])
	Ruins._block(made, Vector3(0, 2.5, 0), Vector3(1.9, 5.0, 1.9))
	for i in 15:
		# The axes stand in a ring, all put down the same evening.
		var out := X.rotated(Y, TAU * i / 15.0 + luck.randf_range(-0.1, 0.1))
		var head := out * luck.randf_range(4.3, 5.0) + Y * 0.05
		var lean := (Y + out * luck.randf_range(-0.1, 0.55) + out.cross(Y) * luck.randf_range(-0.35, 0.35)).normalized()
		if i % 6 == 4:
			lean = (out.cross(Y) + Y * 0.06).normalized()
		kit.bar(head, head + lean * 0.92, 0.055, 0.04, out, "oak_board", 0.008, "oak_end")
		var side := lean.cross(out).normalized()
		kit.bar(head + lean * 0.1 - side * 0.05, head + lean * 0.06 + side * 0.20, 0.17, 0.035, out, "iron_bar", 0.0)
	for i in 19:
		var out := X.rotated(Y, TAU * i / 19.0 + luck.randf_range(-0.12, 0.12)) * luck.randf_range(6.2, 10.4)
		var wide := luck.randf_range(0.28, 0.62)
		var high := luck.randf_range(0.3, 0.75)
		kit.turned(out - Y * 0.3, Y + X * luck.randf_range(-0.06, 0.06), [Vector2(0, wide * 1.5), Vector2(0.35, wide * 1.12), Vector2(0.3 + high, wide)], "oak_bark", 12, 0.03)
		kit.turned(out + Y * (high - 0.005), Y, [Vector2(0, wide), Vector2(0.02, 0)], "oak_end", 12, 0.02)
		Ruins._block(made, out + Y * high / 2.0, Vector3(wide * 1.7, high, wide * 1.7))
	for i in 3:
		var at := Vector3(-3.5 + i * 3.6, 0.3, 7.0 + (i % 2) * 1.2)
		kit.turned(at, Vector3(1, 0.02, 0.25 * i - 0.2), [Vector2(0, 0), Vector2(0, 0.34), Vector2(3.1, 0.3), Vector2(3.1, 0)], "oak_bark", 12, 0.02)


## Piers built upon piers as each one sank. The top one is going too.
static func _piers(kit: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	var decks := [[-0.95, 15.0, 0.9, 0.05, -0.05], [-0.1, 12.5, -0.5, -0.035, 0.035], [0.75, 11.0, 0.3, 0.05, -0.02]]
	for n in decks.size():
		var deck: Array = decks[n]
		var turn := Basis(Z, deck[3]) * Basis(X, -deck[4]) * Basis(Y, 0.05 * (n - 1))
		var middle := Vector3(deck[2], deck[0], deck[1] / 2.0 - 1.0)
		for i in int(deck[1] / 0.36):
			if luck.randf() < 0.30 - n * 0.10:
				continue
			var z: float = -deck[1] / 2.0 + 0.2 + i * 0.36
			var poke := luck.randf_range(-0.16, 0.16)
			kit.bar(middle + turn * Vector3(-1.35 + poke, luck.randf_range(-0.02, 0.02), z), middle + turn * Vector3(1.35 + poke, 0, z), 0.31, 0.06, Y, "oak_planks" if n < 2 else "oak_board", 0.0, "oak_end")
		for x: float in [-1.0, 1.0]:
			Works._beam(kit, middle + turn * Vector3(x, -0.15, -deck[1] / 2.0), middle + turn * Vector3(x, -0.15, deck[1] / 2.0), 0.24)
			for i in 5:
				var z: float = -deck[1] / 2.0 + 0.6 + i * (deck[1] - 1.2) / 4.0
				var top := middle + turn * Vector3(x * 1.2, 0.5 + luck.randf_range(0.0, 0.7), z)
				Works._beam(kit, Vector3(top.x + luck.randf_range(-0.3, 0.3), -3.4, top.z + luck.randf_range(-0.3, 0.3)), top, 0.25)
				Ruins._lashing(kit, middle + turn * Vector3(x * 1.2, -0.05, z), Y, 0.17)
		Ruins._block(made, middle, Vector3(2.7, 0.16, deck[1]), turn)
	# The hoist at the end, and the copper bucket it was still lifting.
	Works._beam(kit, Vector3(0.3, 0.6, 8.3), Vector3(0.1, 4.6, 8.8), 0.28)
	Ruins._block_beam(made, Vector3(0.3, 0.6, 8.3), Vector3(0.1, 4.6, 8.8), 0.28)
	Works._beam(kit, Vector3(0.1, 4.3, 8.0), Vector3(0.3, 4.9, 11.6), 0.22)
	Works._beam(kit, Vector3(0.2, 2.9, 8.5), Vector3(0.3, 4.6, 10.2), 0.16)
	kit.pipe(Vector3(0.3, 4.8, 11.3), Vector3(0.2, 1.5, 11.5), 0.025, "rope", 6)
	kit.turned(Vector3(0.2, 0.75, 11.5), Vector3(0.25, 1, 0), [Vector2(0, 0), Vector2(0, 0.28), Vector2(0.6, 0.4), Vector2(0.6, 0.36), Vector2(0.1, 0.25)], "copper_plate", 14)
	# A boat, which would have been the sensible idea.
	var boat := Vector3(-4.2, -0.72, 4.5)
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var z := -1.9 + i * 0.65
			for row in 3:
				var wide := (0.75 + row * 0.16) * (1.0 - pow(absf(z) / 2.3, 3.0))
				var next := (0.75 + row * 0.16) * (1.0 - pow(absf(z + 0.65) / 2.3, 3.0))
				kit.bar(boat + Vector3(side * wide, row * 0.2, z), boat + Vector3(side * next, row * 0.2, z + 0.65), 0.05, 0.21, X, "oak_planks", 0.0, "oak_end")
		Works._beam(kit, boat + Vector3(-0.8, 0.35, side * 0.8), boat + Vector3(0.8, 0.35, side * 0.8), 0.12)
	Ruins._block(made, boat + Y * 0.2, Vector3(1.7, 0.6, 4.0))


## A tunnel that fell in with the cart still on the rails, one load from done.
static func _cave_in(kit: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	for i in 62:
		# The hill that came down, highest at the back.
		var x := luck.randf_range(-6.2, 6.2)
		var z := luck.randf_range(-6.5, 0.6)
		var rise := maxf(0.0, 1.0 - pow(absf(x) / 6.4, 2.0)) * clampf((1.2 - z) / 3.0, 0.15, 1.0) * clampf((z + 7.5) / 2.5, 0.3, 1.0) * 4.6
		if absf(x) < 1.5 and z > -1.0:
			continue
		var size := luck.randf_range(0.55, 1.5)
		kit.stone(Vector3(x, rise * luck.randf_range(0.45, 0.95), z), Vector3(size, size * 0.75, size * 0.9), "loose_rock", 0.5, 0.2, Basis.from_euler(Vector3(luck.randf() * 6, luck.randf() * 6, 0)), 3)
	for step: Array in [[Vector3(-3.8, 1.0, -3.0), Vector3(4.4, 2.4, 6.4)], [Vector3(3.8, 1.0, -3.0), Vector3(4.4, 2.4, 6.4)], [Vector3(0, 2.0, -3.9), Vector3(6.0, 4.4, 4.4)]]:
		Ruins._block(made, step[0], step[1])
	# Four frames. The first still stands, the others fold up the farther in you look.
	for i in 4:
		var z := 1.4 - i * 1.15
		var drop: float = [0.0, 0.25, 1.0, 1.7][i]
		for x: float in [-1.0, 1.0]:
			Works._beam(kit, Vector3(x * 1.7, -0.4, z), Vector3(x * 1.45 + drop * 0.3, 2.9 - drop * (0.4 if x < 0 else 1.0), z), 0.32)
		Works._beam(kit, Vector3(-2.0, 2.95 - drop * 0.4, z), Vector3(2.0, 2.98 - drop, z), 0.36)
		Ruins._block(made, Vector3(-1.6, 1.3, z), Vector3(0.35, 2.7, 0.35))
		Ruins._block(made, Vector3(1.6, 1.3, z), Vector3(0.35, 2.7, 0.35))
	Works._planks(kit, Vector3(0, 3.2, 1.9), Vector3(0, -0.5, -2.4), Vector3(3.9, -0.1, 0), 6, "oak_planks")
	for x: float in [-0.45, 0.45]:
		kit.bar(Vector3(x, 0.14, -1.0), Vector3(x, 0.12, 6.0), 0.07, 0.10, Y, "iron_bar", 0.0)
		kit.bar(Vector3(x, 0.12, 6.0), Vector3(x + 0.35, 0.4, 7.3), 0.07, 0.10, Y, "iron_bar", 0.0)
	for i in 12:
		Works._beam(kit, Vector3(-0.8, 0.05, -0.8 + i * 0.58), Vector3(0.8, 0.05, -0.8 + i * 0.58 + luck.randf_range(-0.08, 0.08)), 0.15)
	# The cart, full.
	var cart := Vector3(0, 0.55, 0.2)
	for x: float in [-1.0, 1.0]:
		Works._planks(kit, cart + Vector3(x * 0.58, 0, 0), Vector3(x * 0.14, 0.75, 0), Vector3(0, 0, 1.7), 3, "oak_board")
		Works._planks(kit, cart + Vector3(0, 0, x * 0.85), Vector3(0, 0.75, x * 0.08), Vector3(1.25, 0, 0), 3, "oak_board")
		for z: float in [-0.55, 0.55]:
			kit.turned(cart + Vector3(x * 0.45 - 0.04, -0.2, z), X, [Vector2(0, 0), Vector2(0, 0.24), Vector2(0.08, 0.24), Vector2(0.08, 0)], "iron_plate", 14)
	for i in 16:
		kit.stone(cart + Vector3(luck.randf_range(-0.45, 0.45), 0.72 + luck.randf_range(0, 0.22), luck.randf_range(-0.65, 0.65)), Vector3.ONE * luck.randf_range(0.13, 0.25), "charcoal", 0.5, 0.2, Basis.IDENTITY, 2)
	Ruins._block(made, cart + Y * 0.3, Vector3(1.3, 1.2, 1.9))
	# Helmets on the picks, one for each of the crew who did get out.
	for i in 3:
		var at := Vector3(2.6 + i * 0.7, 0, 3.4 + (i % 2) * 0.5)
		Works._beam(kit, at - Y * 0.2, at + Vector3(0.06 * i, 1.05, 0), 0.06)
		kit.turned(at + Vector3(0.06 * i, 0.98, 0), Y, [Vector2(0, 0.17), Vector2(0.02, 0.13), Vector2(0.12, 0.10), Vector2(0.17, 0.0)], "iron_plate", 12)


## A goblin's packing crate, burst along one side. What is left in it is for whoever finds it.
static func _crate(kit: Shapes) -> void:
	for x: float in [-0.44, -0.15, 0.14, 0.43]:
		kit.bar(Vector3(x, 0.05, -0.4), Vector3(x + 0.02, 0.05, 0.4), 0.27, 0.035, Vector3.UP, "oak_planks", 0.01, "oak_end")
	for row in 2:
		for z: float in [-0.42, 0.42]:
			if row == 0 or z < 0:
				kit.bar(Vector3(-0.62, 0.15 + row * 0.2, z), Vector3(0.6, 0.16 + row * 0.19, z), 0.035, 0.17, Vector3.UP, "oak_board", 0.01, "oak_end")
		kit.bar(Vector3(-0.6, 0.15 + row * 0.2, -0.42), Vector3(-0.6, 0.15 + row * 0.2, 0.42), 0.035, 0.17, Vector3.UP, "oak_board", 0.01, "oak_end")
	# The other end has dropped off, and a board has sprung loose.
	kit.bar(Vector3(0.78, 0.04, -0.5), Vector3(0.84, 0.06, 0.36), 0.18, 0.035, Vector3.UP, "oak_board", 0.01, "oak_end")
	kit.bar(Vector3(0.5, 0.05, 0.62), Vector3(-0.35, 0.03, 0.78), 0.17, 0.035, Vector3.UP, "oak_board", 0.01, "oak_end")
	for x: float in [-0.56, 0.54]:
		kit.bar(Vector3(x, 0.02, -0.38), Vector3(x, 0.46, -0.38), 0.06, 0.06, Vector3.BACK, "oak_beam", 0.01)


## Where every owner threw the last owner's machines.
static func _scrapyard(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	for heap: Array in [[Vector3(-4.5, 0, -2.5), 4.6, 4.2], [Vector3(4.8, 0, 1.5), 3.8, 3.2], [Vector3(1.0, 0, -7.0), 3.4, 2.6]]:
		var middle: Vector3 = heap[0]
		for i in int(heap[1] * 21):
			var far := sqrt(luck.randf())
			var out: Vector3 = X.rotated(Y, luck.randf() * TAU) * far * heap[1]
			var at: Vector3 = middle + out + Y * (1.0 - far * far) * heap[2] * luck.randf_range(0.55, 1.0)
			var way := Vector3(luck.randf_range(-1, 1), luck.randf_range(-0.5, 0.6), luck.randf_range(-1, 1)).normalized()
			match i % 7:
				0, 1: Works._beam(kit, at - way * luck.randf_range(0.5, 1.5), at + way * luck.randf_range(0.5, 1.3), luck.randf_range(0.12, 0.3))
				2: kit.bar(at - way * 0.7, at + way * 0.7, luck.randf_range(0.5, 0.9), 0.03, Y, "iron_plate", 0.012)
				3: kit.pipe(at - way * 0.9, at + way * 0.9, luck.randf_range(0.05, 0.14), ["iron_bar", "copper_plate"][i % 2], 9)
				4: Ruins._cog(fine, at, way, luck.randf_range(0.25, 0.7), 0.1, 18 + i % 20, 4, ["brass", "steel_plate"][i % 2])
				5: kit.stone(at, Vector3.ONE * luck.randf_range(0.3, 0.6), "iron_ore", 0.4, 0.25, Basis.IDENTITY, 2)
				6: kit.bar(at - way * 0.5, at + way * 0.5, 0.5, 0.06, Y, "oak_planks", 0.01, "oak_end")
		Ruins._block(made, middle + Y * heap[2] * 0.22, Vector3(heap[1] * 1.5, heap[2] * 0.45, heap[1] * 1.5))
		Ruins._block(made, middle + Y * heap[2] * 0.45, Vector3(heap[1] * 0.8, heap[2] * 0.9, heap[1] * 0.8))
	# The big things, sunk where they were dropped.
	Ruins._cog(kit, Vector3(-6.8, 1.0, 1.2), Vector3(0.5, 0.25, 1).normalized(), 2.5, 0.28, 64, 6, "brass")
	Ruins._block(made, Vector3(-6.8, 1.0, 1.2), Vector3(4.4, 4.0, 0.5), Basis.looking_at(Vector3(0.5, 0.25, 1).normalized()))
	Ruins._cog(kit, Vector3(2.6, 0.5, -5.2), Vector3(-0.7, 0.4, 0.5).normalized(), 1.9, 0.22, 48, 5, "steel_plate")
	var boiler := Vector3(4.2, 1.6, 2.6)
	kit.turned(boiler - Vector3(1.9, 0.5, 0), Vector3(1, 0.24, 0.3), [Vector2(-0.3, 0), Vector2(-0.16, 0.7), Vector2(0, 0.95), Vector2(1.2, 0.97), Vector2(1.2, 1.02), Vector2(1.32, 1.02), Vector2(1.32, 0.97), Vector2(2.8, 0.95), Vector2(2.95, 0.7)], "iron_plate", 22, 0.02)
	for i in 22:
		var angle := TAU * i / 22.0
		var along := Vector3(1, 0.24, 0.3).normalized()
		var side := along.cross(Y).normalized()
		kit.rivet(boiler - Vector3(1.9, 0.5, 0) + along * 1.26 + (side * cos(angle) + side.cross(along) * sin(angle)) * 1.01, side * cos(angle) + side.cross(along) * sin(angle), "iron_bar", 0.04)
	Ruins._block(made, boiler, Vector3(3.6, 1.9, 2.0))
	# Half a waterwheel, leaning on the heap.
	var hub := Vector3(-3.2, 2.1, -4.6)
	var axis := Vector3(0.25, 0.3, 1).normalized()
	var flat := axis.cross(Y).normalized()
	var high := flat.cross(axis)
	for i in 9:
		var out := flat * cos(i * 0.42 - 0.2) + high * sin(i * 0.42 - 0.2)
		var next := flat * cos(i * 0.42 + 0.22) + high * sin(i * 0.42 + 0.22)
		for z: float in [-0.45, 0.45]:
			Works._beam(kit, hub + axis * z + out * 0.3, hub + axis * z + out * 2.7, 0.13)
			if i < 8:
				Works._beam(kit, hub + axis * z + out * 2.55, hub + axis * z + next * 2.55, 0.16)
		if i % 3 != 1:
			kit.bar(hub - axis * 0.55 + out * 2.75, hub + axis * 0.55 + out * 2.75, 0.45, 0.05, out.cross(axis), "oak_planks", 0.01, "oak_end")
	# A price list nobody ever paid.
	Works._beam(kit, Vector3(0.3, -0.4, 4.8), Vector3(0.2, 2.0, 4.9), 0.14)
	kit.bar(Vector3(-0.6, 1.5, 4.98), Vector3(1.1, 1.42, 4.98), 0.05, 0.7, Y, "oak_board", 0.01, "oak_end")


## A charcoal works that took one good order too many.
static func _kilns(kit: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	for kiln: Array in [[Vector3(-6.0, -0.1, 1.5), 1.9, TAU], [Vector3(-1.9, -0.1, 4.0), 1.8, TAU], [Vector3(6.4, -0.1, 2.6), 1.9, TAU * 0.6]]:
		_dome(kit, kiln[0], kiln[1], kiln[2], 0.6)
		Ruins._block(made, kiln[0] + Y * kiln[1] * 0.6, Vector3(kiln[1] * 1.6, kiln[1] * 1.3, kiln[1] * 1.6))
	# The big one. It was twice as wide as anyone advised, and went off like a cork.
	_dome(kit, Vector3(1.0, -0.15, -4.0), 4.3, TAU * 0.70, 2.2)
	for i in 5:
		var out := X.rotated(Y, 1.0 + i * 1.02) * 4.0
		if i != 1:
			Ruins._block(made, Vector3(1, 1.2, -4) + out, Vector3(2.4, 2.8, 2.4))
	for i in 44:
		var out := X.rotated(Y, luck.randf_range(-1.4, 0.9)) * luck.randf_range(3.8, 9.5)
		var size := luck.randf_range(0.15, 0.55)
		kit.stone(Vector3(1, size * 0.3, -4) + out, Vector3(size * 1.4, size * 0.6, size), "furnace_brick", 0.8, 0.12, Basis.from_euler(Vector3(luck.randf(), luck.randf() * 6, luck.randf())), 2)
	for i in 30:
		var at := Vector3(1, 0.15, -4) + X.rotated(Y, luck.randf() * TAU) * luck.randf_range(0.0, 3.3)
		kit.stone(at, Vector3.ONE * luck.randf_range(0.2, 0.5), "charcoal", 0.5, 0.2, Basis.IDENTITY, 2)
	# Wood cut and stacked for the next firing.
	for stack: Array in [[Vector3(-7.5, 0, -4.0), 5], [Vector3(-3.6, 0, 8.0), 4]]:
		for row: int in stack[1]:
			for i in stack[1] - row + 2:
				var at: Vector3 = stack[0] + Vector3(0, 0.16 + row * 0.27, (i + row * 0.5) * 0.32)
				kit.turned(at - X * 1.1, X + Y * luck.randf_range(-0.02, 0.02), [Vector2(0, 0), Vector2(0, 0.15), Vector2(2.2, 0.14), Vector2(2.2, 0)], "oak_bark" if row < 3 else "charcoal", 8, 0.01)
		Ruins._block(made, stack[0] + Vector3(0, 0.6, 1.0), Vector3(2.3, 1.2, 2.2))
	# A cart with the order chalked on it.
	Works._planks(kit, Vector3(4.6, 0.75, 7.2), Vector3(0, 0.1, 2.6), Vector3(1.6, 0.1, 0), 8, "oak_planks")
	for x: float in [-0.95, 0.95]:
		Ruins._cog(kit, Vector3(4.6 + x, 0.55, 8.4), X, 0.62, 0.1, 0 if x > 0 else 1, 6, "oak_beam")
	Ruins._block(made, Vector3(4.6, 0.6, 8.5), Vector3(1.8, 0.8, 2.6))


## A beehive kiln of brick with a low stoke hole, or what is left of one.
static func _dome(kit: Shapes, at: Vector3, wide: float, arc: float, ragged: float) -> void:
	var rows := int(wide * 4.2)
	if arc >= TAU:
		kit.stone(at + Y * (wide * 1.02 + 0.02), Vector3(0.5, 0.12, 0.5), "furnace_brick", 0.3, 0.05, Basis.IDENTITY, 2)
	for row in rows:
		var rise := float(row) / rows
		var around := wide * cos(rise * PI * 0.47)
		var bricks := int(TAU * around / 0.62)
		for i in bricks:
			var angle := TAU * (i + 0.5 * (row % 2)) / bricks
			if angle > arc - kit._luck.randf() * 0.25 * ragged and arc < TAU:
				continue
			if arc < TAU and rise > 0.55 + 0.4 * sin(angle * 2.3) * minf(ragged, 1.0):
				continue
			if row < 4 and absf(angle - 1.55) < 0.55 / around:
				continue
			var turn := Basis(Y, -angle)
			kit.bar(at + turn * Vector3(around, rise * wide * 1.02 + 0.1, -0.30), at + turn * Vector3(around, rise * wide * 1.02 + 0.1, 0.30), 0.235, 0.34, turn.x, "furnace_brick", 0.0)


# --- Dwarf ----------------------------------------------------------------------------------------

## Where the dwarves took their ease once they had made enough. It stands round a hot pool.
static func _bathhouse(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	for i in 8:
		var turn := Basis(Y, TAU * (i + 0.5) / 8.0)
		# Two rings of seats, cut to the eight sides. One side has slid into the water.
		for step in 2:
			var away := 5.9 + step * 1.25
			var half := away * tan(PI / 8.0)
			var sunk := Basis(X, 0.0)
			var down := 0.0
			if i == 2:
				sunk = Basis(Z, 0.14)
				down = -0.25
			for part in 2:
				Ruins._ashlar(kit, turn * Vector3(away, 0.1 + step * 0.32 + down, (part - 0.5) * half), Vector3(half * 0.49, 0.34, 0.62), turn * Basis(Y, PI / 2.0) * sunk)
			Ruins._block(made, turn * Vector3(away, 0.1 + step * 0.32 + down, 0), Vector3(1.24, 0.68, half * 1.96), turn)
		var corner := turn * Basis(Y, PI / 8.0) * Vector3(8.9, 0.0, 0)
		var tall: float = [6.0, 6.0, 1.8, 6.0, 6.0, 6.0, 3.1, 0.9][i]
		Ruins._pillar(kit, made, corner, tall, [0.0, 0.01, 0.04, 0.0, -0.01, 0.0, 0.05, 0.0][i], tall > 5.0)
	# Lintels over the pillars that still have a neighbour.
	for i: int in [1, 4, 5]:
		var turn := Basis(Y, TAU * (i + 0.5) / 8.0)
		Ruins._ashlar(kit, turn * Vector3(8.25, 6.45, 0), Vector3(3.9, 0.42, 0.6), turn * Basis(Y, PI / 2.0) * Basis(Z, 0.008))
		Ruins._ashlar(kit, turn * Vector3(8.25, 7.12, 0.1), Vector3(3.3, 0.25, 0.72), turn * Basis(Y, PI / 2.0))
	Ruins._ashlar(kit, Vector3(4.2, 0.35, -9.6), Vector3(2.4, 0.42, 0.6), Basis(Y, 0.5) * Basis(Z, 0.1))
	Ruins._block(made, Vector3(4.2, 0.35, -9.6), Vector3(4.8, 0.9, 1.2), Basis(Y, 0.5))
	# The works that mixed the water: a manifold, far too many taps, and a wheel that fits none of them.
	var stand := Basis(Y, 0.4) * Vector3(0, 0.7, -8.4)
	Ruins._ashlar(kit, stand, Vector3(1.9, 0.5, 0.6), Basis(Y, 0.4))
	Ruins._block(made, stand + Y * 0.5, Vector3(3.8, 2.0, 1.2), Basis(Y, 0.4))
	var turned := Basis(Y, 0.4)
	for row in 2:
		fine.pipe(stand + turned * Vector3(-1.8, 1.0 + row * 0.6, 0), stand + turned * Vector3(1.8, 1.0 + row * 0.6, 0), 0.14, "brass", 14)
	for i in 9:
		var x := -1.6 + i * 0.4
		var bend := luck.randf_range(-0.1, 0.1)
		fine.pipe(stand + turned * Vector3(x, 1.0, 0), stand + turned * Vector3(x, 1.6, 0), 0.05, "copper_plate", 9)
		if i != 3 and i != 6:
			fine.pipe(stand + turned * Vector3(x, 1.3, 0), stand + turned * Vector3(x + bend, 1.25, 0.62), 0.045, "brass", 9)
			Ruins._cog(fine, stand + turned * Vector3(x + bend, 1.25, 0.66), turned.z, 0.13, 0.04, 8, 4, "steel_plate")
		fine.pipe(stand + turned * Vector3(x, 1.6, 0), stand + turned * Vector3(x, 1.9 + luck.randf() * 0.9, 0), 0.05, "copper_plate", 9)
	for i in 3:
		var angle := 2.2 + i * 0.9
		kit.pipe(stand + turned * Vector3(-1.2 + i * 1.2, 0.9, 0.5), Vector3(cos(angle) * 4.9, 0.55, -sin(angle) * 4.9), 0.11, "copper_plate", 11)
	Ruins._cog(kit, Vector3(-7.6, 0.95, -3.8), Vector3(0.6, 0.5, 0.6).normalized(), 0.95, 0.1, 40, 6, "brass")
	Ruins._warning(fine, made, Vector3(1.5, 0.0, 10.4))


## A vault carried as far from the mine as it would go. Its door stands open and there is nothing in it.
static func _vault(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		Ruins._wall(kit, made, Vector3(side * 4.6, -0.5, -4.2), Vector3(side * 4.6, -0.5, 3.6), [6.2, 6.2, 6.0] if side < 0 else [6.2, 5.0, 5.9], 1.6)
		Ruins._wall(kit, made, Vector3(side * 5.4, -0.5, 3.6), Vector3(side * 1.9, -0.5, 3.6), [6.2, 6.3, 6.3], 1.8)
	Ruins._wall(kit, made, Vector3(-4.6, -0.5, -4.2), Vector3(4.6, -0.5, -4.2), [6.2, 6.2, 6.2], 1.6)
	# Roof slabs. One has come in.
	for i in 5:
		if i == 3:
			Ruins._ashlar(kit, Vector3(2.0, 2.0, -1.2), Vector3(0.95, 0.4, 4.4), Basis(Z, 0.9) * Basis(X, 0.08))
			Ruins._block(made, Vector3(2.0, 2.0, -1.2), Vector3(1.9, 0.8, 8.8), Basis(Z, 0.9))
			continue
		Ruins._ashlar(kit, Vector3(-4.2 + i * 2.1, 6.05, -0.3), Vector3(1.03, 0.42, 5.1))
	Ruins._block(made, Vector3(0, 6.05, -0.3), Vector3(10.4, 0.84, 10.2))
	Ruins._ashlar(kit, Vector3(0, 0.0, -0.4), Vector3(3.9, 0.25, 3.4))
	Ruins._block(made, Vector3(0, 0, 0), Vector3(7.8, 0.5, 8.6))
	# The round doorway, in a frame of wedge stones with a brass lip.
	var mouth := Vector3(0, 2.35, 3.6)
	for i in 18:
		var angle := TAU * (i + 0.5) / 18.0
		var turn := Basis(Z, angle)
		Ruins._ashlar(kit, mouth + turn * Vector3(2.35, 0, 0.1), Vector3(0.45, 0.38, 1.05), turn)
	for corner: Array in [[-1.0, 1.0], [1.0, 1.0]]:
		Ruins._ashlar(kit, mouth + Vector3(corner[0] * 1.5, 2.8, -0.1), Vector3(1.0, 0.6, 0.8))
	Ruins._ashlar(kit, mouth + Vector3(0, 3.05, -0.1), Vector3(1.2, 0.42, 0.8))
	kit.hoop(mouth + Z * 1.05, Z, 1.98, 0.25, 0.12, "brass", 40)
	# The door itself, swung wide on a hinge as thick as a goblin.
	var swing := Basis(Y, 1.95)
	var door := mouth + Vector3(2.5, 0, 1.3) + swing * Vector3(-1.9, 0, 0)
	kit.turned(door - swing.z * 0.3, swing.z, [Vector2(0, 0), Vector2(0, 1.75), Vector2(0.2, 1.75), Vector2(0.2, 1.88), Vector2(0.6, 1.88), Vector2(0.6, 1.5), Vector2(0.52, 1.45), Vector2(0.52, 0)], "steel_plate", 40)
	Ruins._block(made, door, Vector3(3.6, 3.6, 0.6), swing)
	kit.pipe(mouth + Vector3(2.6, -1.3, 1.25), mouth + Vector3(2.6, 1.3, 1.25), 0.2, "brass", 14)
	# Every bolt had its own gear, and every gear its own key.
	for side: float in [0.36, -0.34]:
		Ruins._cog(fine, door + swing.z * side, swing.z, 0.75, 0.1, 48, 5, "brass")
		for i in 8:
			var out := swing * (Basis(Z, TAU * i / 8.0) * X)
			if i != 5:
				Ruins._cog(fine, door + out * 1.02 + swing.z * side, swing.z, 0.24, 0.1, 16, 4, "copper_plate" if i % 2 else "brass")
			fine.pipe(door + out * (1.1 if i % 3 else 1.3) + swing.z * 0.1, door + out * (1.95 if i % 3 else 2.15) + swing.z * 0.1, 0.07, "steel_plate", 10)
	# Shelves cut to hold bars, all bare. Somebody has left one spoon.
	for row in 4:
		Ruins._ashlar(kit, Vector3(0, 0.9 + row * 1.0, -3.1), Vector3(3.6, 0.08, 0.5))
		for i in 7:
			kit.bar(Vector3(-3.3 + i * 1.1, 0.98 + row, -3.3), Vector3(-3.3 + i * 1.1, 1.14 + row, -3.3), 0.05, 0.7, X, "brass", 0.0)
	Ruins._block(made, Vector3(0, 2.2, -3.2), Vector3(7.4, 4.4, 0.8))
	kit.bar(Vector3(-0.8, 1.01, -2.85), Vector3(-0.5, 1.01, -2.8), 0.02, 0.012, Y, "iron_bar", 0.0)
	kit.turned(Vector3(-0.47, 1.0, -2.8), Y, [Vector2(0, 0), Vector2(0.01, 0.035), Vector2(0.025, 0.04)], "iron_bar", 10)
	Ruins._warning(fine, made, Vector3(-4.3, -0.1, 6.4))


## Arches that brought water to something that is gone.
static func _aqueduct(kit: Shapes, made: Dictionary) -> void:
	var luck := kit._luck
	var span := 6.4
	var tops := [8.4, 8.4, 8.4, 5.6, 2.2, 8.4]
	for i in tops.size():
		var x := (i - 2.5) * span
		var top: float = tops[i]
		var y := -2.4
		while y < top - 2.6:
			var wide := 1.05 if y < 0.6 else 0.86
			for part: float in [-1.0, 1.0]:
				Ruins._ashlar(kit, Vector3(x + part * wide * 0.5, y + 0.4, 0), Vector3(wide * 0.49, 0.395, 1.15 if y < 0.6 else 0.98), Basis(Y, luck.randf_range(-0.012, 0.012)))
			y += 0.8
		Ruins._ashlar(kit, Vector3(x, y + 0.14, 0), Vector3(1.12, 0.15, 1.2))
		Ruins._block(made, Vector3(x, (y - 2.4) / 2.0, 0), Vector3(1.9, y + 2.4, 2.1))
		if i in [0, 1]:
			_arch(kit, Vector3(x + span / 2.0, y + 0.3, 0), span / 2.0 - 0.85, 11, 0)
			for part in 4:
				Ruins._ashlar(kit, Vector3(x + (part + 0.5) * span / 4.0, 9.35, 0), Vector3(span / 8.0 - 0.01, 0.35, 1.05))
				for side: float in [-1.0, 1.0]:
					if not (i == 1 and part > 1 and side > 0.0):
						Ruins._ashlar(kit, Vector3(x + (part + 0.5) * span / 4.0, 10.0, side * 0.8), Vector3(span / 8.0 - 0.01, 0.32, 0.25))
			for side: float in [-1.0, 1.0]:
				for row in 3:
					Ruins._ashlar(kit, Vector3(x + span / 2.0 + side * (span / 2.0 - 0.55 - row * 0.05), y + 1.9 + row * 0.8, 0), Vector3(0.6 - row * 0.02, 0.39, 0.95))
		elif i == 2:
			_arch(kit, Vector3(x + span / 2.0, y + 0.3, 0), span / 2.0 - 0.85, 11, 7)
		elif i == 5:
			_arch(kit, Vector3(x - span / 2.0, y + 0.3, 0), span / 2.0 - 0.85, 11, -8)
	# What fell lies under where it was.
	for i in 30:
		var at := Vector3(luck.randf_range(2.0, 14.5), luck.randf_range(0.0, 0.4), luck.randf_range(-3.6, 3.8))
		var turn := Basis.from_euler(Vector3(luck.randf_range(-0.5, 0.5), luck.randf() * TAU, luck.randf_range(-0.5, 0.5)))
		var half := Vector3(luck.randf_range(0.3, 0.75), luck.randf_range(0.25, 0.4), luck.randf_range(0.3, 0.9))
		Ruins._ashlar(kit, at, half, turn)
		if half.x > 0.5:
			Ruins._block(made, at, half * 1.9, turn)
	# A length of the brass trough, bent over the break.
	kit.turned(Vector3(-3.4, 10.2, 0), Vector3(1, -0.02, 0), [Vector2(0, 0.42), Vector2(6.6, 0.42)], "brass", 12, 0.01, PI, 0.0)
	kit.turned(Vector3(3.2, 10.07, 0), Vector3(1, -1.1, 0.1), [Vector2(0, 0.42), Vector2(2.6, 0.38)], "brass", 12, 0.02, PI, 0.0)


## A half ring of wedge stones. `keep` above 0 leaves only that many from the left, below 0 from the right.
static func _arch(kit: Shapes, at: Vector3, radius: float, count: int, keep: int) -> void:
	for i in count:
		if keep > 0 and i < count - keep + 2 or keep < 0 and i >= -keep - 4:
			continue
		var turn := Basis(Z, PI * (i + 0.5) / count)
		Ruins._ashlar(kit, at + turn * Vector3(radius + 0.4, 0, 0), Vector3(0.42, PI * (radius + 0.4) / count * 0.49, 1.0), turn)


## A line of signal stones with brass sockets. Two still murmur to each other across the gap.
static func _relay(kit: Shapes, fine: Shapes, made: Dictionary) -> void:
	for i in 6:
		var at := Vector3((i - 2.5) * 3.1, 0, sin(i * 1.3) * 0.9 + pow((i - 2.5) * 0.45, 2.0))
		var lean: float = [0.03, -0.05, 0.0, 1.38, 0.10, -0.02][i]
		var turn := Basis(Y, i * 0.22 - 0.5) * Basis(Z, lean)
		var tall: float = [2.0, 1.7, 2.2, 1.9, 1.2, 2.1][i]
		var glows := i == 2 or i == 5
		if absf(lean) > 1.0:
			at.y = 0.35
		Ruins._ashlar(kit, Vector3(at.x, 0.05, at.z), Vector3(0.85, 0.22, 0.85), Basis(Y, i * 0.22 - 0.5))
		kit.stone(at + turn * (Y * tall * 0.9), Vector3(0.46, tall, 0.3), "rune_stone" if glows else "limestone", 0.93, 0.05, turn, 4)
		Ruins._block(made, at + turn * (Y * tall * 0.9), Vector3(0.9, tall * 2.0, 0.6), turn)
		if i != 4:
			# The socket on top: rings that turned to face whoever it was listening to.
			var top := at + turn * (Y * tall * 1.9)
			fine.pipe(top - turn.y * 0.1, top + turn.y * 0.35, 0.09, "brass", 12)
			Ruins._cog(fine, top + turn.y * 0.55, (turn.z + turn.x * 0.3 * i).normalized(), 0.36, 0.07, 28, 0, "brass")
			Ruins._cog(fine, top + turn.y * 0.55, (turn.x + turn.y * 0.5).normalized(), 0.25, 0.05, 20, 3, "copper_plate")
		if glows:
			made.lights.append(at + turn * Vector3(0, tall, 0.9))
	# A cut channel ran between them, with a wire in it that goblins have mostly had away.
	for i in 11:
		if i not in [4, 7, 8]:
			Ruins._ashlar(kit, Vector3(-7.7 + i * 1.5, 0.0, pow((i - 5) * 0.24, 2.0) + 1.1), Vector3(0.66, 0.12, 0.24), Basis(Y, -0.08 * (i - 5)))
	kit.pipe(Vector3(-7.9, 0.16, 2.6), Vector3(-5.0, 0.14, 1.7), 0.025, "copper_plate", 6)
	Ruins._slack(kit, Vector3(-5.0, 0.14, 1.7), Vector3(-3.9, 0.7, 2.9), 0.1)
