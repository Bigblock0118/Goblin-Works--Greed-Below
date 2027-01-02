shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, fog_disabled;
// Streams, falls and still pools. water.gd makes the shapes and says what UV, UV2 and COLOR hold.
// The bed is seen bent through the water and fades with depth. The banks are mirrored in it.

#include "res://art/haze.gdshaderinc"

uniform sampler2D waves : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 deep_color : source_color = vec3(0.045, 0.075, 0.072);
uniform vec3 shallow_color : source_color = vec3(0.13, 0.165, 0.145);
uniform vec3 foam_color : source_color = vec3(0.50, 0.53, 0.53);
uniform float speed = 1.3;  // Metres a second on the level.
uniform float glow = 0.0;  // Daylight caught in a fall, where no lamp or sun reaches it.
uniform float chop = 1.0;  // How rough running water is.
uniform float murk = 0.95;  // How quickly the bed is lost, for each metre of water.
uniform int mirror_steps = 22;  // How far reflections are looked for. None at 0.
// Rings that somebody in the water sends out: where (x and z), seconds old, and how strong.
uniform vec4 rings[10];
uniform int ring_count = 0;
uniform float arms_reach = 0.0;  // Anything nearer to the eye than this is what the swimmer holds, and stays dry.

varying vec3 place;
varying float falls;

