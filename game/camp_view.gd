class_name CampView
extends Node3D
## What goes on round a lumberjack camp: its own stand of trees, which grow back as they are felled, and
## the two goblins who fell them. One chops while the other carries the last log home and splits it, and
## then they change places. The rules only count timber. All of this is worked out from that count, so
## every player in a co-op game sees the same tree come down.

const World := preload("res://world.gd")
const Items := preload("res://art/items.gd")

const FELLING := 15.0  # Seconds of work in one tree, as in factory/rules/src/lumber.rs.
const TREE := 3  # Timber in one tree.
const STAND := 8
## The places are felled in this order, so that the goblins go to and fro across the stand.
const ORDER := [0, 4, 7, 2, 5, 1, 6, 3]
const SIZE := 0.47  # A grown tree here, beside a great pine.
const SEEN := 70.0  # Metres at which the goblins are there.
const STEPS := 260.0  # And the trees still grow.
const PACE := 1.9
const FALLS := 1.5  # Seconds that a tree takes to come down.
const LOADS := 1.4  # And to get its log onto a shoulder.
const ASIDE := 0.72  # How far from a trunk its feller stands.
const WILD_ROOM := 2.0  # Metres kept from the valley's own trees.
const NEAR_LAYER := 4  # Stops walkers, but not aiming or building. See Solid.

## Plays a blow of the axe, or a falling tree: func(at: Vector3, felled: bool). The game sets it.
static var heard := Callable()

var _spots: Dictionary = {}  # place -> where its tree stands
var _trees: Dictionary = {}  # place -> what _plant made
var _crew: Array[Dictionary] = []
var _asked: Array = []  # What the rules last said of the stand.
var _look_again := 0.0
var _last := -1  # The number of trees felled when it last looked.
var _down := {}  # The tree that has just come down: {node, left}
var _struck := 0
var _home: Transform3D


static func add(body: Node3D) -> void:
	var camp := CampView.new()
	camp.name = "Camp"
	camp.top_level = true
	body.add_child(camp)
	for i in LumberModels.WAITING.size():
		var bundle := MeshInstance3D.new()
		bundle.name = "Timber%d" % i
		bundle.mesh = Items.mesh("timber")
		bundle.transform = Transform3D(Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.UP, PI / 2.0 + i * 0.06), LumberModels.WAITING[i])
		bundle.visible = false
		body.add_child(bundle)


static func step(body: Node3D, world: World, id: int, delta: float, eye: Vector3) -> void:
	var camp: CampView = body.get_node("Camp")
	var state := world.state(id)
	# Two lengths to a bundle. What a belt takes lies on the belt.
	var waiting := ceili(int(state.get("out", 0)) / 2.0)
	for i in LumberModels.WAITING.size():
		body.get_node("Timber%d" % i).visible = i < waiting
	var far := eye.distance_to(body.global_position)
	if far < STEPS:
		camp._go_on(world, id, state, body.global_transform.orthonormalized(), delta, far < SEEN)


## What a player reads about the ground round a camp.
static func room_says(trees: int) -> String:
	if trees == 0:
		return "No room for its trees. They need open, level ground behind and beside it."
	var says := "Room for %d of %d trees: %s timber a minute." % [trees, STAND, str(trees * TREE * 60.0 / (FELLING * STAND)).trim_suffix(".0")]
	return says if trees == STAND else says + " Clear ground behind and beside it adds more."


## Where each place's tree is in its life, from 0 just felled to 1 full grown. `felled` counts trees and
## `job` is how much of the next one is done, from 0 to 1. `many` is how many places there are.
static func growth(turn: int, felled: int, job: float, many: int) -> float:
	var age := posmod(felled - turn, many) + job
	return clampf(age / maxf(many - 1.0, 0.5), 0.0, 1.0)


func _go_on(world: World, id: int, state: Dictionary, home: Transform3D, delta: float, near: bool) -> void:
	_look_again -= delta
	if _look_again <= 0.0:
		_look_again = 0.6
		_survey(world, id, home)
	var many := _spots.size()
	var felled := int(state.get("made", 0)) / TREE
	var job := clampf(float(state.get("job", 0.0)) / FELLING, 0.0, 1.0)
	var order := _order()
	var works: bool = str(state.get("status", "")) == "felling timber"
	if many > 0 and felled != _last:
		if _last >= 0 and felled == _last + 1:
			_bring_down(order[felled % many])
		_last = felled
		for who in _crew:
			who.since = 0.0
	var left := (1.0 - job) * FELLING * STAND / maxf(many, 1.0)  # Seconds of this job still to go.
	for turn in many:
		_show_tree(order[turn], growth(turn, felled, job, many), left if works and turn == (felled + 1) % many else INF)
	if not _down.is_empty():
		_down.left -= delta
		var node: Node3D = _down.node
		node.scale = Vector3.ONE * SIZE * clampf(_down.left / 0.7, 0.01, 1.0)
		if _down.left <= 0.0:
			node.queue_free()
			_down = {}
	if near and _crew.is_empty():
		_hire(id)
	for i in _crew.size():
		var who := _crew[i]
		who.goblin.visible = near
		who.goblin.process_mode = PROCESS_MODE_INHERIT if near else PROCESS_MODE_DISABLED
		if near:
			_work(world, i, who, order, felled, job, left, works, delta)
		else:
			who.placed = false


