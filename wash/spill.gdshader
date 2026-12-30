shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 pigment : source_color;
uniform vec4 edges;   // мокрые соседи по −X, +X, −Z, +Z
uniform vec4 corners; // диагонали в порядке чтения
varying vec2 ground;
uniform vec2 seat = vec2(-100.);
uniform vec2 mouth = vec2(-100.);
uniform vec2 pour_axis = vec2(0.);
uniform float oil_reach = 0.;
uniform vec2 oil_cells[17];
uniform int oil_count = 0;
uniform float oil_width = 1.;
uniform vec4 sheet_bounds; // общий центр XZ и полуразмеры связного разлива
uniform float front = 1.;
uniform float contact;
uniform bool film;
uniform bool whole;
uniform bool covered;
uniform vec4 channels[9];
uniform sampler2D basin : filter_linear, repeat_disable;
uniform sampler2D paper : filter_linear_mipmap, repeat_enable;
uniform sampler2D routes : filter_linear, repeat_disable;
uniform float water_span = 1.;
uniform vec2 extent = vec2(1.);
uniform float damp;
uniform int wick_count = 0;
uniform vec4 wicks[20]; // xz на земле, радиус и высота языка
uniform vec4 burn_line; // начало XZ, возраст в секундах, скорость фронта
varying vec2 cell;
varying vec2 center;
varying float side;

uniform float flame_heat = 0.;
uniform vec4 wake_left;
uniform vec4 wake_right;
uniform int feet_count = 0;
uniform vec4 soles[12];
float step_wave(vec4 wake) {
	if (wake.w <= 0.) return 0.;
	vec2 d=ground-wake.xy;
	float age=wake.z;
	float r=length(d)+.009*sin(28.*d.x+age*2.)+.014*sin(d.y*19.-d.x*11.);
	float radius=.068+.36*age*(1.49-.49*age);
	float ink=smoothstep(.01,.12,age)*(1.-smoothstep(.27,1.,age));
	float broken=smoothstep(-.7,.36,cos(22.*d.x)+sin(26.*d.y+2.*age));
	float width=.014+.54*fwidth(r);
	float edge=1.-smoothstep(.001,width,abs(r-radius));
	float trough=1.-smoothstep(.01,width+.028,abs(r-radius+.026));
	return wake.w*ink*(edge*(.31+.80*broken)-.43*trough);
}

vec3 surface_contact(vec3 pigment_in) {
	float wave=step_wave(wake_left)+step_wave(wake_right);
	vec3 value=pigment_in+wave*vec3(.184,.153,.11);
	for(int i=0;i<feet_count;i++){
		vec4 heel=soles[i];
		vec2 delta=ground-heel.xy;
		if (dot(delta,delta)>.052) { continue; }
		vec2 dir=vec2(cos(heel.z),sin(heel.z));
		float r=length(vec2(dot(delta,dir)/.146,dot(delta,vec2(-dir.y,dir.x))/.086));
		float ring=1.-smoothstep(.03,.19,abs(r-1.));
		float edge=smoothstep(-.06,.11,dot(delta,vec2(-.71,.71)));
		value*=1.-.7*(1.-smoothstep(.60,1.18,r))*heel.w;
		value+=vec3(.16,.123,.085)*ring*edge*heel.w;
	}
	return max(value,vec3(.001));
}

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
	center = MODEL_MATRIX[3].xz;
	side = abs(VERTEX.x) * 2.;
	cell = (ground-center) / side;
}

float grain(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x + v.y)*v.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(i),grain(i+vec2(1,0)),t.x),
		mix(grain(i+vec2(0,1)),grain(i+vec2(1)),t.x),t.y);
}

