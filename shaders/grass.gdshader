shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D wild : source_color, filter_linear_mipmap, repeat_disable;
uniform bool wind = true;
uniform bool press = true;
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
varying flat float tuft_seed;

void vertex() {
	vec2 p = MODEL_MATRIX[3].xz;
	float h = INSTANCE_CUSTOM.z;
	float f = 1.-UV.y;
	blade = f;
	kind = INSTANCE_CUSTOM.x;
	tuft_seed = INSTANCE_CUSTOM.w;
	float tile = mod(kind,9.);
	distant = smoothstep(7.,13.,2./abs(PROJECTION_MATRIX[1][1]));
	float row = floor(tile/3.);
	vec2 lo = vec2(mod(tile,3.)/3.+.005, row<.5 ? .058 : (row<1.5 ? .339 : .637));
	vec2 hi = vec2(lo.x+.317,row<.5 ? .303 : (row<1.5 ? .615 : .916));
	if (kind>=9.) {
		lo = vec2(mod(tile,3.)/3.+.005, row<.5 ? .041 : (row<1.5 ? .30 : .636));
		hi = vec2(lo.x+.321,row<.5 ? .278 : (row<1.5 ? .608 : .946));
		if (kind==10.) { lo.y = .126; }
		if (kind==11.) { lo.y = .071; }
	}
	UV = mix(lo,hi,vec2(INSTANCE_CUSTOM.w>.5 ? 1.-UV.x : UV.x,UV.y));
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
	vec2 lean = (away*.58+along*side*.78)*weight;
	if (wind) {
		float wave = seconds*1.41-dot(p,vec2(.91,.22));
		float gust = sin(wave)+.31*sin(wave*2.15+p.y*.46+tile*.24);
		lean += vec2(.13*gust,.0335*sin(wave*1.14))*tall;
	}
	// Отклонение в мировых осях при любом повороте пучка.
	VERTEX.y *= tall*h;
	float width = kind==10. ? 1.54 : (kind>=12. && kind<=15. ? .87 : 1.07);
	VERTEX.x *= h*width*(1.+.32*weight);
	vec3 offset = vec3(lean.x,0.,lean.y)*h*mix(f*f,f,weight);
	VERTEX += transpose(mat3(MODEL_MATRIX))*offset;
}

void fragment() {
	float bias = mix(-.65,.19,distant);
	vec4 ink = kind>=9. ? texture(wild,UV,bias) : texture(atlas,UV,bias);
	if (kind==11.) {
		// Гребень распадается на лезвия разной высоты. Фаза закреплена за кочкой.
		vec2 local = (UV-vec2(2./3.+.005,.071))/vec2(.321,.207);
		float phase = tuft_seed*6.283185;
		float edge = .09*sin(local.x*17.+phase)+.055*sin(local.x*32.-phase);
		vec2 blades = vec2(local.x,clamp(local.y-edge*blade,0.,1.));
		vec4 tips = texture(atlas,vec2(.338,.339)+blades*vec2(.317,.276),bias);
		ink.a *= 1.-smoothstep(.36,.63,blade-edge);
		ink.rgb = mix(ink.rgb,tips.rgb,tips.a*smoothstep(.28,.65,blade));
		ink.a = max(ink.a,tips.a);
	}
	ALPHA = ink.a;
	ALPHA_SCISSOR_THRESHOLD = kind>=12. && kind<=15. ? .35 : .46;
	float tip = smoothstep(.40,.94,blade)*smoothstep(.72,1.04,tint);
	float light = .19+.76*smoothstep(.02,.64,blade)+tip*.57*(1.-distant);
	vec3 wash = kind==9. || kind==10. ? vec3(.91,.67,.53) : vec3(.74,.97,.66);
	if (kind==11.) {
		float crest = smoothstep(.18,.71,blade);
		wash *= mix(1.24+.68*crest,1.-.35*crest,distant);
	}
	if (kind>=12. && kind<=15.) { wash *= 1.45; }
	float line = smoothstep(.24,.73,ink.a);
	vec3 colour = ink.rgb*wash*light*tint*line;
	// Сухой полутон объединяет тёмный штрих с подстилкой.
	colour += vec3(.010,.007,.002)*smoothstep(.15,.55,blade);
	vec3 mean = vec3(.048,.039,.014);
	colour = mix(colour,mean,.49*distant);
	ALBEDO = colour*(1.-.34*pressure);
}
