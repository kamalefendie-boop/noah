// Цвет для игровой камеры. Карту туши и широкое пятно читаем отдельно.
uniform bool compact_colour=false;
void colour_scales(vec2 uv, out vec3 raw, out vec3 tone, out vec3 wide){
	if(compact_colour){
		tone=texture(pigment,uv,.91).rgb;
		raw=tone;
	}else{
		raw=texture(pigment,uv,.59).rgb;
		tone=texture(pigment,uv,1.12).rgb;
	}
	wide=texture(pigment,uv,2.04).rgb;
}
