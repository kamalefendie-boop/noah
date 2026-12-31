shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D weights0 : filter_linear, repeat_disable;
uniform sampler2D weights1 : filter_linear, repeat_disable;
uniform sampler2D earth_dry : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_floor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bank : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool grid = false;
uniform bool ford_bed = false;
uniform vec2 extent;
uniform vec2 margin;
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

vec3 layer(sampler2D tex, vec2 uv, float mix_factor, float bias) {
	vec2 second = mat2(vec2(.63,.777), vec2(-.777,.63)) * uv * 1.24 + vec2(.33, .71);
	return mix(texture(tex, uv, bias).rgb, texture(tex, second, bias).rgb, mix_factor);
}

// Светлый резец и тёмные борозды исходного рисунка задают локальную высоту.
float relief(vec3 ink, float median) {
	float tone = sqrt(dot(ink, vec3(.25,.63,.12)));
	return clamp((tone - median)*4.8, -.45, .45);
}

float peak(vec4 v) {
	return max(max(v.r,v.g), max(v.b,v.a));
}

void fragment() {
	vec2 p = ground;
	vec2 q = (p + margin) / extent;
	vec2 warp = vec2(noise2(p*.72), noise2(p*.73+41.0)) - .5;
	float shoal = 1.;
	if (ford_bed) {
		float radius = length((UV-.5)*2. + warp*.10);
		// Край отмели разбираем группами камешков, а не отдельными пикселями.
		shoal = 1.-smoothstep(.59,.98,radius);
		float gravel_edge = .66*noise2(p*4.1+warp)+.34*noise2(p*16.);
		if (shoal <= .21+.58*gravel_edge) { discard; }
	}
	vec2 edge = (warp*.27 + (vec2(noise2(p*4.0), noise2(p*4.0+13.0))-.5)*.10) / extent;
	// У опушки подстилка врезается в луг неравномерными языками.
	vec4 land = texture(weights0,q);
	float wild = smoothstep(.5,.91,land.b+land.a);
	vec2 fringe = vec2(noise2(p*.39+9.),noise2(p*.41-6.))-.5;
	edge += wild*(fringe*2.7+warp*.81)/extent;
	vec4 a = texture(weights0, q+edge);
	vec4 b = texture(weights1, q+edge);
	vec2 uv = (p + warp*.31) / 6.0;
	float second = smoothstep(.12,.88,noise2(p*.42+5.3));
	vec3 dirt = layer(earth_dry, uv, second, 0.0);
	vec3 wet = layer(mud, uv, second, 0.0);
	vec3 path = layer(earth_dry, uv*1.36, second, 0.0)*.70;
	// Ширина куртины 20–40 см. Зоны с разной густотой
	// встречаются по неровной границе, без двойного размытого рисунка.
	float growth = noise2(p*.61+5.7)+.21*noise2(p*2.35);
	vec3 meadow = layer(grass, uv*.89, smoothstep(.39,.61,second), -.32);
	float shade = dot(meadow,vec3(.27,.62,.11));
	meadow = mix(meadow,shade*vec3(1.13,1.04,.52),.31);
	meadow *= .77+.55*smoothstep(.15,.83,growth);
	// На обочинах оставляем между пучками тёмную подстилку с протёртостями.
	float verge = 1.-smoothstep(.44,.97,land.b);
	meadow *= mix(1.,.44+.37*smoothstep(.35,.85,growth),verge);
	// Сухие волокна и проплешины не образуют сплошной светлой каймы.
	float stubble = verge*smoothstep(.28,.84,1.-growth+.32*noise2(p*5.));
	meadow = mix(meadow,dirt*vec3(.63,.68,.55),.53*stubble);
	vec3 forest = layer(forest_floor, uv, second, 0.);
	vec3 sand = layer(bank, uv, second, 0.);
	vec3 gravel = layer(rock, uv, second, 0.);
	float clumps = noise2(p*4.3 + warp) + .52*noise2(p*8.7) - .76;
	float h_mud = relief(wet,.19);
	vec4 h0 = vec4(relief(dirt,.26), h_mud,
		relief(meadow,.18) + clumps*1.12, relief(forest,.20));
	vec4 h1 = vec4(relief(sand,.29), relief(gravel,.22), relief(path,.22), h_mud);
	// Вес определяет доступную площадь. В зоне стыка выше выступают пучки и камни.
	a *= exp2(h0*2.05);
	b *= exp2(h1*2.05);
	b.b *= exp2(.79*clumps);
	float cutoff = max(peak(a),peak(b)) * .86;
	a = max(a - cutoff,vec4(0.));
	b = max(b - cutoff,vec4(0.));
	// А1 уходит в тёмную умбру. Высоту штрихов считаем до тонирования.
	vec3 umber = vec3(.57,.74,.80);
	// У травы и сырой земли камни темнеют до тона истоптанной почвы.
	sand *= mix(1.,.48,smoothstep(.04,.70,land.b+land.g+land.r));
	vec3 ink = dirt*umber*a.r + wet*(a.g + b.a*.38) + path*umber*b.b;
	ink += meadow*a.b + forest*a.a + sand*b.r + gravel*b.g;
	ink /= dot(a+b,vec4(1.));
	ink *= .9 + .2*noise2(p*.16);
	if (ford_bed) {
		ink *= mix(vec3(.62,.65,.69),vec3(1.96,2.04,2.12),smoothstep(.54,1.,shoal));
	}
	if (grid) {
		vec2 lines = abs(fract(p+.5)-.5) / fwidth(p);
		ink = mix(ink, vec3(.9,.71,.42), .52*(1.0-smoothstep(.3,1.1,min(lines.x,lines.y))));
	}
	vec2 borders = min(q, 1.0-q)*extent;
	float fade = smoothstep(0.,10.,min(borders.x,borders.y));
	ALBEDO = mix(vec3(.011,.007,.005), ink, fade);
}
