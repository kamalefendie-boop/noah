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
varying vec3 position;

void vertex(){
	vec3 root=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	phase=COLOR.r*6.283;
	float fuel=1.;
	if (length(inlet.zw)>.01) {
		vec2 flow=inlet.zw;
		vec2 u=root.xz-inlet.xy;
		float along=dot(u,flow);
		float crossflow=dot(u,vec2(-flow.y,flow.x));
		float band=length(vec2((along-.59)*.79,crossflow-.13));
		fuel=smoothstep(-.125,.225,along)*(1.-smoothstep(.54,.951,band));
		fuel*=smoothstep(-.02,.09,reach+.095-length(vec2(along,1.38*crossflow)));
		vec2 push=flow*.145*(1.-smoothstep(.0,.31,along));
		root.xz+=push;
		VERTEX.xz+=push;
	}
	float t=burn_line.z;
	float height=UV.y;
	float angle=UV.x*6.283185;
	float life=t-distance(root.xz,burn_line.xy)/max(.01,burn_line.w)+.023*sin(phase);
	float surge=smoothstep(-.028,.085,life);
	flare=surge*(1.-smoothstep(.09,.43,life));
	float rhythm=t*(6.6+2.3*COLOR.g)+phase*9.;
	float puff=.51+.23*sin(rhythm)+.26*sin(.64*rhythm-1.81*phase);
	float pulse=sin(t*5.3-dot(root.xz,vec2(5.,2.)));
	heat=clamp(surge*(.69+.37*puff+.11*pulse)*air.z,0.,1.);
	spark=surge*smoothstep(.01,.22,fuel);
	float size=UV2.y*(.67+.67*puff+.18*pulse+.58*flare)*heat*fuel;
	float turn=height*6.7-rhythm*1.12;
	float rad=UV2.x*(.92+.22*puff+.16*flare)*surge*sqrt(fuel);
	rad*=pow(1.-height,1.3)*(.90+.20*sin(turn)+.18*sin(3.*angle-turn));
	vec2 arc=vec2(cos(angle),.57*sin(angle));
	float skew=-.75+.91*sin(phase*2.)+height*.48;
	arc=mat2(vec2(cos(skew),sin(skew)),vec2(-sin(skew),cos(skew)))*arc;
	vec2 drift=vec2(.14*sin(turn),.13*cos(turn*.63+phase))+.26*air.xy*height;
	drift+=vec2(.083,-.105)*sin(.8*rhythm);
	VERTEX.xz+=arc*rad+drift*height*size;
	VERTEX.y+=height*size*(1.+.097*cos(angle*3.+phase));
	position=VERTEX;
}

void fragment(){
	float h=UV.y;
	float a=UV.x*6.283185;
	float t=burn_line.z;
	vec3 n=normalize(cross(dFdx(position),dFdy(position))+vec3(.000001));
	float turn=phase+t*8.45-h*9.3;
	float eye=abs(dot(n,INV_VIEW_MATRIX[2].xyz));
	float split=sin(3.*a+sin(turn)*1.7+turn*.33);
	float edge=sin(11.*a+1.9*sin(turn)+h*11.);
	float count=float(textureSize(grain,0).x)/float(textureSize(grain,0).y);
	vec2 p=vec2(.5+.21*sin(a+.48*sin(turn)),.796-.62*h);
	p.x=(p.x+mod(floor(t*11.+phase),count))/count;
	float brush=texture(grain,p).a;
	// Разрыв на конце мазка, тёмная кайма, охра и серно-жёлтый излом.
	float cut=h+.11*split+.037*edge-.093*brush;
	float body=1.-smoothstep(.76,.98,cut);
	float g=.416-.54*h+.137*eye+.109*split+.081*brush+.18*flare+.052*edge;
	g+=.131*sin(turn+2.*a)+.049*cos(phase*4.1+t*6.);
	vec3 rust=mix(vec3(.104,.009,.003),vec3(.69,.068,.008),smoothstep(-.04,.26,g));
	vec3 gold=mix(rust,vec3(1.07,.33,.036),smoothstep(.30,.435,g));
	vec3 center=mix(gold,vec3(1.22,.81,.28),smoothstep(.56,.714,g));
	float ink=(1.-smoothstep(.04,.29,eye))*smoothstep(.16,.54,h);
	ALBEDO=mix(center,vec3(.18,.022,.003),.38*ink)*(.89+.23*heat+.13*air.w);
	ALPHA=spark*body*(.76+.19*brush)*smoothstep(.0,.11,h);
}
