shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
// Falling rain or snow, and the splashes where rain lands. Each drop belongs to a spot in the world,
// repeated every few metres, so that walking moves through them. rain.gd says what UV2 and COLOR hold.
#include "res://art/wind.gdshaderinc"

uniform sampler2D roofs : filter_nearest, repeat_enable;  // The height of what it lands on, by the metre.
uniform float much = 1.0;  // From 0, dry, to 1, pouring.
uniform float snow = 0.0;  // 1 where it is too cold for rain.
uniform float fallen = 0.0;  // Seconds that it has been falling.
uniform vec3 color : source_color = vec3(0.50, 0.55, 0.60);

const float WIDE = 26.0;  // Metres across the space that is filled, around the eye.
const float TALL = 14.0;
const float SIDE = 32.0;  // Metres that the map of roofs is across.

varying float seen;
varying float age;

vec2 around(vec2 spot, vec2 eye) {
	return eye + mod(spot - eye + WIDE * 0.5, WIDE) - WIDE * 0.5;
}

float roof(vec2 spot) {
	return textureLod(roofs, (floor(spot) + 0.5) / SIDE, 0.0).r;
}

void vertex() {
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	vec3 at;
	if (COLOR.a < 0.5) {
		vec2 lean = wind.xy * wind.z * mix(0.16, 0.9, snow);
		float fast = mix(8.5, 1.3, snow) * (0.85 + 0.3 * COLOR.r);
		float drop = fract(COLOR.g - fallen * fast / TALL);  // 1 at the top.
		vec2 spot = UV2 * WIDE + lean * (1.0 - drop) * TALL;
		spot += snow * 0.35 * vec2(sin(fallen * 1.3 + COLOR.r * 40.0), cos(fallen * 1.1 + COLOR.r * 70.0));
		spot = around(spot, eye.xz);
		// Heights repeat in the world as well.
		float high = eye.y + mod(drop * TALL - eye.y + TALL * 0.45, TALL) - TALL * 0.45;
		at = vec3(spot.x, high, spot.y);
		float away = length(eye - at);
		vec3 along = normalize(vec3(-lean.x, 1.0, -lean.y));
		vec3 side = normalize(cross(along, eye - at));
		float tall = mix(0.20 + 0.14 * COLOR.r, 0.012, snow);
		// No thinner than it can be drawn, or it would flicker far off.
		float wide = mix(0.0022, 0.012, snow) * max(1.0, away / 4.0);
		seen = step(roof(spot), high - tall) * smoothstep(0.7, 2.0, away);
		at += side * (UV.x - 0.5) * 2.0 * wide + along * (UV.y - 0.5) * 2.0 * tall;
	} else {
		float beat = COLOR.g + fallen * 2.6;
		age = fract(beat);
		// Somewhere else each time.
		vec2 spot = around((UV2 + fract(floor(beat) * vec2(0.618, 0.382))) * WIDE, eye.xz);
		float high = roof(spot);
		// Only where the ground is nearly level, because its height is known by the metre.
		float steep = max(abs(roof(spot + vec2(1.0, 0.0)) - roof(spot - vec2(1.0, 0.0))), abs(roof(spot + vec2(0.0, 1.0)) - roof(spot - vec2(0.0, 1.0))));
		at = vec3(spot.x, high, spot.y);
		float away = length(eye - at);
		seen = step(steep, 0.35) * step(0.8, away) * (1.0 - snow);
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), eye - at));
		float size = (0.014 + 0.030 * age) * (0.6 + 0.8 * COLOR.r);
		at += side * (UV.x - 0.5) * 2.0 * size + vec3(0.0, UV.y * size * 1.3, 0.0);
	}
	seen *= step(COLOR.b, much) * (1.0 - smoothstep(WIDE * 0.36, WIDE * 0.5, length(at.xz - eye.xz)));
	POSITION = seen > 0.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float shape;
	if (COLOR.a < 0.5) {
		float streak = (1.0 - across) * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.65, UV.y) * 0.40;
		shape = mix(streak, smoothstep(1.0, 0.4, 2.0 * length(UV - 0.5)) * 0.8, snow);
	} else {
		// A few drops thrown up, and a dab of white at their foot.
		float hop = 4.0 * age * (1.0 - age);
		float drops = smoothstep(0.16, 0.05, length(vec2(across - 0.75 * age - 0.1, UV.y - hop * 0.8 - 0.1)));
		float foot = smoothstep(0.7, 0.0, across) * smoothstep(0.35, 0.0, UV.y) * (1.0 - age);
		shape = (drops * 0.5 + foot * 0.45) * (1.0 - age * 0.6);
	}
	ALBEDO = color;
	ALPHA = seen * shape;
}
