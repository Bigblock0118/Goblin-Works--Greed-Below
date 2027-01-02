extends Node3D
## Draws the belt between two machines, in belt_models.gd's pieces: a frame on trestles, slats that
## travel as fast as the loads on them, and a drum at each end. However long a belt is, it takes the
## same few draw calls. What slides down a short drop without power gets a trough instead.
## The rules know only a straight line between the machines, half a metre above their middles. Here
## loads come down the chute of the first and drop into the funnel of the next, as in ports.gd.

const World := preload("res://world.gd")
const UP := Vector3.UP
const ABOVE := 0.5  # The line's height over the middle of a machine, as in wiring.rs.
const LEG_EVERY := 2.4
const LEG_MOST := 4.5  # Metres. Over a deeper drop, a belt hangs from its ends.
const SHORTEST := 0.5

var world: World
var _belts: Dictionary = {}  # Machine id -> Belt
var _used: Dictionary = {}


class Belt:
	extends Node3D
	var made_for: Array = []
	var path: PackedVector3Array = []  # What loads follow, from the middle of one machine to the next.
	var from := 0.0  # Where along it the belt itself starts and ends.
	var to := 0.0
	var long := 0.0
	var was := 0.0  # How far its first load had come when it was last drawn.

	## Where a load is that has gone this share of the way. It is out of sight inside the first
	## machine, and drops into the next.
	func place(share: float) -> Transform3D:
		var gone := clampf(share, 0.0, 1.0) * long
		var left := gone
		for i in path.size() - 1:
			var step := path[i].distance_to(path[i + 1])
			if left <= step or i == path.size() - 2:
				var along := (path[i + 1] - path[i]) / maxf(step, 0.001)
				var at := path[i] + along * minf(left, step)
				if gone > to + 0.02:
					at += Vector3.DOWN * minf(0.35, pow((gone - to) * 2.2, 2.0))
				return Transform3D(Basis.looking_at(-along, Vector3.UP if absf(along.y) < 0.99 else Vector3.RIGHT), at)
			left -= step
		return Transform3D(Basis.IDENTITY, path[0])

	func shows(share: float) -> bool:
		return share * long >= from - 0.1


## The belt from one machine to the one it feeds, moved on by `delta` seconds. Call it every frame.
func lay(id: int, spec: Dictionary, delta: float) -> Belt:
	_used[id] = true
	var start := world.pose(id)
	var end := world.pose(spec.to)
	var next := world.part(spec.to)
	var slides: bool = spec.k != "slat_belt" and start.origin.distance_to(end.origin) <= (3.6 if "tipper" in [spec.k, next.k] else 3.0) \
			and end.origin.y <= start.origin.y + 0.35
	var made_for := [start.origin.snappedf(0.01), end.origin.snappedf(0.01), start.basis.x.snappedf(0.01), start.basis.z.snappedf(0.01), end.basis.x.snappedf(0.01), spec.k, next.k, slides]
	var belt: Belt = _belts.get(id)
	if belt == null or belt.made_for != made_for:
		if belt != null:
			belt.queue_free()
		belt = Belt.new()
		belt.made_for = made_for
		add_child(belt)
		_belts[id] = belt
		_make(belt, spec, next, start, end, slides)
	if belt.has_node("Slats"):
		roll(belt, world.spin_of(id), delta)
	return belt


## Takes away the belts that were not laid since the last call.
func tidy() -> void:
	for id: int in _belts.keys():
		if not _used.has(id):
			_belts[id].queue_free()
			_belts.erase(id)
	_used.clear()