void vertex() {
	falls = smoothstep(0.62, 0.9, COLOR.r);
	float lively = min(speed, 1.0) * (1.0 - falls);
	VERTEX.y += (sin(TIME * 2.6 + UV.y * 1.9 + UV.x * 1.3) + sin(TIME * 3.7 + UV.y * 3.1 - UV.x * 2.3)) * (0.008 + COLOR.r * 0.03) * lively;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 spot_at(vec2 uv, float depth, mat4 unproject) {
	vec4 at = unproject * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return at.xyz / at.w;
}

void fragment() {
	float away = length(VERTEX);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 flat_normal = NORMAL * (dot(NORMAL, up) < 0.0 && falls < 0.5 ? -1.0 : 1.0);

	// What lies behind the water, and how much water is in front of it.
	float depth = texture(depths, SCREEN_UV).r;
	vec3 bed = depth > 0.0 ? spot_at(SCREEN_UV, depth, INV_PROJECTION_MATRIX) : VERTEX * 20.0;
	float through = min(distance(bed, VERTEX), 50.0);
	// Straight down from the surface. On a slope above the eye, the bed behind is higher than the water.
	float under = depth > 0.0 ? max(dot(VERTEX - bed, flat_normal), through * 0.25) : 50.0;
	float touch = min(under * 1.4, through);

	// Waves of four sizes drift apart. The small ones only show from near by.
	float t = TIME * speed;
	float runs = smoothstep(0.1, 0.8, speed);
	vec2 at = vec2(UV.x, UV.y * mix(1.0, 0.72, runs));
	vec3 one = texture(waves, at * 0.37 + vec2(sin(TIME * 0.11) * 0.05, -t * 0.37)).rgb;
	vec3 two = texture(waves, at.yx * vec2(0.17, 0.21) + vec2(-t * 0.25, 0.37 + TIME * 0.011)).rgb;
	vec3 three = texture(waves, at * 0.93 + vec2(0.3, -t * 1.05)).rgb;
	vec3 four = texture(waves, at.yx * vec2(1.9, 2.3) + vec2(-t * 2.3, 0.6)).rgb;
	float near = smoothstep(16.0, 2.0, away);
	vec2 slope = (one.rg - 0.5) * 0.9 + (two.gr - 0.5) + (three.rg - 0.5) * 0.9 + (four.gr - 0.5) * 0.6 * near;
	// Some stretches lie smooth and others are ruffled.
	float ruffled = mix(0.45, 1.35, smoothstep(0.30, 0.68, texture(waves, place.xz * 0.023 + vec2(0.0, TIME * 0.004)).r));
	float far = smoothstep(5.0, 45.0, away);
	float rough = (mix(0.05, 0.34, runs) * chop * ruffled + COLOR.r * 0.55) * mix(1.0, 0.2, far);
	slope *= rough;

	// Rings from feet and things that fall in.
	float stirred = 0.0;
	vec2 pushed = vec2(0.0);
	for (int i = 0; i < ring_count; i++) {
		vec2 from = place.xz - rings[i].xy;
		float off = length(from);
		float wide = 0.10 + rings[i].z * 0.11;
		float part = (off - 0.18 - rings[i].z * 0.95) / wide;
		if (abs(part) < 4.0) {
			float strong = rings[i].w * exp(-rings[i].z * 1.5) * exp(-part * part * 0.35);
			pushed += from / max(off, 0.05) * sin(part * 2.6) * strong;
			stirred += strong * smoothstep(0.9, 0.0, rings[i].z);
		}
	}
	vec3 normal = normalize(flat_normal + (TANGENT * slope.x + BINORMAL * slope.y) * (1.0 - falls)
			+ (VIEW_MATRIX * vec4(pushed.x, 0.0, pushed.y, 0.0)).xyz * 1.1);

	// Foam is fine froth that gathers where water meets anything, and where it runs steep.
	float froth = one.b * 0.38 + three.b * 0.40 + mix(0.5, four.b, near) * 0.34;
	float lace = one.b * 0.55 + two.b * 0.55;
	float white = smoothstep(0.22, 0.62, COLOR.r) * (1.0 - smoothstep(0.62, 0.9, COLOR.r) * 0.3);
	float rim = smoothstep(mix(0.05, 0.26, runs), 0.0, touch) * (0.55 + 0.45 * sin(TIME * 1.1 + UV.y * 2.1 + lace * 5.0));
	float gather = white * 0.62 + rim * mix(0.30, 0.62, runs) + stirred * 0.30;
	float heap = froth + lace * 0.35;
	// Thin froth lets the water through, and only the thickest is white.
	float foam = (smoothstep(0.99 - gather, 1.24 - gather, heap) * 0.5 + smoothstep(1.06 - gather, 1.42 - gather, heap) * 0.45) * smoothstep(0.0, 0.1, gather);
	float bubbles = smoothstep(0.5, 1.3, heap * 0.6 + gather) * white;

	// Look for what the surface mirrors, along the way the light takes from it.
	float facing = clamp(dot(normal, VIEW), 0.0, 1.0);
	float mirror = (0.02 + 0.98 * pow(1.0 - facing, 5.0) / (1.0 + rough * 1.6)) * (1.0 - foam) * (1.0 - falls);
	vec3 calm_normal = normalize(mix(flat_normal, normal, mix(0.5, 0.25, far)));
	vec3 way = reflect(-VIEW, calm_normal);
	vec3 way_up = (INV_VIEW_MATRIX * vec4(way, 0.0)).xyz;
	float found = 0.0;
	vec3 image = vec3(0.0);
	if (mirror_steps > 0 && mirror > 0.025 && falls < 0.5) {
		float reach = 0.12;
		float last = 0.0;
		for (int i = 0; i < mirror_steps; i++) {
			vec3 ray = VERTEX + way * reach;
			if (ray.z > -0.06) {
				break;
			}
			vec4 shown = PROJECTION_MATRIX * vec4(ray, 1.0);
			vec2 uv = shown.xy / shown.w * 0.5 + 0.5;
			if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
				break;
			}
			float there = textureLod(depths, uv, 0.0).r;
			float over = there > 0.0 ? spot_at(uv, there, INV_PROJECTION_MATRIX).z - ray.z : -1.0;
			if (over > 0.0 && ray.z < -arms_reach && over < (reach - last) * 2.0 + 0.6) {
				// Between this step and the last. Halve the way to it.
				float a = last;
				float b = reach;
				for (int k = 0; k < 5; k++) {
					float middle = (a + b) * 0.5;
					shown = PROJECTION_MATRIX * vec4(VERTEX + way * middle, 1.0);
					uv = shown.xy / shown.w * 0.5 + 0.5;
					there = textureLod(depths, uv, 0.0).r;
					if (there > 0.0 && spot_at(uv, there, INV_PROJECTION_MATRIX).z > (VERTEX + way * middle).z) {
						b = middle;
					} else {
						a = middle;
					}
				}
				vec2 edge = smoothstep(vec2(0.0), vec2(0.07), uv) * smoothstep(vec2(0.0), vec2(0.07), 1.0 - uv);
				found = edge.x * edge.y;
				image = textureLod(behind, uv, clamp(log2(1.0 + b * rough * 1.5), 0.0, 3.5)).rgb;
				break;
			}
			last = reach;
			reach *= 1.36;
		}
	}

	// The bed, bent by the waves. Nothing that stands in front of the water may show in it.
	vec2 bent = SCREEN_UV + (normal.xy - flat_normal.xy) * vec2(1.0, -1.0) * 0.10 * min(under, 1.0) / max(1.0, away * 0.35);
	float bent_depth = texture(depths, bent).r;
	vec3 bent_bed = bent_depth > 0.0 ? spot_at(bent, bent_depth, INV_PROJECTION_MATRIX) : VERTEX * 20.0;
	if (bent_bed.z > VERTEX.z || length(bent_bed) < arms_reach) {
		bent = SCREEN_UV;
		bent_bed = bed;
	}
	float water = min(distance(bent_bed, VERTEX), 50.0);
	// Red light is lost first.
	vec3 left = exp(-water * murk * vec3(1.6, 1.0, 1.0));
	vec3 seen = textureLod(behind, bent, clamp(water * murk * 0.8, 0.0, 2.0)).rgb * left * mix(0.72, 1.0, exp(-under * 8.0));
	vec3 body = mix(shallow_color, deep_color, 1.0 - exp(-under * murk * 1.6)) * (1.0 - left.g) * (0.74 + bubbles * 1.2);

	vec3 color = mix(body, foam_color * (0.44 + 0.42 * froth), foam);
	float solid = smoothstep(0.0, 0.035, touch);

	// A fall is torn into strands that stretch as they drop, thinnest at its sides.
	if (falls > 0.0) {
		float drop = TIME * mix(4.6, 5.9, COLOR.g);
		float side = COLOR.g * 0.37;
		// A narrow fall has as many strands as a wide one.
		float fine = clamp(2.6 / max(UV2.y, 0.3), 1.0, 5.0);
		float across = UV.x * fine;
		float long_ones = texture(waves, vec2(across * 0.42 + side, (UV.y - drop) * 0.045)).b;
		float short_ones = texture(waves, vec2(across * 0.95 + side * 2.0, (UV.y - drop * 1.15) * 0.13 * sqrt(fine))).b;
		float drops = texture(waves, vec2(across * 2.1 + side * 3.0, (UV.y - drop * 1.2) * 0.38 * sqrt(fine))).b;
		float main_body = texture(waves, vec2(across * 0.16 + side, (UV.y - drop * 0.8) * 0.02)).r;
		float strand = long_ones * 0.70 + short_ones * 0.42 + (main_body - 0.5) * 0.9 + (drops - 0.4) * 0.75 * near;
		float middle = smoothstep(0.02, 0.30, min(UV2.x, 1.0 - UV2.x) + (short_ones - 0.45) * 0.28 + (drops - 0.4) * 0.16 * near);
		float torn = smoothstep(0.06, 0.62, strand * 0.8 + middle * 0.62 - 0.42 - COLOR.g * 0.16);
		vec3 falling = mix(shallow_color * 0.8, foam_color * 0.92, smoothstep(0.10, 0.78, strand));
		color = mix(color, falling, falls);
		solid = mix(solid, torn * mix(0.88, 0.6, COLOR.g), falls);
		rough = mix(rough, 0.7, falls);
	}

	// Falling drops catch the light from above as well.
	NORMAL = normalize(mix(normal, up, falls * 0.5));
	float calm = (1.0 - foam) * (1.0 - falls);

	// The valley's air is laid over solid things only, so the water carries its own.
	vec4 air = haze_between(CAMERA_POSITION_WORLD, place, 1.0);
	float clear = 1.0 - air.a;
	ALBEDO = color * clear;
	EMISSION = air.rgb * air.a + (color * glow * falls + (seen * (1.0 - mirror) + image * mirror * found) * calm) * clear;
	ROUGHNESS = mix(0.8, mix(0.05, 0.10, runs) + far * 0.14, calm);
	// The sky fills in where nothing else is mirrored. Low down it is hidden by what stands around.
	SPECULAR = 0.35 * calm * clear * (1.0 - found) * mix(0.45, 1.0, smoothstep(0.02, 0.30, way_up.y));
	ALPHA = length(bed) < arms_reach ? 0.0 : solid;
}
