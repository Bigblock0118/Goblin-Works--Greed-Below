shader_type canvas_item;
// A part's picture gone over with a stick of chalk: its edges, in a shaky hand, with some scratching
// where it is dark. `half_drawn` leaves the top right as a few faint dots.

uniform float half_drawn = 0.0;

const vec3 CHALK = vec3(0.86, 0.80, 0.66);

float noise(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

// How light and how solid the picture is at a place, as one number.
float tone(sampler2D picture, vec2 at) {
	vec4 c = texture(picture, at);
	return c.a * (0.35 + dot(c.rgb, vec3(0.3, 0.6, 0.1)));
}

void fragment() {
	vec2 shake = vec2(sin(UV.y * 37.0) + sin(UV.y * 91.0), sin(UV.x * 43.0) + sin(UV.x * 83.0)) * 0.004;
	vec2 at = UV + shake;
	vec2 step_by = TEXTURE_PIXEL_SIZE * 1.6;
	float across = tone(TEXTURE, at + vec2(step_by.x, 0.0)) - tone(TEXTURE, at - vec2(step_by.x, 0.0));
	float down = tone(TEXTURE, at + vec2(0.0, step_by.y)) - tone(TEXTURE, at - vec2(0.0, step_by.y));
	float ink = smoothstep(0.08, 0.3, length(vec2(across, down)));
	vec4 here = texture(TEXTURE, at);
	float dark = here.a * (1.0 - smoothstep(0.12, 0.3, dot(here.rgb, vec3(0.3, 0.6, 0.1))));
	float scratch = step(0.72, fract((UV.x + UV.y) * 24.0));
	ink = max(ink, dark * scratch * 0.45);
	ink *= 0.75 + 0.25 * noise(floor(UV * 96.0));
	if (half_drawn > 0.5 && UV.x - UV.y * 0.6 + sin(UV.y * 25.0) * 0.04 > 0.12) {
		ink *= 0.28 * step(0.55, noise(floor(UV * 40.0)));
	}
	COLOR = vec4(CHALK, ink);
}
