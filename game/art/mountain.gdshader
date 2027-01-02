shader_type spatial;
render_mode cull_disabled, fog_disabled, diffuse_lambert;
// Far mountains: dark forest low down, bare rock above it, and snow where it can lie.
// The valley's air is laid over them afterwards, by mist.gdshader.

uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rock : source_color = vec3(0.34, 0.345, 0.35);
uniform vec3 wood : source_color = vec3(0.115, 0.145, 0.095);
uniform vec3 snow : source_color = vec3(0.80, 0.82, 0.85);

varying vec3 spot;
varying vec3 facing;

vec3 rough(vec2 uv) {
	return texture(rock_normal, uv).rgb * 2.0 - 1.0;
}

void vertex() {
	spot = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 up = normalize(facing);
	up *= sign(up.y + 0.0001);
	// Crags at two sizes, laid on from above and from the steeper side.
	bool east = abs(up.x) > abs(up.z);
	vec2 wall = east ? spot.zy : spot.xy;
	vec3 big = rough(spot.xz / 310.0) * up.y + rough(wall / 260.0) * (1.0 - up.y);
	vec3 small = rough(spot.xz / 74.0) * up.y + rough(wall / 62.0) * (1.0 - up.y);
	vec3 lean = east ? vec3(0.0, big.y + small.y * 0.7, big.x + small.x * 0.7) : vec3(big.x + small.x * 0.7, big.y + small.y * 0.7, 0.0);
	up = normalize(up + lean * 0.75);
	float speck = (texture(patches, spot.xz / 170.0).g - 0.85) + (texture(patches, spot.xz / 47.0).g - 0.85) * 0.6;
	float pale = dot(texture(rock_albedo, wall / 120.0).rgb, vec3(0.333));
	vec3 color = rock * mix(0.45, 1.35, smoothstep(0.05, 0.32, pale));
	float trees = (1.0 - smoothstep(150.0, 235.0, spot.y + speck * 420.0)) * smoothstep(0.35, 0.6, up.y);
	color = mix(color, wood * mix(0.65, 1.25, texture(patches, spot.xz / 23.0).r), trees);
	float cap = smoothstep(270.0, 420.0, spot.y + speck * 560.0) * smoothstep(0.50, 0.74, up.y);
	color = mix(color, snow, cap);
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
}
