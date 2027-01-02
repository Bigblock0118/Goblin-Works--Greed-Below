shader_type spatial;
render_mode diffuse_burley;
// A loose boulder in the same stone as the cliffs: the cliff scan for its breaks, the fine rock scan
// for its grain, moss on top and damp soil around its foot. The scans are laid on in meters, so
// boulders of every size show the same grain.
#include "res://art/grow_in.gdshaderinc"

uniform sampler2D crag_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crag_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform vec3 rock_face_tint = vec3(0.37, 0.385, 0.40);
uniform float crag_metres = 9.0;
uniform float grain_metres = 1.7;
uniform float soil = 1.0;  // How much earth has splashed on its foot.

varying vec3 spot;
varying vec3 facing;
varying vec3 world_up;
varying vec3 place;

void vertex() {
	float big = length(MODEL_MATRIX[0].xyz);
	spot = VERTEX * big;
	facing = NORMAL;
	world_up = normalize((vec4(0.0, 1.0, 0.0, 0.0) * MODEL_MATRIX).xyz);
	place = MODEL_MATRIX[3].xyz * 0.37;
	VERTEX *= grown(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	vec3 up = normalize(facing);
	vec3 sides = pow(abs(up), vec3(6.0));
	sides /= sides.x + sides.y + sides.z;
	vec3 at = spot + place;
	vec3 face = vec3(0.0);
	vec3 grain = vec3(0.0);
	vec3 bump = vec3(0.0);
	for (int axis = 0; axis < 3; axis++) {
		vec2 uv = axis == 0 ? vec2(at.z, -at.y) : (axis == 1 ? at.xz : vec2(at.x, -at.y));
		face += texture(crag_albedo, uv / crag_metres).rgb * sides[axis];
		grain += texture(grain_albedo, uv / grain_metres).rgb * sides[axis];
		vec2 n = (texture(crag_normal, uv / crag_metres).rg * 2.0 - 1.0) * 0.8 + (texture(grain_normal, uv / grain_metres).rg * 2.0 - 1.0) * 0.6;
		bump += (axis == 0 ? vec3(0.0, n.y, n.x) : (axis == 1 ? vec3(n.x, 0.0, -n.y) : vec3(n.x, n.y, 0.0))) * sides[axis];
	}
	float pale = dot(face, vec3(0.30, 0.45, 0.25));
	vec3 stone = mix(vec3(pale), face, 0.22) * rock_face_tint * mix(0.62, 1.38, smoothstep(0.04, 0.34, dot(grain, vec3(0.333))));
	// Moss settles where the stone leans back.
	float lie = dot(up, world_up);
	float blotch = texture(patches, at.xz / 2.3).g * 0.6 + texture(patches, at.zx / 0.7).g * 0.4;
	float moss = smoothstep(0.84, 0.93, blotch + (lie - 0.75) * 0.22);
	stone = mix(stone, mix(stone * vec3(0.50, 0.60, 0.34), vec3(0.050, 0.062, 0.022), 0.45), moss * 0.85);
	// Splashed soil at the foot.
	float foot = 1.0 - smoothstep(0.02, 0.45, dot(spot, world_up) + (blotch - 0.85) * 1.6);
	foot *= soil;
	stone = mix(stone, stone * vec3(0.55, 0.47, 0.38), foot * 0.8);
	ALBEDO = stone;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(up + bump), 0.0)).xyz);
	AO = 1.0 - foot * 0.45;
	AO_LIGHT_AFFECT = 0.2;
	ROUGHNESS = 0.88;
	SPECULAR = mix(0.2, 0.08, moss);
}
