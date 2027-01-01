extends Node3D
## Draws the world state and gives it collision. Only the site near the player exists
## as nodes; the simulation keeps running for all of them.

const Geo := preload("res://geo.gd")
const World := preload("res://world.gd")

var world: World
var player: Node3D
var site := ""
var nodes: Dictionary = {}  # part id -> AnimatableBody3D
var _signatures: Dictionary = {}
var _terrain := Node3D.new()
var _scenery := Node3D.new()
var _moving := Node3D.new()  # Belt items and cables, redrawn every frame.
var _lines := ImmediateMesh.new()
var _built_revision := -1


func _ready() -> void:
	add_child(_scenery)
	add_child(_terrain)
	add_child(_moving)
	var lines := MeshInstance3D.new()
	lines.mesh = _lines
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.08, 0.06, 0.04)
	lines.material_override = ink
	add_child(lines)


func _fill_body(body: CollisionObject3D, size: Vector3, visual: Mesh) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = visual
	body.add_child(mesh)


func _static(parent: Node3D, box: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.transform = box.xf
	body.set_meta("tag", box.tag)
	_fill_body(body, box.half * 2.0, Art.place(box.tag, box.half * 2.0, box.xf.origin))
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
		if site == "quarry":
			var zone := MeshInstance3D.new()
			zone.mesh = Art.box(Vector3(Geo.ORE_ZONE.size.x, 0.01, Geo.ORE_ZONE.size.y), {"face": "ore_ground"}, Vector3.ZERO, 0.0)
			zone.position = Geo.origin(site) + Vector3(Geo.ORE_ZONE.get_center().x, 0.0, Geo.ORE_ZONE.get_center().y)
			_scenery.add_child(zone)
		_built_revision = -1
	if _built_revision != world.revision:
		_built_revision = world.revision
		_clear(_terrain)
		for box in world.terrain_boxes(site):
			_static(_terrain, box)
		_sync_parts()
	for child in _scenery.get_children():
		var tag: String = child.get_meta("tag", "")
		if tag.begins_with("web:"):
			var gone: bool = world.harvested(int(tag.get_slice(":", 1)))
			child.visible = not gone
			child.get_child(0).disabled = gone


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
			_fill_body(body, World.size_of(spec), Art.part(spec.k, World.size_of(spec), spec.silk))
			if not spec.k in ["beam", "deck", "hinge"]:
				var label := Label3D.new()
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				label.font_size = 40
				label.pixel_size = 0.005
				label.outline_size = 10
				label.position.y = World.size_of(spec).y / 2.0 + 0.3
				label.name = "Status"
				body.add_child(label)
			add_child(body)
			nodes[id] = body
			_signatures[id] = wanted[id]


func _physics_process(_delta: float) -> void:
	refresh()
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


func _process(_delta: float) -> void:
	_clear(_moving)
	_lines.clear_surfaces()
	var segments: PackedVector3Array = []
	for id: int in nodes:
		var spec := world.part(id)
		var to: int = spec.to
		if to == 0 or world.part(to).is_empty():
			continue
		var a := world.pose(id).origin
		var b := world.pose(to).origin
		segments.append_array([a + Vector3.UP * 0.5, b + Vector3.UP * 0.5])
		if spec.k in World.FEEDS:
			var length := maxf(a.distance_to(b), 0.01)
			for travelled: float in world.state(id).belt:
				var item := MeshInstance3D.new()
				item.mesh = Art.box(Vector3.ONE * 0.3, {"face": "iron_ingot" if spec.k == "smelter" else "iron_ore"})
				item.position = (a + Vector3.UP * 0.5).lerp(b + Vector3.UP * 0.5, travelled / length)
				_moving.add_child(item)
	if not segments.is_empty():
		_lines.surface_begin(Mesh.PRIMITIVE_LINES)
		for point in segments:
			_lines.surface_add_vertex(point)
		_lines.surface_end()
