shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, fog_disabled;
// Streams, falls and still pools. water.gd makes the shapes and says what UV, UV2 and COLOR hold.
// How much you see through it depends on how much water is in the way.

#include "res://art/haze.gdshaderinc"

uniform sampler2D waves : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 deep_color : source_color = vec3(0.045, 0.075, 0.072);
uniform vec3 shallow_color : source_color = vec3(0.13, 0.165, 0.145);
uniform vec3 foam_color : source_color = vec3(0.50, 0.53, 0.53);
uniform float speed = 1.3;  // Metres a second on the level.
uniform float glow = 0.0;  // Daylight caught in a fall, where no lamp or sun reaches it.
uniform float chop = 1.0;  // How rough running water is.
uniform float murk = 0.95;  // How quickly the bed is lost, for each metre of water.

varying vec3 place;
varying float falls;

void vertex() {
	falls = smoothstep(0.62, 0.9, COLOR.r);
	float lively = min(speed, 1.0) * (1.0 - falls);
	VERTEX.y += (sin(TIME * 2.6 + UV.y * 1.9 + UV.x * 1.3) + sin(TIME * 3.7 + UV.y * 3.1 - UV.x * 2.3)) * (0.008 + COLOR.r * 0.03) * lively;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// What lies behind the water, and how much water is in front of it.
	float depth = texture(depths, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 bed = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz;
	float through = depth > 0.0 ? distance(bed, place) : 50.0;
	// Straight down from the surface. On a slope above the eye, the bed behind is higher than the water.
	vec3 top = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	top *= top.y < 0.0 ? -1.0 : 1.0;
	float under = depth > 0.0 ? max(dot(place - bed, top), through * 0.25) : 50.0;

	// Two layers of waves that drift apart, and longer ones on fast water.
	float t = TIME * speed;
	float runs = smoothstep(0.1, 0.8, speed);
	vec2 at = vec2(UV.x, UV.y * mix(1.0, 0.72, runs));
	vec3 one = texture(waves, at * 0.37 + vec2(sin(TIME * 0.11) * 0.05, -t * 0.37)).rgb;
	vec3 two = texture(waves, at.yx * vec2(0.17, 0.21) + vec2(-t * 0.25, 0.37 + TIME * 0.011)).rgb;
	vec2 slope = (one.rg - 0.5) + (two.gr - 0.5);
	slope += (texture(waves, at * 0.83 + vec2(0.3, -t * 0.83)).rg - 0.5) * 0.7;
	// Far off, the waves are too small to see one by one: they only dull the mirror.
	float away = smoothstep(8.0, 70.0, length(VERTEX));
	float rough = (mix(0.045, 0.5, runs) * chop + COLOR.r * 0.7) * mix(1.0, 0.25, away);

	// Foam: a thin line where water meets anything, and streaks where it runs steep.
	float lace = one.b * 0.65 + two.b * 0.5;
	float touch = min(under * 1.4, through);
	float shore = smoothstep(mix(0.10, 0.34, runs), 0.0, touch) * smoothstep(0.14, 0.55, lace + 0.16 * sin(TIME * 1.1 + UV.y * 2.1));
	float rapids = smoothstep(1.05, 0.55, lace + 1.0 - smoothstep(0.16, 0.75, COLOR.r)) * smoothstep(0.24, 0.5, COLOR.r);
	rapids *= smoothstep(0.1, 0.5, lace);
	float foam = clamp(shore * mix(0.5, 0.85, runs) + rapids, 0.0, 1.0);

	float thick = 1.0 - exp(-through * murk);
	vec3 color = mix(shallow_color, deep_color, 1.0 - exp(-under * murk * 1.6));
	float solid = max(thick, foam * 0.9) * smoothstep(0.0, 0.05, touch);

	// A fall is torn into strands that stretch as they drop, thinnest at its sides.
	if (falls > 0.0) {
		float drop = TIME * mix(4.6, 5.9, COLOR.g);
		float side = COLOR.g * 0.37;
		float long_ones = texture(waves, vec2(UV.x * 0.42 + side, (UV.y - drop) * 0.045)).b;
		float short_ones = texture(waves, vec2(UV.x * 0.95 + side * 2.0, (UV.y - drop * 1.15) * 0.13)).b;
		float body = texture(waves, vec2(UV.x * 0.16 + side, (UV.y - drop * 0.8) * 0.02)).r;
		float strand = long_ones * 0.75 + short_ones * 0.45 + (body - 0.5) * 0.9;
		float middle = smoothstep(0.0, 0.26, min(UV2.x, 1.0 - UV2.x));
		float torn = smoothstep(0.06, 0.62, strand * 0.8 + middle * 0.62 - 0.42 - COLOR.g * 0.16);
		vec3 white = mix(shallow_color * 1.25, foam_color, smoothstep(0.05, 0.6, strand)) * 1.15;
		color = mix(color, white, falls);
		solid = mix(solid, torn * mix(0.88, 0.6, COLOR.g), falls);
		foam = mix(foam, 0.0, falls);
		rough = mix(rough, 0.7, falls);
	}

	// Falling drops catch the light from above as well.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, falls * 0.5));
	NORMAL_MAP = vec3(slope * 0.5 * rough + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	// Seen along the surface, water is a mirror.
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * (1.0 - falls);
	float calm = (1.0 - foam) * (1.0 - falls);

	// The valley's air is laid over solid things only, so the water carries its own.
	vec4 air = haze_between(CAMERA_POSITION_WORLD, place, 1.0);
	ALBEDO = mix(color, foam_color, foam) * (1.0 - air.a);
	EMISSION = air.rgb * air.a + color * glow * falls;
	ROUGHNESS = mix(0.65, mix(0.06, 0.24, runs) + away * 0.2, calm);
	SPECULAR = mix(0.5, 0.34, runs) * calm * (1.0 - air.a);
	solid = max(solid, smoothstep(34.0, 60.0, length(VERTEX)) * (1.0 - falls) * 0.9);
	ALPHA = max(mix(solid, max(solid, 0.9) * smoothstep(0.0, 0.05, touch), glance), air.a * smoothstep(0.0, 0.05, touch) * (1.0 - falls));
}
