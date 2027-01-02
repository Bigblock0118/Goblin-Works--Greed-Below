shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, fog_disabled;
// A brisk, silty hill brook and its falls.
// COLOR.r carries foam intensity (high at waterfall crest, cascade, and plunge pool).

#include "res://art/haze.gdshaderinc"

uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.065, 0.125, 0.115);
uniform vec3 shallow_color : source_color = vec3(0.19, 0.29, 0.26);
uniform vec3 foam_color : source_color = vec3(0.58, 0.62, 0.62);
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

	float edge_foam = smoothstep(0.08, 0.0, min(UV.x, 1.0 - UV.x)) * smoothstep(0.55, 0.85, churn);
	float rapid_foam = smoothstep(0.95, 1.07, churn) * (0.10 + COLOR.r * 0.9);
	float still = 1.0 - smoothstep(0.05, 0.3, flow_speed);
	// White water only where it falls, broken into strands.
	float strand = texture(patches, vec2(UV.x * 5.0, UV.y * 0.35 - t * 1.3)).g;
	float cascade_foam = smoothstep(0.25, 0.9, COLOR.r) * (0.35 + smoothstep(0.74, 0.95, strand) * 0.65);
	float foam = clamp(max(max(edge_foam * 0.6, rapid_foam), cascade_foam), 0.0, 1.0);

	vec3 water_col = mix(deep_color, shallow_color, smoothstep(0.35, 0.88, churn));
	ALBEDO = mix(water_col, foam_color * 0.72, foam);
	ALPHA = mix(0.76, 0.92, foam);
	// The falls are ragged, with rock showing between the strands.
	float falling = smoothstep(0.7, 0.95, COLOR.r);
	float ragged = smoothstep(0.0, 0.3, min(UV.x, 1.0 - UV.x) + (strand - 0.85) * 1.2);
	ALPHA *= mix(1.0, ragged * mix(0.45, 1.0, smoothstep(0.74, 0.92, strand)), falling);
	ROUGHNESS = mix(mix(0.24, 0.09, still), 0.6, foam);
	SPECULAR = mix(mix(0.16, 0.5, still), 0.1, foam);
	// Subtle animated ripple perturbation for afternoon sun glints.
	vec2 grad = vec2(
		texture(patches, uv1 + vec2(0.03, 0.0)).g - n1,
		texture(patches, uv2 + vec2(0.0, 0.03)).g - n2
	);
	NORMAL = normalize(NORMAL + vec3(grad.x, 0.0, grad.y) * mix(mix(0.85, 0.10, still), 0.25, foam));
	// The valley's air is laid over solid things only, so the water carries its own.
	vec3 place = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 air = haze_between(CAMERA_POSITION_WORLD, place, 1.0);
	EMISSION = air.rgb * air.a;
	ALBEDO *= (1.0 - air.a) * mix(1.0, 0.45, still);
	ALPHA = max(ALPHA, air.a);
}
