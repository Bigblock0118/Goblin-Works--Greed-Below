shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Lays the valley's air over the finished picture, from how far off each thing is.
#include "res://art/haze.gdshaderinc"

uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D banks : filter_linear_mipmap, repeat_enable;
uniform vec2 drift;
uniform float even = 0.0;  // 1 when it lies everywhere the same, not in banks.

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depths, SCREEN_UV).r;
	if (depth <= 0.0) {
		discard;  // The sky has its own haze.
	}
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 at = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz;
	float bank = textureLod(banks, (at.xz + at.y * vec2(0.6, -0.4)) / 320.0 + drift, 4.0).r;
	float thick = mix(mix(0.45, 1.8, smoothstep(0.35, 0.7, bank)), 1.1, even);
	vec4 haze = haze_between(CAMERA_POSITION_WORLD, at, thick);
	ALBEDO = haze.rgb;
	ALPHA = haze.a;
}
