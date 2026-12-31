shader_type spatial;
render_mode unshaded, cull_disabled;
#include "plant_contact.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D wild : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 layer_width = vec2(1.);
uniform vec4 squall;
uniform bool wind = true;
uniform bool press = true;
uniform bool scarred = false;
uniform vec2 scar_extent = vec2(1.);
uniform sampler2D scar_field : filter_linear, repeat_disable;
uniform float seconds = 0.;
uniform int count = 0;
uniform vec2 feet[16];
uniform vec4 history[256];
uniform vec4 areas[16];
uniform int protected_count = 0;
uniform vec2 markers[16];
varying flat float tint;
varying float blade;
varying flat float kind;
varying flat float distant;
varying flat float pressure;
varying float sun;

void vertex() {
	vec2 p = MODEL_MATRIX[3].xz;
	float h = INSTANCE_CUSTOM.z;
	float f = 1.-UV.y;
	blade = f;
	kind = INSTANCE_CUSTOM.x;
	float rank = UV2.x;
	bool low = UV2.y>.5;
	float seed = INSTANCE_CUSTOM.w;
	bool tuft = kind==11.;
	bool fan = tuft || kind<6. || kind==7.;
	// Семь рисунков, повтор на последней плоскости отражён. У кочки нет сплошной тёмной подложки.
	float tile = mod(kind,9.);
	if (fan) {
		float first = tuft ? floor(seed*7.) : (kind==7. ? 6. : kind);
		tile = mod(first+rank*(seed<.5 ? 2. : 3.)+7.,7.);
		if (tile==6.) { tile = 7.; }
	}
	distant = smoothstep(7.,13.,2./abs(PROJECTION_MATRIX[1][1]));
	float row = floor(tile/3.);
	vec2 lo = vec2(mod(tile,3.)/3.+.005, row<.5 ? .058 : (row<1.5 ? .339 : .637));
	vec2 hi = vec2(lo.x+.317,row<.5 ? .303 : (row<1.5 ? .615 : .916));
	if (kind>=9. && !tuft) {
		lo = vec2(mod(tile,3.)/3.+.005, row<.5 ? .041 : (row<1.5 ? .30 : .636));
		hi = vec2(lo.x+.321,row<.5 ? .278 : (row<1.5 ? .608 : .946));
		if (kind==10.) { lo.y = .126; }
	}
	UV = mix(lo,hi,vec2(fract(seed+rank*.5)>.5 ? 1.-UV.x : UV.x,UV.y));
	tint = INSTANCE_CUSTOM.y;
	float weight = 0.;
	vec2 push = vec2(0.);
	if (press) {
		for (int i=0;i<count;i++) {
			vec2 d = p-feet[i];
			float nearby = 1.-smoothstep(.10,.52,length(d));
			if (nearby>weight) {
				weight = nearby;
				push = d;
			}
			if (any(lessThan(p,areas[i].xy)) || any(greaterThan(p,areas[i].zw))) { continue; }
			for (int j=0;j<16;j++) {
				vec4 mark = history[i*16+j];
				if (mark.w<.5) { break; }
				vec2 offset = p-mark.xy;
				float strength = (1.-smoothstep(.10,.52,length(offset)))*(1.-smoothstep(0.,1.5,seconds-mark.z));
				if (strength>weight) {
					weight = strength;
					push = offset;
				}
			}
		}
	}
	if (press && scarred) {
		float wear = textureLod(scar_field,p/scar_extent,0.).r;
		if (wear > weight) {
			weight = wear;
			push = vec2(cos(seed*6.28),sin(seed*6.28));
		}
	}
	vec2 impulse = vec2(0.);
	if (press) {
		vec3 body = fallen_bend(p,vec2(.19,.54));
		if (body.z>weight) {
			weight = body.z;
			push = body.xy;
		}
		if (impact_count>0) {
			impulse = impact_bend(p)*(1.-weight);
			weight = max(weight,.44*length(impulse));
		}
	}
	pressure = weight;
	float tall = 1.-.94*weight;
	for (int i=0;i<protected_count;i++) {
		tall = min(tall,smoothstep(.22,.54,distance(p,markers[i])));
	}
	// Лежащие стебли разворачиваются по земле. Без продольного изгиба
	// край пучка виден ребром и пропадает как раз под ногой.
	vec2 along = normalize(MODEL_MATRIX[2].xz);
	vec2 away = push/max(.12,length(push));
	float side = dot(along,away)<0. ? -1. : 1.;
	vec2 lean = (away*.58+along*side*.78)*weight+impulse*.94;
	if (wind) {
		float wave = seconds*1.41-dot(p,vec2(.91,.22));
		float gust = sin(wave)+.31*sin(wave*2.15+p.y*.46+kind*.24);
		lean += vec2(.13*gust,.0335*sin(wave*1.14))*tall;
		lean += squall.xy * (.48+.13*gust) * tall;
	}
	// Отклонение в мировых осях при любом повороте пучка.
	// Все плоскости качаются вместе.
	sun = 1.;
	if (fan) {
		vec2 facing = mat2(MODEL_MATRIX[0].xz,MODEL_MATRIX[2].xz)*VERTEX.xz;
		float side_light = dot(facing,vec2(-.92,.39));
		sun = clamp(1.13+.64*side_light+.15*sin(seed*6.283185+rank*2.1),.53,1.68);
		sun *= mix(.64,1.20,smoothstep(.22,.80,f));
		// Разные длины и наклоны от общего корня разбивают симметрию сверху.
		float phase = seed*6.283185+rank*2.4;
		float width = low ? 2.05 : (tuft ? 1.74 : 1.56);
		// Дополнительные плоскости сужаются до смены сетки.
		float lod = rank>=8. ? layer_width.x : (mod(rank,2.)>0. ? layer_width.y : 1.);
		VERTEX.xz *= lod*h*width*(.24+.93*f)*(1.+.16*cos(phase)+.22*weight);
		VERTEX.y *= 1.02+.22*sin(phase)+.10*cos(seed*6.283185);
		lean += (vec2(-.38,-.38)+.54*vec2(cos(phase),sin(phase)))*tall;
		lean += vec2(.055,.032)*sin(seed*6.283185+seconds*2.3)*tall*float(wind);
	} else {
		float width = kind==10. ? 1.54 : (kind>=12. && kind<=15. ? .87 : 1.07);
		VERTEX.x *= h*width*(1.+.32*weight);
	}
	VERTEX.y *= tall*h;
	vec3 offset = vec3(lean.x,0.,lean.y)*h*f;
	VERTEX += transpose(mat3(MODEL_MATRIX))*offset;
}

