extends Node3D
## Draws the world state and gives it collision. Parts collide as plain boxes, as in the
## rules, and what you see is modelled to fit them. The land collides as the surface you see.
## Only the site near the player exists as nodes; the simulation keeps running for all of them.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")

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
			_fill_body(body, World.size_of(spec), Models.part(spec.k, World.size_of(spec), spec.silk))
			if not spec.k in ["beam", "deck", "hinge"]:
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
			label.text = kind if s.status == "" else "%s: %s" % [kind, s.status]


func _process(delta: float) -> void:
	var powered: bool = world.stock().power
	_laid = 0
	for id: int in nodes:
		var spec := world.part(id)
		if spec.k == "wheel" and powered:
			nodes[id].get_child(1).rotate_z(delta * 0.6)
		var to: int = spec.to
		if to == 0 or world.part(to).is_empty():
			continue
		var a := world.pose(id).origin + Vector3.UP * 0.5
		var b := world.pose(to).origin + Vector3.UP * 0.5
		if spec.k in World.FEEDS:
			_run("belt", a, b)
			var length := maxf(a.distance_to(b), 0.01)
			for travelled: float in world.state(id).belt:
				_lay(Models.cargo("iron_ingot" if spec.k == "smelter" else "iron_ore"), Transform3D(_facing(b - a), a.lerp(b, travelled / length)))
		elif spec.k == "winch":
			_run("spider_silk" if spec.silk else "rope", a - Vector3.UP * 0.48, b - Vector3.UP * 0.45)
		elif spec.k == "ram":
			_run("rod", a - Vector3.UP * 0.07, b - Vector3.UP * 0.5)
	for i in range(_laid, _moving.get_child_count()):
		_moving.get_child(i).visible = false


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
