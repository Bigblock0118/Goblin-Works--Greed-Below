shader_type spatial;
render_mode cull_disabled;
// Weathered goblin banner cloth with gentle wind ripple.

uniform sampler2D cloth_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint_color : source_color = vec3(0.58, 0.16, 0.13);

void vertex() {
	float hang = clamp(1.0 - UV.y, 0.0, 1.0);
	float wave = sin(TIME * 2.3 + UV.y * 5.2 + UV.x * 2.0) * 0.09 + sin(TIME * 4.1 + UV.x * 4.5) * 0.03;
	VERTEX.z += wave * hang * hang;
}

void fragment() {
	vec3 tex = texture(cloth_albedo, UV * vec2(1.4, 2.2)).rgb;
	// Subtle ochre heraldic stripe down the center.
	float stripe = smoothstep(0.11, 0.08, abs(UV.x - 0.5));
	vec3 dye = mix(tint_color, vec3(0.72, 0.56, 0.24), stripe * 0.85);
	ALBEDO = tex * dye * 1.45;
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
