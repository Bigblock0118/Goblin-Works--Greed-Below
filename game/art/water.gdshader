shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
// Animated turquoise rushing river & foaming waterfall shader.
// COLOR.r carries foam intensity (high at waterfall crest, cascade, and plunge pool).

uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.08, 0.33, 0.36);
uniform vec3 shallow_color : source_color = vec3(0.18, 0.56, 0.58);
uniform vec3 foam_color : source_color = vec3(0.90, 0.95, 0.96);
uniform float flow_speed = 0.65;

void vertex() {
	float ripple = sin(TIME * 3.8 + UV.y * 14.0 + UV.x * 7.0) * 0.025;
	float crest = COLOR.r * sin(TIME * 7.5 + UV.y * 22.0 + UV.x * 11.0) * 0.03;
	VERTEX.y += (ripple + crest) * (1.0 - COLOR.r * 0.65);
}

void fragment() {
	float t = TIME * flow_speed;
	vec2 uv1 = vec2(UV.x * 1.6, UV.y * 0.85 - t);
	vec2 uv2 = vec2(UV.x * 2.9 + sin(TIME * 0.7 + UV.y * 3.0) * 0.08, UV.y * 1.75 - t * 1.45);
	float n1 = texture(patches, uv1).g;
	float n2 = texture(patches, uv2).g;
	float churn = clamp((n1 * 0.58 + n2 * 0.52), 0.0, 1.0);

	float edge_foam = smoothstep(0.22, 0.0, min(UV.x, 1.0 - UV.x));
	float rapid_foam = smoothstep(0.76, 0.96, churn) * 0.75;
	float cascade_foam = COLOR.r * (0.68 + churn * 0.38);
	float foam = clamp(max(max(edge_foam * 0.85, rapid_foam), cascade_foam), 0.0, 1.0);

	vec3 water_col = mix(deep_color, shallow_color, smoothstep(0.35, 0.88, churn));
	ALBEDO = mix(water_col, foam_color, foam);
	ALPHA = mix(0.84, 0.95, foam);
	ROUGHNESS = mix(0.08, 0.55, foam);
	SPECULAR = 0.75;
	// Subtle animated ripple perturbation for afternoon sun glints.
	vec2 grad = vec2(
		texture(patches, uv1 + vec2(0.03, 0.0)).g - n1,
		texture(patches, uv2 + vec2(0.0, 0.03)).g - n2
	);
	NORMAL = normalize(NORMAL + vec3(grad.x, 0.0, grad.y) * mix(0.85, 0.25, foam));
}
