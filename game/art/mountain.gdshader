shader_type spatial;
render_mode cull_disabled, fog_disabled;
// Far mountains. The fog would swallow them whole, so they carry their own blue haze, mixed into
// the color so that night darkens it too. COLOR.r is height and COLOR.g roughness.

uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform vec3 rock : source_color = vec3(0.30, 0.31, 0.32);
uniform vec3 wood : source_color = vec3(0.10, 0.14, 0.12);
uniform vec3 snow : source_color = vec3(0.86, 0.88, 0.90);
uniform vec3 haze : source_color = vec3(0.60, 0.66, 0.70);

uniform float daylight = 1.0;

varying vec3 spot;
varying float flatness;

void vertex() {
	spot = VERTEX;
	flatness = abs(NORMAL.y);
}

void fragment() {
	float speck = texture(patches, (spot.xz + spot.yy) / 140.0).g;
	float streak = texture(patches, vec2(atan(spot.z, spot.x) * 14.0, spot.y / 160.0)).g;
	float trees = (1.0 - smoothstep(0.16, 0.30, COLOR.r + (speck - 0.85) * 0.6)) * smoothstep(0.25, 0.55, flatness);
	float cap = smoothstep(0.40, 0.48, COLOR.r + (speck - 0.85) * 0.5 + (streak - 0.85) * 1.1);
	vec3 color = rock * mix(0.65, 1.25, smoothstep(0.72, 0.98, streak));
	color = mix(color, wood, trees);
	color = mix(color, snow, cap);
	float far = smoothstep(900.0, 1500.0, length(spot.xz));
	// Thickest low down, where the range sinks into the valley's own mist.
	float mist = 1.0 - smoothstep(0.14, 0.52, COLOR.r);
	ALBEDO = mix(color, haze, max(mix(0.48, 0.68, far), mist)) * mix(0.16, 1.0, daylight);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// In the mist there is no shape to shade.
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(FRONT_FACING ? NORMAL : -NORMAL, up, mist * 0.85));
}
