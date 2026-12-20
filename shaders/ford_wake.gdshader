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
	float wave = sin(8.*x-4.*t+seed)+.32*sin(19.*x-6.*t+seed);
	float side = abs(p.y+.028*wave);
	float arc = side-.27-(.30+.07*sin(seed))*x;
	float trim = smoothstep(.09,.26,x)*(1.-smoothstep(.48,1.43+.13*sin(seed),x));
	float chop = sin(17.*x+seed-5.*t+wave);
	float foam = crest*smoothstep(-.64,.52,chop)*(1.-smoothstep(.01,.115,abs(arc)));
	float ink = (1.-smoothstep(-.14,.08,arc))*(.32+.22*sin(23.*p.y+wave*2.));
	float cover = texture(water,(world+margin)/extent).r;
	ALBEDO = mix(vec3(.004,.002,.001),vec3(.48,.40,.27),foam);
	ALPHA = max(.81*ink,.45*foam)*trim*smoothstep(.57,.93,cover);
}
