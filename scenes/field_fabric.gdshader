shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;

// Временная деформация геометрии field_kit. Координаты рисунка остаются на ткани.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int kind;
uniform bool ink;
uniform float seconds;
uniform vec3 base;
uniform vec3 stretch;

uniform vec3 head;
uniform vec3 anchor;
uniform bool released;
uniform vec4 bounds;
uniform vec4 bodies[6];
uniform int body_count;
uniform int people_count;
uniform vec3 people[12];
uniform vec3 shoulders[12];
varying vec2 weave;
varying float rest_height;

vec3 canopy(vec3 p, float t, vec2 st) {
	float u = st.x;
	float v = st.y;
	float a = sin(3.14159*u);
	float b = sin(3.14159*v);
	vec2 pinned = vec2(stretch.x,0.);
	vec2 rest = st*stretch.xz;
	vec2 ray = rest-pinned;
	float r = length(ray);
	float theta = atan(ray.y+.001,-ray.x+.001);
	float strain = (1.-v)*smoothstep(.0,.24,r);
	// Низкие углы закреплены у земли, левый верхний освобождается.
	float tension = mix(stretch.y,.145,v) - .15*a*(1.-v) - .14*b;
	float dt = max(0.,t-.034-.21*u-.18*v);
	float loosen = smoothstep(.0,.42,dt);
	float billow = a*b*loosen;
	float phase = theta*22. + .74*sin(r*3.8) + 1.9*v;
	float fold = pow(.5+.5*cos(phase),2.);
	float ridge = sin(phase+2.3*r)+.59*sin(phase*1.76-.4*r);
	float crumple = sin(19.*u+7.*v+3.*sin(9.*v))*.54 + sin(33.*v+2.4*sin(u*11.))*.42;
	float crest = .19*sin(7.*u+4.*v-12.*dt)+.085*sin(13.*v-10.*dt);
	float high = max(0.,tension-4.55*dt*dt+.46*billow+crest*loosen*(a+b)*.5);
	float ground = .012 + p.y*1.4 + .22*fold*strain + .077*pow(1.+crumple,2.)*a;
	// Тяжёлые складки собираются к оставшейся опоре по радиусам.
	float suspended = max(0.,stretch.y - 1.21*r + .13*ridge*strain)*(1.-v);
	float low = max(ground,suspended);
	float crush = (1.-smoothstep(.0,.32,high-low))*loosen;
	float edge = smoothstep(.0,.08,min(min(u,1.-u),min(v,1.-v)));
	float settle = smoothstep(.26,.98,dt);
	vec2 q = rest - ray*min(.35,.63/(r+.01))*strain*settle;
	float flutter = sin(19.*v+8.*u-15.*dt)*(1.-smoothstep(.43,1.16,dt))*loosen;
	q += (vec2(p.x*.25,p.z*.2)+.5-st)*stretch.xz*.42*(a+b)*.5;
	q += vec2(.18*(1.-u),.24)*(1.-v)*loosen*(1.-settle)*strain;
	q += vec2(.095*flutter,.08*sin(phase)*crush)*a*b;
	// Весь шов со стороны упавшего шеста остаётся внутри площадки.
	q = clamp(q,vec2(.0),stretch.xz);
	// Ушки полотнища подходят вплотную к узлам. Ближнее соскальзывает.
	float back = smoothstep(.935,1.,v);
	float near = 1.-smoothstep(0.,.065,v);
	q.x += .048*smoothstep(.951,1.,u)*(near+back);
	q.x -= .048*(1.-smoothstep(0.,.049,u))*(near*(1.-smoothstep(0.,.12,t))+back);
	for(int i=0;i<body_count;i++) {
		vec4 body = bodies[i];
		vec2 segment = body.zw;
		vec2 diff = q-body.xy;
		float along = clamp(dot(diff,segment)/max(.01,dot(segment,segment)),.0,1.);
		float d = length(diff-segment*along);
		float shoulder = .51 + .45*smoothstep(.0,.53,along);
		low = max(low,(shoulder*(1.-smoothstep(.35,.87,d))+.048*fold)*smoothstep(.11,.43,t));
	}
	float y = max(high,low);
	y += .045*edge*(1.-settle)*(1.+flutter)*loosen;
	y += (.27*p.y+.042*ridge+.021*crumple)*edge*(1.-crush);
	y += .045*sin(10.*u+5.*v)*a*(1.-v)*(1.-settle);
	y += .06*crush*(1.-smoothstep(.65,1.34,dt))*(1.+sin(17.*dt+7.*u))*strain;
	return vec3(q.x,y,q.y);
}