// Отдельные клетки остаются для брошенного масла.
float lobe(vec2 p, vec2 offset, float active_cell) {
	vec2 world = center + offset * side;
	float under = 1.-step(.02,distance(world,seat));
	vec2 drift = vec2(grain(world+3.2),grain(world-7.1))-.5;
	float r = mix(.44+.055*grain(world+1.7),.52,under);
	vec2 radial=p-offset-drift*.14;
	float d=length(radial)+.053*sin(5.*radial.x+3.4*radial.y+drift.y)*sin(6.6*radial.y);
	float w = max(0.,1.-d/(r*1.94));
	return max(under,active_cell)*w*w;
}

float unite(float a, float b, float k) {
	float h = max(k-abs(a-b),0.)/k;
	return max(a,b) + h*h*k*.25;
}

// Отпечаток вязкого дёгтя и вина в клетках боя.
float shoreline(vec2 p, vec2 source, float bend, float curl, float grit) {
	vec2 drift = vec2(bend,curl)-.5;
	vec2 q = p + drift*.26 + .19*(vec2(wash(ground*2.6+3.7),wash(ground*1.9-2.8))-.5);
	vec2 ax = source/max(length(source),.001);
	vec2 normal = vec2(-ax.y,ax.x);
	vec2 local = vec2(dot(q,ax),dot(q,normal));
	float lake = .66-length((local-vec2(.18,.07))*vec2(.85,1.09));
	// Горло попадает в широкую часть вытянутого следа.
	float len = max(length(source),.12);
	float u = clamp(local.x/len,0.,1.);
	float d = length(local-vec2(u*len,.19*sin(u*3.14)));
	lake = unite(lake, mix(.31,.47,u)-d,.18);
	float dry = 3.;
	for (int i=0; i<9; i++) {
		vec4 tip = channels[i];
		if (tip.z < 0.) {
			dry = min(dry,length(q-tip.xy)+tip.z);
		} else if (i != 4) {
			vec2 seed = vec2(sin(tip.w*1.671),cos(tip.w*2.53));
			vec2 end = tip.xy + seed*.113;
			vec2 root = .33*tip.xy + normal*.22*seed.y;
			vec2 span = end-root;
			float k = clamp(dot(q-root,span)/dot(span,span),0.,1.);
			vec2 meander = vec2(-span.y,span.x) * (k*(1.-k)*.77*seed.x);
			float radius = mix(.28,tip.z,smoothstep(.22,1.,k));
			float run = radius - length(q-root-span*k-meander);
			// Центр каждой опасной клетки читается даже у тонкого ручья.
			run = max(run,.16-distance(p,tip.xy));
			lake = unite(lake,run,.155);
		}
	}
	return min(lake,dry) + .085*(grit-.5) + .078*(curl-.5);
}

// Радиус ручья плавно сужается. Мелкие колебания остаются на берегу,
// а силуэт задают три потока с разными изгибами и длиной.
float rivulet(vec2 p, vec2 a, vec2 b, float r0, float r1) {
	vec2 v=b-a;
	float k=clamp(dot(p-a,v)/dot(v,v),0.,1.);
	return mix(r0,r1,k)-length(p-a-v*k);
}

float oil_bank(vec2 p, float bend, float curl, float grit) {
	vec2 q=p+.112*(vec2(bend,curl)-.5)+.047*(vec2(grit,curl)-.5);
	q.y+=.051*sin(8.4*p.x+2.5*p.y+.54*bend);
	q.x+=.049*sin(8.7*p.y+1.6*p.x+curl*.39);
	float head=rivulet(q,vec2(-.075,.0),vec2(.235,.064),.177,.299);
	float flow=rivulet(q,vec2(.225,.055),vec2(.708,-.206),.236,.228);
	float trail=rivulet(q,vec2(.697,-.203),vec2(1.365,-.17),.24,.083);
	float lip=rivulet(q,vec2(.045,.09),vec2(.178,.46),.145,.205);
	float hook=rivulet(q,vec2(.194,.444),vec2(.619,.57),.191,.083);
	float arm=rivulet(q,vec2(.55,-.11),vec2(.71,.295),.131,.139);
	float tip=rivulet(q,vec2(.713,.286),vec2(1.211,.455),.166,.099);
	float d=unite(head,unite(flow,trail,.089),.118);
	d=unite(d,unite(lip,hook,.081),.134);
	d=unite(d,unite(arm,tip,.072),.079);
	return d+.078*(bend-.5)+.062*(grit-.5);
}

