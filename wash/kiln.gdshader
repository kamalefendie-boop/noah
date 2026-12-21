shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Угольки и отсвет на исходных камнях, золе и поленьях.
uniform vec3 origin;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 center_px;
varying vec2 coords;
uniform float radius;
uniform int surface_id;
uniform float heat;
uniform float pulse;
varying vec3 p;
varying vec3 n;

void vertex() {
	p = ((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-origin)/radius;
	n = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	vec2 screen = vec2(.707106781*(p.x-p.z),.54167522*(p.x+p.z)-.64278761*p.y);
	coords = (center_px+screen*160.*radius)/vec2(textureSize(paint,0));
}

void fragment() {
	float r = length(p.xz);
	if(r>1.3) discard;
	vec3 ray = normalize(vec3(0.,.51,0.)-p);
	float side = clamp(dot(n,ray),0.,1.);
	float fall = 1.-smoothstep(.15,1.26,r);
	float u = dot(p.xz,vec2(.84,-.54));
	float v = dot(p.xz,vec2(.54,.84));
	float wave = sin(6.*u+pulse)*sin(9.*v-pulse*1.22);
	float warmth = heat*(1.+wave*.13);
	vec4 ink = texture(paint,coords);
	float cut = smoothstep(.014,.19,ink.r);
	if (surface_id==2) {
		ALBEDO = vec3(.87,.244,.042);
		ALPHA = (.077+.32*cut)*side*(1.-smoothstep(.75,1.21,r))*warmth;
	} else {
		// Маска жара следует отпечатку золы и трещинам в росписи углей.
		float warp = sin(u*49.+1.8*cos(21.*v))*.039+sin(v*34.+cos(u*77.))*.038;
		float cap = 1.-smoothstep(.21,.694,r+warp+.025*wave);
		float light = smoothstep(.045,.29,ink.r+.031*wave);
		float fleck = smoothstep(.25,.57,ink.r+.074*wave);
		if(surface_id==0){
			if(ink.a<.48) discard;
			vec3 ash = mix(vec3(.019,.006,.003),vec3(.27,.022,.003),cap*light);
			vec3 hot = mix(vec3(.97,.079,.006),vec3(1.,.51,.063),fleck);
			ALBEDO = mix(ash,hot,cap*light)*warmth*.83;
			ALPHA = (1.-smoothstep(.48,.91,r))*(.44+.51*cap);
		} else {
			float fissure = smoothstep(.038,.109,ink.r)*(1.-smoothstep(.106,.21,ink.r));
			float char_line = fissure*cap*smoothstep(-.01,.058,warp+wave*.041);
			ALBEDO = mix(vec3(.87,.191,.018),vec3(1.,.387,.048),char_line);
			ALPHA = clamp(warmth*(fall*(.022+(.47*side+.28*cap)*cut)+char_line*.64),0.,.95);
		}
	}
}
