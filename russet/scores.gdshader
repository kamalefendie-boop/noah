shader_type spatial;
render_mode cull_disabled,depth_draw_never,shadows_disabled;
uniform int piece=0;
uniform int kit=0;
uniform float degree=1.;
instance uniform float blade_limit : instance_index(7) = 0.;
varying vec3 local;
void vertex(){
	if(blade_limit>0.) VERTEX.y=min(VERTEX.y,blade_limit);
	local=VERTEX;
	POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	POSITION.z+=.000015*POSITION.w;
}
float slash(vec2 p,vec2 a,vec2 b,float w){
	vec2 t=b-a;
	float u=clamp(dot(p-a,t)/dot(t,t),0.,1.);
	float dist=length(p-a-u*t);
	float r=w*(.1+.87*sin(3.14159*u))+.00038;
	float aa=max(.00065,fwidth(dist)*.45);
	return 1.-smoothstep(r-aa,r+aa,dist);
}
void fragment(){
	vec2 p=local.zy;
	vec3 ink=vec3(.022,.009,.005);
	float dark=0.;
	float cut=0.;
	vec3 bright=vec3(.47,.315,.149);
	if(piece==1){
		if(local.z<.093) discard;
		p=local.xy;
		if(kit==2) p=vec2(-p.x,p.y-.034);
		if(kit==3) p=mat2(vec2(.83,.56),vec2(-.56,.83))*p;
		// Парные засечки на досках. Под тёмным сломом остаётся золотистый край древесины.
		vec2 o=vec2(.003,.005);
		for(int j=0;j<2;j++){
			vec2 q=p+float(j)*o;
			float a=slash(q,vec2(-.245,.199),vec2(.008,-.088),.009);
			a=max(a,slash(q,vec2(-.25,.148),vec2(-.096,-.039),.006));
			a=max(a,slash(q,vec2(.094,.186),vec2(.21,.072),.005));
			a=max(a,slash(q,vec2(.081,-.195),vec2(.269,-.058),.008));
			a=max(a,slash(q,vec2(-.065,-.284),vec2(-.093,-.159),.005));
			a=max(a,slash(q,vec2(.243,.318),vec2(.175,.244),.012));
			a=max(a,slash(q,vec2(-.326,.083),vec2(-.268,.051),.015));
			if(j==0)dark=a;
			else cut=a;
		}
		float groove=150.*p.x+.49*sin(24.*p.y);
		float grain=sin(groove)*(1.-smoothstep(.89,2.52,fwidth(groove)));
		cut=max(cut,.53*smoothstep(.45,.94,grain)*smoothstep(.94,.99,cos(p.y*39.+p.x*56.))*(1.-smoothstep(.13,.31,abs(p.x))));
	}else{
		if(piece==2){
			if(p.y<.103) discard;
			bright=vec3(.84,.76,.62);
			for(int j=0;j<4;j++){
				vec2 q=p-vec2(.0,.117*float(j));
				dark=max(dark,slash(q,vec2(-.035,.162),vec2(.035,.232),.004));
				cut=max(cut,slash(q,vec2(-.035,.158),vec2(.035,.228),.0025));
			}
		}else if(piece==3){
			if(p.y<.33) discard;
			for(int j=0;j<4;j++){
				vec2 q=p-vec2(.045*float(j),.018*float(j));
				dark=max(dark,slash(q,vec2(-.19,.4),vec2(.118,.559),.006));
				cut=max(cut,slash(q,vec2(-.19,.395),vec2(.118,.554),.004));
				cut=max(cut,slash(q,vec2(.063,.49),vec2(.152,.69),.003));
			}
		}else{
			cut=slash(p,vec2(-.061,.012),vec2(.066,.075),.005);
			cut=max(cut,slash(p,vec2(-.054,-.157),vec2(.058,-.068),.005));
			dark=slash(p,vec2(-.054,-.15),vec2(.058,-.058),.007);
		}
	}
	float a=max(dark,cut);
	if(a<.03) discard;
	ALBEDO=mix(ink,bright,cut*(1.-dark));
	ROUGHNESS=.85;
	SPECULAR=.12;
	ALPHA=a*degree;
}
