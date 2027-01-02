shader_type spatial;
// Natural ground. The vertex color says how much grass, rock, gravel and earth there is,
// and steep places lose their grass. Textures are laid on from three sides so nothing stretches.

group_uniforms grass;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grass_tint = vec3(1.0);
uniform sampler2D grass_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_orm : filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms rock;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rock_tint = vec3(1.0);
uniform sampler2D rock_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_orm : filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms gravel;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 gravel_tint = vec3(1.0);
uniform sampler2D gravel_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_orm : filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms earth;
uniform sampler2D earth_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 earth_tint = vec3(1.0);
uniform sampler2D earth_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_orm : filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms ore;
uniform sampler2D ore_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 ore_tint = vec3(1.0);
uniform sampler2D ore_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ore_orm : filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
// Metres that one tile of grass, rock, gravel and earth covers. Ore uses gravel's.
uniform vec4 metres = vec4(2.0);
// Where ore shows at ground level: middle x and z, then half sizes. Zero for none.
uniform vec4 ore_zone = vec4(0.0);
// Seams that never run out: the same for each, then its lowest and highest y.
uniform vec4 seam_zones[16];
uniform vec2 seam_depths[16];
uniform int seam_count = 0;

// Squares where the land is drawn in full, so this is left out: middle x and z, then half sizes.
uniform vec4 near_player = vec4(0.0);
uniform vec4 near_site = vec4(0.0);

varying vec3 spot;
varying vec3 facing;
varying vec4 kinds;

void vertex() {
	spot = VERTEX;
	facing = NORMAL;
	kinds = COLOR;
}

void layer(sampler2D albedo_map, vec3 tint, sampler2D normal_map, sampler2D orm_map, float size, float amount, vec3 sides,
		inout vec3 albedo, inout vec3 bump, inout vec3 orm) {
	if (amount < 0.02) {
		return;
	}
	vec3 p = spot / size;
	vec3 dx = dFdx(spot) / size;
	vec3 dy = dFdy(spot) / size;
	for (int axis = 0; axis < 3; axis++) {
		float share = sides[axis] * amount;
		if (share < 0.02) {
			continue;
		}
		vec2 uv = axis == 0 ? vec2(p.z, -p.y) : (axis == 1 ? p.xz : vec2(p.x, -p.y));
		vec2 ux = axis == 0 ? vec2(dx.z, -dx.y) : (axis == 1 ? dx.xz : vec2(dx.x, -dx.y));
		vec2 uy = axis == 0 ? vec2(dy.z, -dy.y) : (axis == 1 ? dy.xz : vec2(dy.x, -dy.y));
		vec3 color = textureGrad(albedo_map, uv, ux, uy).rgb;
		// A second, larger and turned copy takes over in patches, so a wide face never repeats.
		float other = smoothstep(0.80, 0.92, texture(patches, (axis == 1 ? spot.xz : vec2(spot.x + spot.z, spot.y * 1.6)) / 17.0).r);
		if (other > 0.01) {
			mat2 turn = mat2(vec2(0.54, 0.84), vec2(-0.84, 0.54));
			color = mix(color, textureGrad(albedo_map, turn * uv * 0.61 + vec2(0.37, 0.71), turn * ux * 0.61, turn * uy * 0.61).rgb, other);
		}
		albedo += color * tint * share;
		orm += textureGrad(orm_map, uv, ux, uy).rgb * share;
		vec2 n = textureGrad(normal_map, uv, ux, uy).rg * 2.0 - 1.0;
		bump += (axis == 0 ? vec3(0.0, n.y, n.x) : (axis == 1 ? vec3(n.x, 0.0, -n.y) : vec3(n.x, n.y, 0.0))) * share;
	}
}

// How far inside a zone this spot is, with a ragged edge.
float inside(vec4 zone, float ragged) {
	vec2 edge = zone.zw - abs(spot.xz - zone.xy) + ragged;
	return zone.z > 0.0 ? smoothstep(-1.5, 2.0, min(edge.x, edge.y)) : 0.0;
}

