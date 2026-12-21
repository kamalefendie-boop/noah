shader_type spatial;

uniform sampler2D diffuse : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normals : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_map : hint_default_white;
uniform sampler2D metal_map : hint_default_white;
uniform vec4 tint : source_color;
uniform float metal;
uniform float rough;
uniform float strength;

#include "res://shaders/fabric_uniforms.gdshaderinc"
void vertex() {
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}

}

void fragment() {
	// Подмешиваем нормаль деформированной поверхности к мелким деталям ткани.
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	if (fabric_weight > 0.0 && dot(face, face) > 1e-14) {
		vec3 n = normalize(face);
		NORMAL = normalize(mix(NORMAL, n * sign(dot(n, NORMAL)), 0.36 * fabric_weight));
	}
	ALBEDO = tint.rgb * texture(diffuse, UV).rgb;
	METALLIC = metal * texture(metal_map, UV).b;
	ROUGHNESS = rough * texture(rough_map, UV).g;
	NORMAL_MAP = texture(normals, UV).rgb;
	NORMAL_MAP_DEPTH = strength;
}