## The places that have a tree, in the order they are felled.
func _order() -> Array:
	return ORDER.filter(func(place: int) -> bool: return _spots.has(place))


## Asks the rules where trees can stand, and plants or clears what has changed.
func _survey(world: World, id: int, home: Transform3D) -> void:
	_home = home
	var stand: Array = world.camp_stand(id)
	if stand == _asked:
		return
	_asked = stand
	var now: Dictionary = {}
	for tree: Array in stand:
		now[tree[0]] = tree[1]
	for place: int in _trees.keys():
		if not now.has(place):
			_trees[place].root.queue_free()
			_trees.erase(place)
	_spots = {}
	var woods := Forest.standing_near(world, home.origin, 12.0)
	for place: int in now:
		var at := _clear_of(woods, world, now[place])
		_spots[place] = at
		if not _trees.has(place):
			_trees[place] = _plant(place + id * STAND)
			add_child(_trees[place].root)
		_trees[place].root.position = at


## The valley's own trees are not the camp's, so its trees stand between them.
static func _clear_of(woods: PackedVector3Array, world: World, at: Vector3) -> Vector3:
	var best := at
	var most := -1.0
	for i in 9:
		var spot := at + (Vector3.ZERO if i == 0 else Basis(Vector3.UP, i * TAU / 8.0) * Vector3(0, 0, 1.3))
		var room := WILD_ROOM
		for tree in woods:
			room = minf(room, Vector2(tree.x - spot.x, tree.z - spot.z).length())
		if room > most + 0.01:
			most = room
			best = spot
	if best != at:
		best.y = world.floor_under(best + Vector3.UP)
	return best


func _plant(luck: int) -> Dictionary:
	var root := Node3D.new()
	var tree := Node3D.new()  # Leans as it falls.
	root.add_child(tree)
	var variant := posmod(luck, Trees.PINES)
	var pine := Trees.pine_node(variant, SIZE)
	pine.rotation.y = luck * 2.4
	tree.add_child(pine)
	var stump := MeshInstance3D.new()
	stump.mesh = Trees.stump(0)
	stump.scale = Vector3.ONE * SIZE * 0.62
	stump.rotation.y = luck * 1.7
	stump.visibility_range_end = 90.0
	root.add_child(stump)
	var trunk := StaticBody3D.new()
	trunk.collision_layer = NEAR_LAYER
	trunk.collision_mask = 0
	var shape := CollisionShape3D.new()
	var post := CylinderShape3D.new()
	post.radius = 0.16
	post.height = 2.4
	shape.shape = post
	shape.position.y = 1.2
	trunk.add_child(shape)
	root.add_child(trunk)
	return {"root": root, "tree": tree, "pine": pine, "stump": stump, "shape": shape, "variant": variant}


func _show_tree(place: int, grown: float, left: float) -> void:
	var held: Dictionary = _trees[place]
	# A shoot comes up beside the old stump and swallows it.
	var size := SIZE * lerpf(0.07, 1.0, pow(grown, 0.85))
	held.pine.scale = Vector3.ONE * size
	held.stump.visible = grown < 0.5
	held.shape.disabled = grown < 0.35
	var fallen := clampf(1.0 - left / FALLS, 0.0, 1.0)
	held.tree.basis = Basis(_fall_axis(place), fallen * fallen * 1.5)


## It falls away from the camp.
func _fall_axis(place: int) -> Vector3:
	var out: Vector3 = _spots[place] - _home.origin
	return Vector3.UP.cross(Vector3(out.x, 0, out.z).normalized())


## The fallen tree lies there while its log is cut out, and then it is gone.
func _bring_down(place: int) -> void:
	if not _down.is_empty():
		_down.node.queue_free()
	var old: Dictionary = _trees[place]
	var node := Node3D.new()
	node.position = old.root.position
	node.basis = Basis(_fall_axis(place), 1.5)
	var pine := Trees.pine_node(old.variant, 1.0)
	pine.rotation.y = old.pine.rotation.y
	node.add_child(pine)
	node.scale = Vector3.ONE * SIZE
	add_child(node)
	_down = {"node": node, "left": LOADS + 0.7}


# ------------------------------------------------------------ The goblins

func _hire(id: int) -> void:
	for i in 2:
		var goblin := Goblin.new()
		var luck := id * 2 + i
		var look := {"body": GoblinBody.KINDS.keys()[posmod(luck, GoblinBody.KINDS.size())], "skin": luck % 3, "shirt": (luck + 1) % 5,
			"hat": ["pointy", "none"][i], "beard": ["none", "long"][i]}
		GoblinLook.dress(goblin, GoblinLook.plain().merged(look, true))
		add_child(goblin)
		var log := MeshInstance3D.new()
		log.name = "Log"
		log.mesh = Trees.log_piece(i)
		log.visible = false
		goblin.add_child(log)
		_crew.append({"goblin": goblin, "at": Vector3.ZERO, "yaw": 0.0, "placed": false, "since": 99.0, "to": Vector3.INF,
			"way": PackedVector3Array(), "next": 0, "search": null, "beat": 0.0})


