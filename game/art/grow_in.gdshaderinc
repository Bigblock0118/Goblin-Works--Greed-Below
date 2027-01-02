// What is strewn on the ground comes and goes by itself, and not a whole patch at a time. Each thing
// grows out of the ground as the player nears, a little sooner or later than the one beside it.
uniform float seen_to = 0.0;  // Metres from the eye at which the last of it is gone. 0 shows it at any distance.
uniform float seen_from = 0.0;  // For a plainer stand-in: the `seen_to` of what it takes over from.

// Metres between the first and the last to go, and over which each one grows.
const float GROW_SPREAD = 5.0;
const float GROW_OVER = 8.0;

// How much of its full size a thing has, from 0 to 1. `eye` has to be MAIN_CAM_INV_VIEW_MATRIX, so
// that shadows are as big as what throws them.
float grown(mat4 model, mat4 eye) {
	if (seen_to <= 0.0) {
		return 1.0;
	}
	float off = distance(model[3].xyz, eye[3].xyz) + GROW_SPREAD * fract(sin(dot(model[3].xz, vec2(12.9898, 78.233))) * 43758.5453);
	float size = 1.0 - smoothstep(seen_to - GROW_OVER, seen_to, off);
	if (seen_from > 0.0) {  // Full-grown before the other starts to shrink.
		size *= smoothstep(seen_from - GROW_OVER * 1.5, seen_from - GROW_OVER, off);
	}
	return size;
}
