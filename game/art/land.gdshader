shader_type spatial;
render_mode diffuse_lambert;  // Burley's rim of light turns a low-lit meadow to sand.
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
uniform vec3 seam_tints[16];  // What the ore's color is multiplied by, for each kind of ore.
uniform int seam_count = 0;
// The ore in each seam's veins: its color, then how rough it is, and how much of it is metal.
uniform vec4 seam_veins[16];
uniform float seam_metal[16];
// The same for the iron in the quarry floor.
uniform vec4 floor_vein = vec4(0.15, 0.032, 0.010, 0.6);

// Squares where the land is drawn in full, so this is left out: middle x and z, then half sizes.
uniform vec4 near_player = vec4(0.0);
uniform vec4 near_site = vec4(0.0);

// Cart roads: each runs from xy to zw, with its width in road_wide. Wheels have cut ruts in them.
const int ROADS = 48;
uniform vec4 roads[ROADS];
uniform float road_wide[ROADS];
// How far along its road each stretch starts.
uniform float road_start[ROADS];
uniform int road_count = 0;
// 1 up close. The coarse far land has no use for ruts and pools.
uniform float close_up = 1.0;
// How wet the ground is, from 0 to 1.
uniform float wet = 0.6;
// The cracked cliff face: color, normal, and openness, roughness and height in one. Its size in metres.
uniform sampler2D crag_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crag_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crag_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float crag_metres = 8.1;
uniform vec3 rock_face_tint = vec3(0.45, 0.465, 0.485);
// Worked rock, where the quarry was cut: middle x and z, then half sizes. Zero for none.
uniform vec4 worked_zone = vec4(0.0);
// Where water falls down the worked rock: x and z, how far it wets, and how high.
uniform vec4 worked_fall = vec4(0.0);
// How deep the cracks look up close, in metres. Zero where the graphics setting saves it.
uniform float crack_deep = 0.28;
// The color each part of the valley gives its ground, and how strongly, with the sheet's corner
// and size in metres. See biomes.gd.
uniform sampler2D biomes : filter_linear, repeat_disable;
uniform vec4 biome_sheet = vec4(0.0, 0.0, 1.0, 1.0);
// Fallen leaves, pine needles and road mud. See forest_floor.gd. Low quality leaves them out.
uniform bool litter_on = true;
uniform bool mud_on = true;
// Where two kinds of ground meet, the one that stands higher there covers the other.
uniform bool edges_on = true;
uniform sampler2D leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needle_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needle_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needle_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_orm : filter_linear_mipmap_anisotropic, repeat_enable;
// How thickly leaves (r) and needles (g) lie, with the sheet's corner and size in metres.
uniform sampler2D fallen : filter_linear, repeat_disable;
uniform vec4 fallen_sheet = vec4(0.0, 0.0, 1.0, 1.0);
// The color of the mud in each biome and how wet its roads are, on the biomes' own sheet.
uniform sampler2D road_looks : filter_linear, repeat_disable;

varying vec3 spot;
varying vec3 facing;
varying vec4 kinds;
varying float cave;  // 1 where cave.gd found a roof of land.
varying float lode_stone;  // 1 on a loose boulder that carries iron, which is not part of the land.

// How near a spot is to a sheet of ore. The sheets are tipped through the rock and wander, so the
// ground, a cliff and a dug face all cut the same ones. x is the ore itself, y the stain beside it.
vec2 sheet(float along, float apart, float wide) {
	float away = abs(fract(along / apart + 0.5) - 0.5) * apart;
	float soft = clamp(fwidth(along), 0.015, 0.35);
	return vec2(1.0 - smoothstep(wide - soft, wide + soft, away), 1.0 - smoothstep(wide, wide * 4.0 + 0.15, away));
}

// Ore running through the rock at a spot. `rich` near 1 is a seam that never runs out.
vec2 veins(vec3 at, float rich) {
	float wander = (texture(patches, (at.xz + at.y * 0.6) / 11.0).g - 0.85) * 9.0 + (texture(patches, (at.xy + at.z * 0.7) / 3.1).b - 0.85) * 2.2;
	float swell = texture(patches, (at.zy + at.x * 0.8) / 5.3).g;
	float thick = smoothstep(0.72, 0.98, swell);
	// Steep enough that flat ground cuts them as narrow lines, not broad pools.
	vec2 main = sheet(dot(at, vec3(0.72, 0.42, 0.55)) + wander, mix(3.1, 2.3, rich), mix(0.025, 0.05, rich) + thick * mix(0.08, 0.15, rich));
	// Thinner stringers crossing them, which pinch out.
	vec2 side = sheet(dot(at, vec3(-0.70, 0.42, 0.58)) - wander * 0.6, mix(4.3, 2.9, rich), 0.02 + thick * 0.07) * smoothstep(0.80, 0.90, swell);
	return max(main, side);
}

