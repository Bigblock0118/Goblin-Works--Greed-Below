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
varying float hand;  // 0 off the hands, rising to 1 at the fingertips. -1 on a first-person sleeve.

void vertex() {
	rest = CUSTOM0.xyz;
	hand = CUSTOM0.w;
}

float speck(vec3 at) {
	vec3 cell = floor(at);
	vec3 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	float n[8];
	for (int i = 0; i < 8; i++) {
		vec3 corner = cell + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		n[i] = fract(sin(dot(corner, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	}
	return mix(mix(mix(n[0], n[1], f.x), mix(n[2], n[3], f.x), f.y), mix(mix(n[4], n[5], f.x), mix(n[6], n[7], f.x), f.y), f.z);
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
	// Grime in patches, thickest on the hands, which also have creased knuckles and dark, dirty nails.
	float grain = speck(rest * 75.0) * 0.55 + speck(rest * 260.0) * 0.45;
	float on_hand = step(0.01, hand);
	float grime = smoothstep(0.46, 0.68, grain) * mix(0.14, 0.52, on_hand) * a.r;
	color *= vec3(1.0) - grime * vec3(0.75, 1.0, 1.15);
	// A sleeve is coarse weave, stained and darker than new cloth.
	float cloth = step(hand, -0.5);
	float weave = speck(rest * 420.0);
	float stain = speck(rest * 38.0);
	color *= mix(1.0, 0.42 + 0.22 * weave + 0.2 * stain, cloth);
	color *= vec3(1.0) - cloth * smoothstep(0.5, 0.8, grain) * vec3(0.25, 0.32, 0.4);
	float knuckles = max(exp(-pow((hand - 0.42) / 0.07, 2.0)), exp(-pow((hand - 0.66) / 0.055, 2.0))) * on_hand * a.r;
	color *= vec3(1.0) - knuckles * vec3(0.28, 0.5, 0.5);
	float nail = smoothstep(0.77, 0.82, hand) * a.r;
	color *= 1.0 - 0.16 * on_hand * a.r;  // Working hands are darker than faces.
	color = mix(color, vec3(0.075, 0.055, 0.03) * (0.7 + 0.6 * grain), nail * 0.85);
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
	// Skin is dull and uneven, not waxy.
	float dull = clamp(max(orm.g, 0.72) + (grain - 0.5) * 0.35, 0.0, 1.0);
	ROUGHNESS = mix(mix(mix(mix(orm.g, dull, a.r), 0.4, nail), 0.7, lid), 0.95, cloth);
	METALLIC = orm.b * (1.0 - a.r);
	SPECULAR = mix(0.5, 0.25, a.r);
	NORMAL_MAP = mix(texture(normal_map, UV).rgb, vec3(0.5, 0.5, 1.0), lid);
}
