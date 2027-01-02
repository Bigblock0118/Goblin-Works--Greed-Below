shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The flame in a lantern and the old glass round it, in one draw. lanterns.gd makes the shapes:
//   glass  UV is metres across and up from the flame
//   flame  UV.x is 10 plus how tall the flame is in metres, UV.y runs from 0 at the wick to 1
#include "res://art/haze.gdshaderinc"

uniform vec3 heart : source_color = vec3(1.0, 0.84, 0.52);
uniform vec3 edge : source_color = vec3(1.0, 0.47, 0.06);
uniform vec3 glass : source_color = vec3(0.20, 0.17, 0.11);

varying vec3 place;
varying float flare;

void vertex() {
	flare = 0.0;
	if (UV.x > 5.0) {
		float tall = UV.x - 10.0;
		float t = TIME + dot(MODEL_MATRIX[3].xyz, vec3(3.1, 1.7, 2.3)) + VERTEX.x * 9.0;
		float free = UV.y * UV.y;
		flare = sin(t * 9.0) * 0.5 + sin(t * 14.3 + 1.0) * 0.3 + sin(t * 3.1) * 0.4;
		VERTEX.x += tall * free * 0.13 * (sin(t * 5.3) + 0.5 * sin(t * 11.7 + UV.y * 4.0));
		VERTEX.z += tall * free * 0.13 * (sin(t * 4.1 + 2.0) + 0.5 * sin(t * 12.9 + UV.y * 4.0));
		VERTEX.y += tall * free * 0.10 * flare;
	}
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	vec3 light;
	float solid;
	if (UV.x > 5.0) {
		float body = smoothstep(0.05, 0.75, facing) * mix(1.0, 0.35, UV.y * UV.y);
		float core = smoothstep(0.35, 0.95, facing) * (1.0 - 0.8 * UV.y);
		light = mix(edge * 1.3, heart * 3.0, core) * body;
		light = mix(light, vec3(0.10, 0.16, 0.42) * body, smoothstep(0.16, 0.0, UV.y) * 0.75);
		solid = body * 0.55;
	} else {
		// Lit from inside, sooty at the top, and with a sheen where it is seen along its face.
		float near = exp(-dot(UV, UV) * 420.0);
		float wide = exp(-dot(UV, UV) * 60.0);
		float soot = smoothstep(0.03, 0.13, UV.y);
		float sheen = pow(1.0 - facing, 3.0);
		solid = mix(0.13, 0.5, soot) + 0.25 * sheen;
		light = glass * 0.25 * solid;
		light += (edge * 0.15 * wide + mix(edge, heart, 0.3) * 0.42 * near) * mix(0.55, 1.0, facing) * (1.0 - 0.6 * soot);
	}
	// The valley's air is laid over solid things only, so clear ones carry their own.
	vec4 air = haze_between(CAMERA_POSITION_WORLD, place, 1.0);
	ALBEDO = light * (1.0 - air.a) + air.rgb * air.a * solid;
	ALPHA = solid;
}
