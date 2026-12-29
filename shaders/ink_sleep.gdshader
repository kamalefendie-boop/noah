shader_type canvas_item;
#include "res://shaders/ink_edge.gdshaderinc"

void fragment() {
	float a = ink_edge(UV,COLOR.a);
	COLOR = vec4(vec3(.087,.054,.038)*(1.-a),a);
}
