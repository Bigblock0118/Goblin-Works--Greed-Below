shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Bushes from up close to far off. COLOR is as in foliage.gdshader. INSTANCE_CUSTOM is the color of
// the leaves, and how much snow lies on them.
#include "res://art/wind.gdshaderinc"

uniform sampler2D spray : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float seen_to = 300.0;  // Metres from the eye at which the last of them is gone.
uniform float lower = 0.4;  // How much lower the far land is drawn than the land nearby.

varying vec4 own;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float luck = fract(sin(dot(foot.xz, vec2(12.9898, 78.233))) * 43758.5453);
	own = INSTANCE_CUSTOM;
	own.rgb *= 0.82 + 0.36 * luck;
	VERTEX += blown(MODEL_MATRIX, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, 0.05 * COLOR.r, COLOR.g);
	// Each shrinks away by itself, a little sooner or later than the next.
	float off = distance(foot, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	VERTEX *= 1.0 - smoothstep(seen_to - 70.0, seen_to, off + 25.0 * luck);
	VERTEX.y -= lower * smoothstep(34.0, 50.0, off) / length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	vec4 leaf = texture(spray, UV);
	// Far off, the small mips fade thin leaves away, so give them their weight back.
	vec2 spread = fwidth(UV * vec2(textureSize(spray, 0)));
	ALPHA = leaf.a * (1.0 + max(0.0, log2(max(spread.x, spread.y))) * 0.25);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	float deep = COLOR.b;
	vec3 color = leaf.rgb * own.rgb * mix(0.78, 1.18, COLOR.g) * mix(1.0, 0.45, deep);
	ALBEDO = mix(color, vec3(0.34, 0.38, 0.43), own.a * smoothstep(0.25, 0.6, COLOR.g * 0.5 + leaf.g * 1.2) * (1.0 - deep * 0.7));
	ROUGHNESS = 0.6;  // How far the light wraps around a spray.
	SPECULAR = 0.0;
	BACKLIGHT = color * 0.35 * (1.0 - deep);
	AO = 1.0 - deep * 0.5;
	AO_LIGHT_AFFECT = 0.25;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
