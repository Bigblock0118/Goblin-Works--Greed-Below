shader_type spatial;
// For ground and rock faces. Same look as the other materials, but large soft patches
// of light and dark hide the repeat over wide areas.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : source_color, filter_linear_mipmap, repeat_enable;
uniform float metres = 2.0;

void fragment() {
	vec2 at = UV / metres;
	vec3 orm = texture(orm_texture, at).rgb;
	// Two sizes that never line up.
	vec3 patch = texture(patches, UV / 23.0).rgb * texture(patches, UV.yx / 61.0).rgb;
	ALBEDO = texture(albedo_texture, at).rgb * patch * 1.25;
	NORMAL_MAP = texture(normal_texture, at).rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
}
