// The wind of the whole valley, set by wind.gd: direction over x and z, strength, how far it has blown.
global uniform vec4 wind;

// How far the wind pushes a point, in the model's own space. `reach` is the farthest it can go in
// meters, and `own` is a number from 0 to 1 that keeps neighbors from moving together.
vec3 blown(mat4 model, vec3 at, float reach, float own) {
	float along = dot(at.xz, wind.xy);
	float across = dot(at.xz, vec2(-wind.y, wind.x));
	// Gusts roll over the ground as broken, curved fronts.
	float front = sin(along * 0.33 - wind.w * 1.7 + sin(across * 0.21 + wind.w * 0.13) * 1.6);
	float push = wind.z * (0.55 + 0.45 * front);
	float shiver = sin(wind.w * 6.1 + own * 6.28 + along * 1.9) * 0.16 * (0.4 + wind.z);
	vec2 over = (wind.xy * (push + shiver) + vec2(-wind.y, wind.x) * shiver * 0.6) * reach;
	vec3 off = vec3(over.x, -dot(over, over) * 0.5 / max(reach * 1.6, 0.01), over.y);
	mat3 turn = mat3(model);
	return (off * turn) / max(dot(turn[1], turn[1]), 1e-4);
}
