shader_type spatial;
render_mode cull_disabled;
// Weathered goblin banner cloth with gentle wind ripple.

uniform sampler2D cloth_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint_color : source_color = vec3(0.29, 0.13, 0.11);

void vertex() {
	float hang = clamp(1.0 - UV.y, 0.0, 1.0);
	float wave = sin(TIME * 2.3 + UV.y * 5.2 + UV.x * 2.0) * 0.09 + sin(TIME * 4.1 + UV.x * 4.5) * 0.03;
	VERTEX.z += wave * hang * hang;
}

void fragment() {
	vec3 tex = texture(cloth_albedo, UV * vec2(1.4, 2.2)).rgb;
	// The works' mark: a pale, worn cog.
	vec2 mid = (UV - vec2(0.5, 0.42)) * vec2(1.0, 1.7);
	float far = length(mid);
	float teeth = step(0.0, cos(atan(mid.y, mid.x) * 8.0)) * 0.06;
	float cog = smoothstep(0.015, -0.015, far - 0.24 - teeth) * smoothstep(-0.015, 0.015, far - 0.11);
	vec3 dye = mix(tint_color, vec3(0.50, 0.43, 0.31), cog * mix(0.5, 0.85, tex.r));
	// Faded unevenly and grimed along the hem.
	float fade = texture(cloth_albedo, UV * 0.23 + vec2(0.4)).r;
	ALBEDO = tex * dye * mix(0.85, 1.15, fade) * mix(1.0, 0.65, smoothstep(0.72, 1.0, UV.y));
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
