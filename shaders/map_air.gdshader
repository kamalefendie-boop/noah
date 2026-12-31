shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D paper : filter_linear_mipmap, repeat_enable;
uniform sampler2D crowns : filter_linear, repeat_disable;
uniform vec2 land_size;
uniform sampler2D basin : filter_linear, repeat_disable;
uniform vec3 sun = vec3(.6,.5,-.4);
uniform vec4 climate;
uniform vec2 air;
uniform vec4 weather;
uniform vec4 squall;
uniform vec4 hearth_a;
uniform vec4 feeling;
uniform float pressure = 0.;
uniform bool scarred = false;
uniform sampler2D scar_field : filter_linear, repeat_disable;
uniform vec4 hearth_b;
uniform vec4 storm;
uniform sampler2D covers : filter_linear, repeat_disable;
uniform vec4 hand_lamps[3];
uniform int carried_count = 0;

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

// Тень колод на расписанной земле. Направление задаёт светящийся
// центр, за опорой полутень раскрывается веером.
uniform vec2 timbers[3];
uniform vec2 pit;
uniform vec2 spit_pit;
float long_shadow(vec2 soil,vec3 light){
	vec2 delta = soil-pit;
	vec2 shift = light.xz-pit;
	float occlusion=0.;
	for(int i=0;i<3;i++){
		vec2 a=timbers[i];
		vec2 b=vec2(-a.y,a.x);
		float range=dot(a,delta);
		float dist=dot(a,shift);
		float k=clamp((2.13-dist)/max(range-dist,.25),.32,1.);
		float height=light.y*(1.-k);
		float edge=abs(dot(b,mix(shift,delta,k)))-1.;
		float blur=.048+.14*(1.-k);
		float span=1.-smoothstep(-blur,blur,edge);
		float post=1.-smoothstep(.09,.18+blur,abs(edge+.28));
		float wood=smoothstep(.10,.26,height)*(1.-smoothstep(.46,.61,height));
		float cover=max(wood*span,post*(1.-smoothstep(.24,.34,height)));
		// Обе чурки опираются на землю, даже под самой колодой.
		float near_axle=abs(range-2.13);
		float stump=length(vec2(near_axle,abs(dot(b,delta))-.72));
		float contact=1.-smoothstep(.09,.28,stump);
		contact=max(contact,.38*span*(1.-smoothstep(.07,.34,near_axle)));
		occlusion=max(occlusion,max(contact,cover*smoothstep(2.09,2.24,range)));
	}
	return occlusion;
}

