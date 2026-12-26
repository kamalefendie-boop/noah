shader_type spatial;
// Для стандартных материалов GLB до полного выхода меча из ножен.
instance uniform float blade_limit : instance_index(7) = 0.;
uniform sampler2D steel_color : source_color, filter_linear_mipmap;
uniform sampler2D steel_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D steel_finish : hint_default_white, filter_linear_mipmap;
uniform float rough = 1.;
uniform float metal = 1.;
void vertex(){
	if(blade_limit>0.) VERTEX.y=min(VERTEX.y,blade_limit);
}
void fragment(){
	ALBEDO=texture(steel_color,UV).rgb;
	NORMAL_MAP=texture(steel_normal,UV).rgb;
	vec2 finish=texture(steel_finish,UV).gb;
	ROUGHNESS=finish.x*rough;
	METALLIC=finish.y*metal;
}
