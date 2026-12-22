shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D paper : filter_linear_mipmap, repeat_enable;
uniform sampler2D crowns : filter_linear, repeat_disable;
uniform vec2 land_size;
uniform vec3 sun = vec3(.6,.5,-.4);
uniform vec4 climate;
uniform vec2 air;
uniform vec4 hearth_a;
uniform vec4 hearth_b;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}

float wash(vec2 p) {
	return texture(paper,p).r;
}

float flecks(vec2 p,float t) {
	vec2 cell = floor(p);
	vec3 r = fract(cell.xyx*vec3(.1031,.1030,.0973));
	r += dot(r,r.yzx+33.33);
	vec3 h = fract((r.xxy+r.yzz)*r.zyx);
	vec2 at = .19+.62*h.xy+.115*sin(vec2(1.7,1.1)*t+6.28*h.yx);
	vec2 d = (fract(p)-at)*vec2(.78,1.18);
	return step(.67,h.z)*(1.-smoothstep(.002,.016,length(d)))*(.6+.4*sin(2.6*t+28.*h.z));
}

float fire_light(vec4 lamp,vec3 p,vec3 ray) {
	vec3 v = lamp.xyz-p;
	vec3 diff = v-ray*max(0.,dot(v,ray));
	return exp2(-dot(diff,diff)*.93)*lamp.w;
}

