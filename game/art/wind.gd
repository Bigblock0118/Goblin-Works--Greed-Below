class_name Wind
## One wind for the whole valley. Grass, trees and drifting leaves all follow it. The shaders read it
## from the global `wind`: direction in x and y, strength in z, and how far it has blown in w.

## Which way it blows, over x and z.
static var direction := Vector2(0.86, 0.51)
## About 0.3 is a calm breeze and 1 is a full gust.
static var strength := 0.4
static var blown := 0.0


## Moves the wind along. The gusts come and go without a beat that anyone could count.
static func blow(delta: float, time: float) -> void:
	var gust := maxf(0.0, sin(time * 0.21) * 0.5 + sin(time * 0.37 + 1.3) * 0.35 + sin(time * 0.083 + 4.0) * 0.4)
	strength = 0.3 + 0.7 * smoothstep(0.1, 1.0, gust) + 0.25 * Weather.much(Weather.Kind.RAIN)
	direction = Vector2.from_angle(0.53 + sin(time * 0.031) * 0.35)
	blown = fposmod(blown + delta * (0.6 + strength), 3600.0)
	RenderingServer.global_shader_parameter_set("wind", Vector4(direction.x, direction.y, strength, blown))