// Ножки вертела в paint_probe/hearth.gd стоят по обе стороны огня.
float spit_shadow(vec2 soil, vec2 lamp) {
	float shade=0.;
	for(int i=0;i<2;i++){
		vec2 pin=spit_pit+vec2(i==0 ? -.76 : .76,0.);
		vec2 axis=normalize(pin-lamp);
		vec2 local=soil-pin;
		float along=dot(local,axis);
		float across=abs(dot(local,vec2(-axis.y,axis.x)));
		float core=1.-smoothstep(.028,.135,length(local));
		float cast=smoothstep(-.04,.055,along)*(1.-smoothstep(.39,1.55,along));
		cast*=1.-smoothstep(.014,.068+.115*max(0.,along),across);
		shade=max(shade,max(core,.78*cast));
	}
	return shade;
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
	vec2 drift = vec2(-.21,.027)*t - squall.xy*.15;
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
	float lit = climate.y*(1.-.98*weather.x)*tree*(.60+.49*cloud);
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

	// Свет на земле дают источники сцены. Рассеяние в воздухе
	// оставляем только у огня, с разрывами по краям в дымке.
	float scatter = fire_light(hearth_a,wp,view)+fire_light(hearth_b,wp,view);
	float fire = scatter * mix(1.,.57+.31*grain,night);
	vec3 warm = vec3(0.);
	vec3 copper = vec3(.96,.375,.076);
	float ribbon = 0.;
	for (int i=0;i<carried_count;i++) {
		vec4 lamp = hand_lamps[i];
		vec3 v = wp-lamp.xyz;
		float range2 = dot(v,v);
		vec2 d = vec2(dot(v.xz,vec2(.707,-.707)),dot(v.xz,vec2(.707)));
		float mirror = exp2(-5.2*d.x*d.x-.56*(d.y-lamp.y)*(d.y-lamp.y));
		ribbon += lamp.w*mirror*smoothstep(.0,.33,d.y);
		float spill = lamp.w*exp2(-.88*range2);
		float halo = fire_light(lamp,wp,view);
		float core = exp2(-58.*dot(v-view*dot(v,view),v-view*dot(v,view)))*smoothstep(-.24,.02,-dot(v,view));
		warm += copper*(halo*halo*.118 + spill*(.031+.46*min(y,.21)) + .012*halo + .30*core*lamp.w);
		fire += halo;
	}
	float amber = fire*(.006+.026*night)*(.57+.65*cloud);
	// Пятна света привязаны к лесу. Широкое облако движется с ветром,
	// тень мелких ветвей качается в пределах кроны.
	vec2 projected=wp.xz-sunlight*wp.y;
	vec2 wave=vec2(dot(projected,vec2(.812,-.584)),dot(projected,vec2(.584,.812)))-t*vec2(.91,.16);
	float cover=wash(wave*vec2(.016,.009));
	float fringe=wash(wave*vec2(.048,.034)+.04*cover);
	float shadow=smoothstep(.39,.63,cover*.81+fringe*.19);
	float dim=1.-weather.x*.9;
	float path=1.-smoothstep(.22,1.41,wp.y);
	float dapple=0.;
	if(tree>.005 && path>.01){
		vec2 sway=squall.xy*.27+.113*vec2(sin(1.41*t+low*5.),sin(t*1.62+high*4.));
		vec2 wood=projected+sunlight*2.1-sway;
		float branch=wash(wood*.069);
		float lace=wash(wood*.197+sway*.073);
		dapple=tree*path*smoothstep(.404,.599,branch*.62+lace*.38);
	}
	float noon=mix(.46,.25,night);
	float shade_wind=(shadow*noon+dapple*(.47-.22*shadow))*dim;
	shade_wind*=mix(.5,1.,path)*(1.-smoothstep(.18,1.48,fire));
	float reach=distance(wp.xz,pit);
	float torch=0.;
	if(night>.02 && abs(wp.y)<.12){
		if(hearth_a.w>.1 && reach<5.6){
			torch=long_shadow(wp.xz,hearth_a.xyz)*smoothstep(.1,2.5,hearth_a.w);
			torch*=1.-smoothstep(2.75,5.6,reach);
		}
		if(hearth_b.w>.1 && distance(wp.xz,spit_pit)<2.45){
			torch=max(torch,spit_shadow(wp.xz,hearth_b.xz)*smoothstep(.1,1.65,hearth_b.w));
		}
		torch*=night*(1.-smoothstep(.035,.12,abs(wp.y)));
		amber*=1.-.78*torch;
	}
	// Открытая улица сохраняет погоду и следы, даже когда Ной под крышей.
	vec2 shelter = texture(covers,wp.xz/land_size).rg;
	float below = smoothstep(.05,.39,shelter.x*8.-max(wp.y,0.));
	float strength = 1.-below*(1.-air.y);
	ink+=(1.-ink)*strength*clamp(shade_wind+.70*torch,0.,.78);
	// У горящих очагов сжимаем только вершину светов на непрозрачных
	// поверхностях. Мера общая для RGB, поэтому оттенок блика сохраняется.
	// Пламя рисуется отдельно, грунт и погасшие костры пропускаем.
	if (night>.001 && y>.18 && wp.y>.035 && max(hearth_a.w,hearth_b.w)>.001) {
		float large=smoothstep(.0,1.8,hearth_a.w)*(1.-smoothstep(2.35,4.5,reach));
		float small=smoothstep(.0,1.2,hearth_b.w)*(1.-smoothstep(1.55,2.8,distance(wp.xz,spit_pit)));
		float exposed=night*max(large,small)*smoothstep(.035,.19,wp.y);
		float excess=y-.18;
		float retained=.18+excess/(1.+.94*excess);
		ink+=(1.-ink)*exposed*(1.-retained/y);
	}
	float light=(.196*column+1.25*sparks)*(1.-.81*shadow);
	// Низкая дымка под деревьями и размытые края туч, без молочной пелены на лицах.
	fog += weather.w*(.012+.108*cloud)*(.18+.82*height)*(.58+.40*woods+1.04*distance_fade);
	mist = mix(mist,mix(vec3(.14,.18,.215),vec3(.040,.069,.104),night),weather.x*.84);
	float alpha = clamp((light+fog+amber)*strength,0.,.86);
	vec3 glow = strength*(gold*light+mist*fog+vec3(.96,.29,.05)*amber);
	// Чёрный пигмент только затемняет, исключая белые штрихи в ночи.
	float opacity = alpha+(1.-alpha)*ink;
	if (weather.x + weather.z > .001) {
		// Привязка к земле сохраняет рисунок луж при прокрутке. Тон и
		// отражения складываются с тушью за один проход, без размытия.
		float floor_mask = 1.-smoothstep(.038,.145,abs(wp.y));
		float open_air = 1.-smoothstep(.007,.058,shelter.x);
		float runoff = smoothstep(.012,.064,shelter.y);
		float damp = weather.z*strength*open_air;
		// Капель под ветвями и у карниза поддерживает лужи после дождя.
		float drying = 1.-smoothstep(.01,.52,weather.y);
		damp = min(1.,damp*(1.+.48*runoff+drying*(.35*woods+.34*(low-.5))));
		float sky = weather.x*strength;
		float cast = sky*(.195+.20*cloud)*(1.-.66*night);
		cast += .11*storm.x*strength*(.68+.32*cloud);
		float shine = 0.;
		vec3 reflected = vec3(0.);
		if (floor_mask*damp > .001) {
			// Крупные углубления остаются тёмными дольше земли вокруг них.
			float hollow = texture(basin,foot/land_size).r;
			// Кромка повторяет разводы на земле. Скорость дождя меняет только воду внутри.
			float fibre = wash(foot*.28+vec2(.33,-.28)*grain);
			float relief = hollow+.072*(grain-.5)+.088*(fibre-.5);
			float margin = .94-.39*damp;
			float fill = smoothstep(.12,.51,damp);
			float edge = relief-margin;
			float pool = smoothstep(-.016,.026,edge)*fill;
			float rim_wet = smoothstep(-.118,-.025,edge)*(1.-pool)*fill;
			float wick = smoothstep(-.024,-.006,edge)*(1.-pool)*fill;
			float bed_wet = smoothstep(.06,.8,damp+.54*(hollow-.5))*smoothstep(.0,.2,damp);
			// Широкий след неба, полутон низких веток и прерывистый край тушью.
			vec2 along = vec2(dot(foot,vec2(.7071,-.7071)),dot(foot,vec2(.7071)));
			float riffle = wash(along*vec2(.11,1.02)-vec2(.006,.105)*t);
			float streak = smoothstep(.55,.76,.73*riffle+.27*grain);
			float branch = wash(along*vec2(.24,.036)+vec2(.0,riffle*.12));
			float shade_tree = smoothstep(.32,.63,branch+woods*.19);
			float flash = smoothstep(.59,.76,riffle)*smoothstep(.44,.61,grain);
			float border = 1.-smoothstep(.004,.013,abs(edge-.014));
			float silver = fill*border*smoothstep(.36,.70,grain)*(.3+.7*streak);
			float shore = smoothstep(-.028,.004,edge)*(1.-smoothstep(.004,.031,edge));
			cast += floor_mask*fill*shore*(.08+.16*fibre);
			shine = floor_mask*(.029*bed_wet*streak+pool*(.405+.16*streak+.14*flash)+.27*silver);
			vec3 water = mix(vec3(.085,.103,.109),vec3(.021,.033,.056),night);
			water *= .88-.53*shade_tree+.42*streak;
			water += mix(vec3(.105,.121,.109),vec3(.042,.052,.061),night)*(.8*silver+.61*flash);
			cast += floor_mask*(.19*rim_wet+.41*wick+.09*bed_wet);
			// Разорванная отражённая дорожка от ближнего костра.
			vec2 ca = foot-hearth_a.xz;
			vec2 cb = foot-hearth_b.xz;
			vec2 lamp = dot(ca,ca) < dot(cb,cb) ? ca : cb;
			vec2 mirror = vec2(dot(lamp,vec2(.707,-.707)),dot(lamp,vec2(.707)));
			float strip = exp2(-4.1*mirror.x*mirror.x-.37*mirror.y*mirror.y)*smoothstep(.1,.76,mirror.y);
			reflected = water+vec3(.84,.264,.048)*strip*(.11+.72*streak)*night*min(1.,max(hearth_a.w,hearth_b.w));
			float ripple = .22+.78*smoothstep(.37,.72,riffle+.11*(grain-.5));
			reflected += copper*ribbon*(.15+.69*ripple);
			shine = min(.92,shine+.21*floor_mask*ribbon*ripple*damp);
			reflected += vec3(.18,.27,.41)*storm.z*(.30+.7*ripple);
		}
		float darken = clamp(cast+.145*damp*floor_mask,0.,.62)*(1.-.72*min(1.,fire));
		float veil = 1.-(1.-darken)*(1.-shine);
		glow += (1.-opacity)*(reflected*shine+vec3(.004,.012,.022)*cast);
		opacity += (1.-opacity)*veil;
	}
	// Вспышка освещает склоны и рёбра, в тени крон остаётся глубокая тушь.
	if (storm.z>.0001 && strength>.001) {
		vec3 normal = normalize(cross(dFdx(wp),dFdy(wp))+vec3(0.,.000001,0.));
		normal *= sign(dot(normal,view));
		vec3 burst = normalize(vec3(.79*storm.w,.68,-.66));
		float face = smoothstep(-.25,.88,dot(normal,burst));
		float cast_tree = texture(crowns,(wp.xz+burst.xz*2.7)/land_size).r;
		float broken_sky = smoothstep(.36,.63,wash(wp.xz*.125)+.11*grain);
		float deep = cast_tree*(.2+.77*broken_sky)*path;
		float exposed = (.19+.81*face)*(1.-.87*deep);
		float intensity = storm.z*strength;
		float shade = (1.-exposed)*.34*intensity;
		opacity += (1.-opacity)*shade;
		vec3 silver = vec3(.55,.76,1.)*(.025+.70*min(.38,y)+night*.034);
		glow += silver*intensity*exposed*(1.-.74*trace);
	}
	glow += warm*(1.-.52*ink);
	opacity = max(opacity,min(.24,dot(warm,vec3(.24))));
	// Примятая трава и борозда следуют земле, а не экрану.
	if (scarred && abs(wp.y)<.13) {
		vec2 mark = texture(scar_field,foot/land_size).rg;
		float soil = (1.-smoothstep(.03,.13,abs(wp.y)))*strength;
		float torn = smoothstep(.24,.78,mark.x+.41*(grain-.54));
		float groove = smoothstep(.10,.63,mark.y+.17*(grain-.46));
		float imprint = max(torn*.45,groove*.60)*soil;
		float fibre = wash(foot*vec2(.86,.43)+.24*grain);
		vec3 earth = mix(vec3(.15,.088,.039),vec3(.48,.28,.10),smoothstep(.42,.64,fibre));
		vec3 stain = vec3(.52,.025,.014)*(.63+.41*grain);
		vec3 trace_color = mix(earth,stain,groove)*(.001+min(y,.34));
		glow = mix(glow,trace_color,imprint);
		opacity = mix(opacity,1.,imprint);
	}
	// Три шкалы и короткий отклик на попадание. При нуле исходный проход неизменен.
	float weight = max(max(feeling.x,feeling.y),max(feeling.z,feeling.w));
	if (weight>.0001) {
		vec2 off = (uv-.5)*vec2(1.38,1.72);
		float fringe_ink = smoothstep(.27,1.,length(off)+.12*(grain-.5));
		float warmth = clamp(fire*.73+smoothstep(.11,.51,y),0.,1.);
		vec3 toned = base;
		float fear = feeling.x*(1.-.79*warmth);
		vec3 blue = mix(base,vec3(y),.55)*vec3(.69,1.06,1.32);
		blue += vec3(.0009,.0021,.0041)*(1.-smoothstep(.025,.13,y));
		toned = mix(toned,blue,fear);
		toned = mix(toned,vec3(y)*vec3(1.15,1.,.81)+vec3(.003,.002,.001),.51*feeling.z*(1.-.72*warmth));
		toned *= 1.-fringe_ink*(.19*feeling.x+.18*feeling.z);
		float hurt = clamp(.75*feeling.y+.67*feeling.w,0.,1.);
		float border = smoothstep(.22,.92,fringe_ink+.12*grain);
		float wine = hurt*(.16+.82*border+.16*feeling.w)*(1.-.62*warmth);
		toned = mix(toned,vec3(.92,.23,.19)*y+vec3(.026,.0007,.0005),wine);
		float amount = smoothstep(0.,.16,weight);
		// SCREEN_TEXTURE не содержит полупрозрачные подсказки. Сохраняем
		// подложку и добавляем только разницу цвета, ограничивая поглощение.
		vec3 absorb = (base-toned)/max(base,vec3(.0002));
		float veil_ink = clamp(max(max(absorb.r,absorb.g),absorb.b),.035,.39);
		vec3 add_ink = max(vec3(0.),toned-base*(1.-veil_ink));
		glow += add_ink*(1.-opacity)*amount;
		opacity += (1.-opacity)*amount*veil_ink;
	}
	// Отзвук видимого силуэта. Сдвиг идёт к краям, у Ноя и прицела изображение неподвижно.
	if (pressure > .001) {
		vec2 ray = uv-.5;
		float edge = smoothstep(.105,.51,length(ray*vec2(1.26,1.)));
		float beat = .70+.30*sin(t*2.35+.43*sin(t*1.4));
		vec2 drag = ray*(.015+.046*beat)*pressure;
		drag.y += .0027*pressure*sin(uv.x*19.+t*2.);
		vec2 other = uv-drag;
		float offset_z = textureLod(depth_map,other,0.).x;
		float height = (offset_z-z)*abs(INV_PROJECTION_MATRIX[2].z);
		float shadow = smoothstep(.13,.49,height);
		vec3 shifted = textureLod(scene,other,0.).rgb;
		float fade = (1.-opacity)*edge*pressure;
		float washout = .21+.47*shadow;
		vec3 echo_color = shifted*vec3(.58,.67,.74)*.25*(1.-shadow);
		glow += fade*(echo_color+vec3(.001,.002,.003)*shadow);
		opacity += fade*washout;
	}
	ALBEDO = glow/max(.0001,opacity);
	ALPHA = opacity;
}
