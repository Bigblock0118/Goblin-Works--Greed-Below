class_name HotPools
## The Steamfields' hot pools: bowls of milky water on ledges, one under another, that steam.
## They are bowls and not streams, so no waterwheel turns in them.

const Geo := preload("res://geo.gd")
## Each pool's x, how high the ground stands around it, its z, and how far it reaches.
const POOLS := [
	Vector4(-309, 12.4, 391, 6.5), Vector4(-294, 10.2, 399, 5.0), Vector4(-278, 8.6, 393, 7.0), Vector4(-262, 6.2, 401, 5.5),
	Vector4(-246, 3.0, 395, 4.5), Vector4(-220, 0.2, 406, 10.0), Vector4(-330, 12.5, 334, 5.0), Vector4(-258, 8.3, 346, 4.5), Vector4(-196, 3.6, 424, 5.5),
]
const DEEP := 1.1


## Level ground for each to lie in.
static func ledges() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pool: Vector4 in POOLS:
		var side := Vector3(pool.w * 0.4, 0, pool.w * 0.25)
		var middle := Vector3(pool.x, pool.y, pool.z)
		out.append({"from": middle - side, "to": middle + side, "width": pool.w * 2.0 + 2.0, "tall": 0.0, "way": Geo.Way.GUIDE})
	return out


static func bowls() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pool: Vector4 in POOLS:
		var half := Vector3(pool.w, 0, pool.w * 0.8)
		var middle := Vector3(pool.x, pool.y, pool.z)
		out.append(Geo._block(middle - half - Vector3.UP * DEEP, middle + half + Vector3.UP * 4.0, Geo.Soil.ROCK, 0.5, pool.w * 0.7, 1.2))
	return out


static func build(holder: Node3D, flowing: ShaderMaterial) -> void:
	var look: ShaderMaterial = flowing.duplicate()
	look.set_shader_parameter("flow_speed", 0.05)
	look.set_shader_parameter("deep_color", Color(0.15, 0.28, 0.27))
	look.set_shader_parameter("shallow_color", Color(0.33, 0.41, 0.34))
	look.set_shader_parameter("foam_color", Color(0.45, 0.46, 0.38))
	for pool: Vector4 in POOLS:
		var water := MeshInstance3D.new()
		water.mesh = _disc(pool.w * 1.12, pool.w * 0.92)
		water.material_override = look
		water.position = Vector3(pool.x, pool.y - 0.32, pool.z)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.visibility_range_end = 320.0
		holder.add_child(water)
		var steam := SiteFx.mist(water.position + Vector3.UP * 0.6, 6 + int(pool.w))
		steam.visibility_range_end = 110.0
		holder.add_child(steam)


static func _disc(wide: float, deep: float) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 20:
		for at: Vector2 in [Vector2.ZERO, Vector2.from_angle(i * TAU / 20.0), Vector2.from_angle((i + 1) * TAU / 20.0)]:
			tool.set_color(Color.BLACK)
			# Across stays clear of 0 and 1, where running water foams against its banks.
			tool.set_uv(Vector2(0.5 + at.x * 0.3, at.y * deep * 0.11))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(at.x * wide, 0, at.y * deep))
	return tool.commit()
