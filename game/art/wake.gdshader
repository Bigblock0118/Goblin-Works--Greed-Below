shader_type spatial;
// White water around a stone in a stream and trailing away behind it. UV.y runs downstream.
render_mode cull_disabled, depth_draw_never;

#include "res://art/haze.gdshaderinc"

uniform sampler2D waves : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 foam_color : source_color = vec3(0.46, 0.49, 0.49);

varying vec3 place;
varying vec2 metres;
varying float luck;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	metres = UV * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	luck = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.37, 0.11, 0.73)));
}

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	// The stone stands at a sixth of the way down. Two arms of foam part there and fade.
	float down = (UV.y - 0.10) / 0.90;
	float arm = mix(0.34, 0.78, sqrt(clamp(down, 0.0, 1.0)));
	float strong = smoothstep(0.42, 0.0, abs(across - arm)) * smoothstep(0.0, 0.12, down) * pow(1.0 - clamp(down, 0.0, 1.0), 1.4);
	// Broken water in between.
	strong += 0.55 * smoothstep(arm, arm * 0.4, across) * smoothstep(0.12, 0.3, down) * smoothstep(0.75, 0.25, down);
	float lace = texture(waves, metres * vec2(0.55, 0.38) + vec2(luck, luck * 3.1 - TIME * 0.55)).b;
	lace = lace * 0.6 + 0.6 * texture(waves, metres * vec2(1.1, 0.8) + vec2(luck * 5.0, -TIME * 0.95)).b;
	float foam = smoothstep(0.25, 0.70, strong * 1.25 + lace - 0.80) * smoothstep(0.0, 0.12, strong);
	vec4 air = haze_between(CAMERA_POSITION_WORLD, place, 1.0);
	ALBEDO = foam_color * (1.0 - air.a);
	EMISSION = air.rgb * air.a;
	ROUGHNESS = 0.7;
	SPECULAR = 0.1;
	ALPHA = foam * 0.8;
}
