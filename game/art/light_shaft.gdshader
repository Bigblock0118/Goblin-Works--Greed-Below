shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A shaft of light through dusty air. UV.x runs around it, UV.y from the crack (0) to the ground (1).

uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(1.0, 0.80, 0.52);
uniform float strength = 1.0;

void fragment() {
	// Thickest where the eye looks through the middle, gone at the outline.
	float middle = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float streaks = mix(0.55, 1.0, texture(patches, vec2(UV.x * 2.0, UV.y * 0.06 + TIME * 0.006)).g);
	float dust = mix(0.7, 1.0, texture(patches, vec2(UV.x - TIME * 0.011, UV.y * 0.7 - TIME * 0.02)).g);
	float ends = smoothstep(0.0, 0.05, UV.y) * mix(1.0, 0.12, smoothstep(0.15, 1.0, UV.y));
	ALBEDO = color * middle * streaks * dust * ends * strength * 0.34;
}