void fragment() {
	float bias = mix(-.12,.72,distant);
	vec4 ink = kind>=9. && kind!=11. ? texture(wild,UV,bias) : texture(atlas,UV,bias);
	ALPHA = ink.a;
	ALPHA_SCISSOR_THRESHOLD = kind>=12. && kind<=15. ? .35 : .46;
	float tip = smoothstep(.40,.94,blade)*smoothstep(.72,1.04,tint);
	float light = .19+.76*smoothstep(.02,.64,blade)+tip*.57*(1.-distant);
	vec3 wash = kind==9. || kind==10. ? vec3(.91,.67,.53) : vec3(.74,.97,.66);
	if (kind==11.) {
		float crest = smoothstep(.18,.71,blade);
		wash *= mix(1.04+.23*crest,1.-.35*crest,distant);
	}
	if (kind>=12. && kind<=15.) { wash *= 1.45; }
	float line = smoothstep(.24,.73,ink.a);
	vec3 colour = ink.rgb*wash*light*tint*line*sun;
	// Сухой полутон объединяет тёмный штрих с подстилкой.
	colour += vec3(.010,.007,.002)*smoothstep(.15,.55,blade);
	// У корня тёплая тень сохраняется и на дальнем плане. У низкой
	// травы у обочины нет отдельного светлого пятна под каждым пучком.
	float stem = smoothstep(.06,.56,blade);
	vec3 mean = mix(vec3(.015,.009,.004),vec3(.048,.039,.014),stem);
	colour = mix(colour,mean*(.46+.63*tint),.49*distant);
	colour = mix(colour*vec3(.78,.60,.49)+vec3(.004,.002,.001),colour,stem);
	ALBEDO = colour*(1.-.34*pressure);
}
