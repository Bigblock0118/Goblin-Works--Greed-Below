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

// The average painted color of each part. goblin_body.gd has them for each body.
uniform vec3 skin_paint = vec3(0.206, 0.226, 0.073);
uniform vec3 hair_paint = vec3(0.062, 0.055, 0.033);
uniform vec3 leather_paint = vec3(0.071, 0.045, 0.027);
uniform vec3 shirt_paint = vec3(0.342, 0.291, 0.234);
uniform vec3 trousers_paint = vec3(0.102, 0.081, 0.053);

uniform float mouth_open = 0.0;  // GoblinMouth marks the triangles between the lips in UV2.

// A blink: how shut the lids are, and where GoblinEyes says the eyes are on the body at rest.
uniform float blink = 0.0;
uniform vec2 eye_a = vec2(0.0);
uniform vec2 eye_b = vec2(0.0);
uniform vec2 eye_size = vec2(0.0);
varying vec3 rest;

void vertex() {
	rest = CUSTOM0.xyz;
}

float brightness(vec3 color) {
	return dot(color, vec3(0.2126, 0.7152, 0.0722));
}

// Keeps the painted folds, warts and dirt, and some of the difference between green and pink skin.
vec3 recolor(vec3 painted, vec3 average, vec4 wanted, float amount) {
	vec3 flat_tint = wanted.rgb * brightness(painted) / brightness(average);
	vec3 varied_tint = wanted.rgb * painted / average;
	return mix(painted, mix(flat_tint, varied_tint, 0.3), amount * wanted.a);
}

// Colors reach this shader linear in Forward+ but sRGB in the Compatibility renderer. Match the averages to them.
vec3 paint(vec3 average) {
	return OUTPUT_IS_SRGB ? 1.055 * pow(average, vec3(1.0 / 2.4)) - 0.055 : average;
}

void fragment() {
	vec3 color = texture(albedo_map, UV).rgb;
	vec3 a = texture(mask_a, UV).rgb;
	vec3 b = texture(mask_b, UV).rgb;
	color = recolor(color, paint(skin_paint), skin, a.r);
	color = recolor(color, paint(hair_paint), hair, a.g);
	color = recolor(color, paint(leather_paint), leather, a.b);
	color = recolor(color, paint(shirt_paint), shirt, b.r);
	color = recolor(color, paint(trousers_paint), trousers, b.g);
	// A rounded opening, narrowing to the corners, with a little of each lip left showing.
	float down = UV2.x - 1.0;
	float round_off = sqrt(max(0.0, 1.0 - UV2.y * UV2.y));
	float inside = step(0.5, UV2.x) * smoothstep(0.0, 0.08, 0.46 * round_off - abs(down - 0.48));
	ALBEDO = mix(clamp(color, 0.0, 1.0), vec3(0.035, 0.006, 0.004), inside * smoothstep(0.05, 0.4, mouth_open));
	float lid = 0.0;
	if (blink > 0.0 && rest.z < -0.02) {
		vec2 from = abs(rest.x - eye_a.x) < abs(rest.x - eye_b.x) ? eye_a : eye_b;
		vec2 at = (rest.xy - from) / eye_size;
		// The upper lid comes down and the lower one rises a little, and they meet low on the eye.
		float upper = 1.0 - 1.45 * blink;
		float lower = -1.0 + 0.55 * blink;
		float covered = max(smoothstep(upper - 0.08, upper + 0.08, at.y), 1.0 - smoothstep(lower - 0.08, lower + 0.08, at.y));
		lid = (1.0 - smoothstep(0.95, 1.2, length(at))) * covered;
		vec3 skin_here = recolor(paint(skin_paint), paint(skin_paint), skin, 1.0);
		float lash = 1.0 - smoothstep(0.04, 0.22, abs(at.y - upper - 0.05 * at.x * at.x));
		ALBEDO = mix(ALBEDO, skin_here * (0.92 - 0.12 * dot(at, at)) * (1.0 - 0.65 * lash), lid);
	}
	vec3 orm = texture(orm_map, UV).rgb;
	ROUGHNESS = mix(orm.g, 0.7, lid);
	METALLIC = orm.b;
	NORMAL_MAP = mix(texture(normal_map, UV).rgb, vec3(0.5, 0.5, 1.0), lid);
}
