shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Grass blades. Red is how far up the blade, green tells blades apart, and blue is how dry it is.
#include "res://art/wind.gdshaderinc"
#include "res://art/grow_in.gdshaderinc"

uniform vec3 root : source_color = vec3(0.085, 0.100, 0.045);
uniform vec3 tip : source_color = vec3(0.245, 0.265, 0.120);
uniform vec3 dry : source_color = vec3(0.40, 0.34, 0.20);
uniform float bend = 0.08;  // Meters that a tip gives in a full gust.
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;

varying vec2 soil;

void vertex() {
	VERTEX *= grown(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += blown(MODEL_MATRIX, at, bend * COLOR.r * COLOR.r, COLOR.g);
	// The same two patterns that tint the turf below, so that blades and ground change together.
	soil = vec2(textureLod(patches, at.zx / 41.0, 1.0).g, textureLod(patches, at.xz / 5.3, 1.0).g);
}

void fragment() {
	vec3 color = mix(root, tip, COLOR.r * (0.7 + 0.3 * COLOR.r));
	float green = smoothstep(0.76, 0.94, soil.x);
	color *= mix(vec3(1.10, 0.98, 0.86), vec3(0.84, 1.0, 0.80), green);
	// Dead blades stand among the live ones, more of them where the turf is thin.
	float dead = clamp(COLOR.b + smoothstep(0.80, 1.0, COLOR.g + (0.85 - soil.y) * 1.5) * 0.7, 0.0, 1.0);
	color = mix(color, dry * mix(0.35, 1.0, COLOR.r), dead * 0.8);
	ALBEDO = color * mix(0.72, 1.16, fract(COLOR.g * 7.3));
	ROUGHNESS = 0.5;  // How far light wraps around a blade.
	SPECULAR = 0.0;
	BACKLIGHT = color * 0.45 * COLOR.r;
	AO = mix(0.6, 1.0, smoothstep(0.0, 0.55, COLOR.r));
	AO_LIGHT_AFFECT = 0.35;
	// Light both faces alike, as if leaning to the sky.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
