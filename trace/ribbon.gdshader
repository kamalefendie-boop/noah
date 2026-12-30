shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool wash=false;
uniform bool axe=false;
uniform float opacity=1.;
float line(float y,float mid,float w,float aa){
	return 1.-smoothstep(max(0.,w-aa),w+aa,abs(y-mid));
}
void fragment(){
	float u=UV.x;
	float v=UV.y;
	float t=1.-min(u,1.);
	float far_view=1.-smoothstep(68.,125.,abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5);
	float aa=clamp(.65*fwidth(v),.008,.18);
	float tip=smoothstep(.0,.044,u);
	float tail=1.-smoothstep(.29,1.,u);
	vec3 cream=vec3(.98,.737,.375);
	vec3 ink=vec3(.029,.012,.006);
	vec3 honey=vec3(.94,.452,.136);
	float body=0.;
	float shine=0.;
	vec3 color=cream;
	if(!wash){
		float mid=.105+.07*u;
		float w=(.102*t+.013)*(1.+.52*far_view);
		body=line(v,mid,w+.09*t,aa)*.84;
		shine=line(v,mid,w,aa);
		float second=line(v,.61-.19*u,.057*t,aa)*(1.-smoothstep(.25,.68,u));
		color=mix(ink,mix(cream,honey,u*.93),max(shine,second));
		body=max(body,max(shine,second*.76));
	}else{
		float fringe=.014*sin(112.*v+7.*u)+.011*sin(49.*v-11.*u);
		float mid=.091+.095*u;
		float edge=line(v,mid,.046*t+.012,aa);
		float core=line(v,mid+.069,.065*t,aa);
		float fabric=smoothstep(.04,.19,v)*(1.-smoothstep(.26,.94-.49*u+fringe,v));
		float ribs=line(v,.29+.012*sin(6.*u),.014*t,aa)+line(v,.59-.17*u,.018*t,aa)+line(v,.73-.24*u,.018*t,aa)*smoothstep(.12,.29,u);
		float cuts=line(v,.396-.08*u,.021,aa)+line(v,.49-.07*u,.015,aa);
		float dry=1.-smoothstep(.47,1.,u+.17*sin(v*83.+u*2.)+.07*sin(v*199.+u));
		body=max(.69*fabric*dry*(1.-cuts),core*.91);
		shine=max(edge,ribs*.85*dry);
		color=mix(mix(ink,vec3(.53,.234,.061),core*.8+.17*(1.-v)),mix(cream,honey,.7*u),shine);
		body=max(body,shine);
	}
	// Расщепление ворса к хвосту. Высветление по переднему краю клинка.
	float grain = sin(81.*v+7.*u+sin(9.*u))*.5+sin(169.*v+13.*u)*.31;
	float fibers = smoothstep(-.74,-.08,grain+.53-u*.64);
	float broken = smoothstep(.12,.67,u) * (1.-fibers);
	float crack = smoothstep(.23,.36,u)*smoothstep(.41,.87,sin(42.*u+11.*v)+.42*sin(61.*u-32.*v));
	float cut = smoothstep(.02,.14,u)*(1.-smoothstep(.15,.43,u));
	if(wash) {
		float split = line(v,.38+.04*sin(8.*u),.018+.016*u,aa);
		float tuft = line(v,.83-.48*u,.021*t,aa)*smoothstep(.2,.48,u);
		body = max(body*(1.-.91*split),tuft*.82);
		if(axe) {
			body *= 1.-.65*smoothstep(.33,.64,u+grain*.29);
			color = mix(color,vec3(.63,.286,.082),.23);
		}
	}
	body *= (1.-(.93-.57*far_view)*broken)*(1.-(.82-.43*far_view)*crack);
	color = mix(color,vec3(1.,.87,.57),cut*shine*.74);
	ALBEDO=color;
	ALPHA=clamp(opacity*body*tip*tail*(1.+.29*far_view),0.,1.);
}
