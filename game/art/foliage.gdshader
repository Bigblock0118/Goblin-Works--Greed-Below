shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Sprays of needles and leaves, cut out by their outline and moved by the wind.
// COLOR.r is how far a point bends, COLOR.g varies the tone from spray to spray, and COLOR.b is
// how deep inside the crown it lies.
#include "res://art/wind.gdshaderinc"
#include "res://art/grow_in.gdshaderinc"
#include "res://art/swap_in.gdshaderinc"

uniform sampler2D spray : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 1.0;
uniform float frost = 0.0;  // Snow lying on the sprays.

varying flat float left;  // Share of the real tree that shows.

void vertex() {
	left = share_left(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX);
	if (swapped_out(left)) {
		VERTEX = vec3(0.0);
	}
	VERTEX *= grown(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += blown(MODEL_MATRIX, at, 0.10 * COLOR.r * COLOR.r * sway, COLOR.g);
}

void fragment() {
	if (swapped_grain(FRAGCOORD.xy, left)) {
		discard;
	}
	vec4 leaf = texture(spray, UV);
	// Far off, the small mips fade thin needles away, so give them their weight back.
	vec2 spread = fwidth(UV * vec2(textureSize(spray, 0)));
	ALPHA = leaf.a * (1.0 + max(0.0, log2(max(spread.x, spread.y))) * 0.25);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	float deep = COLOR.b;
	ALBEDO = leaf.rgb * tint * mix(0.80, 1.15, COLOR.g) * mix(1.0, 0.5, deep);
	ALBEDO = mix(ALBEDO, vec3(0.34, 0.38, 0.43), frost * smoothstep(0.25, 0.6, COLOR.g * 0.5 + leaf.g * 1.2) * (1.0 - deep * 0.7));
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.6;  // How far the light wraps around a spray.
	// A little sun comes through the young tips.
	SPECULAR = 0.0;
	BACKLIGHT = leaf.rgb * tint * 0.35 * (1.0 - deep);
	AO = 1.0 - deep * 0.4;
	AO_LIGHT_AFFECT = 0.2;
	// Both sides of a spray are lit as the outside of the crown.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
