shader_type spatial;
// What a bark material in art/materials looks like, for a trunk that changes places with a picture.
#include "res://art/swap_in.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 scale = vec2(1.0);
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm : hint_roughness_g, filter_linear_mipmap_anisotropic, repeat_enable;

varying flat float left;  // Share of the real tree that shows.

void vertex() {
	left = share_left(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX);
	if (swapped_out(left)) {
		VERTEX = vec3(0.0);
	}
	UV *= scale;
}

void fragment() {
	if (swapped_grain(FRAGCOORD.xy, left)) {
		discard;
	}
	vec3 rough = texture(orm, UV).rgb;
	ALBEDO = texture(albedo, UV).rgb * tint;
	AO = rough.r;
	ROUGHNESS = rough.g;
	METALLIC = rough.b;
	NORMAL_MAP = texture(bumps, UV).rgb;
}
