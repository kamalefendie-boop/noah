shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 burn_line;
uniform vec4 air;
uniform vec4 inlet;
uniform float reach = 10.;
varying float spark;
varying float phase;
varying float flare;
varying float heat;
varying float turn;
varying float flank;

void vertex(){
	vec2 root=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	vec2 flow=inlet.zw;
	vec2 u=root-inlet.xy;
	vec2 local=vec2(dot(u,flow),dot(u,vec2(-flow.y,flow.x)));
	float fuel=smoothstep(-.015,.09,reach+.095-length(local*vec2(1.,1.38)));
	float t=burn_line.z;
	float h=UV.y;
	float angle=UV.x*6.283185;
	phase=COLOR.r*6.283;
	float life=t-distance(root,burn_line.xy)/max(.01,burn_line.w);
	float surge=smoothstep(.0,.136,life)*fuel;
	flare=surge*(1.-smoothstep(.14,.52,life));
	// Медленная общая волна и более быстрые складки в отдельных языках.
	float roll=5.1*t-5.4*local.x+2.1*local.y;
	float beat=t*(7.8-2.2*COLOR.g)+phase;
	float pulse=.52+.25*sin(beat)+.15*cos(1.61*beat+phase)+.08*sin(roll);
	float size=UV2.y*(.59+.78*pulse+.13*sin(roll)+.29*flare)*surge*air.z;
	turn=beat*1.34-h*6.6;
	heat=clamp((.68+.48*pulse+.10*sin(roll))*air.z,0.,1.);
	spark=surge;
	// Объёмный овальный срез вытягивается вверх. Кончик догоняет
	// движение основания с запаздыванием и уходит с порывом ветра.
	vec2 right=vec2(.707107,-.707107);
	vec2 depth=vec2(.707107,.707107);
	float thick=(.735+.17*pulse+.16*flare)*(.92+.20*cos(turn)+.114*sin(2.*angle-turn));
	float radius=UV2.x*thick*pow(max(0.,1.-h),.79)*(1.59-.53*smoothstep(0.,.29,h));
	flank=cos(angle);
	vec2 rim=right*flank+depth*(.50+.33*(1.-smoothstep(.0,.22,h)))*sin(angle);
	float lean=.17*sin(turn)+.083*sin(1.72*turn+phase)+.12*cos(roll-h*3.)+.14*sin(2.*phase);
	vec2 lift=right*lean-depth*(.11+.048*sin(turn*.69))+air.xy*(.08+.20*h);
	VERTEX.xz+=rim*radius*surge+lift*h*size;
	VERTEX.y+=h*size*(1.+.058*sin(angle*2.+phase+roll));
}

void fragment(){
	float h=UV.y;
	float t=burn_line.z;
	float count=float(textureSize(grain,0).x)/float(textureSize(grain,0).y);
	vec2 p=vec2(.50+.29*flank+.04*sin(turn),.811-.65*h);
	p.x=(p.x+mod(floor(t*10.+phase),count))/count;
	vec4 pigment=texture(grain,p);
	float brush=pigment.a;
	float nib=sin(flank*8.9+turn*1.23+sin(turn*1.77));
	float fleck=sin(17.*h+phase-t*12.8+flank*4.4);
	float fold=sin(turn*.78+flank*3.8+phase);
	float edge=abs(flank+.086*fold);
	float tip=h+.08*fold+.097*(.5-brush)+.042*nib;
	float fade=1.-smoothstep(.80,1.,tip);
	float groove=smoothstep(.49,.93,nib+.16*fleck)*smoothstep(.23,.63,h);
	fade*=1.-.78*groove;
	fade*=1.-smoothstep(.88,1.14,edge+.11*fleck+.076*nib);
	// Глубокая киноварь по краю и тонкое прерывистое золотое перо внутри.
	float slit=abs(flank-.25*sin(turn+.6)-.14*sin(turn*1.8));
	float line=1.-smoothstep(.04,.31,slit);
	float value=.71-.65*h-.30*edge+.108*fold+.139*(brush-.5)+.09*flare+.074*heat;
	value+=.076*nib+.035*fleck-.145*groove+.084*line;
	vec3 ember=mix(vec3(.115,.009,.003),vec3(.61,.046,.003),smoothstep(.02,.215,value));
	vec3 fire=mix(ember,vec3(1.14,.283,.014),smoothstep(.27,.42,value));
	fire=mix(fire,vec3(1.25,.649,.109),smoothstep(.46,.64,value));
	fire=mix(fire,vec3(1.33,.929,.486),smoothstep(.55,.77,value)*(.31+.69*line));
	float glaze=smoothstep(.02,.19,h);
	fire=mix(vec3(.94,.162,.01)+vec3(.24,.133,.05)*fold,fire,glaze);
	float ink=smoothstep(.79,.99,edge)*smoothstep(.11,.63,h);
	ALBEDO=mix(fire,vec3(.207,.022,.006),.56*ink)*(.84+.16*heat+.09*air.w);
	ALPHA=spark*fade*(.55+.32*brush)*(1.-.40*ink)*smoothstep(.0,.079,h);
}