func _make(belt: Belt, spec: Dictionary, next: Dictionary, start: Transform3D, end: Transform3D, slides: bool) -> void:
	var a := start.origin + UP * ABOVE
	var b := Ports.way_in(next.k, end)
	var flat := (b - a) * Vector3(1, 0, 1)
	var way := flat.normalized() if flat.length() > 0.05 else Vector3.ZERO
	var first := 0  # The stretch of the path that needs a belt of its own.
	belt.path = [a]
	if spec.k == "slat_belt":
		var off := _tip(start, spec, b)
		belt.path = [start.origin + start.basis.y * Models.BELT_TOP, off]
		a = off
		first = 1
	var chute := Ports.way_out(spec.k, start, b)
	if not chute.is_empty() and ((b - chute[-1]) * Vector3(1, 0, 1)).length() < SHORTEST * 1.4:
		chute.clear()  # Side by side: there is no room for a belt to climb from one to the other.
	if not chute.is_empty():
		belt.path = chute
		a = chute[-1]
		first = chute.size() - 1
		slides = slides and b.y < a.y  # A trough only where things would slide. Anything else gets a belt.
	if next.k == "slat_belt":
		b = _tip(end, next, a)
		belt.path.append_array([b + UP * 0.1, end.origin + end.basis.y * Models.BELT_TOP])
	else:
		belt.path.append(b)
	for i in belt.path.size() - 1:
		belt.long += belt.path[i].distance_to(belt.path[i + 1])
	var p := belt.path[first]
	var q := belt.path[first + 1]
	var before := 0.0
	for i in first:
		before += belt.path[i].distance_to(belt.path[i + 1])
	var length := p.distance_to(q)
	var out := 0.06 if spec.k == "slat_belt" else 0.0 if first > 0 else _reach(start, spec, way, 0.55)
	var into := 0.06 if next.k == "slat_belt" else Ports.RIM if Ports.IN.has(next.k) else _reach(end, next, way, 0.6)
	if out + into > length - SHORTEST:  # Machines side by side: from one rim to the other.
		var squeeze := maxf(0.0, length - SHORTEST) / maxf(out + into, 0.01)
		out *= squeeze
		into *= squeeze
	belt.from = before + out if chute.is_empty() else float(Ports.OUT[spec.k].hid)
	belt.to = before + length - into
	if next.k == "chest":
		_many(belt, "intake", [Transform3D(Basis.IDENTITY, b)])
	if length < SHORTEST or spec.k == "chute":
		belt.to = belt.long
		return
	var along := (q - p).normalized()
	var turn := Basis.looking_at(-along, UP if absf(along.y) < 0.99 else Vector3.RIGHT)
	var run := length - out - into
	p += along * out
	var count := maxi(1, roundi(run))
	var each := run / count
	var stretched := turn * Basis.from_scale(Vector3(1, 1, each))
	var frames: Array[Transform3D] = []
	for i in count:
		frames.append(Transform3D(stretched, p + along * each * i))
	if slides:
		_many(belt, "belt_trough", frames)
		return
	_many(belt, "belt_frame", frames)
	var about := turn * Basis(UP, PI)
	_many(belt, "belt_end", [Transform3D(about, p), Transform3D(turn, p + along * run)])
	_legs(belt, p, along, run, turn, 0.3 if first > 0 else maxf(0.35, _half(start, spec, way) - out + 0.12), maxf(0.35, _half(end, next, way) - into + 0.12))
	add_slats(belt, Transform3D(turn, p), run)


## The slats and drums of a belt that runs for `run` metres along the z of `at`.
static func add_slats(body: Node3D, at: Transform3D, run: float) -> void:
	var count := maxi(1, roundi(run))
	var slats := _many(body, "belt_slats", [], count + 1)
	slats.name = "Slats"
	slats.transform = at
	slats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # The frame casts it.
	slats.material_override = Worn.material("belt")
	slats.custom_aabb = AABB(Vector3(-0.3, -0.1, 0), Vector3(0.6, 0.2, run))
	slats.set_instance_shader_parameter("run_of", Vector2(count, run / count))
	var drums := _many(body, "belt_drum", [], 2)
	drums.name = "Drums"
	drums.transform = at
	drums.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drums.set_meta("run", run)
	drums.set_meta("moved", 0.0)
	_turn(body, 0.0)


