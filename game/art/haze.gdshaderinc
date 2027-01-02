// The air of the valley: thin blue haze that grows with distance, and pale mist lying in low
// places. mist.gdshader lays it over everything solid. Clear things, such as water, add it themselves.
global uniform vec4 haze_air;  // Color, and how much of it there is in a metre.
global uniform vec4 haze_mist;  // Color, and how much there is in a metre at the mist's foot.
global uniform vec4 haze_sun;  // The glow around the sun, and how strong it is.
global uniform vec3 haze_sun_from;  // The way to the sun.
const float MIST_FOOT = -4.0;  // World height where the mist is thickest.
const float MIST_TALL = 9.0;  // It thins to a third in this many metres.

// Color and share of the haze between the eye and a place. `thick` near 1 makes banks of mist.
vec4 haze_between(vec3 eye, vec3 at, float thick) {
	vec3 ray = at - eye;
	float far = length(ray);
	float air = far * haze_air.a;
	float a = clamp((eye.y - MIST_FOOT) / MIST_TALL, -0.5, 30.0);
	float b = clamp((at.y - MIST_FOOT) / MIST_TALL, -0.5, 30.0);
	float mean = abs(b - a) < 0.01 ? exp(-a) : (exp(-a) - exp(-b)) / (b - a);
	float mist = haze_mist.a * thick * mean * max(far - 14.0, 0.0);
	float share = 1.0 - exp(-air - mist);
	float glow = pow(max(dot(ray / max(far, 0.001), haze_sun_from), 0.0), 5.0) * haze_sun.a;
	vec3 color = mix(haze_air.rgb, haze_mist.rgb, mist / max(air + mist, 0.00001));
	return vec4(color + haze_sun.rgb * glow, min(share, 0.96));
}
