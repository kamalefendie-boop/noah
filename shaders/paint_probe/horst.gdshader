shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform sampler2D cover : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D room : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D weave : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 rug_bounds;
uniform float dusk;
uniform vec3 anchor;
uniform bool stencil;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 cell;
uniform bool near_wall;
uniform bool awning;
uniform bool regalia;
uniform bool floor_layer;
uniform vec3 actor;
uniform float inside;
uniform float outside;
uniform float rim;
uniform float radius;
varying vec3 world;
varying vec2 sheet_uv;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 d = world - anchor;
	vec2 screen = vec2(.707106781*(d.x-d.z),.54167522*(d.x+d.z)-.64278761*d.y+.35);
	sheet_uv = .5 + screen/9.6;
}

// Координаты в нижнем фрагменте исходного листа интерьера 1536×1536.
// Отделяем от старой ткани контур столешницы, ножки, полог и опору.
// Роспись едина на всех мешах, в том числе там, где выступает за каркас.
bool furniture(vec2 p) {
	float edge = p.y - .76*p.x;
	float end = p.x + 1.24*p.y;
	bool desk = edge > -67. && edge < 114. && end > 374. && end < 784.;
	desk = desk || (edge<120. && edge>108. && p.x>156. && p.x<340.);
	bool legs = (abs(p.x-162.)<10. && p.y<303. && p.y>213.) ||
		(abs(p.x-332.)<11. && p.y<435. && p.y>339.) ||
		(abs(p.x-417.)<11. && p.y<361. && p.y>285.);
	bool curtain = p.x>326. && p.x<405. && p.y<205.-.55*(p.x-340.);
	bool mast = abs(p.x-543.)<16. && p.y < 279.-.022*(p.x-543.)*(p.x-543.);
	bool brazier = length((p-vec2(100.,254.))/vec2(54.,43.))<1. ||
		(p.x<137. && p.y>269. && p.y<347.);
	return brazier || desk || legs || curtain || mast;
}

vec3 furnished(vec2 uv) {
	vec3 base = texture(room,uv).rgb;
	vec2 p = uv*1536.-vec2(224.,554.);
	vec2 screen = (p-vec2(544.,266.))/vec2(113.1371,86.668);
	vec2 floor_xz = .5*vec2(screen.y+screen.x,screen.y-screen.x);
	vec2 rug = (floor_xz-rug_bounds.xy)/rug_bounds.zw;
	float border = max(abs(rug.x-.5),abs(rug.y-.5));
	float side = p.y-.608*p.x;
	float end = p.x+p.y;
	bool old_cloth = side > -125. && side < 216. && end>382. && end<973.;
	if ((old_cloth || border<.51) && !furniture(p)) {
		// Открытый грунт у столба берём с соседнего чистого участка пола.
		vec2 soil_uv = p + 4.*sin(p.yx*.053) + 7.*sin(p.yx*.037);
		vec2 dirt = vec2(684.,205.) + abs(fract(soil_uv/vec2(316.,348.))-.5)*vec2(316.,348.);
		vec3 soil = textureLod(room,(dirt+vec2(224.,554.))/1536.,0.).rgb;
		float raw = min(min(side+125.,216.-side),min(end-382.,973.-end));
		base = mix(base,soil,smoothstep(0.,9.,raw));
		if (border<.5) {
			vec2 thread = vec2(.03,1.10)+rug*vec2(.94,.82);
			vec3 wool = textureLod(weave,thread*.25,.35).rgb;
			float fringe = 1.-smoothstep(.13,.47,min(wool.r,min(wool.g,wool.b)));
			float shade = smoothstep(.1,.92,length((floor_xz-vec2(-.81,1.46))*vec2(.8,1.38)));
			base = mix(base,wool*vec3(.49,.41,.36)*(.42+.58*shade),fringe);
		}
		float contact = length((p-vec2(544.,275.))/vec2(43.,22.));
		base *= .37+.63*smoothstep(.21,1.,contact);
	}
	// У карты на росписи видна чашка подсвечника. Фитиль гаснет с рассветом.
	vec2 wick = p-vec2(391.,260.);
	float warm = 1.-smoothstep(12.,195.,length(wick));
	base *= mix(vec3(1.),vec3(.75,.87,.92)+vec3(.42,.38,.08)*warm*warm,dusk);
	if (dusk>0. && abs(wick.x)<13. && abs(wick.y)<21.) {
		float h = clamp(-wick.y/17.,0.,1.);
		float bend = h*h*(1.6+sin(TIME*6.));
		float flame = length(vec2((wick.x-bend)/(4.6-2.9*h),(wick.y+7.)/9.));
		base += vec3(1.65,.78,.19)*dusk*(1.-smoothstep(.4,1.18,flame));
	}
	return base;
}

void fragment() {
	// За стойкой и щитом оставляем глубину пола по силуэту исходного предмета.
	if (stencil) {
		vec3 stamp = texture(sheet,(cell+mix(vec2(.006),vec2(.994),UV))*.25).rgb;
		if (min(stamp.r,min(stamp.g,stamp.b))>.64) { discard; }
	}
	vec3 delta = mat3(VIEW_MATRIX)*(world-actor);
	// Узкая просветлённая полоса по силуэту героя. Край уходит в складки
	// полотна, без чёрной дуги поперёк клиньев.
	vec2 gap = vec2(delta.x, max(abs(delta.y+.19)-.56,0.));
	float fold = sin(dot(sheet_uv,vec2(71.,-43.))) * .035;
	float fade = 1. - smoothstep(radius-.04,radius+.26,length(gap)+fold);
	float rank = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	// Бортик остаётся только при входе. За шатром открываем грунт
	// до самой подошвы, без фрагментов дальней стенки в просвете.
	if (rank<outside*fade && delta.z>-.98) { discard; }
	if (world.y>rim && near_wall && rank<inside) { discard; }
	bool opened = rank<inside;
	if ((floor_layer || awning) && !opened) { discard; }
	if (regalia && opened) { discard; }
	vec3 linen = texture(cover,sheet_uv).rgb;
	vec3 local = world-anchor;
	float canopy = .18;
	if (!opened && local.y>2.33) {
		// Крутизну клиньев задаёт наклон нормали к солнцу. Альбедо
		// принимает тень шеста и полотнища от той же лампы, что и грунт.
		float r = length(local.xz);
		vec2 radial = local.xz/max(.01,r);
		float side = dot(radial,vec2(.707107,-.707107));
		float far = smoothstep(-.86,.8,side);
		float hem = smoothstep(3.32,3.54,r);
		float tip = 1.-smoothstep(.06,.68,r);
		float seam = 1.-smoothstep(.012,.065,linen.r);
		float hatch = smoothstep(.72,.98,sin(326.*r+11.*side+3.*sin(14.*r)));
		linen *= (1.10-.32*far)*(1.-.64*hem)*(1.-.45*tip);
		linen *= 1.-seam*.38-hatch*(.07*far+.26*tip+.17*hem);
		canopy = .65;
	}
	vec3 pigment = opened ? furnished(sheet_uv) : linen;
	ALBEDO = pigment*canopy;
	EMISSION = pigment-ALBEDO;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(ATTENUATION);
	} else {
		float wrap = .22 + .78 * max(dot(NORMAL, LIGHT), 0.);
		DIFFUSE_LIGHT += min(LIGHT_COLOR * ATTENUATION / PI, vec3(1.6)) * wrap;
	}
}
