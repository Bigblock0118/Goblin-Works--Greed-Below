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
		albedo += textureGrad(albedo_map, uv, ux, uy).rgb * tint * share;
		orm += textureGrad(orm_map, uv, ux, uy).rgb * share;
		vec2 n = textureGrad(normal_map, uv, ux, uy).rg * 2.0 - 1.0;
		bump += (axis == 0 ? vec3(0.0, n.y, n.x) : (axis == 1 ? vec3(n.x, 0.0, -n.y) : vec3(n.x, n.y, 0.0))) * share;
	}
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
	if (ore_zone.z > 0.0) {
		vec2 edge = ore_zone.zw - abs(spot.xz - ore_zone.xy) + (blotch - 0.85) * 6.0;
		ore = smoothstep(-0.5, 0.7, min(edge.x, edge.y)) * smoothstep(0.7, 0.2, spot.y) * (1.0 - k.g);
		k *= 1.0 - ore;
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
	float strata = sin(spot.y * 2.5 + blotch * 2.8) * 0.5 + sin(spot.y * 7.8 + wide * 3.5) * 0.25;
	albedo *= mix(1.0, 0.88 + 0.22 * (strata * 0.5 + 0.5), cliff * 0.75);
	bump.y += cos(spot.y * 7.8 + wide * 3.5) * 0.14 * cliff;
	ALBEDO = albedo * mix(0.75, 1.15, smoothstep(0.7, 1.0, wide)) * mix(0.88, 1.06, smoothstep(0.7, 1.0, blotch));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(up + bump), 0.0)).xyz);
	AO = orm.r;
	// Open ground is dusty, never wet.
	ROUGHNESS = max(orm.g, 0.8);
	SPECULAR = 0.3;
}
