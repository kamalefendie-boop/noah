shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D water : filter_linear, repeat_disable;
uniform float frozen_time = -1.0;
uniform vec2 extent;
uniform vec2 margin;
uniform vec2 banks;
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
	q.x -= .035*sin(phase);
	q.y += (hash(key+8.)-.5)*.51 + .044*sin(q.x*11.+phase) + q.x*q.x*.63 + .016*sin(q.x*41.+phase);
	float tip = 1.-smoothstep(.06, .22+.18*hash(key-17.), abs(q.x));
	float aa = max(.008, fwidth(cell.y)*.54);
	float stroke = 1.-smoothstep(-aa,aa,abs(q.y)-.046*tip);
	float echo = 1.-smoothstep(-aa,aa,abs(q.y-.135-.038*sin(phase))-.019*tip);
	return (stroke+.56*echo)*tip*smoothstep(.08,.47,k)*(.64+.36*sin(phase));
}

float bank_mask(vec2 uv) {
	// Сглаживание поперёк исходной сетки 0,5 м.
	vec2 dx = vec2(.38/extent.x,0.);
	return .38*texture(water,uv).r
		+.24*(texture(water,uv+dx).r+texture(water,uv-dx).r)
		+.07*(texture(water,uv+dx*2.).r+texture(water,uv-dx*2.).r);
}

// Мелкие камни неподвижны. Только прибой накрывает их и уходит.
vec2 shingle(vec2 p) {
	vec2 tile = floor(p);
	float seed = hash(tile);
	vec2 delta = fract(p)-.5+.35*(vec2(seed,hash(tile-8.))-.5);
	delta.y += delta.x*(seed-.5)*.76;
	float r = length(delta*vec2(.91,1.36));
	float size = mix(.094,.31,hash(tile+4.));
	float shape = 1.-smoothstep(size-.054,size+.047,r);
	float bevel = smoothstep(.035,size,r)*(.53*delta.x-delta.y)*4.;
	return vec2(shape,max(0.,.24+.42*seed+bevel));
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
	// На краю маска отвечает за форму берега, но не может утопить опору.
	// Отклонение линии воды от стыка клеток не больше 0,25 м.
	float inset = min(p.y-banks.x,banks.y-p.y);
	if (inset< -1.1) { discard; }
	float bend = noise2(p*1.17);
	float chipped = noise2(p*4.72+2.6*bend);
	float contour = inset+.094*(cover-.5)+.182*(bend-.5)+.05*(chipped-.5)+.036*(noise2(p*10.)-.5);
	float wave = .4*shore*sign(banks.x+banks.y-2.*p.y);
	cover = smoothstep(-.42,.42,contour+wave);
	// Влажный след шире прибоя и не повторяет каждое колебание.
	float damp = smoothstep(-.69,-.06,contour+.36*(chipped-.5)+.15*(bend-.5));
	if (max(cover,damp)<.015) { discard; }
	float ford = texture(water,centre).g;
	// Переход на мель растягиваем вдоль +X, чтобы границы маски
	// не пересекали всю реку резкими поперечными полосами.
	vec2 along = vec2(1./extent.x,0.);
	float shoal = .28*ford;
	for (int i=1; i<=3; i++) {
		vec2 delta = along*float(i)*.88;
		shoal += (.22-.05*float(i))*(texture(water,centre+delta).g+texture(water,centre-delta).g);
	}
	float depth = .0;
	for (int i=1; i<=4; i++) {
		vec2 step_uv = vec2(0.,float(i)*.97/extent.y);
		depth += .25*min(texture(water,centre+step_uv).r,texture(water,centre-step_uv).r);
	}
	float drift = noise2(p*vec2(.34,2.7)-vec2(t*.10,0.))-.5;
	depth = smoothstep(.0,.97,depth+.13*drift)*(1.-.68*shoal);
	float grain = noise2(p*vec2(4.2,21.)-vec2(t*1.2,0.))-.5;
	// Широкие пряди русла разрываются на быстрых участках.
	float braid = noise2(p*vec2(.38,1.1)-vec2(.21*t,0.));
	vec2 pen = p+vec2(0.,.24*drift+.013*grain+.29*braid);
	float slow = ripple(pen,t,vec2(.72,7.3),.19);
	float fast = ripple(pen,t,vec2(.183,2.4),1.08);
	float eddy = ripple(pen+11.,t,vec2(.47,4.6),.37);
	float brisk = smoothstep(.27,.93,depth);
	float ink = mix(slow+.79*eddy, fast*smoothstep(.14,.66,braid)+.24*eddy,brisk);
	vec3 river = mix(vec3(.061,.047,.024),vec3(.013,.010,.0046),depth);
	river *= vec3(2.03,2.20,2.41);
	river *= (1.+.31*drift+.21*grain+.24*(braid-.5))*(1.-.91*min(1.,ink));
	float lace = sin(cover*41.+drift*6.+grain*3.-t*2.);
	float froth = smoothstep(.52,.96,lace)*smoothstep(-.22,.21,grain+drift)
		*(1.-smoothstep(.62,.98,cover));
	river += vec3(.38,.31,.22)*froth;
	// Бумага проступает на коротком участке гребня. Блик гаснет вместе со штрихом.
	float flicker = sin(t*2.4+drift*4.+p.y*3.);
	river += vec3(.56,.47,.32)*smoothstep(.63,.97,slow)*smoothstep(.8,.99,flicker)
		*smoothstep(.04,.33,grain);
	float wet = damp*(.71+.24*grain);
	float edge = smoothstep(.467,.508,cover);
	vec2 border = min(uv,1.-uv)*extent;
	vec3 shore_colour = vec3(.006,.003,.001);
	if (edge<1.) {
		vec2 stones = shingle(p*vec2(8.4,10.7)+vec2(.28*chipped,.62*bend));
		vec2 chips = shingle(p*vec2(15.6,18.2)+.46*chipped);
		float group = smoothstep(.22,.72,bend*.46+chipped*.54);
		float gravel = max(stones.x,.64*chips.x)*group;
		float top = stones.x>chips.x ? stones.y : chips.y;
		shore_colour += vec3(.114,.086,.050)*gravel*top;
		wet = max(wet,gravel*smoothstep(.07,.31,damp));
	}
	vec3 colour = mix(shore_colour,river,edge);
	ALBEDO = mix(vec3(.011,.007,.005),colour,smoothstep(0.,10.,min(border.x,border.y)));
	ALPHA = mix(.88*wet,.91+.09*depth-.36*mix(shoal,ford,.28),edge)*(grid ? .64 : 1.);
}