// Узкая щель и размытый соседний просвет. Центры остаются в мировых
// координатах при движении солнца, плотность задаёт карта крон.
float shaft(vec2 p,vec2 cell,vec2 axis,vec2 normal,float soft) {
	vec3 seed = fract(cell.xyx*vec3(.1031,.1030,.0973));
	seed += dot(seed,seed.yzx+33.33);
	vec3 r = fract((seed.xxy+seed.yzz)*seed.zyx);
	vec2 local = p-cell*5.6-(r.xy-.5)*1.8;
	float along = dot(local,axis);
	float u = dot(local,normal)+.063*(soft-.5);
	float width = max(.13,.22+.38*r.z-.043*along);
	float primary = 1.-smoothstep(.23*width,1.42*width,abs(u));
	float secondary = 1.-smoothstep(.05*width,.54*width,abs(u-1.60*width));
	float outer = 1.-smoothstep(.15,2.52*width,abs(u+.16));
	float fade = smoothstep(-4.3,-.48,along)*(1.-smoothstep(1.47,4.23,along));
	return (primary+.58*secondary+.17*outer)*fade*(.63+.44*r.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float z = textureLod(depth_map,uv,0.).x;
	if (z<=0.) { discard; }
	vec4 pos = INV_PROJECTION_MATRIX*vec4(uv*2.-1.,z,1.);
	vec3 wp = (INV_VIEW_MATRIX*vec4(pos.xyz/pos.w,1.)).xyz;
	vec3 view = INV_VIEW_MATRIX[2].xyz;
	vec2 slope = view.xz/max(.2,view.y);
	vec2 foot = wp.xz - slope*wp.y;
	vec2 px = 1./VIEWPORT_SIZE;
	float t = air.x;
	float night = climate.z;
	float evening = climate.w;

	// На ортографической камере перепад буфера глубины линеен.
	// Рисуем с внутренней стороны силуэта, сохраняя исходные цвета.
	vec2 dx = vec2(px.x,0.);
	vec2 dy = vec2(0.,px.y);
	vec4 adj = vec4(textureLod(depth_map,uv+dx,0.).r,textureLod(depth_map,uv-dx,0.).r,
		textureLod(depth_map,uv+dy,0.).r,textureLod(depth_map,uv-dy,0.).r);
	vec4 delta = (vec4(z)-adj)*abs(INV_PROJECTION_MATRIX[2].z);
	float cut = max(max(delta.x,delta.y),max(delta.z,delta.w));
	// Мелкая перфорация полупрозрачных крон не должна чернеть.
	float holes = dot(smoothstep(vec4(.2),vec4(.45),delta),vec4(1.));
	float rim = smoothstep(.052,.37,cut)*(1.-.86*smoothstep(1.6,3.,holes));
	vec3 base = textureLod(scene,uv,0.).rgb;
	float y = dot(base,vec3(.25,.65,.1));
	float grain = wash(foot*.67);
	float value = smoothstep(.002,.035,y);
	float dry = smoothstep(.056,.18,fwidth(y))*(1.-smoothstep(.028,.092,y));
	float trace = max(.26*dry,rim*mix(.42,.77,value))*(.76+.41*grain);

	// Одна группа прерывистых штрихов. Координаты привязаны к миру.
	float stripe = dot(foot,vec2(13.9,8.94)) + .44*grain;
	float aa = max(.04,fwidth(stripe));
	float hatch = (1.-smoothstep(.042,.07+aa*.68,abs(fract(stripe)-.5)))*(1.-smoothstep(.24,.54,aa));
	float shade = (1.-smoothstep(.032,.16,y))*smoothstep(.002,.013,y);
	float broken = smoothstep(.30,.58,grain);
	float step_ink = (1.-smoothstep(.031,.043,y))*.067 + (1.-smoothstep(.105,.135,y))*.035;
	float ink = max(trace, (.48*hatch*broken*shade+step_ink)*mix(1.,.53,night));

	// Ветер сносит два слоя тушевой дымки вдоль земли. Верхние ветки
	// и головы перед туманом получают меньше рассеянного света.
	vec2 bank = vec2(dot(foot,vec2(.825,-.565)),dot(foot,vec2(.565,.825)));
	vec2 drift = vec2(-.21,.027)*t;
	float low = wash((bank+drift)*vec2(.038,.106));
	float high = wash((bank+drift*1.58)*vec2(.098,.245)+low*.043);
	float cloud = smoothstep(.29,.74,.72*low+.28*high);
	float height = 1.-smoothstep(.11,1.6+.58*cloud,wp.y);
	float distance_fade = 1.-smoothstep(.0,.81,uv.y);
	float woods = texture(crowns,foot/land_size).r;
	float fog = climate.x*(.032+.74*cloud)*(.09+.91*height)*(.65+.45*distance_fade);
	fog += distance_fade*(.012+.055*woods)*(.64+.36*cloud);
	vec3 mist = mix(vec3(.245,.242,.212),vec3(.27,.151,.078),evening);
	mist = mix(mist,vec3(.17,.218,.242),woods*.54);
	mist = mix(mist,vec3(.069,.089,.147),night);

	// След солнечной проекции на уровне почвы. Углы меняются вместе
	// с небом, рисунок просветов — с положением крон над картой.
	vec2 sunlight = sun.xz/max(.30,sun.y);
	vec2 axis = normalize(slope-sunlight+vec2(.001));
	vec2 cross_axis = vec2(-axis.y,axis.x);
	float stand = texture(crowns,(foot+sunlight*1.35)/land_size).r;
	float tree = smoothstep(.035,.76,.76*stand+.58*woods);
	float beam = 0.;
	float lit = climate.y*tree*(.60+.49*cloud);
	if (lit>.001) {
		vec2 tile = floor(foot/5.6);
		for (int k=0;k<4;k++) {
			vec2 node = tile+vec2(float(k%2),float(k/2));
			beam += shaft(foot,node,axis,cross_axis,high);
		}
	}
	float column = lit*beam*(1.-smoothstep(.65,5.1,wp.y))*(.31+1.10*distance_fade);
	vec3 gold = mix(vec3(.94,.63,.286),vec3(.96,.41,.141),evening);
	float sparks = flecks(foot*vec2(1.,1.26)+vec2(-.09,.12)*t,t)*lit*beam;

	float fire = fire_light(hearth_a,wp,view)+fire_light(hearth_b,wp,view);
	float amber = fire*(.006+.026*night)*(.57+.65*cloud);
	float light = .196*column+1.25*sparks;
	float strength = air.y;
	float alpha = clamp((light+fog+amber)*strength,0.,.86);
	vec3 glow = strength*(gold*light+mist*fog+vec3(.96,.29,.05)*amber);
	// Чёрный пигмент только затемняет, исключая белые штрихи в ночи.
	float opacity = alpha+(1.-alpha)*ink;
	ALBEDO = glow/max(.0001,opacity);
	ALPHA = opacity;
}