// Те же низины, уровень заполнения и бумага, что у дождя в map_air.
float flooded(vec2 pos) {
	float tooth=texture(paper,pos*.67).r;
	float fibre=texture(paper,pos*.28+vec2(.33,-.28)*tooth).r;
	float relief=texture(basin,pos/extent).r+.072*(tooth-.5)+.088*(fibre-.5);
	return smoothstep(-.016,.026,relief-(.94-.39*damp)) * smoothstep(.12,.51,damp);
}

// Встречные завихрения растягивают тёплые полосы масла. Вода
// проглядывает между ними вместе с отражениями и рябью от дождя.
vec2 eddy(vec2 p, vec2 hub, float turn) {
	vec2 r = p-hub;
	float a = turn * exp(-5.3*dot(r,r));
	return hub + mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a))) * r;
}

vec4 floating_oil(vec2 along, float water, float dist, float wave, float t, float curl, float grit) {
	vec2 route = texture(routes, .5+(ground-seat)/water_span).rg;
	float steps = route.r;
	float wet_ink = smoothstep(-.09,.11,dist);
	float reach = 1.-smoothstep(.45,.96,steps+.14*(curl-.5));
	float pass = reach*smoothstep(-.29,-.06,along.x+.07*(curl-.5));
	float spread = oil_reach*t-3.1*route.g-1.37*steps;
	float arrival = mix(min(wave,spread),wave,wet_ink);
	float swirl = smoothstep(-.06,1.57,arrival+.50*steps+.50*route.g);
	vec2 p = along + .105*(vec2(wash(ground*2.7),curl)-.5);
	// Тонкие полосы расходятся по воде с разной скоростью. Разбиваем
	// один крупный вихрь на два потока вокруг места удара.
	p = eddy(p,vec2(.42,.19),-2.18*swirl);
	p = eddy(p,vec2(.74,-.31),2.56*swirl);
	p = eddy(p,vec2(.22,.71),-1.82*swirl);
	p.x -= .32*swirl;
	float fold = wash(p*vec2(2.1,3.13)+1.4);
	float ribbon = wash(p*vec2(2.8,7.8)+vec2(.68*fold, .42*fold));
	float thread = wash(p*vec2(3.2,19.)+vec2(.25*swirl,1.2*ribbon));
	float vein = .44*ribbon+.24*fold+.32*thread+.055*(grit-.5);
	float fringe = 1.-smoothstep(.003,.029,abs(vein-.55));
	float gold = smoothstep(.24,.72,vein);
	float edge = arrival+.12*(fold-.5)+.05*(curl-.5);
	float arrived = smoothstep(-.07,.15,edge);
	// Блик рвётся на волокнах бумаги и теряет контраст с напором.
	// Короткая рябь от удара уходит вперёд, за ней остаётся сама плёнка.
	float broken = smoothstep(.24,.71,.48*curl+.32*thread+.2*grit);
	float rim = 1.-smoothstep(.004,.031,abs(edge-.056));
	rim *= broken*(1.-smoothstep(.20,.87,t));
	float ring = 1.-smoothstep(.003,.022,abs(length(along)-3.2*t-.07+.042*curl));
	ring *= (.20+.80*broken)*(1.-smoothstep(.035,.29,t));
	float dash = smoothstep(.55,.83,wash(vec2(ground.x-ground.y,ground.x+ground.y)*vec2(2.,12.)+.31*fold));
	vec3 blue = vec3(.027,.050,.065);
	vec3 amber = mix(vec3(.136,.066,.018), vec3(.282,.147,.042),fold);
	vec3 paint = mix(blue,amber,gold) + vec3(.23,.168,.088)*(fringe*(.13+.44*curl)+rim*.42);
	paint += vec3(.32,.30,.24)*(dash*.48+ring*.35);
	float opacity = (.21+.43*gold+.065*fringe+.10*rim) * (1.-.47*steps);
	return vec4(paint, water*pass*min(.79,arrived*opacity+.24*ring));
}