void vertex() {
	spot = VERTEX;
	facing = NORMAL;
	kinds = COLOR;
	cave = UV.x;
	lode_stone = UV.y;
}

void layer(vec3 at, sampler2D albedo_map, vec3 tint, sampler2D normal_map, sampler2D orm_map, float size, float amount, vec3 sides,
		inout vec3 albedo, inout vec3 bump, inout vec3 orm) {
	if (amount < 0.02) {
		return;
	}
	vec3 p = at / size;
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

// Where a look lands on the cracked face, when the cracks have real depth. Only worth it close by.
vec3 into_cracks(vec3 sides, vec3 eye, float deep) {
	int axis = sides.x > sides.z ? 0 : 2;
	vec3 step_in = -eye / max(abs(eye[axis]), 0.3) * deep / 14.0;
	vec2 size = vec2(1.0, -1.0) / crag_metres;
	vec2 uv = (axis == 0 ? spot.zy : spot.xy) * size;
	vec2 go = (axis == 0 ? step_in.zy : step_in.xy) * size;
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	float last = 0.0;
	for (int i = 0; i < 14; i++) {
		float gap = (1.0 - textureGrad(crag_orm, uv + go * float(i), ux, uy).b) - float(i) / 14.0;
		if (gap <= 0.0) {
			float back = last / max(last - gap, 1e-4);
			return spot + step_in * (float(i) - 1.0 + back) * float(i > 0);
		}
		last = gap;
	}
	return spot + step_in * 13.0;
}

// The broken blocks, ledges and cracks of a cliff. The rock scan adds the grain of the stone.
void crags(vec3 at, vec3 sides, inout vec3 color, inout vec3 bump, inout float open) {
	vec3 p = at / crag_metres;
	vec3 dx = dFdx(spot) / crag_metres;
	vec3 dy = dFdy(spot) / crag_metres;
	for (int axis = 0; axis < 3; axis++) {
		float share = sides[axis];
		if (share < 0.02) {
			continue;
		}
		vec2 uv = axis == 0 ? vec2(p.z, -p.y) : (axis == 1 ? p.xz : vec2(p.x, -p.y));
		vec2 ux = axis == 0 ? vec2(dx.z, -dx.y) : (axis == 1 ? dx.xz : vec2(dx.x, -dx.y));
		vec2 uy = axis == 0 ? vec2(dy.z, -dy.y) : (axis == 1 ? dy.xz : vec2(dy.x, -dy.y));
		vec2 n = textureGrad(crag_normal, uv, ux, uy).rg * 2.0 - 1.0;
		bump += (axis == 0 ? vec3(0.0, n.y, n.x) : (axis == 1 ? vec3(n.x, 0.0, -n.y) : vec3(n.x, n.y, 0.0))) * share;
		color += textureGrad(crag_albedo, uv, ux, uy).rgb * share;
		open += textureGrad(crag_orm, uv, ux, uy).r * share;
	}
}

// What years of work have bared in a cut face: beds of warmer and cooler stone, ledges, iron and drill holes.
// Gives back how much iron shows in x and how damp the rock is in y.
vec2 work_marks(float along, vec3 up, float much, float near, inout vec3 albedo, inout vec3 bump) {
	float drift = (texture(patches, vec2(along / 47.0, 0.37)).g - 0.85) * 9.0 + along * 0.045;
	float y = spot.y + drift;
	float rough = (texture(patches, vec2(along / 6.0, spot.y / 5.0)).g - 0.85) * 1.6;
	// Three kinds of bed, each with its own thickness, broken off and picked up again.
	float bed = texture(patches, vec2(along / 210.0, (y + rough) / 13.0)).g;
	float warm = smoothstep(0.87, 0.93, bed);
	float cold = smoothstep(0.82, 0.76, bed);
	albedo *= mix(vec3(1.0), vec3(1.02, 0.86, 0.64), warm * much);
	albedo *= mix(vec3(1.0), vec3(0.58, 0.63, 0.70), cold * much);
	// Ledges: the lip catches light and the rock under it lies in shade.
	float step_at = (y + rough * 0.8) / 2.3;
	float in_step = fract(step_at);
	float kept = smoothstep(0.82, 0.90, texture(patches, vec2(along / 15.0, floor(step_at) * 0.29)).g) * much;
	float lip = smoothstep(0.0, 0.05, in_step) * smoothstep(0.16, 0.05, in_step);
	float under = smoothstep(0.80, 0.985, in_step) * smoothstep(1.0, 0.985, in_step);
	bump.y += (lip * 0.9 - under * 0.7) * kept;
	albedo *= 1.0 + (lip * 0.18 - under * 0.55) * kept;
	// Iron runs in thin crooked veins, thickest where several meet.
	vec2 v = vec2(along * 0.8 + spot.y * 0.5, spot.y * 0.9 - along * 0.25);
	float where = smoothstep(0.84, 0.92, texture(patches, v / 27.0 + 0.2).g);
	float vein = abs(texture(patches, v / 19.0).g - 0.855 + rough * 0.006);
	float iron = smoothstep(0.009, 0.002, vein) * where * much;
	float halo = smoothstep(0.026, 0.0, vein) * where * much;
	albedo = mix(albedo, albedo * vec3(0.80, 0.55, 0.38), halo * 0.75);
	albedo = mix(albedo, albedo * 0.35 + vec3(0.060, 0.024, 0.012), iron * 0.9);
	// Half of each drill hole is left where the rock was split off, in short rows.
	if (near > 0.01) {
		float row = floor(spot.y / 3.1);
		float hole = along / 0.62 + row * 0.37;
		float there = smoothstep(0.90, 0.915, texture(patches, vec2(floor(hole / 7.0) * 0.137, row * 0.219)).g);
		float x = (fract(hole) - 0.5) * 0.62 / 0.045;
		float length_of = fract(spot.y / 3.1);
		float groove = (1.0 - smoothstep(0.7, 1.0, abs(x))) * smoothstep(0.08, 0.10, length_of) * smoothstep(0.74, 0.70, length_of);
		groove *= there * near * much * smoothstep(0.35, 0.15, abs(up.y));
		albedo *= 1.0 - groove * 0.38;
		bump += vec3(abs(up.z), 0.0, abs(up.x)) * clamp(x, -1.0, 1.0) * groove * 0.8;
	}
	// Spray wets the rock by the fall, and seeps follow the cold beds.
	float spray = worked_fall.z > 0.0 ? smoothstep(worked_fall.z, worked_fall.z * 0.3, length(spot.xz - worked_fall.xy) + rough * 2.0) * smoothstep(worked_fall.w + 1.0, worked_fall.w - 1.0, spot.y) : 0.0;
	float seep = smoothstep(0.87, 0.95, texture(patches, vec2(along / 7.0, spot.y / 44.0 + 0.6)).g) * (0.35 + cold * 0.65);
	float damp = clamp(max(spray, seep * 0.8), 0.0, 1.0) * much;
	albedo *= 1.0 - damp * 0.42;
	return vec2(iron, damp);
}

// How far a place is to the side of the nearest road, and how far along it. Far off, x is large.
vec3 on_road(vec2 at) {
	vec3 best = vec3(99.0, 0.0, 4.0);
	for (int i = 0; i < road_count; i++) {
		vec2 run = roads[i].zw - roads[i].xy;
		float long = length(run);
		run /= long;
		vec2 off = at - roads[i].xy;
		float along = dot(off, run);
		float side = dot(off, vec2(run.y, -run.x));
		float past = max(max(-along, along - long), 0.0);
		float away = length(vec2(side, past));
		if (away < abs(best.x)) {
			best = vec3(away * (side < 0.0 ? -1.0 : 1.0), along + road_start[i], road_wide[i]);
		}
	}
	return best;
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
	// A cliff cut through turf shows rock, not soil.
	float sheer = smoothstep(0.62, 0.42, up.y);
	k.g += k.r * (1.0 - level) * sheer + (k.b + k.a * smoothstep(0.1, 0.35, k.g)) * sheer;
	k.b *= 1.0 - sheer;
	k.a *= 1.0 - sheer * smoothstep(0.1, 0.35, kinds.g);
	k.a += k.r * (1.0 - level) * (1.0 - sheer);
	k.r *= level;
	float worn = k.r * smoothstep(0.84, 0.74, blotch);
	k.r -= worn;
	k.a += worn;
	// On banks, sod and bare soil invade each other in tongues, so that no border runs straight. Rock stays bare.
	float bank = smoothstep(0.93, 0.80, up.y) * smoothstep(0.12, 0.3, up.y) * smoothstep(0.15, 0.02, max(k.g, kinds.g));
	if (bank > 0.01) {
		float run_by = spot.x + spot.z;
		float tongue = texture(patches, vec2(run_by, spot.y * 1.4) / 11.0).g * 0.6 + texture(patches, vec2(run_by, spot.y * 1.2) / 3.7 + 0.4).b * 0.4;
		float soil = k.r + k.a;
		float sod = smoothstep(0.815, 0.865, tongue + (up.y - 0.7) * 0.06);
		k.r = mix(k.r, soil * sod, bank);
		k.a = soil - k.r;
	}
	float ore = 0.0;
	vec3 tint = ore_tint;
	vec2 vein = vec2(0.0);
	vec4 ore_look = floor_vein;
	float ore_metal = 0.25;
	if (ore_zone.z > 0.0 || seam_count > 0 || lode_stone > 0.5) {
		float ragged = (blotch - 0.85) * 8.0 + (texture(patches, spot.xz / 13.0).g - 0.85) * 10.0;
		float here = inside(ore_zone, ragged) * smoothstep(0.7, 0.2, spot.y);
		float rich = lode_stone;
		here = max(here, lode_stone);
		for (int i = 0; i < seam_count; i++) {
			vec2 y = seam_depths[i];
			float deep = smoothstep(y.x - 0.5, y.x + 0.5, spot.y) * smoothstep(y.y + 0.5, y.y - 1.0, spot.y);
			float seam = inside(seam_zones[i], ragged) * deep;
			if (seam > 0.0 && seam >= here) {
				here = seam;
				rich = 1.0;
				ore_look = seam_veins[i];
				ore_metal = seam_metal[i];
				tint = ore_tint * seam_tints[i];
			}
		}
		if (here > 0.01) {
			vein = veins(spot * (1.0 + lode_stone * 1.4), rich) * smoothstep(0.05, 0.5, here);  // Finer on a boulder.
			// Where a seam reaches open ground its rock breaks through the soil.
			float bare = here * rich * smoothstep(0.76, 0.88, texture(patches, spot.xz / 7.0).g + vein.y * 0.14);
			k = mix(k, vec4(0.0, 1.0, 0.0, 0.0), bare);
			// Broken ore lies along a vein that runs under loose ground.
			ore = vein.x * (1.0 - k.g) * 0.7;
			k *= 1.0 - ore;
		}
	}
	// Carts keep to the same lines and churn the road to mud.
	float mud = 0.0;
	float pool = 0.0;
	float fill = 0.0;
	float damp = 0.0;
	vec3 mud_tint = vec3(0.0);
	vec2 rut_lean = vec2(0.0);
	float rut = 0.0;
	if (road_count > 0 && up.y > 0.75) {
		vec3 road = on_road(spot.xz);
		float half_wide = road.z * 0.5;
		if (abs(road.x) < half_wide + 2.5) {
			float wander = (texture(patches, vec2(road.y / 37.0, 0.3)).g - 0.85) * 3.0;
			float edge = (blotch - 0.85) * 5.0 + (wide - 0.85) * 4.0;
			mud = smoothstep(half_wide + 0.9, half_wide - 0.7, abs(road.x) + edge);
			float x = road.x + wander;
			// Two carts' worth of wheel lines, a goblin cart's width apart.
			for (int i = 0; i < 4; i++) {
				float line = (i < 2 ? -0.35 : 0.5) + (i % 2 == 0 ? -0.72 : 0.72) + (texture(patches, vec2(road.y / 19.0, float(i) * 0.23)).g - 0.85) * 1.1;
				float off = (x - line) / 0.17;
				float cut = exp(-off * off) * (i < 2 ? 1.0 : 0.65);
				rut = max(rut, cut);
				rut_lean.x += off * cut * 1.5;
			}
			rut *= mud;
			rut_lean *= mud;
			// Rain stands in the lowest stretches.
			vec4 way = texture(road_looks, (spot.xz - biome_sheet.xy) / biome_sheet.zw);
			float soaked = way.a * wet / 0.6;
			float low = smoothstep(0.875, 0.80, texture(patches, vec2(road.y / 29.0, road.x / 41.0 + 0.6)).g);
			pool = smoothstep(0.66, 0.80, rut * 0.62 + low * 0.34 + (0.85 - blotch) * 1.3 - texture(patches, spot.xz / 1.9).b * 0.5 + 0.42) * low * mud * soaked * 1.6 * close_up;
			pool = clamp(pool, 0.0, 1.0);
			fill = (rut * 0.5 + low * 0.45 + (0.85 - blotch) * 1.1) * mud * soaked * 1.25 * close_up - step(soaked, 0.05);
			damp = mud * soaked;
			mud_tint = way.rgb;
			k.a += (k.b + k.r * 0.8) * mud * 0.85;
			k.b *= 1.0 - mud * 0.85;
			k.r *= 1.0 - mud * 0.8;
			// The lean runs across the road.
			vec2 a = vec2(dFdx(road.x), dFdy(road.x));
			vec3 sx = dFdx(spot);
			vec3 sy = dFdy(spot);
			vec2 across = normalize(a.x * sx.xz / max(dot(sx.xz, sx.xz), 1e-8) + a.y * sy.xz / max(dot(sy.xz, sy.xz), 1e-8) + 1e-6);
			rut_lean = across * rut_lean.x;
		}
	}
	// Grass creeps out along the ground and thins in tufts. It never fades like paint.
	float tuft = texture(patches, spot.xz / 1.7 + spot.y * 0.21).g * 0.6 + texture(patches, spot.zx / 0.43).b * 0.4;
	float ragged_by = mix(1.0, smoothstep(0.78, 0.93, tuft), close_up);
	k.r *= mix(0.35, 1.9, ragged_by);
	k.a *= mix(1.7, 0.5, ragged_by);
	k = mix(k, k * k * (3.0 - 2.0 * min(k, vec4(1.0))), close_up * 0.8);
	float leaves = 0.0;
	float needles = 0.0;
	if (litter_on && kinds.r > 0.1) {
		// They gather around trees and thin out in ragged drifts. Ground that was dug has none.
		vec2 here = texture(fallen, (spot.xz - fallen_sheet.xy) / fallen_sheet.zw).rg;
		float most = max(here.r, here.g);
		float cover = smoothstep(0.28, 0.54, most + (tuft - 0.86) * 2.2 + (blotch - 0.85) * 1.2) * smoothstep(0.02, 0.15, most);
		cover *= smoothstep(0.1, 0.5, kinds.r) * (1.0 - mud);
		float soft = (k.r + k.a) * cover;
		leaves = soft * here.r / max(here.r + here.g, 0.001);
		needles = soft - leaves;
		k.r *= 1.0 - cover;
		k.a *= 1.0 - cover;
	}
	float scanned = mud_on ? k.a * smoothstep(0.1, 0.6, mud) : 0.0;
	k.a -= scanned;
	float total = k.r + k.g + k.b + k.a + ore + leaves + needles + scanned;
	k /= total;
	ore /= total;
	leaves /= total;
	needles /= total;
	scanned /= total;
	vec3 albedo = vec3(0.0);
	vec3 bump = vec3(0.0);
	vec3 orm = vec3(0.0);
	// Each kind of loose ground by itself: grass, gravel, earth, ore, leaves, needles and mud.
	float part[7] = {k.r, k.b, k.a, ore, leaves, needles, scanned};
	vec3 color[7];
	vec3 lean[7];
	vec3 rest[7];
	for (int i = 0; i < 7; i++) {
		color[i] = vec3(0.0);
		lean[i] = vec3(0.0);
		rest[i] = vec3(0.0);
	}
	layer(spot, grass_albedo, grass_tint, grass_normal, grass_orm, metres.r, step(0.02, part[0]), sides, color[0], lean[0], rest[0]);
	layer(spot, gravel_albedo, gravel_tint, gravel_normal, gravel_orm, metres.b, step(0.02, part[1]), sides, color[1], lean[1], rest[1]);
	layer(spot, earth_albedo, earth_tint, earth_normal, earth_orm, metres.a, step(0.02, part[2]), sides, color[2], lean[2], rest[2]);
	layer(spot, ore_albedo, tint, ore_normal, ore_orm, metres.b, step(0.02, part[3]), sides, color[3], lean[3], rest[3]);
	layer(spot, leaf_albedo, vec3(0.85, 0.98, 1.2), leaf_normal, leaf_orm, 2.35, step(0.02, part[4]), sides, color[4], lean[4], rest[4]);
	layer(spot, needle_albedo, vec3(0.125, 0.130, 0.100), needle_normal, needle_orm, 2.0, step(0.02, part[5]), sides, color[5], lean[5], rest[5]);
	layer(spot, mud_albedo, mud_tint, mud_normal, mud_orm, 1.3, step(0.02, part[6]), sides, color[6], lean[6], rest[6]);
	float loose = 0.0;
	float top = 0.0;
	for (int i = 0; i < 7; i++) {
		part[i] *= step(0.02, part[i]);
		loose += part[i];
		if (edges_on) {
			// Stones stand out of the mud, and grass roots grip the soil.
			part[i] += rest[i].b * 0.55 * smoothstep(0.02, 0.15, part[i]);
			top = max(top, part[i]);
		}
	}
	float kept_all = 0.0001;
	for (int i = 0; i < 7; i++) {
		if (edges_on) {
			part[i] = max(part[i] - top + mix(0.5, 0.16, close_up), 0.0);
		}
		kept_all += part[i];
	}
	for (int i = 0; i < 7; i++) {
		part[i] *= loose / kept_all;
		albedo += color[i] * part[i];
		bump += lean[i] * part[i];
		orm += rest[i] * part[i];
	}
	k.r = part[0];
	ore = part[3];
	leaves = part[4];
	needles = part[5];
	float soaked_in = 0.0;
	float depth = 1.0;
	if (scanned > 0.02) {
		// Water finds its level: it fills the hollows of the mud and leaves the lumps dry.
		float deep = fill - 0.27 - rest[6].b * 0.42;
		float only = smoothstep(0.3, 0.7, scanned);
		pool = smoothstep(0.0, 0.05, deep) * only;
		depth = clamp(deep * 5.0, 0.0, 1.0);
		soaked_in = smoothstep(-0.22, 0.02, deep) * mud * only;
	}
	// Grey, weathered limestone: the scan's own brown is for its cracks.
	float cliff = k.g * (1.0 - level);
	float crack = 0.0;
	if (k.g > 0.02) {
		vec3 at = spot;
		vec3 to_eye = CAMERA_POSITION_WORLD - spot;
		float away = length(to_eye);
		float deep = crack_deep * close_up * smoothstep(0.35, 0.7, k.g) * smoothstep(0.75, 0.5, up.y) * smoothstep(20.0, 10.0, away);
		if (deep > 0.01) {
			at = into_cracks(sides, to_eye / away, deep);
		}
		vec3 grain = vec3(0.0);
		vec3 grain_bump = vec3(0.0);
		vec3 grain_orm = vec3(0.0);
		layer(at, rock_albedo, vec3(1.0), rock_normal, rock_orm, metres.g, 1.0, sides, grain, grain_bump, grain_orm);
		vec3 face = vec3(0.0);
		vec3 face_bump = vec3(0.0);
		float open = 0.0;
		crags(at, sides, face, face_bump, open);
		crack = smoothstep(0.85, 0.35, open);
		float pale = dot(face, vec3(0.30, 0.45, 0.25));
		vec3 stone = mix(vec3(pale), face, 0.22) * rock_face_tint * mix(0.62, 1.38, smoothstep(0.04, 0.34, dot(grain, vec3(0.333))));
		albedo += stone * k.g;
		bump += (face_bump * 1.25 + grain_bump * 0.55) * k.g;
		orm += vec3(grain_orm.r * mix(0.45, 1.0, open), grain_orm.g, 0.0) * k.g;
	}
	// Beds of rock: uneven, tipped and broken off, never ruled lines.
	float along = spot.x + spot.z;
	float warp = texture(patches, vec2(along / 23.0, spot.y / 31.0)).g * 9.0 + blotch * 2.0;
	float bed = texture(patches, vec2(along / 67.0, (spot.y + along * 0.07 + warp * 0.9) / 7.5)).g;
	float seam = smoothstep(0.80, 0.96, bed);
	albedo *= mix(1.0, mix(0.82, 1.10, seam), cliff);
	// Moss and turf cling in patches, thickest where the rock leans back.
	// Seen from far off, woods darken every slope that is not sheer.
	float woods = (1.0 - close_up) * smoothstep(0.78, 0.90, texture(patches, mix(vec2(spot.x + spot.z, spot.y * 1.7), spot.xz, smoothstep(0.5, 0.8, up.y)) / 71.0).g + up.y * 0.10) * smoothstep(0.10, 0.35, up.y) * smoothstep(8.0, 22.0, spot.y);
	float moss = smoothstep(0.86, 0.95, texture(patches, vec2(along / 9.0, spot.y / 6.0)).g * 0.6 + texture(patches, vec2(along / 2.3, spot.y / 1.9)).g * 0.4 + up.y * 0.12);
	albedo = mix(albedo, albedo * vec3(0.50, 0.60, 0.34), moss * k.g * 0.62);
	// Rusty stain in places, and dark runs where water has trickled down.
	float ochre = smoothstep(0.82, 0.96, texture(patches, vec2(along / 14.0, spot.y / 11.0)).g);
	albedo = mix(albedo, albedo * vec3(1.12, 0.96, 0.82), ochre * cliff * 0.5);
	float run = smoothstep(0.86, 0.97, texture(patches, vec2(along / 5.0, spot.y / 38.0)).g);
	albedo *= 1.0 - run * cliff * 0.20 * close_up;
	// Splashed earth and scree colour at the foot.
	float foot = cliff * (1.0 - smoothstep(0.2, 2.4, spot.y + (blotch - 0.85) * 4.0)) * step(-0.05, spot.y);
	albedo = mix(albedo, albedo * vec3(0.72, 0.67, 0.60), foot * 0.5);
	// Upright splits run down the face, each with a shaded and a lit edge.
	vec2 split_at = vec2(along / 9.0 + warp * 0.012, spot.y / 47.0);
	float split_here = texture(patches, split_at).g;
	float split = smoothstep(0.815, 0.755, split_here + (texture(patches, vec2(along / 2.1, spot.y / 3.7)).g - 0.85) * 0.22);
	albedo *= 1.0 - split * cliff * 0.22 * close_up;
	float split_lean = (texture(patches, split_at + vec2(0.012, 0.0)).g - split_here) * 5.0 * cliff;
	bump += vec3(abs(up.z), 0.0, abs(up.x)) * clamp(split_lean, -0.2, 0.2);
	bump.y += (seam - 0.5) * 0.15 * cliff;
	vec2 marks = vec2(0.0);
	if (worked_zone.z > 0.0 && cliff > 0.05) {
		vec2 edge = worked_zone.zw - abs(spot.xz - worked_zone.xy);
		float much = smoothstep(0.0, 8.0, min(edge.x, edge.y)) * cliff;
		if (much > 0.01) {
			marks = work_marks(along, up, much, smoothstep(40.0, 18.0, distance(CAMERA_POSITION_WORLD, spot)), albedo, bump);
		}
	}
	// Hill turf: duller and greener than the scan, browner where it is thin.
	albedo = mix(albedo, albedo * mix(vec3(0.60, 0.56, 0.42), vec3(0.50, 0.60, 0.42), smoothstep(0.76, 0.94, wide)), k.r);
	vec4 land = texture(biomes, (spot.xz - biome_sheet.xy) / biome_sheet.zw);
	if (land.a > 0.01) {
		// Its color, with the light and dark of the ground kept. Cliffs and mud take less of it.
		float pale = clamp(dot(albedo, vec3(0.30, 0.55, 0.15)) / 0.055, 0.0, 2.2);
		float much = land.a * mix(1.0, 0.42, k.g * (1.0 - level)) * (1.0 - max(mud, leaves + needles) * 0.45) * mix(0.72, 1.0, smoothstep(0.76, 0.92, wide)) * (1.0 - ore);
		albedo = mix(albedo, land.rgb * mix(0.55, 1.25, pale / 2.2), much);
		woods *= 1.0 - land.a * 0.75;
	}
	albedo = mix(albedo, vec3(0.030, 0.042, 0.024), woods * 0.85);
	// Ore in the rock: a stain beside each vein, a dark crack at its edge and the mineral inside.
	float lode = 0.0;
	if (vein.y > 0.0) {
		float grain = dot(texture(ore_albedo, (spot.xz + spot.y * vec2(0.7, -0.6)) / 0.9).rgb, vec3(0.333));
		float fleck = smoothstep(0.08, 0.26, grain);
		// A vein is ore and dull gangue by turns, never one flat color.
		float broken = smoothstep(0.76, 0.93, texture(patches, (spot.xz + spot.y * 0.8) / 1.9).g);
		albedo = mix(albedo, albedo * mix(vec3(1.0), ore_look.rgb / max(max(ore_look.r, max(ore_look.g, ore_look.b)), 0.05), 0.45), vein.y * 0.55);
		albedo *= 1.0 - vein.y * (1.0 - vein.x) * 0.25;
		lode = vein.x;
		albedo = mix(albedo, ore_look.rgb * mix(0.35, 1.5, fleck), lode * mix(0.45, 1.0, broken));
		orm.g = mix(orm.g, mix(1.0, ore_look.a, 0.4 + fleck * 0.6), lode);
	}
	// Mud is dark and damp, darkest in the ruts.
	albedo = mix(albedo, albedo * vec3(0.66, 0.60, 0.55), damp);
	albedo *= 1.0 - rut * 0.2;
	bump.xz += rut_lean * 0.7 * (1.0 - pool) * close_up;
	bump *= mix(1.35, 0.06, pool);
	albedo *= mix(vec3(1.0), vec3(0.52, 0.49, 0.46), soaked_in);
	albedo = mix(albedo, mud_on ? vec3(0.020, 0.017, 0.012) : vec3(0.035, 0.030, 0.024), pool * mix(0.35, 0.90, depth));
	// No daylight, no moss: dark stone that drips, with thin water standing on the level floor.
	float drip = 0.0;
	float film = 0.0;
	if (cave > 0.01) {
		float grey = dot(albedo, vec3(0.3, 0.45, 0.25));
		albedo = mix(albedo, mix(vec3(grey), albedo, 0.45) * vec3(0.74, 0.80, 0.86), cave);
		drip = cave * smoothstep(0.70, 0.92, texture(patches, vec2(spot.x + spot.z, spot.y * 0.5) / 7.0).g);
		film = cave * smoothstep(0.90, 0.97, up.y) * smoothstep(0.84, 0.79, texture(patches, spot.xz / 15.0).g * 0.75 + blotch * 0.25);
		albedo *= 1.0 - drip * 0.3 - film * 0.45;
		bump *= 1.0 - film * 0.93;
	}
	ALBEDO = albedo * mix(0.75, 1.15, smoothstep(0.7, 1.0, wide)) * mix(0.88, 1.06, smoothstep(0.7, 1.0, blotch));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(mix(up, vec3(0.0, 1.0, 0.0), pool) + bump), 0.0)).xyz);
	AO = mix(orm.r * (1.0 - crack * 0.6) * (1.0 - rut * 0.15), 1.0, pool);
	AO_LIGHT_AFFECT = 0.25;
	// Dusty where it is dry. Damp mud and the dark runs down a cliff catch the light.
	float shine = clamp(damp * (0.35 + rut * 0.5) + run * cliff * 0.7 * wet + marks.y * 0.95 + marks.x * 0.4, 0.0, 1.0);
	ROUGHNESS = mix(mix(mix(1.0 - (1.0 - orm.g) * 0.55, 0.55, shine), 0.50, soaked_in * 0.85), mud_on ? 0.05 : 0.11, pool);
	shine = max(shine, soaked_in);
	SPECULAR = mix(mix(mix(0.16, 0.08, k.r), 0.24, shine), 0.45, pool);
	ROUGHNESS = mix(mix(ROUGHNESS, 0.38, drip), 0.07, film);
	SPECULAR = mix(mix(SPECULAR, 0.45, drip), 0.5, film);
	// Metal and coal catch the light. Nothing glows.
	SPECULAR = mix(SPECULAR, 0.3, lode);
	METALLIC = lode * ore_metal;
}
