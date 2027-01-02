class_name GoblinEyes
## Eyelids. The models have open eyes sculpted on and no lids, so goblin.gdshader draws a lid over each eye
## while a goblin blinks. It finds the eyes by where they are on the body at rest, which the mesh carries along.

## For each body: the middle of each eye (x and y), and half its width and height.
const ABOUT := {
	"goblin": [Vector2(0.070, 1.171), Vector2(-0.073, 1.179), Vector2(0.023, 0.021)],
	"goblin_grumpy": [Vector2(0.043, 1.193), Vector2(-0.043, 1.193), Vector2(0.017, 0.012)],
	"goblin_scout": [Vector2(0.037, 1.167), Vector2(-0.035, 1.174), Vector2(0.018, 0.018)],
	"goblin_tinker": [Vector2(0.058, 1.153), Vector2(-0.057, 1.153), Vector2(0.022, 0.017)],
}
const BLINK := 0.17  # Seconds, shut and open again.
const FORMAT := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT


## Gives every point its place at rest, for the shader.
static func mark(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var places := PackedFloat32Array()
	places.resize(points.size() * 3)
	for v in points.size():
		for k in 3:
			places[v * 3 + k] = points[v][k]
	arrays[Mesh.ARRAY_CUSTOM0] = places


static func set_up(material: ShaderMaterial, kind: String) -> void:
	var about: Array = ABOUT[kind]
	material.set_shader_parameter("eye_a", about[0])
	material.set_shader_parameter("eye_b", about[1])
	material.set_shader_parameter("eye_size", about[2])


## How shut the lids are, `seconds` into a blink.
static func shut(seconds: float) -> float:
	return maxf(0.0, 1.0 - absf(seconds / BLINK * 2.0 - 1.0)) if seconds >= 0.0 else 0.0