func _work(world: World, i: int, who: Dictionary, order: Array, felled: int, job: float, left: float, works: bool, delta: float) -> void:
	var goblin: Goblin = who.goblin
	var log: Node3D = goblin.get_node("Log")
	var many := order.size()
	var carries := (felled + i) % 2 == 0
	var by_block := _home * LumberModels.BY_BLOCK
	who.since += delta
	if many == 0:  # Nowhere for a tree.
		log.visible = false
		var idle := by_block + _home.basis * Vector3(i * 1.1, 0, 0)
		_stand(world, who, idle, _home.origin, "doze" if i == 0 else "shrug", delta)
		return
	var place: int = order[felled % many] if carries else order[(felled + 1) % many]
	var tree: Vector3 = _spots[place]
	var beside := tree + _toward(tree, _home.origin) * ASIDE
	if not who.placed:  # Somebody has just come near enough to see them.
		who.placed = true
		who.at = by_block if carries and who.since > 8.0 else beside
		who.to = Vector3.INF
		goblin.go(who.at, who.yaw)
	if carries and who.since < LOADS:
		log.visible = false
		_stand(world, who, who.at, tree, "heave", delta)
	elif carries:
		var there := _walk(world, who, by_block, delta)
		log.visible = not there
		if not there:
			goblin.job = "shoulder"
		else:
			_face(who, _home * LumberModels.BLOCK)
			goblin.job = "split" if works else ("doze" if who.since > 20.0 else "wait")
			_blow(who, "split", _home * LumberModels.BLOCK)
		goblin.go(who.at, who.yaw)
	else:
		log.visible = false
		var there := _walk(world, who, beside, delta)
		if there:
			_face(who, tree)
		var grown: bool = growth(order.find(place), felled, job, many) > 0.93
		goblin.job = "" if not there else "chop" if works and grown and left > FALLS else "watch" if works else "wait"
		if there and works and left <= FALLS and who.beat >= 0.0:
			who.beat = -1.0  # Down it comes, once.
			if heard.is_valid():
				heard.call(tree + Vector3.UP * 0.6, true)
		elif left > FALLS:
			who.beat = maxf(who.beat, 0.0)
			_blow(who, "chop", tree + Vector3.UP * 0.5)
		goblin.go(who.at, who.yaw)


## A knock each time the axe lands.
func _blow(who: Dictionary, job: String, at: Vector3) -> void:
	if who.goblin.job != job:
		return
	var beat := GoblinAxe.blows(job, who.goblin._time)
	if beat != int(who.beat):
		who.beat = float(beat)
		if heard.is_valid():
			heard.call(at, false)


func _stand(world: World, who: Dictionary, at: Vector3, look: Vector3, job: String, delta: float) -> void:
	var there := _walk(world, who, at, delta)
	if there:
		_face(who, look)
	who.goblin.job = job if there else ""
	who.goblin.go(who.at, who.yaw)


func _face(who: Dictionary, look: Vector3) -> void:
	var way := look - (who.at as Vector3)
	if Vector2(way.x, way.z).length() > 0.05:
		who.yaw = atan2(-way.x, -way.z)


static func _toward(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0, to.z - from.z).normalized()


## Goes round whatever is built on the way. True once it is there.
func _walk(world: World, who: Dictionary, to: Vector3, delta: float) -> bool:
	var at: Vector3 = who.at
	if to != who.to:
		who.to = to
		who.next = 0
		who.way = PackedVector3Array()
		who.search = null if Vector2(to.x - at.x, to.z - at.z).length() < 1.2 else world.start_walk(at, to, 0.7)
		if who.search == null:
			who.way.append(to)
	if who.search != null:
		if not world.look_for_way(who.search, 60):
			return false
		who.way = who.search.way
		if who.way.is_empty():  # Shut in. It squeezes round the side.
			var side := signf((_home.affine_inverse() * to).x + (_home.affine_inverse() * at).x)
			who.way = PackedVector3Array([_home * Vector3(side * 2.1, LumberModels.LOW, 0.3)])
		who.way.append(to)
		who.search = null
	var left := PACE * delta
	while who.next < who.way.size() and left > 0.0:
		var point: Vector3 = who.way[who.next]
		var way := Vector3(point.x - at.x, 0, point.z - at.z)
		var far := way.length()
		if far > 0.02:
			who.yaw = atan2(-way.x, -way.z)
		if far <= left:
			at = Vector3(point.x, at.y, point.z)
			left -= far
			who.next += 1
		else:
			at += way / far * left
			left = 0.0
	# Round the other trunks, not through them.
	for place: int in _spots:
		var off := Vector2(at.x - _spots[place].x, at.z - _spots[place].z)
		if off.length() < 0.5 and off.length() > 0.001:
			off = off.normalized() * 0.5
			at.x = _spots[place].x + off.x
			at.z = _spots[place].z + off.y
	at.y = world.floor_under(at + Vector3.UP * 0.6)
	who.at = at
	return who.next >= who.way.size()
