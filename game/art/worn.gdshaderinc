// How worn.gdshader and belt.gdshader draw. See worn.gdshader.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray albedo_maps : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_maps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray orm_maps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint[32] : source_color;
uniform vec4 about[32]; // which picture, what it is (0 wood, 1 iron, 2 copper or brass, 3 stone, 4 soft), how faded (z)
uniform float rust_picture = 0.0;

varying flat int material;
varying vec4 state;
varying vec4 piece;

#ifdef BELT
// The slats of a belt are lengths of one metre, laid end to end round and round. Each instance's
// custom data says which length it is. What is past either end is folded flat, inside the drum.
instance uniform float moved = 0.0; // metres
instance uniform vec2 run_of = vec2(1.0, 1.0); // how many lengths, and how long each is
#endif

void vertex() {
#ifdef BELT
	VERTEX.z = clamp(VERTEX.z + mod(INSTANCE_CUSTOM.x + moved / run_of.y, run_of.x + 1.0) - 1.0, 0.0, run_of.x) * run_of.y;
#endif
	material = int(round(COLOR.a * 255.0));
	state = COLOR;
	piece = CUSTOM0;
}

void fragment() {
	float picture = about[material].x;
	int kind = int(about[material].y);
	vec3 color = texture(albedo_maps, vec3(UV, picture)).rgb * tint[material].rgb;
	color = mix(color, tint[material].rgb * vec3(0.17, 0.125, 0.085), about[material].z);
	vec3 orm = texture(orm_maps, vec3(UV, picture)).rgb;
	vec3 rust = texture(albedo_maps, vec3(UV * 0.43 + 0.37, rust_picture)).rgb;
	float patchy = texture(orm_maps, vec3(UV * 0.43 + 0.37, rust_picture)).g;
	float coarse = texture(orm_maps, vec3(UV * 0.11 + 0.71, rust_picture)).g;
	patchy = clamp((patchy * 0.55 + coarse * 0.45 - 0.78) * 6.0 + 0.5, 0.0, 1.0);

	float open = state.r;
	float metal = orm.b;
	float rough = orm.g;
	color *= mix(0.74, 1.22, piece.r);

	// How far this spot is from an edge that hands, ropes and ore rub against.
	float width = kind == 1 || kind == 2 ? 0.0055 : 0.011;
	float rubbed = state.g;
	if (UV2.y > 0.0) {
		rubbed = max(rubbed, 1.0 - smoothstep(0.0, width, UV2.y - abs(UV2.x) + (patchy - 0.35) * width * 1.6));
	}
	rubbed *= smoothstep(0.2, 0.6, open) * smoothstep(1.0, kind == 1 ? 0.45 : 0.35, patchy);

	if (kind == 0) {
		float grey = dot(color, vec3(0.3, 0.6, 0.1));
		color = mix(color, vec3(grey) * vec3(1.02, 1.0, 0.95), 0.18);
		color = mix(color, color * 1.7 + vec3(0.03, 0.022, 0.012), rubbed * 0.55);
		rough = mix(rough, 0.72, rubbed * 0.5);
	} else if (kind == 1) {
		float rusty = smoothstep(0.55, 1.0, patchy * 0.85 + (1.0 - open) * 0.3);
		color = mix(vec3(dot(color, vec3(0.3, 0.6, 0.1))) * vec3(1.0, 0.97, 0.94), color, 0.35) * 0.8;
		color = mix(color, rust * vec3(0.36, 0.30, 0.27), rusty * 0.7);
		rough = mix(rough, 0.92, rusty * 0.8);
		metal = mix(metal, 0.1, rusty * 0.8);
		color = mix(color, vec3(0.34, 0.325, 0.30), rubbed * 0.75);
		rough = mix(rough, 0.36, rubbed * 0.7);
		metal = mix(metal, 0.95, rubbed * 0.7);
	} else if (kind == 2) {
		float dull = smoothstep(0.45, 0.9, patchy * 0.7 + (1.0 - open) * 0.6);
		color = mix(color, color * vec3(0.38, 0.42, 0.36), dull * 0.8);
		rough = mix(rough, 0.85, dull * 0.7);
		color = mix(color, color * 1.5 + 0.03, rubbed * 0.6);
		rough = mix(rough, 0.3, rubbed * 0.6);
	} else if (kind == 3) {
		color = mix(color, color * 1.35, rubbed * 0.5);
	} else {
		color = mix(color, color * 1.3, rubbed * 0.4);
	}

	// Dirt settles where nothing rubs it off.
	color *= mix(0.42, 1.0, smoothstep(0.0, 0.85, open));
	float grease = piece.b * smoothstep(0.8, 0.25, patchy);
	color = mix(color, vec3(0.022, 0.018, 0.014), grease * 0.85);
	rough = mix(rough, 0.34, grease * 0.8);
	float mud = smoothstep(0.2, 0.9, piece.g * (0.3 + 1.1 * patchy));
	color = mix(color, vec3(0.052, 0.038, 0.026) * (0.6 + 0.7 * patchy), mud * 0.7);
	rough = mix(rough, 0.95, mud);
	metal *= 1.0 - mud;
	float soot = smoothstep(0.1, 0.85, state.b * (0.6 + 0.8 * patchy));
	color = mix(color, vec3(0.017, 0.015, 0.014), soot * 0.88);
	rough = mix(rough, 0.93, soot);
	metal *= 1.0 - soot;

	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = clamp(rough, 0.18, 1.0);
	AO = orm.r * open;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = texture(normal_maps, vec3(UV, picture)).rgb;
	NORMAL_MAP_DEPTH = kind == 0 ? 1.35 : 1.0;
}