void fragment() {
	if (covered || front <= contact) { discard; }
	float water = damp > .12 ? flooded(ground) : 0.;
	if (film && water < .012) { discard; }
	float broad = wash(ground * 3.1);
	float curl = wash(ground * 7.3);
	float grit = wash(ground * 19.);
	float bend = wash(ground*1.75 + .65*curl);
	bool directed = oil_reach > 0.;
	vec2 flow = directed ? pour_axis : (mouth-seat) / max(.05,length(mouth-seat));
	vec2 delta = ground-mouth;
	vec2 along = vec2(dot(delta,flow),dot(delta,vec2(-flow.y,flow.x)));
	float nearest = 10.;
	float second = 10.;
	float dist;
	if (directed) {
		// Короткие протоки соединяют зоны под ногами. Огибаем
		// препятствия мягким берегом без квадратов боевой сетки.
		if (along.x < -.55 || along.x > 2.1 || abs(along.y) > 1.65) { discard; }
		for (int i=0; i<oil_count; i++) {
			float d=distance(ground,oil_cells[i]);
			second=min(second,max(nearest,d));
			nearest=min(nearest,d);
		}
		if (nearest > .89*oil_width) { discard; }
		dist = oil_bank(along,bend,curl,grit);
	} else if (whole) {
		dist = shoreline(cell,(mouth-seat)/side,bend,curl,grit);
	} else {
		vec2 p = cell + .15*(vec2(broad,curl)-.5);
		float fill = lobe(p,vec2(0),1.);
		fill += lobe(p,vec2(-1,0),edges.x) + lobe(p,vec2(1,0),edges.y);
		fill += lobe(p,vec2(0,-1),edges.z) + lobe(p,vec2(0,1),edges.w);
		fill += lobe(p,vec2(-1,-1),corners.x) + lobe(p,vec2(1,-1),corners.y);
		fill += lobe(p,vec2(-1,1),corners.z) + lobe(p,vec2(1,1),corners.w);
		vec2 joined = mix(edges.xz,edges.yw,step(vec2(0.),cell));
		vec2 bound = .499 - abs(cell) + joined;
		// Единая линза с вытянутыми рукавами. Ядро доходит до центров
		// крайних боевых клеток, между ними берег может отступить.
		vec2 shore = ground*vec2(1.4,1.9);
		float meander = .5+.5*sin(shore.x*1.63+shore.y+.71*sin(shore.y*2.8));
		float verge = .019+.163*meander+.114*bend+.105*(curl-.5)+.054*(grit-.5);
		float shore_d = min(bound.x,bound.y)-.26*pow(max(.0,1.-abs(bound.x-bound.y)),2.);
		float limit = min(min(bound.x,bound.y)-.008,shore_d-verge);
		float dirt=.17*(broad-.5)+.107*(curl-.5)+.069*(grit-.5);
		float bulk=fill-.203+dirt;
		if (min(sheet_bounds.z,sheet_bounds.w)>side*.94) {
			vec2 q=(ground-sheet_bounds.xy)/sheet_bounds.zw;
			float seed=6.28*grain(sheet_bounds.xy);
			float turn=atan(q.y+.000013,q.x)+seed;
			float coast=.734+.168*sin(3.*turn)+.116*cos(5.*turn+1.1)+.063*sin(8.*turn);
			coast+=.052*sin(14.*turn+.78*curl)+.087*(bend-.5);
			float body=coast-length(q)+dirt;
			// Струйки с разным изгибом доходят до опор. Вершины не образуют квадрат.
			for(int i=0;i<4;i++){
				vec2 tip=vec2((i%2)==0 ? 1.:-1., i<2 ? 1.:-1.)*(1.-.5*side/sheet_bounds.zw);
				float k=clamp(dot(q,tip)/max(.001,dot(tip,tip)),0.,1.);
				float stain=sin(seed+float(i)*4.1);
				vec2 axis=tip*k+vec2(tip.y,-tip.x)*stain*(.8*k*(1.-k));
				float width=mix(.37,.123+.038*stain,k)+dirt*.5;
				body=unite(body,width-length(q-axis),.105);
			}
			bulk=min(bulk+.09,body);
		}
		dist=min(min(bound.x,bound.y)-.005,max(.126-length(cell)+.043*(curl-.5),min(bulk,limit)));
	}
	// Скорость уже учтена в front. У струи поперечный разлив медленнее.
	float t = clamp((front-contact)/(1.-contact),0.,1.);
	float travel = length(delta);
	float drift = clamp(travel*2.,0.,1.);
	float path = length(along*vec2(1.,directed ? 1.38 : .85)) - .095;
	// На самой опоре время совпадает с началом скольжения.
	float ragged = directed ? smoothstep(.06,.29,nearest) : 1.;
	path -= ragged*drift*(.24*(bend-.5)+.13*(curl-.5)+.071*(grit-.5)+.08*water);
	float reach = (directed ? oil_reach : 3.1)*t;
	float wavefront = reach-path;
	vec2 axis = vec2(ground.x-ground.y,ground.x+ground.y);
	dist = max(dist, .27-travel+.11*(curl-.5));
	if (directed) {
		float bridge=1.-smoothstep(.72,.89,second/oil_width);
		float bank = (.714+.11*bridge)*oil_width - nearest + .204*(bend-.5) + .079*(grit-.5);
		float toes = .188*oil_width - nearest + .105*(curl-.5) + .036*(grit-.5);
		dist = min(unite(dist,toes,.109),bank);
		dist = min(dist,along.x+.49+.10*(bend-.5));
	}
	vec3 color;
	float opacity;
	if (film) {
		vec4 glaze = floating_oil(along,water,dist,wavefront,t,curl,grit);
		color=glaze.rgb;
		// Тонкие вытянутые разводы за кромкой, без заливки всей площади клеток.
		float wick = .21*(bend-.5) + .062*(grit-.5) + .092*sin(8.*along.x+3.9*along.y);
		float plume = smoothstep(-.26,.07,dist+wick);
		opacity=glaze.a * (1.-smoothstep(.52,.86,nearest/oil_width))*(.19+.81*plume);
	} else {
		float bead = .29*(grit-.82) - .44*abs(dist+.10);
		dist = max(dist,bead);
		if (directed || front < 1.) {
			dist = min(dist,wavefront);
		}
		float aa = clamp(fwidth(dist)*.65,.005,.038);
		float pool = smoothstep(-aa,aa,dist);
		float gleam = wash(axis*vec2(2.7,8.) + vec2(curl,broad)*1.42 - vec2(.0,.55)*smoothstep(.0,.95,t));
		float lip = 1.-smoothstep(.004,.011+aa,abs(dist-.032));
		float glint = lip * smoothstep(.18,.72,gleam+.32*(grit-.5));
		float wave = sin(28.*travel-31.*t+5.*broad+2.*curl);
		float ripple = smoothstep(.77,1.,wave)*(1.-smoothstep(.03,.48,t))*smoothstep(.38,.74,gleam);
		float sky = smoothstep(.61,.95,gleam+.12*(broad-.5));
		float dash = smoothstep(.71,.90,wash(axis*vec2(5.,30.)+broad*4.)) * sky;
		vec3 ink = mix(vec3(.003,.002,.002),pigment.rgb,smoothstep(.008,.068,dist));
		ink *= .37+.57*broad+.32*curl;
		vec3 light = vec3(.88,.72,.49)*(glint*.64 + dash*.46 + ripple*.48);
		if (damp > .12) {
			// Длинные прерывистые блики на масле повторяют отражения в воде.
			float streak = wash(axis*vec2(1.15,11.)+vec2(.43*curl,.53*broad-.37*t));
			float spec = smoothstep(.66,.97,streak) * smoothstep(.34,.72,bend);
			light += vec3(.27,.245,.183)*spec;
			ink *= .78 + .21*curl;
		}
		if (directed) {
			float run=wash(along*vec2(2.1,8.7)+.67*curl);
			ink=mix(ink*.78,vec3(.015,.017,.025),smoothstep(.18,.94,run)*.68);
			light+=vec3(.39,.213,.088)*lip*smoothstep(.22,.72,run)*.37;
		}
		color=ink+light + vec3(.225,.20,.16)*sky*sky;
		opacity=pool* mix(.91,.64,smoothstep(.05,.25,dist)) * (1.-.69*water);
	}
	if (opacity>.001) {
		color=surface_contact(color);
		color+=vec3(.49,.084,.008)*flame_heat;
	}
	// Рисуем жар внутри того же мокрого контура, включая просветы воды.
	if (burn_line.w>0. && opacity>.001) {
		float seconds=burn_line.z;
		float distance_m=length(ground-burn_line.xy);
		float advance=seconds*burn_line.w-distance_m+.23*(bend-.5)+.094*(grit-.5);
		float burnt=smoothstep(-.038,.086,advance);
		float crest=1.-smoothstep(.012,.28,abs(advance-.08));
		float fold=wash(ground*4.81+.42*curl+vec2(.71,-.36)*seconds);
		// Жар собирается под изгибами пламени. Оставляем видимыми
		// и маслянистый берег, и тёмные просветы между языками.
		vec2 sample_at=ground+.094*(vec2(curl,fold)-.5)+.043*(vec2(grit,bend)-.5);
		float ribbon=-1.;
		float reflection=-1.;
		for(int i=0;i<wick_count;i++){
			vec4 wick=wicks[i];
			vec2 rel=sample_at-wick.xy;
			float area=wick.z*1.18+.028-length(rel);
			ribbon=unite(ribbon,area,.143);
			if(film){
				vec2 strip=vec2(rel.x-rel.y,rel.x+rel.y)*.707;
				strip.y-=clamp(strip.y,0.,wick.w*.56);
				reflection=max(reflection,wick.z-length(strip));
			}
		}
		float hot=smoothstep(-.111,.052,ribbon);
		float edge=(1.-smoothstep(.006,.032,abs(ribbon+.022)))*smoothstep(.36,.67,fold);
		float seam=sin(22.*along.y+4.6*fold+3.*sin(5.1*along.x-1.34*seconds)+.82*seconds);
		float stitch=smoothstep(.60,.98,seam)*smoothstep(.30,.72,fold+.13*grit);
		float flamelet=smoothstep(.51,.85,.47*grit+.53*fold+.12*hot);
		float glow=.125+.18*fold+.51*hot+.30*edge+.32*stitch+.11*flamelet;
		vec3 ember=mix(color*.32,vec3(.33,.023,.003),smoothstep(.32,.76,glow));
		ember+=vec3(.71,.148,.009)*smoothstep(.65,.97,glow);
		ember+=vec3(1.01,.374,.034)*(edge*.55+flamelet*hot*.23+crest*(.30+.52*curl));
		float glow_alpha=opacity;
		if(film){
			// Дроблёная дорожка отражения на мокрой плёнке остаётся за краем огня.
			float rip=wash(axis*vec2(2.7,23.)+vec2(.6*curl,fold-.42*seconds));
			float flash=smoothstep(-.089,.056,reflection)*smoothstep(.32,.76,rip);
			ember+=vec3(1.05,.414,.056)*flash;
			glow_alpha=max(opacity,water*(.65*hot+.16*edge+.35*flash));
		} else {
			glow_alpha=max(opacity, min(1.,opacity*5.)*(.62+.35*hot));
		}
		color=mix(color,ember,burnt);
		opacity=mix(opacity,min(1.,glow_alpha),burnt);
	}
	ALBEDO=color;
	ALPHA=opacity;
}
