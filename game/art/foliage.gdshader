shader_type spatial;
render_mode cull_disabled;
// Wind-swayed organic leaf and pine-needle bough cards.
// COLOR.r is branch flexibility (0 at trunk, 1 at outer tips).
// COLOR.g varies shading per card.

uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform vec3 shade_color : source_color = vec3(0.11, 0.21, 0.09);
uniform vec3 lit_color : source_color = vec3(0.28, 0.39, 0.16);
uniform float scissor_cut = 0.36;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.45 + world_pos.x * 0.45 + world_pos.z * 0.38)
		+ sin(TIME * 2.8 + world_pos.y * 0.7 + world_pos.x * 1.1) * 0.35;
	float flex = COLOR.r * COLOR.r;
	VERTEX.x += gust * 0.055 * flex;
	VERTEX.z += gust * 0.025 * flex;
}

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float radial = 1.0 - dot(centered, centered);
	float d = texture(patches, UV * 1.9 + vec2(COLOR.g * 3.7, COLOR.r * 2.1)).g;
	float leaf_mask = radial * 0.92 + (d - 0.52) * 0.95;
	ALPHA = leaf_mask;
	ALPHA_SCISSOR_THRESHOLD = scissor_cut;

	float sun_mix = clamp(COLOR.r * 0.55 + d * 0.45, 0.0, 1.0);
	ALBEDO = mix(shade_color, lit_color, sun_mix) * mix(0.84, 1.14, COLOR.g);
	ROUGHNESS = 0.86;
	SPECULAR = 0.18;
	BACKLIGHT = vec3(0.16, 0.20, 0.06);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
