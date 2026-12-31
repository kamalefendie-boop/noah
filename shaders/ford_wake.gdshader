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
varying vec2 rock;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	local = vec2(world.x-MODEL_MATRIX[3].x+.62,VERTEX.z*1.45);
	crest = INSTANCE_CUSTOM.r;
	float a = INSTANCE_CUSTOM.a;
	vec2 d = world-MODEL_MATRIX[3].xz+vec2(.62,0.);
	rock = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*d/max(vec2(.025),INSTANCE_CUSTOM.gb);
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
	// Короткая дуга на встречной стороне. Противоположный край рвётся по ходу струи.
	float r = length(rock);
	float phase = t*2.6+seed+rock.y*5.;
	float rim = r-.501-.032*sin(phase)-.015*wave;
	float lip = 1.-smoothstep(.011,.052,abs(rim));
	float echo = 1.-smoothstep(.0,.038,abs(rim-.115-.025*sin(phase-1.4)));
	float upstream = 1.-smoothstep(-.12,.085,x);
	float glint = (.38+.62*crest)*upstream*(.83*lip+.29*echo)*smoothstep(-.61,.83,sin(phase)+.49);
	ALBEDO = mix(vec3(.004,.002,.001),vec3(.60,.52,.38),max(foam,smoothstep(.04,.62,glint)));
	ALPHA = max(max(.58*ink,.72*foam)*trim,.86*glint)*smoothstep(.57,.93,cover);
}