vec3 guy(vec3 p,float t) {
	float u = p.y+.5;
	vec3 end = base;
	float loose = released ? smoothstep(.0,.56,t) : 0.;
	float snap = released ? sin(13.*t)*exp(-4.8*t) : 0.;
	float recoil = smoothstep(.0,.35,t);
	vec3 release = mix(base,anchor,.43*recoil+.37*loose);
	if (released) end = release;
	end.y = mix(base.y,.028,loose)+.17*snap;
	vec3 arc = mix(end,head,u);
	float weight = sin(3.14159*u);
	arc.y -= weight*(.027+loose*.92);
	arc.x += weight*(.23*loose*sin(10.*u+1.)+.36*snap);
	arc.z += weight*(.28*loose*sin(8.*u)+.47*snap);
	vec3 dir = normalize(head-end);
	vec3 x = normalize(cross(dir,vec3(.0,1.,.02)));

	return vec3(arc.x,max(.026,arc.y),arc.z)+x*p.x+cross(dir,x)*p.z;
}

void vertex() {
	float t = seconds;
	vec3 p = VERTEX;
	weave = UV;
	rest_height = 1.;
	if (kind == 1) {
		weave = vec2(p.y+.5,UV.x);
		p = guy(p,t);
	} else if (kind == 2) {
		vec2 st = clamp((UV - bounds.xy) / bounds.zw, vec2(0.), vec2(1.));
		weave = st;
		p = canopy(p,t,st);
		rest_height = p.y;
	} else if (kind == 3 || kind == 6) {
		// Три из 24 секций остаются у ближнего узла. Цветные тряпки
		// уходят в воду с длинным концом, дальний узел не сдвигается.
		float u = clamp(p.x,0.,1.);
		weave.x = u;
		if (kind == 6) {
			float arc = smoothstep(.0,.24,t)*1.30
				+ .54*sin(17.*t)*smoothstep(.0,.14,t)*exp(-3.7*t);
			float lever = max(.0,p.x-.06/stretch.x);
			p.x -= lever*(1.-cos(arc));
			p.y -= lever*stretch.x*sin(arc);
			p.z += lever*.47*sin(15.*t)*exp(-4.*t);
		} else {
			float dt = max(0.,t-.31*max(.0,u-.125));
			float w = sin(13.*u-10.*dt)*min(dt,.32)*.42*(1.-smoothstep(.31,1.06,dt));
			float settle = smoothstep(.0,.76,dt);
			float drop = min(.82,4.9*dt*dt);
			p.x += (1.-u)*(.13*smoothstep(.0,.25,t)+.06*settle);
			p.z += (w+.12*settle*sin(7.*u))*(1.-u);
			p.y -= min(drop,(1.-u)*stretch.x*1.45);
		}
	} else if (kind == 5) {
		// Колышек остаётся у земли. Перерезанный конец отскакивает к нему.
		float u=clamp(p.x,0.,1.);
		float knot=smoothstep(.015,.37,t);
		p.x*=1.-.92*knot;
		p.y+=u*(.29*sin(12.*t)*(1.-knot)-.66*knot);
		p.z+=.29*u*sin(12.*t+1.8*u)*sin(3.14159*knot);
		p.y-=smoothstep(.34,.64,t)*.68;
	} else {
		float u = max(.0,p.x-.06);
		float a = 1.-smoothstep(0.,.38,t);
		float snap = max(0.,sin(t*13.))*exp(-3.6*t);
		float coil = smoothstep(.12,.20,-p.z);
		p.y = mix(p.y,.5-.08*u,a*(1.-coil)) + snap*.23*u;
		p.z += (1.-coil)*sin(u*6.-t*10.)*snap*.26;
	}
	VERTEX = p;
}
void fragment() {
	if ((kind == 6 && weave.x > .125) || (kind == 3 && weave.x <= .125)) discard;
	if (ink && (kind == 2 || !FRONT_FACING)) discard;
	vec3 pigment = texture(paint,UV).rgb;
	vec3 n = NORMAL;
	if (kind == 1 || kind == 2) n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (kind == 1) {
		pigment = vec3(.225,.122,.049)*(.78+.21*sin(weave.x*225.+weave.y*6.28));
	} else if (kind == 2) {
		// Срез ткани со стороны камеры, только над видимыми бойцами.
		float cover = 1.;
		for (int i=0;i<people_count;i++) {
			vec3 foot = (VIEW_MATRIX * vec4(people[i],1.)).xyz;
			vec3 eye = (VIEW_MATRIX * vec4(shoulders[i],1.)).xyz;
			vec2 line = eye.xy-foot.xy;
			float v = clamp(dot(VERTEX.xy-foot.xy,line)/max(.001,dot(line,line)),.0,1.);
			vec3 point = mix(foot,eye,v);
			float dist = length(point.xy-VERTEX.xy);
			float layer = smoothstep(-.6,.0,VERTEX.z-point.z);
			float prone = 1.-smoothstep(.68,1.3,shoulders[i].y-people[i].y);
			float veil = mix(.88,.52+.16*smoothstep(.19,.74,seconds),prone);
			float reveal = 1.-smoothstep(.045,1.06,dist);
			cover = min(cover,1.-veil*layer*reveal);
		}
		float grain = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00583))));
		if (cover < grain) discard;
		vec2 hem = min(weave,1.-weave)*stretch.xz;
		float dist = min(hem.x,hem.y);
		float line = smoothstep(.004,.017,dist);
		float seam = 1.-smoothstep(.003,.013,abs(dist-.048));
		pigment *= mix(.09,1.,line)*(1.-.56*seam);
		vec2 stitch = (weave-vec2(.284,.384))*stretch.xz;
		stitch += vec2(.072*stitch.y,-.048*stitch.x)+.006*sin(stitch.yx*32.);
		vec2 edge = vec2(.204,.226)-abs(stitch);
		float inset = min(edge.x,edge.y);
		float patch = smoothstep(-.007,.0,inset);
		pigment *= mix(vec3(1.),vec3(.75,.51,.38),patch);
		pigment *= .36+.64*smoothstep(.002,.013,abs(inset));
		float dash = smoothstep(.24,.59,cos((edge.y<edge.x?stitch.x:stitch.y)*119.));
		pigment *= 1.-.74*dash*(1.-smoothstep(.016,.025,abs(inset)));
		// Штрихи сгущаются в провалах между складками, у подола контакт темнее.
		float ridge = (INV_VIEW_MATRIX*vec4(n,0.)).y;
		float hatch = .5+.5*sin((weave.x+.53*weave.y)*535.+sin(weave.y*68.)*1.5);
		float depth = smoothstep(.02,.58,rest_height);
		pigment *= mix(.54,1.,depth)*(.87+.24*abs(ridge));
		pigment *= 1.-.29*hatch*(1.-abs(ridge));
	}
	if (dot(n,VIEW) < 0.) n = -n;
	NORMAL = n;
	float facing = abs(dot(n,VIEW));
	float up = (INV_VIEW_MATRIX * vec4(n,0.)).y;
	pigment *= mix(.52,1.,smoothstep(.04,.52,facing)) * mix(.86,1.08,smoothstep(-.2,.9,up));
	ALBEDO = ink ? vec3(.0) : .43*pigment;
	EMISSION = ink ? vec3(.012,.008,.006) : pigment;
}
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = .16 + .84 * max(dot(NORMAL,LIGHT),0.);
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 1.65 * wrap / PI;
	}
}
