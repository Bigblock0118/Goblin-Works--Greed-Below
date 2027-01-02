shader_type sky;
// A broken, heavy mountain sky: grey bellies, lit edges, and light spilling around the sun.

uniform sampler2D heaps : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color = vec3(0.22, 0.34, 0.50);
uniform vec3 horizon : source_color = vec3(0.70, 0.74, 0.76);
uniform vec3 cloud_lit : source_color = vec3(0.95, 0.93, 0.90);
uniform vec3 cloud_dark : source_color = vec3(0.30, 0.33, 0.38);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 sun_from = vec3(0.0, 1.0, 0.0);
uniform float sun_strength = 1.0;
uniform float cover = 0.78;
uniform vec2 drift;
uniform float veil = 0.0;  // How much of the sky rain and mist hide, from 0 to 1.
uniform vec3 veil_color : source_color = vec3(0.3, 0.33, 0.36);

void sky() {
	vec3 way = EYEDIR;
	float up = max(way.y, 0.0);
	vec3 color = mix(horizon, top, pow(up, 0.5));
	float toward = max(dot(way, sun_from), 0.0);
	float glow = pow(toward, 6.0) * 0.35 + pow(toward, 60.0) * 0.9;
	color += sun_color * glow * sun_strength * 0.6;
	float cloud = 0.0;
	if (way.y > 0.0) {
		vec2 uv = way.xz / (way.y + 0.16) * 0.16 + drift;
		float big = texture(heaps, uv).r;
		float small = texture(heaps, uv * 3.1 + 0.37).r;
		float wisps = texture(heaps, uv * 9.0 + 0.11).r;
		float heap = big * 0.62 + small * 0.27 + wisps * 0.11;
		vec2 lean = normalize(sun_from.xz + 0.0001) * 0.022;
		float ahead = texture(heaps, uv + lean).r * 0.62 + texture(heaps, uv * 3.1 + 0.37 + lean * 2.0).r * 0.27 + wisps * 0.11;
		float from = mix(0.72, 0.28, cover);
		cloud = smoothstep(from, from + 0.13, heap);
		float belly = smoothstep(from + 0.02, from + 0.30, heap);
		float lit = clamp(0.5 + (heap - ahead) * 5.0, 0.0, 1.0);
		vec3 shade = mix(cloud_lit, cloud_dark, clamp(belly * 0.95 - (lit - 0.5) * 0.9, 0.0, 1.0));
		// Thin edges near the sun let it through.
		shade += sun_color * (pow(toward, 8.0) * (1.0 - belly) * 0.9 + pow(toward, 3.0) * lit * 0.15) * sun_strength;
		cloud *= smoothstep(0.015, 0.14, way.y);
		color = mix(color, shade, cloud);
	}
	if (!AT_CUBEMAP_PASS) {
		color += sun_color * smoothstep(0.9994, 0.9998, toward) * 14.0 * sun_strength * (1.0 - cloud * 0.97);
	}
	color = mix(color, veil_color + sun_color * pow(toward, 5.0) * 0.06 * sun_strength, veil * smoothstep(0.9, 0.15, way.y));
	COLOR = mix(color, horizon * 0.55, smoothstep(0.0, -0.12, way.y));
}
