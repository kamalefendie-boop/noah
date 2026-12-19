shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D water : filter_linear, repeat_disable;
uniform vec2 extent;
uniform vec2 margin;
uniform float frozen_time = -1.;
varying vec2 world;
varying float seed;
varying vec2 local;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	local = vec2(world.x-MODEL_MATRIX[3].x+.62,VERTEX.z*1.45);
	seed = float(INSTANCE_ID)*17.3;
}

void fragment() {
	float t = frozen_time < 0. ? TIME : frozen_time;
	vec2 p = local;
	float wave = sin(13.*p.x-6.*t+seed)+.5*sin(33.*p.x-9.*t+seed);
	float bend = abs(p.y+.041*wave);
	float arc = length(vec2(min(0.,p.x)*2.1,bend))-.46-.32*max(0.,p.x);
	float trim = (1.-smoothstep(.07,1.35,p.x))*smoothstep(-.36,-.22,p.x);
	float chop = sin(42.*arc+wave+sin(62.*p.y+seed)-t*4.);
	float foam = smoothstep(.45,.99,chop)*(1.-smoothstep(.01,.205,abs(arc)));
	float cover = texture(water,(world+margin)/extent).r;
	ALBEDO = vec3(.45,.384,.278);
	ALPHA = .54*foam*trim*smoothstep(.57,.93,cover);
}
