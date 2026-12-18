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


// Длинные редкие штрихи вытянуты вдоль реки.
float ripple(vec2 p, float t) {
	vec2 cell = p*vec2(.36, 2.8);
	cell.x += hash(vec2(floor(cell.y),7.))*8.;
	vec2 key = floor(cell);
	float k = hash(key);
	float phase = t*.53 + k*43.;
	vec2 q = fract(cell) - .5;
	q.x -= .085*sin(phase);
	q.y += (hash(key+8.)-.5)*.51 + .060*sin(q.x*14.+phase) + q.x*q.x*.63 + .016*sin(q.x*41.+phase);
	float tip = 1.-smoothstep(.06, .22+.18*hash(key-17.), abs(q.x));
	float aa = max(.008, fwidth(cell.y)*.54);
	float stroke = 1.-smoothstep(-aa,aa,abs(q.y)-.021*tip);
	return stroke*tip*smoothstep(.56,.88,k)*(.64+.36*sin(phase));
}

float bank_mask(vec2 uv) {
	// Сглаживание поперёк исходной сетки 0,5 м.
	vec2 dx = vec2(.38/extent.x,0.);
	return .38*texture(water,uv).r
		+.24*(texture(water,uv+dx).r+texture(water,uv-dx).r)
		+.07*(texture(water,uv+dx*2.).r+texture(water,uv-dx*2.).r);
}

void fragment() {
	vec2 p = ground;
	vec2 uv = (p + margin) / extent;
	float t = frozen_time < 0. ? TIME : frozen_time;
	float shore = (noise2(p*.89)-.5)*.17 + (noise2(p*2.08)-.5)*.027;
	vec2 centre = uv+vec2(0.,shore/extent.y);
	vec2 dy = vec2(0.,.26/extent.y);
	float cover = .54*bank_mask(centre)+.23*(bank_mask(centre+dy)+bank_mask(centre-dy));
	float drift = noise2(p*vec2(.63,1.65)-vec2(t*.051,0.))-.5;
	float grain = noise2(p*vec2(2.2,7.3)-vec2(t*.14,0.))-.5;
	vec3 river = vec3(.028,.027,.021) * (1.+.45*drift+.16*grain);
	river += vec3(.082,.074,.056)*ripple(p,t);
	river *= .54 + .46*smoothstep(.48,.84,cover);
	float wet = smoothstep(.016,.12,cover);
	float edge = smoothstep(.467,.508,cover);
	vec2 border = min(uv,1.-uv)*extent;
	vec3 colour = mix(vec3(.009,.006,.0035),river,edge);
	ALBEDO = mix(vec3(.011,.007,.005),colour,smoothstep(0.,10.,min(border.x,border.y)));
	ALPHA = mix(.76*wet,1.,edge)*(grid ? .64 : 1.);
}
