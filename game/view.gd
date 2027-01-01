extends Node3D
## Draws the world state and gives it collision. Parts collide as plain boxes, as in the
## rules, and what you see is modelled to fit them. The land collides as the surface you see.
## Only the site near the player exists as nodes; the simulation keeps running for all of them.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")
const BELT_SPEED := 1.4
const DRUM := 0.155  # Radius of the rope on a winch, and of a rope pulley's groove.
const SHEAVE := 0.125

var world: World
var player: Node3D
var site := ""
var nodes: Dictionary = {}  # part id -> AnimatableBody3D
var _signatures: Dictionary = {}
var _grounds: Dictionary = {}  # site -> Ground. Sites you have been to stay made.
var _scenery := Node3D.new()
var _moving := Node3D.new()  # Belts, their goods and cables, laid out again every frame.
var _laid := 0
var _built_revision := -1
var _phase := 0.0  # How far the belts have run, in metres.
var _fanned: Dictionary = {}  # part id -> belts drawn on it so far this frame


func _ready() -> void:
	add_child(_scenery)
	add_child(_moving)


func _fill_body(body: CollisionObject3D, size: Vector3, visual: Mesh) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	if visual == null:
		return
	var mesh := MeshInstance3D.new()
	mesh.mesh = visual
	body.add_child(mesh)