void fragment() {
	vec2 off_player = abs(spot.xz - near_player.xy);
	vec2 off_site = abs(spot.xz - near_site.xy);
	if (all(lessThan(off_player, near_player.zw)) || all(lessThan(off_site, near_site.zw))) {
		discard;
	}
	vec3 up = normalize(facing);
	vec3 sides = pow(abs(up), vec3(6.0));
	sides /= sides.x + sides.y + sides.z;
	float blotch = texture(patches, spot.xz / 9.0).g;
	float wide = texture(patches, spot.zx / 41.0).g;
	vec4 k = kinds;
	// Grass needs level soil. Bare rock gathers a little of it on top.
	float level = smoothstep(0.72, 0.9, up.y + (blotch - 0.85) * 0.6);
	float settled = k.g * level * smoothstep(0.8, 0.92, blotch);
	k.g -= settled;
	k.r += settled;
	k.a += k.r * (1.0 - level);
	k.r *= level;
	float worn = k.r * smoothstep(0.84, 0.74, blotch);
	k.r -= worn;
	k.a += worn;
	float ore = 0.0;
	if (ore_zone.z > 0.0 || seam_count > 0) {
		float ragged = (blotch - 0.85) * 8.0 + (texture(patches, spot.xz / 13.0).g - 0.85) * 10.0;
		ore = inside(ore_zone, ragged) * smoothstep(0.7, 0.2, spot.y) * (1.0 - k.g);
		// Out on open ground a seam shows in streaks. Underground it shows in rock too.
		float streaks = smoothstep(0.90, 0.80, texture(patches, spot.xz / 6.0).g);
		for (int i = 0; i < seam_count; i++) {
			vec2 y = seam_depths[i];
			float deep = smoothstep(y.x - 0.5, y.x + 0.5, spot.y) * smoothstep(y.y + 0.5, y.y - 1.0, spot.y);
			ore = max(ore, inside(seam_zones[i], ragged) * deep * mix(streaks * (1.0 - k.g), 1.0, smoothstep(1.0, 4.0, y.y - spot.y)));
		}
		k *= 1.0 - ore;
		// Rusty ground shows through trodden grit rather than lying like a carpet.
		float grit = ore * smoothstep(0.93, 0.80, texture(patches, spot.zx / 19.0).g) * 0.45;
		ore -= grit;
		k.b += grit;
	}
	float total = k.r + k.g + k.b + k.a + ore;
	k /= total;
	ore /= total;
	vec3 albedo = vec3(0.0);
	vec3 bump = vec3(0.0);
	vec3 orm = vec3(0.0);
	layer(grass_albedo, grass_tint, grass_normal, grass_orm, metres.r, k.r, sides, albedo, bump, orm);
	layer(rock_albedo, rock_tint, rock_normal, rock_orm, metres.g, k.g, sides, albedo, bump, orm);
	layer(gravel_albedo, gravel_tint, gravel_normal, gravel_orm, metres.b, k.b, sides, albedo, bump, orm);
	layer(earth_albedo, earth_tint, earth_normal, earth_orm, metres.a, k.a, sides, albedo, bump, orm);
	layer(ore_albedo, ore_tint, ore_normal, ore_orm, metres.b, ore, sides, albedo, bump, orm);
	float cliff = k.g * (1.0 - level);
	// Beds of rock: uneven, tipped and broken off, never ruled lines.
	float along = spot.x + spot.z;
	float warp = texture(patches, vec2(along / 23.0, spot.y / 31.0)).g * 9.0 + blotch * 2.0;
	float bed = texture(patches, vec2(along / 67.0, (spot.y + along * 0.07 + warp * 0.9) / 7.5)).g;
	float seam = smoothstep(0.80, 0.96, bed);
	albedo *= mix(1.0, mix(0.80, 1.14, seam), cliff);
	// Moss and turf cling in patches, thickest where the rock leans back.
	float moss = smoothstep(0.86, 0.95, texture(patches, vec2(along / 9.0, spot.y / 6.0)).g * 0.6 + texture(patches, vec2(along / 2.3, spot.y / 1.9)).g * 0.4 + up.y * 0.12);
	albedo = mix(albedo, albedo * vec3(0.52, 0.66, 0.30), moss * k.g * 0.85);
	// Rusty stain in places, and dark runs where water has trickled down.
	float ochre = smoothstep(0.82, 0.96, texture(patches, vec2(along / 14.0, spot.y / 11.0)).g);
	albedo = mix(albedo, albedo * vec3(1.12, 0.96, 0.82), ochre * cliff * 0.5);
	float run = smoothstep(0.86, 0.97, texture(patches, vec2(along / 5.0, spot.y / 38.0)).g);
	albedo *= 1.0 - run * cliff * 0.28;
	// Splashed earth and scree colour at the foot.
	float foot = cliff * (1.0 - smoothstep(0.2, 2.4, spot.y + (blotch - 0.85) * 4.0)) * step(-0.05, spot.y);
	albedo = mix(albedo, albedo * vec3(0.92, 0.80, 0.66), foot * 0.7);
	bump.y += (seam - 0.5) * 0.18 * cliff;
	ALBEDO = albedo * mix(0.75, 1.15, smoothstep(0.7, 1.0, wide)) * mix(0.88, 1.06, smoothstep(0.7, 1.0, blotch));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(up + bump), 0.0)).xyz);
	AO = orm.r;
	// Open ground is dusty, never wet.
	ROUGHNESS = max(orm.g, 0.8);
	SPECULAR = 0.3;
}
