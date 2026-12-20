shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D water : filter_linear, repeat_disable;
uniform vec2 extent;
uniform vec2 margin;
uniform float frozen_time = -1.;
varying vec2 world;
varying float seed;
varying flat float crest;
varying vec2 local;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	local = vec2(world.x-MODEL_MATRIX[3].x+.62,VERTEX.z*1.45);
	crest = INSTANCE_CUSTOM.r;
	seed = float(INSTANCE_ID)*17.3;
}

void fragment() {
	float t = frozen_time < 0. ? TIME : frozen_time;
	vec2 p = local;
	// Узкий след расширяется за камнем и постепенно распадается.
	float x = p.x;
	float wave = sin(14.*x-5.*t+seed)+.5*sin(29.*x-8.*t+seed);
	float side = abs(p.y+.057*wave);
	float arc = side-.36-(.39+.06*sin(seed))*x;
	float trim = smoothstep(.0,.21,x)*(1.-smoothstep(.28,1.46+.12*sin(seed),x));
	float chop = sin(33.*arc+wave+sin(37.*p.y+seed)-t*3.);
	float foam = crest*smoothstep(.28,.98,chop)*(1.-smoothstep(.035,.25,abs(arc)));
	float ink = (1.-smoothstep(-.14,.08,arc))*(.48+.38*sin(31.*p.y+wave*2.));
	float cover = texture(water,(world+margin)/extent).r;
	ALBEDO = mix(vec3(.004,.002,.001),vec3(.60,.52,.38),foam);
	ALPHA = max(.58*ink,.72*foam)*trim*smoothstep(.57,.93,cover);
}