func _static(parent: Node3D, box: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.transform = box.xf
	body.set_meta("tag", box.tag)
	_fill_body(body, box.half * 2.0, Models.place(box.tag, box.half * 2.0))
	parent.add_child(body)


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func refresh() -> void:
	var here := Geo.site_at(player.position)
	if here != site:
		site = here
		_clear(_scenery)
		for box in Geo.static_boxes(site):
			_static(_scenery, box)
		_show_ground()
		_built_revision = -1
	if _built_revision != world.revision:
		_built_revision = world.revision
		_sync_parts()
	for child in _scenery.get_children():
		var tag: String = child.get_meta("tag", "")
		if tag.begins_with("web:"):
			var gone: bool = world.harvested(int(tag.get_slice(":", 1)))
			child.visible = not gone
			child.get_child(0).disabled = gone


func _show_ground() -> void:
	for other: String in _grounds:
		_grounds[other].visible = other == site
	if not _grounds.has(site):
		_grounds[site] = Ground.new(world, site)
		add_child(_grounds[site])


func _sync_parts() -> void:
	var wanted: Dictionary = {}
	for id in world.ids():
		var spec := world.part(id)
		if Geo.site_at(World.base_of(spec).origin) == site:
			wanted[id] = "%s %s %s %s" % [spec.k, World.size_of(spec), spec.p, spec.silk]
	for id: int in nodes.keys():
		if wanted.get(id) != _signatures.get(id):
			var old: Node = nodes[id]
			remove_child(old)
			old.queue_free()
			nodes.erase(id)
			_signatures.erase(id)
	for id: int in wanted:
		if not nodes.has(id):
			var spec := world.part(id)
			var body := AnimatableBody3D.new()
			body.transform = world.pose(id)
			body.set_meta("part_id", id)
			var halves := Models.halves(spec.k, spec.silk)
			_fill_body(body, World.size_of(spec), Models.part(spec.k, World.size_of(spec), spec.silk) if halves.is_empty() else halves[0])
			if not halves.is_empty():
				var moving := MeshInstance3D.new()
				moving.name = "Moving"
				moving.mesh = halves[1]
				body.add_child(moving)
			if not spec.k in ["beam", "deck", "hinge", "pulley", "clutch", "sheave"]:
				var label := Label3D.new()
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				label.font_size = 40
				label.pixel_size = 0.005
				label.outline_size = 10
				label.position.y = World.size_of(spec).y / 2.0 + 0.3
				label.name = "Status"
				label.visibility_range_begin = 3.5  # Any closer, and the crosshair says it instead.
				body.add_child(label)
			add_child(body)
			nodes[id] = body
			_signatures[id] = wanted[id]


func _physics_process(_delta: float) -> void:
	refresh()
	var remade := world.take_remade()
	for ground: Ground in _grounds.values():
		ground.remake(remade, player.position)
	for id: int in nodes:
		var body: AnimatableBody3D = nodes[id]
		var target := world.pose(id)
		if not body.global_transform.is_equal_approx(target):
			body.global_transform = target
		var label := body.get_node_or_null("Status") as Label3D
		if label != null:
			var kind: String = world.part(id).k
			var s := world.state(id)
			label.global_position = target.origin + Vector3.UP * (World.size_of(world.part(id)).y / 2.0 + 0.3)
			label.text = World.title(kind) if s.status == "" else "%s: %s" % [World.title(kind), s.status]


func _process(delta: float) -> void:
	_laid = 0
	_phase = fmod(_phase + delta * BELT_SPEED, 1000.0)
	_fanned.clear()
	for id: int in nodes:
		var spec := world.part(id)
		if spec.from != 0 and not world.part(spec.from).is_empty():
			_belt(spec.from, id)
		if spec.k == "wheel" and world.turning(id):
			nodes[id].get_child(1).rotate_z(delta * 0.6)
		elif spec.k == "hinge" and not world.state(id).free:
			_lay(Models.fitting("bolt"), world.pose(id))
		elif spec.k == "clutch":
			var out: bool = world.state(id).goal != 0
			var lever: Node3D = nodes[id].get_node("Moving")
			lever.position.x = move_toward(lever.position.x, 0.07 if out else 0.0, delta * 0.3)
		if spec.k in ["winch", "ram", "sheave"]:
			_rope(id, spec)
		elif spec.k in World.FEEDS and not world.part(spec.to).is_empty():
			_conveyor(id, spec)
	for i in range(_laid, _moving.get_child_count()):
		_moving.get_child(i).visible = false


func _conveyor(id: int, spec: Dictionary) -> void:
	var a := world.pose(id).origin + Vector3.UP * 0.5
	var b := world.pose(spec.to).origin + Vector3.UP * 0.5
	if "bin" in [spec.k, world.part(spec.to).k] and a.distance_to(b) > 3.3:
		return  # A bin tips its ore out once it is near enough.
	_run("belt", a, b)
	var length := maxf(a.distance_to(b), 0.01)
	for travelled: float in world.state(id).belt:
		_lay(Models.cargo("iron_ingot" if spec.k == "smelter" else "iron_ore"), Transform3D(_facing(b - a), a.lerp(b, travelled / length)))


## A winch's rope over its pulleys to what it holds, or the rod of a ram.
func _rope(id: int, spec: Dictionary) -> void:
	var line := world.line(id)
	if spec.k == "ram":
		if line.size() == 2:
			_run("rod", line[0], line[1])
			_lay(Models.fitting("hook"), Transform3D(Basis.IDENTITY, line[1]))
		return
	if line.is_empty():
		return  # A rope pulley on a winch's rope is drawn with that.
	var kind := "spider_silk" if spec.silk else "rope"
	var length := 0.0
	for i in range(1, line.size()):
		length += line[i].distance_to(line[i - 1])
	var start := line[0]
	if spec.k == "winch":
		var drum: Node3D = nodes[id].get_node("Moving")
		drum.transform = Transform3D(Basis(Vector3.BACK, length / DRUM), Vector3(0, 0.02, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0))
		if line.size() > 1:
			# Off the side of the drum, not out of its middle.
			start += world.pose(id).basis.z.cross(line[1] - line[0]).normalized() * DRUM
	for i in range(1, line.size()):
		if i == line.size() - 1:
			_run(kind, start, line[i])
			break
		# In on one side of the pulley's wheel, around it, and off the other.
		var back := (start - line[i]).normalized()
		var on := (line[i + 1] - line[i]).normalized()
		var outside := -(back + on)
		if outside.length() < 0.05:
			outside = Vector3.UP
		var enter := (outside - back * outside.dot(back)).normalized()
		var leave := (outside - on * outside.dot(on)).normalized()
		_run(kind, start, line[i] + enter * SHEAVE)
		var from := line[i] + enter * SHEAVE
		for step in range(1, 7):
			var to := line[i] + enter.slerp(leave, step / 6.0) * SHEAVE
			_run(kind, from, to)
			from = to
		start = from
	var slings := world.slings(id)
	if not slings.is_empty():
		_lay(Models.fitting("hook"), Transform3D(Basis.IDENTITY, line[-1]))
	for corner in slings:
		_run(kind, line[-1], corner)


## A belt from one part's wheel to another's. It runs while the source turns.
func _belt(from: int, to: int) -> void:
	var a := world.pose(from)
	var b := world.pose(to)
	var across := (b.origin - a.origin).cross(Vector3.UP)
	across = a.basis.x if across.length() < 0.05 else across.normalized()
	var start := _belt_end(from, a, across, b.origin)
	var end := _belt_end(to, b, across, a.origin)
	if start.distance_to(end) < 0.1:
		return
	var along := _facing(end - start)
	var turn := Basis(along.x, _phase / 0.14 if world.turning(from) else 0.0) * along
	for at: Vector3 in [start, end]:
		_lay(Models.fitting("belt_wheel"), Transform3D(turn, at))
	var rim := along.y * 0.145
	_run("strap", start + rim, end + rim)
	_run("strap", end - rim, start - rim)
	var length := start.distance_to(end)
	var offset := fposmod(_phase, 1.0) if world.turning(from) else 0.0
	for i in ceili(length):
		if i + offset < length:
			_lay(Models.fitting("lace"), Transform3D(along, start + rim + along.z * (i + offset)))
			_lay(Models.fitting("lace"), Transform3D(along, end - rim - along.z * (i + offset)))


## Where a belt meets a part: on its near side, next to any other belts there.
func _belt_end(id: int, pose: Transform3D, across: Vector3, towards: Vector3) -> Vector3:
	var kind: String = world.part(id).k
	var nth: int = _fanned.get(id, 0)
	_fanned[id] = nth + 1
	match kind:
		"pulley":
			return pose.origin + across * (0.11 * ((nth + 1) / 2) * (1 if nth % 2 else -1))
		"clutch":
			var side := 1.0 if nth > 0 else -1.0  # Its own belt is drawn when its turn comes.
			if (towards - pose.origin).dot(pose.basis.x) != 0.0:
				side = signf((towards - pose.origin).dot(pose.basis.x))
			return pose.origin + pose.basis.x * side * 0.32
		"wheel":
			var side := signf((towards - pose.origin).dot(pose.basis.z))
			return pose.origin + pose.basis.z * (1.0 if side == 0.0 else side) * (0.36 + 0.12 * nth)
	var half := World.size_of(world.part(id)) / 2.0
	var out := absf(across.dot(pose.basis.x)) * half.x + absf(across.dot(pose.basis.y)) * half.y + absf(across.dot(pose.basis.z)) * half.z
	return pose.origin + across * (out + 0.1)


## Turns z along a direction, keeping y as upright as it can.
func _facing(along: Vector3) -> Basis:
	var z := along.normalized()
	var x := (Vector3.UP if absf(z.y) < 0.99 else Vector3.RIGHT).cross(z).normalized()
	return Basis(x, z.cross(x), z)


## Lays lengths of belt, rope or rod end to end, each squeezed a little to fit.
func _run(kind: String, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	if length < 0.05:
		return
	var count := maxi(1, roundi(length))
	var basis_along := _facing(b - a)
	basis_along.z *= length / count
	for i in count:
		_lay(Models.run(kind), Transform3D(basis_along, a.lerp(b, float(i) / count)))


func _lay(mesh: Mesh, at: Transform3D) -> void:
	if _laid == _moving.get_child_count():
		_moving.add_child(MeshInstance3D.new())
	var node: MeshInstance3D = _moving.get_child(_laid)
	node.mesh = mesh
	node.transform = at
	node.visible = true
	_laid += 1
