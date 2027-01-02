// A tree and its flat picture change places between two distances from the eye, grain by grain.
uniform vec2 swap = vec2(0.0);  // Where the picture starts to show, and where it is all there is. 0 for never.
uniform bool is_picture = false;

// How much of the real tree shows. `eye` has to be MAIN_CAM_INV_VIEW_MATRIX, for the shadows' sake.
float share_left(mat4 model, mat4 eye) {
	return swap.y > 0.0 ? 1.0 - smoothstep(swap.x, swap.y, distance(model[3].xyz, eye[3].xyz)) : 1.0;
}

// Whether nothing of this shows, so that its corners can be dropped.
bool swapped_out(float share) {
	return swap.y > 0.0 && (is_picture ? share >= 1.0 : share <= 0.0);
}

// Whether this grain of the screen belongs to the other one.
bool swapped_grain(vec2 at, float share) {
	float grain = fract(52.9829189 * fract(dot(floor(at), vec2(0.06711056, 0.00583715))));
	return swap.y > 0.0 && (grain < share) == is_picture;
}
