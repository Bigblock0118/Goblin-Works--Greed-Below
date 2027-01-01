shader_type spatial;
// The goblin's own textures, with its skin, hair and clothes recolored where the masks say.
// The masks come from art/goblin/make_masks.py.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_a : filter_linear_mipmap;
uniform sampler2D mask_b : filter_linear_mipmap;

// Each color's alpha is how far to move from the painted color: 0 leaves it as it is.
uniform vec4 skin : source_color = vec4(0.0);
uniform vec4 hair : source_color = vec4(0.0);
uniform vec4 leather : source_color = vec4(0.0);
uniform vec4 shirt : source_color = vec4(0.0);
uniform vec4 trousers : source_color = vec4(0.0);

// The average painted color of each part, printed by make_masks.py.
const vec3 SKIN = vec3(0.206, 0.226, 0.073);
const vec3 HAIR = vec3(0.062, 0.055, 0.033);
const vec3 LEATHER = vec3(0.071, 0.045, 0.027);
const vec3 SHIRT = vec3(0.342, 0.291, 0.234);
const vec3 TROUSERS = vec3(0.102, 0.081, 0.053);

float brightness(vec3 color) {
	return dot(color, vec3(0.2126, 0.7152, 0.0722));
}

// Keeps the painted folds, warts and dirt, and some of the difference between green and pink skin.
vec3 recolor(vec3 painted, vec3 average, vec4 wanted, float amount) {
	vec3 flat_tint = wanted.rgb * brightness(painted) / brightness(average);
	vec3 varied_tint = wanted.rgb * painted / average;
	return mix(painted, mix(flat_tint, varied_tint, 0.3), amount * wanted.a);
}

void fragment() {
	vec3 color = texture(albedo_map, UV).rgb;
	vec3 a = texture(mask_a, UV).rgb;
	vec3 b = texture(mask_b, UV).rgb;
	color = recolor(color, SKIN, skin, a.r);
	color = recolor(color, HAIR, hair, a.g);
	color = recolor(color, LEATHER, leather, a.b);
	color = recolor(color, SHIRT, shirt, b.r);
	color = recolor(color, TROUSERS, trousers, b.g);
	ALBEDO = clamp(color, 0.0, 1.0);
	vec3 orm = texture(orm_map, UV).rgb;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