## Moves them on. `spin` is from World.spin_of(), and a belt goes a metre a second at the speed of a waterwheel.
static func roll(body: Node3D, spin: PackedFloat64Array, delta: float) -> void:
	var pace := absf(spin[1] * spin[3]) if spin.size() > 3 else 0.0
	if pace > 0.0 and body.is_visible_in_tree():
		var drums: Node = body.get_node("Drums")
		_turn(body, fposmod(float(drums.get_meta("moved")) + pace * delta, 5040.0))


## Where nothing drives a belt, its loads pull the slats along with them. `first` is how far the first has come.
static func drag(belt: Belt, first: float) -> void:
	var moved := first - belt.was
	belt.was = first
	if moved > 0.0 and moved < 0.5 and belt.has_node("Drums"):
		_turn(belt, fposmod(float(belt.get_node("Drums").get_meta("moved")) + moved, 5040.0))


static func _turn(body: Node3D, moved: float) -> void:
	var drums: MultiMeshInstance3D = body.get_node("Drums")
	drums.set_meta("moved", moved)
	(body.get_node("Slats") as MultiMeshInstance3D).set_instance_shader_parameter("moved", moved)
	var around := Basis(Vector3.RIGHT, fposmod(moved / BeltModels.DRUM, TAU))
	drums.multimesh.set_instance_transform(0, Transform3D(around, Vector3(0, -BeltModels.DRUM, 0)))
	drums.multimesh.set_instance_transform(1, Transform3D(around, Vector3(0, -BeltModels.DRUM, drums.get_meta("run"))))


## The end of a placed slat belt, or the point along it, that is nearest to another place.
func _tip(pose: Transform3D, spec: Dictionary, other: Vector3) -> Vector3:
	var half: float = World.size_of(spec).x / 2.0 - 0.05
	var along := clampf((other - pose.origin).dot(pose.basis.x), -half, half)
	return pose.origin + pose.basis.x * along + pose.basis.y * Models.BELT_TOP


## How far a machine reaches towards the other one.
func _half(pose: Transform3D, spec: Dictionary, way: Vector3) -> float:
	var half := World.size_of(spec) / 2.0
	var x := absf(pose.basis.x.dot(way))
	var z := absf(pose.basis.z.dot(way))
	return minf(half.x / maxf(x, 0.001), half.z / maxf(z, 0.001)) if way != Vector3.ZERO else 0.0


## Where the belt starts or stops, from the middle of a machine: over its open top, or at its side
## if it is taller than the belt.
func _reach(pose: Transform3D, spec: Dictionary, way: Vector3, share: float) -> float:
	var half := _half(pose, spec, way)
	return half + 0.03 if World.size_of(spec).y / 2.0 > ABOVE + 0.05 else half * share


func _legs(belt: Belt, p: Vector3, along: Vector3, run: float, turn: Basis, clear_start: float, clear_end: float) -> void:
	var room := run - clear_start - clear_end
	if room < 0.0:
		return
	var spans := ceili(room / LEG_EVERY)
	var flat := (along * Vector3(1, 0, 1)).normalized()
	var legs: Array[Transform3D] = []
	for i in spans + 1:
		var at := p + along * (clear_start + room * (float(i) / spans if spans > 0 else 0.5)) - turn.y * 0.17
		var deep := 0.0
		while deep < LEG_MOST and world.land_distance(at + Vector3.DOWN * deep) > 0.0:
			deep += 0.12
		if deep < LEG_MOST and deep > 0.15:
			legs.append(Transform3D(Basis(turn.x, UP * (deep + 0.05), flat), at))
	if not legs.is_empty():
		_many(belt, "belt_leg", legs)


static func _many(body: Node3D, kind: String, at: Array[Transform3D], count := 0) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = count > 0
	many.mesh = Models.piece(kind) if kind == "intake" else Models.fitting(kind)
	many.instance_count = maxi(count, at.size())
	for i in many.instance_count:
		many.set_instance_transform(i, at[i] if count == 0 else Transform3D.IDENTITY)
		if count > 0:
			many.set_instance_custom_data(i, Color(i, 0, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	body.add_child(node)
	return node
