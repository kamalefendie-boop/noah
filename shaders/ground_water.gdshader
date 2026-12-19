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


// Скорость постоянна вдоль каждой дорожки, иначе со временем штрихи растянутся.
float ripple(vec2 p, float t, vec2 scale, float speed) {
	vec2 cell = p*scale;
	float row = hash(vec2(floor(cell.y),7.));
	cell.x += row*8.-t*scale.x*speed*(.78+.44*row);
	vec2 key = floor(cell);
	float k = hash(key);
	float phase = t*1.53 + k*43.;
	vec2 q = fract(cell) - .5;
	q.x -= .085*sin(phase);
	q.y += (hash(key+8.)-.5)*.51 + .060*sin(q.x*14.+phase) + q.x*q.x*.63 + .016*sin(q.x*41.+phase);
	float tip = 1.-smoothstep(.06, .22+.18*hash(key-17.), abs(q.x));
	float aa = max(.008, fwidth(cell.y)*.54);
	float stroke = 1.-smoothstep(-aa,aa,abs(q.y)-.039*tip);
	float echo = 1.-smoothstep(-aa,aa,abs(q.y-.135-.038*sin(phase))-.024*tip);
	return (stroke+.56*echo)*tip*smoothstep(.08,.47,k)*(.64+.36*sin(phase));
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
	shore += .052*sin(t*1.72+p.x*2.7+shore*21.)+.019*sin(t*2.9-p.x*6.3);
	vec2 centre = uv+vec2(0.,shore/extent.y);
	vec2 dy = vec2(0.,.26/extent.y);
	float cover = .54*bank_mask(centre)+.23*(bank_mask(centre+dy)+bank_mask(centre-dy));
	// Вторая компонента маски — мель. Берега ищем поперёк русла.
	if (cover<.015) { discard; }
	float ford = texture(water,centre).g;
	float depth = .0;
	for (int i=1; i<=4; i++) {
		vec2 step_uv = vec2(0.,float(i)*.97/extent.y);
		depth += .25*min(texture(water,centre+step_uv).r,texture(water,centre-step_uv).r);
	}
	float drift = noise2(p*vec2(.73,2.7)-vec2(t*.28,0.))-.5;
	depth = smoothstep(.0,.91,depth+.13*drift)*(1.-.68*ford);
	float grain = noise2(p*vec2(4.2,21.)-vec2(t*1.2,0.))-.5;
	vec2 pen = p+vec2(0.,.072*drift+.009*grain);
	float slow = ripple(pen,t,vec2(.83,6.1),.23);
	float fast = ripple(pen,t,vec2(.58,4.3),.82);
	float ink = ripple(pen+11.,t,vec2(1.46,10.7),.46);
	vec3 river = mix(vec3(.046,.052,.045),vec3(.019,.023,.021),depth);
	river *= 1.+.53*drift+.26*grain-.84*ink;
	river += vec3(.19,.172,.13)*(slow*(1.-.85*depth)+fast*(.12+.88*depth));
	float lace = sin(cover*41.+drift*6.+grain*3.-t*2.);
	float froth = smoothstep(.52,.96,lace)*smoothstep(-.22,.21,grain+drift)
		*(1.-smoothstep(.62,.98,cover));
	river += vec3(.38,.31,.22)*froth;
	// Бумага проступает на коротком участке гребня. Блик гаснет вместе со штрихом.
	float flicker = sin(t*2.4+drift*4.+p.y*3.);
	river += vec3(.56,.47,.32)*smoothstep(.59,.96,fast)*smoothstep(.74,.99,flicker)
		*smoothstep(-.1,.29,grain);
	float wet = smoothstep(.016,.29,cover);
	float edge = smoothstep(.467,.508,cover);
	vec2 border = min(uv,1.-uv)*extent;
	vec3 colour = mix(vec3(.009,.006,.0035),river,edge);
	ALBEDO = mix(vec3(.011,.007,.005),colour,smoothstep(0.,10.,min(border.x,border.y)));
	ALPHA = mix(.88*wet,.86+.14*depth-.19*ford,edge)*(grid ? .64 : 1.);
}
