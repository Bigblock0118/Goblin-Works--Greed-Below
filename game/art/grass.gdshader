shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Grass blades. Red is how far up the blade, green tells blades apart.

uniform vec3 root : source_color = vec3(0.17, 0.165, 0.09);
uniform vec3 tip : source_color = vec3(0.33, 0.34, 0.19);
uniform vec3 dry : source_color = vec3(0.47, 0.40, 0.25);

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.7 + at.x * 0.7 + at.z * 0.5) + sin(TIME * 3.1 + at.x * 2.3) * 0.4;
	VERTEX.x += gust * 0.012 * COLOR.r * COLOR.r;
}

void fragment() {
	ALBEDO = mix(mix(root, tip, COLOR.r), dry, smoothstep(0.75, 1.0, COLOR.g) * 0.45) * mix(0.8, 1.1, COLOR.g);
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.07, 0.08, 0.025);
	// Light both faces alike, as if leaning to the sky.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
