class_name OreGround
extends MeshInstance3D
## Tints the ground that a miner can dig, near a player who holds one. It is part of the preview: only
## that player sees it, and it goes when they put the miner away.

const World := preload("res://world.gd")

const FAR := 9  # Metres each way.
const AGAIN := 3.0  # Metres the player goes before it is worked out again.
const HIGH := 0.05
const TINT := Color(1.0, 0.68, 0.24)

var _made_for: Array = []


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := StandardMaterial3D.new()
	look.roughness = 1.0  # Lit like the ground, or it glares in the shade.
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = look


func show_near(world: World, feet: Vector3, wanted: bool) -> void:
	visible = wanted
	if not wanted:
		return
	var key := [feet.snappedf(AGAIN), world.land_epoch, world.ids().size()]
	if key == _made_for:
		return
	_made_for = key
	mesh = _make(world, (feet.snappedf(AGAIN)).round())


func _make(world: World, middle: Vector3) -> ArrayMesh:
	var space := get_world_3d().direct_space_state
	var wide := FAR * 2 + 1
	var high: PackedFloat32Array = []
	for z in wide:
		for x in wide:
			high.append(_ground(space, middle + Vector3(x - FAR, 0, z - FAR)))
	var ore: Dictionary = {}
	var bare: Dictionary = {}
	for z in wide - 1:
		for x in wide - 1:
			var corners := [high[z * wide + x], high[z * wide + x + 1], high[(z + 1) * wide + x], high[(z + 1) * wide + x + 1]]
			if corners.min() == -INF or corners.max() - corners.min() > 1.5:
				continue
			var at := middle + Vector3(x - FAR + 0.5, 0, z - FAR + 0.5)
			at.y = (corners[0] + corners[3]) / 2.0 + 0.5  # The middle of a miner that stands here.
			if can_dig(world, at):
				ore[Vector2i(x, z)] = true
			else:
				bare[Vector2i(x, z)] = true
	if ore.is_empty():
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(x: float, z: float, strong: float) -> void:
		var x0 := clampi(floori(x), 0, wide - 2)
		var z0 := clampi(floori(z), 0, wide - 2)
		var y := lerpf(lerpf(high[z0 * wide + x0], high[z0 * wide + x0 + 1], x - x0), lerpf(high[(z0 + 1) * wide + x0], high[(z0 + 1) * wide + x0 + 1], x - x0), z - z0)
		var fade := 1.0 - smoothstep(FAR * 0.6, FAR * 0.98, Vector2(x - FAR, z - FAR).length())
		tool.set_color(Color(TINT, strong * fade))
		tool.set_normal(Vector3.UP)
		tool.add_vertex(Vector3(middle.x + x - FAR, y + HIGH, middle.z + z - FAR))
	var quad := func(x0: float, z0: float, x1: float, z1: float, strong: float) -> void:
		for corner: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z0), Vector2(x1, z1), Vector2(x0, z1)]:
			put.call(corner.x, corner.y, strong)
	for cell: Vector2i in ore:
		quad.call(cell.x, cell.y, cell.x + 1, cell.y + 1, 0.22)
		# A line along the edge of the ore.
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + way
			if ore.has(next) or not bare.has(next):
				continue
			var from := Vector2(cell) + Vector2(maxi(way.x, 0), maxi(way.y, 0))
			var to := from + (Vector2(0, 1) if way.x != 0 else Vector2(1, 0))
			var inner := -Vector2(way) * 0.08
			quad.call(minf(from.x, to.x + inner.x), minf(from.y, to.y + inner.y), maxf(from.x, to.x + inner.x), maxf(from.y, to.y + inner.y), 0.75)
	return tool.commit()


## Is there ore left for a miner whose middle is here?
static func can_dig(world: World, at: Vector3) -> bool:
	var seam: Dictionary = world.seam_at(at)
	return not seam.is_empty() and (seam.endless or seam.left > 0)


## The ground below a spot, also in a tunnel. -INF where there is none, or something stands on it.
func _ground(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.2, at + Vector3.DOWN * 5.0)
	ray.hit_back_faces = false
	var hit := space.intersect_ray(ray)
	return hit.position.y if not hit.is_empty() and hit.collider.get_meta("tag", "") == "land" else -INF
