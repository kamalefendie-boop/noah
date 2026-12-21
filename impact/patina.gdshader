shader_type spatial;
render_mode depth_draw_never, cull_back, shadows_disabled;
uniform mat4 item_space;
uniform vec3 blade;
uniform float hits = 0.;
uniform bool board = false;
uniform vec4 cut0;
uniform vec4 cut1;
uniform vec4 cut2;
uniform vec4 cut3;
uniform vec4 cut4;
varying vec3 q;
void vertex() {
	q = (item_space*vec4(VERTEX,1.)).xyz;
}
float groove(vec2 p,float width) {
	float taper = smoothstep(.0,.13,p.x)*(1.-smoothstep(.48,1.,p.x));
	float d = abs(p.y + .027*sin(13.*p.x) + .011*sin(47.*p.x));
	float w = width*taper;
	return (1.-smoothstep(w,w+.036,d))*taper;
}
vec3 carve(vec4 cut) {
	if(abs(cut.w)<.001) return vec3(0.);
	vec2 axis = vec2(cos(cut.z),sin(cut.z));
	vec2 d = (q.xy-cut.xy)/abs(cut.w);
	vec2 p = vec2(dot(d,axis),dot(d,vec2(-axis.y,axis.x)));
	p.x = p.x*.54+.47;
	float edge = groove(p,.116);
	float gash = groove(p-vec2(.01,.041),.081);
	float chip = groove(vec2((p.x-.38)*1.76,p.y-.41*(p.x-.38)),.04);
	float torn = groove(vec2(p.x*1.41+.035,p.y+.13),.025);
	return vec3(max(edge,max(gash,chip)),max(edge-gash*.94,chip*.8)+torn*.75,float(cut.w<0.)*edge);
}
void fragment() {
	if(board){
		// Только лицевая сторона. Скол следует за щитом, даже когда рука разворачивается.
		if(q.z<.078) discard;
		vec3 m = max(max(carve(cut0),carve(cut1)),max(carve(cut2),max(carve(cut3),carve(cut4))));
		vec3 wood = mix(vec3(.016,.006,.003),vec3(.55,.264,.092),clamp(m.y,0.,1.));
		vec3 iron = mix(vec3(.035,.025,.02),vec3(.69,.66,.57),m.y);
		ALBEDO = mix(wood,iron,m.z);
		ALPHA = clamp(max(m.x,m.y),0.,1.);
		ROUGHNESS = .87;
	} else {
		if(hits<.5 || q.y<blade.x-.05) discard;
		float t = (q.y-blade.x)/max(.001,blade.y-blade.x);
		bool axe = blade.z>.0;
		float edge = axe ? q.z/blade.z : t;
		float across = axe ? q.y : q.z;
		float grain = sin(across*168.+1.9*sin(across*37.)+edge*6.);
		float rough = .13*grain+.064*sin(362.*across-7.*edge)+.036*sin(58.*edge+71.*across);
		float limit = (axe?.65:.64)-.087*(hits-1.);
		float wet = smoothstep(limit-.071,limit+.027,edge+rough);
		float drag = smoothstep(.64,.99,grain)*smoothstep(.12,limit,edge);
		float sample_dye = .5+.5*sin(71.*across+22.*edge+grain);
		float dot_mask = smoothstep(.88,.99,sample_dye)*smoothstep(.72,.93,sin(102.*edge+44.*across));
		vec3 dye = mix(vec3(.061,.002,.003),vec3(.225,.008,.009),.32+.54*sample_dye);
		float rim = smoothstep(.84,1.,edge)*(.5+.5*grain);
		ALBEDO = mix(dye,vec3(.31,.014,.013),rim);
		ALPHA = clamp(max(wet*.98,max(drag,dot_mask*.84)),0.,1.)*smoothstep(.13,.25,edge);
		ROUGHNESS = .41;
		SPECULAR = .21;
	}
}
void light(){
	float n = max(0.,dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT += ALBEDO*ATTENUATION*LIGHT_COLOR*(.43+.64*n)/PI;
	if(!board) {
		float fleck = pow(max(0.,dot(normalize(VIEW+LIGHT),NORMAL)),38.);
		SPECULAR_LIGHT += LIGHT_COLOR*ATTENUATION*vec3(.124,.032,.026)*fleck;
	}
}
