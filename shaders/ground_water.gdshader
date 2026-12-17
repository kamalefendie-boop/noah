shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D water : filter_linear, repeat_disable;
uniform float frozen_time = -1.0;
uniform vec2 extent;
uniform vec2 margin;
uniform bool grid;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1,0)), t.x),
		mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), t.x), t.y);
}


// Отдельные сужающиеся штрихи вдоль течения. Фазы соседних полос независимы.
float ripple(vec2 p, float t) {
	vec2 cell = p * vec2(1.21, 5.8);
	float row = floor(cell.y);
	cell.x += hash(vec2(row, 7.0))*8.0;
	vec2 key = floor(cell);
	float k = hash(key);
	float phase = t*.73 + k*43.;
	vec2 q = fract(cell) - .5;
	q.x -= .12*sin(phase);
	q.y += (hash(key+8.)-.5)*.51 + .036*sin(q.x*18.+phase) + q.x*q.x*1.1;
	float tip = 1.-smoothstep(.03, .12+.19*hash(key-17.), abs(q.x));
	float aa = max(.009, fwidth(cell.y)*.52);
	float stroke = 1.-smoothstep(-aa,aa,abs(q.y)-.039*tip);
	return stroke*tip*smoothstep(.55,.86,k)*(.59+.41*sin(phase));
}

void fragment() {
	vec2 p = ground;
	vec2 uv = (p + margin) / extent;
	float t = frozen_time < 0. ? TIME : frozen_time;
	float shore = (noise2(p*4.)-.5)*.21 + (noise2(p*16.)-.5)*.085;
	float cover = texture(water, uv+vec2(.0,shore/extent.y)).r;
	float stroke = ripple(p,t);
	vec3 river = vec3(.026,.024,.017) * (.94 + .12*noise2(p*vec2(1.4,8.)));
	river += vec3(.114,.092,.061)*stroke;
	river *= .57 + .43*smoothstep(.47,.58,cover);
	vec2 border = min(uv,1.-uv)*extent;
	ALBEDO = mix(vec3(.011,.007,.005),river,smoothstep(0.,10.,min(border.x,border.y)));
	ALPHA = smoothstep(.425,.48,cover)*(grid ? .64 : 1.);
}
