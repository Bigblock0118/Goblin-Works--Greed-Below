shader_type spatial;
// The rat has no bones, so its legs and tail are moved here. Its head points along +Z and its
// feet stand at y = 0, as the model came.

uniform sampler2D albedo : source_color, filter_linear_mipmap;
uniform sampler2D normals : hint_normal, filter_linear_mipmap;
uniform float gait = 0.0; // 0 sitting, 1 scurrying.
uniform float phase = 0.0;

void vertex() {
	// Legs swing in diagonal pairs.
	float leg = 1.0 - smoothstep(0.004, 0.013, VERTEX.y);
	float pair = (VERTEX.z > -0.006 ? 0.0 : PI) + (VERTEX.x > 0.0 ? 0.0 : PI);
	float swing = sin(phase + pair) * gait * leg;
	VERTEX.z += swing * 0.006;
	VERTEX.y += max(cos(phase + pair), 0.0) * gait * leg * 0.004;
	// The tail sweeps, more towards its tip.
	float tail = max(-0.032 - VERTEX.z, 0.0);
	VERTEX.x += sin(TIME * (2.5 + gait * 9.0) + VERTEX.z * 55.0) * tail * (0.12 + gait * 0.1);
	// The body bobs as it runs, and the nose works as it sits.
	VERTEX.y += abs(sin(phase)) * gait * 0.002 * (1.0 - leg);
	VERTEX.y += sin(TIME * 16.0) * (1.0 - gait) * 0.0012 * smoothstep(0.022, 0.04, VERTEX.z);
}

void fragment() {
	ALBEDO = texture(albedo, UV).rgb;
	NORMAL_MAP = texture(normals, UV).rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
}
