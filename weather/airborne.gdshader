shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 air;
uniform vec2 breeze;
uniform sampler2D crowns : filter_linear,repeat_disable;
uniform vec2 land_size;
uniform vec4 hearth_a;
uniform vec4 hearth_b;
uniform int side;
varying flat float kind;
varying flat vec4 pigment;
varying flat float wing;

vec3 tea(vec2 cell){
	vec3 p=fract(cell.xyx*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.xxy+p.yzz)*p.zyx);
}

void vertex(){
	float t=air.x;
	float dark=air.y;
	vec3 eye=INV_VIEW_MATRIX[3].xyz;
	vec3 ray=INV_VIEW_MATRIX[2].xyz;
	vec2 center=eye.xz-ray.xz*(eye.y-.9)/max(.25,ray.y);
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 up=INV_VIEW_MATRIX[1].xyz;
	vec2 corner=UV-.5;
	float fade=air.z;
	int block=side*side;
	vec3 pos=vec3(0.);
	float reach=.1;
	vec3 color=vec3(0.);
	wing=0.;
	kind=0.;
	if(INSTANCE_ID < 2*block){
		bool bug=INSTANCE_ID>=block;
		int idx=INSTANCE_ID%block;
		vec2 cell=floor(center/2.12)+vec2(float(idx%side),float(idx/side))-float(side/2);
		vec3 k=tea(cell+vec2(bug?33.:0.,5.));
		vec2 anchor=(cell+k.xy)*2.12;
		float trees=textureLod(crowns,anchor/land_size,0.).r;
		float cycle=t*(.135+.082*k.x)+k.z*13.;
		vec3 q=tea(cell+vec2(floor(cycle)*13.,3.));
		float f=fract(cycle);
		float phase=k.y*63.;
		float drift=.60+.38*sin(t*1.43+phase);
		float dist=distance(center,anchor);
		fade*=1.-smoothstep(10.6,14.4,dist);
		if(bug){
			// Рой над подлеском. Ночью насекомые светятся в разное время.
			kind=1.;
			float pulse=pow(.5+.5*sin(t*(2.6+k.y*2.)+phase),3.);
			float beat=.5+.5*sin(t*44.+phase);
			wing=beat;
			pos.xz=anchor+vec2(.43*sin(t*1.74+phase)+.18*cos(4.*t+phase),.36*cos(t*2.32+phase));
			pos.y=.58+.87*k.z+.25*sin(1.71*t+phase)+.09*sin(5.1*t+phase);
			fade*=smoothstep(.0,.32,trees+.14-k.z*.19)*(1.-smoothstep(.06,.68,air.w));
			fade*=mix(.46+.4*beat,.08+.90*pulse,dark);
			reach=mix(.077+.038*k.x,.142+.109*pulse,dark);
			color=mix(vec3(.78,.58,.25),vec3(.94,.75,.25),dark);
			pos+=(right*corner.x+up*corner.y)*reach;
		} else {
			// Порыв приподнимает лист с тропы. Под кроной он начинает путь выше.
			bool drop=k.z<trees*.80;
			float gust=smoothstep(.17,.36,f)*(1.-smoothstep(.36,.76,f));
			float fall=drop?1.-smoothstep(.0,.74,f):0.;
			float loft=drop?fall:gust;
			float push=smoothstep(.08,.71,f);
			pos.xz=anchor+vec2(.87,-.42)*(push-.48)*(1.52+1.47*q.x);
			pos.xz+=loft*(breeze*.84+vec2(.38*cos(t*3.7+phase),.31*sin(3.14*t+phase)));
			pos.y=.038+fall*(3.84+.52*q.y)+loft*(.12+.52*drift)+.082*gust*abs(sin(t*8.2));
			fade*=smoothstep(.0,.105,f)*(1.-smoothstep(.8,.99,f));
			fade*=smoothstep(-.2,.13,.37+.61*trees-q.z);
			float spin=phase+loft*.4+push*10.;
			float turn=(.14+.86*loft)*sin(6.*t+phase);
			vec3 axis=vec3(cos(spin),0.,sin(spin));
			vec3 rib=vec3(-axis.z*cos(turn),sin(turn),axis.x*cos(turn));
			reach=.151+.114*k.y;
			pos+=(axis*corner.x+rib*corner.y*.72)*reach;
			color=mix(vec3(.19,.064,.014),vec3(.68,.368,.064),q.x);
			color*=mix(1.,.154,dark)*(.76+.23*turn)*(1.-.46*air.w);
			wing=k.z;
		}
	} else {
		// Лепестки золы и ночные мотыльки у двух очагов.
		int idx=INSTANCE_ID-2*block;
		vec4 lamp=idx<24?hearth_a:hearth_b;
		vec3 k=tea(vec2(float(idx),7.));
		float phase=6.28*k.z;
		float cycle=t*(.31+k.x*.37)+k.z;
		float f=fract(cycle);
		float theta=t*(1.5+1.3*k.x)+phase;
		fade*=smoothstep(.1,1.42,lamp.w);
		if(idx%24<5){
			kind=1.;
			float radial=.63+.52*k.z+.29*sin(t*3.54+phase);
			pos.xz=lamp.xz+vec2(cos(theta),sin(theta))*radial;
			pos.y=.81+k.y*.83+.26*sin(theta*1.79)+.08*cos(8.*t+phase);
			color=vec3(.94,.61,.25);
			wing=.5+.5*sin(t*40.+phase);
			reach=.103+.037*k.z;
			fade*=dark*.89;
		} else {
			kind=2.;
			pos.xz=lamp.xz+breeze*(f*3.4)+vec2(.26*cos(theta+f*4.),.21*sin(theta+f*5.))*(1.+f);
			pos.y=.43+f*(1.42+k.y*.94);
			color=mix(vec3(1.4,.5,.061),vec3(.097,.078,.065),smoothstep(.1,.61,f));
			fade*=smoothstep(.05,.23,f)*(1.-smoothstep(.49,1.,f));
			reach=.032+.042*k.y;
		}
		pos+=(right*corner.x+up*corner.y)*reach;
	}
	pigment=vec4(color,fade);
	VERTEX=(VIEW_MATRIX*vec4(pos,1.)).xyz;
}
void fragment(){
	vec2 p=UV*2.-1.;
	vec3 col=pigment.rgb;
	float mask=0.;
	if(kind<.5){
		float y=p.y-.16*sin(3.*p.x+wing);
		float width=(1.-abs(p.x))*(.69+.50*abs(p.x))*(.90+.12*sin(17.*p.x+wing));
		float edge=width-abs(y);
		mask=smoothstep(-.09,.05,edge);
		col*=.16+.84*smoothstep(.04,.17,edge);
		col*=mix(.46,1.,smoothstep(-.08,.11,y));
		col*=1.-.52*(1.-smoothstep(.012,.086,abs(y)));
		if(abs(y)<.065 && p.x<-.42){mask=1.;col*=.37;}
	} else if(kind<1.5){
		float wings=length(vec2((abs(p.x)-(.14+.26*wing))/(.14+.24*wing), (p.y-.51*abs(p.x))/.35));
		float body=length(p*vec2(4.8,2.45));
		mask=1.-smoothstep(.52,1.12,min(body,wings));
		if(air.y>.5 && pigment.g>.68){
			float r=length(p);
			mask=.28*exp(-4.1*r*r)+.72*(1.-smoothstep(.053,.21,r));
		}
	} else {
		mask=1.-smoothstep(.37,.85,length(vec2(1.61*p.x+.60*p.y,p.y)));
	}
	ALBEDO=col;
	ALPHA=mask*pigment.a;
}
