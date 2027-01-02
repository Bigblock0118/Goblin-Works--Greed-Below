shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Tufts of grass for the middle distance, colored like the blades of grass.gdshader that take over
// nearby. INSTANCE_CUSTOM tints them for their biome.
uniform vec3 root : source_color = vec3(0.105, 0.118, 0.055);
uniform vec3 tip : source_color = vec3(0.315, 0.325, 0.165);
uniform vec3 dry : source_color = vec3(0.40, 0.34, 0.20);
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform float seen_from = 43.0;  // Metres from the eye at which the near grass ends.
uniform float seen_to = 150.0;  // And at which the last of these is gone.

varying vec3 tint;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float luck = fract(sin(dot(foot.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float off = distance(foot, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	VERTEX *= smoothstep(seen_from - 11.0, seen_from - 2.0, off - 4.0 * luck) * (1.0 - smoothstep(seen_to - 50.0, seen_to, off + 25.0 * luck));
	// The same pattern that tints the turf below.
	float green = smoothstep(0.76, 0.94, textureLod(patches, foot.zx / 41.0, 1.0).g);
	float dead = smoothstep(0.80, 1.0, COLOR.g + (0.85 - textureLod(patches, foot.xz / 5.3, 1.0).g) * 1.5) * 0.7;
	vec3 color = mix(root, tip, COLOR.r) * mix(vec3(1.10, 0.98, 0.86), vec3(0.84, 1.0, 0.80), green);
	tint = mix(color, dry * mix(0.35, 1.0, COLOR.r), dead * 0.8) * mix(0.72, 1.16, fract(COLOR.g * 7.3)) * INSTANCE_CUSTOM.rgb;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.5;  // How far light wraps around a blade.
	SPECULAR = 0.0;
	BACKLIGHT = tint * 0.45 * COLOR.r;
	AO = mix(0.6, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
