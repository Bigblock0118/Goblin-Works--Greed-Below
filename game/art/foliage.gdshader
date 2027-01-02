shader_type spatial;
render_mode cull_disabled;
// Wind-swayed cards of leaves and needles, cut out by a drawn spray.
// COLOR.r is branch flexibility (0 at trunk, 1 at outer tips).
// COLOR.g varies shading per card.

uniform sampler2D sprig : filter_linear_mipmap, repeat_disable;
uniform vec3 shade_color : source_color = vec3(0.11, 0.21, 0.09);
uniform vec3 lit_color : source_color = vec3(0.28, 0.39, 0.16);
uniform float scissor_cut = 0.5;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.45 + world_pos.x * 0.45 + world_pos.z * 0.38)
		+ sin(TIME * 2.8 + world_pos.y * 0.7 + world_pos.x * 1.1) * 0.35;
	float flex = COLOR.r * COLOR.r;
	VERTEX.x += gust * 0.055 * flex;
	VERTEX.z += gust * 0.025 * flex;
}

void fragment() {
	vec4 spray = texture(sprig, UV);
	// Far off, the small mips fade the needles away, so give them their weight back.
	vec2 spread = fwidth(UV * 256.0);
	ALPHA = spray.a * (1.0 + max(0.0, log2(max(spread.x, spread.y))) * 0.3);
	ALPHA_SCISSOR_THRESHOLD = scissor_cut;

	float sun_mix = clamp(COLOR.r * 0.4 + spray.r * 0.65, 0.0, 1.0);
	ALBEDO = mix(shade_color, lit_color, sun_mix) * mix(0.82, 1.16, COLOR.g);
	ROUGHNESS = 0.86;
	SPECULAR = 0.18;
	BACKLIGHT = vec3(0.10, 0.12, 0.04);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
