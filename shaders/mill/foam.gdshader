shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float angle;
uniform float speed;
uniform float offset;
instance uniform float delay = 0.;
uniform float contact;
uniform float entry;
uniform sampler2D splash : filter_linear_mipmap, repeat_disable;
varying flat float spray;
varying vec2 local;

void vertex() {
	// Вертикальный лист обращён к камере, пена лежит на воде.
	local = VERTEX.xz+vec2(offset,0.);
	spray = abs(NORMAL.z);
	if (spray>.5) {
		MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),
			vec4(0.,0.,1.,0.),MODELVIEW_MATRIX[3]);
	}
}

float hash(vec2 p) {
	vec3 h = fract(p.xyx*vec3(.1031,.103,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
		mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void fragment() {
	float shift = (angle-entry)*28.;
	ALBEDO = vec3(.63,.51,.33);
	if (spray>.5) {
		float frame = floor(fract((shift-delay*28.*speed)/TAU)*TAU/(28.*speed)*12.);
		vec2 uv = vec2((UV.x+min(frame,5.))/6.,UV.y);
		float drops = texture(splash,uv).a;
		vec2 pixel = 1./vec2(textureSize(splash,0));
		drops = max(drops,texture(splash,uv+pixel).a);
		drops = max(drops,texture(splash,uv-pixel).a);
		ALPHA = frame<6. ? min(1.,drops*1.65) : 0.;
	} else {
		vec2 p = local;
		float x = p.x-contact;
		float y = p.y-.16*max(0.,x);
		float bank = smoothstep(-.69,-.48,p.y);
		float hit = .5+.5*cos(shift-.85);
		vec2 q = vec2(p.x-.32*shift,y);
		float bend = wash(q*vec2(1.9,3.8))-.5;
		float dist = length(vec2(abs(p.x)-contact,max(0.,abs(p.y)-.54)*1.6));
		float boil = 1.-smoothstep(.06,.64+.16*hit,dist+.31*bend);
		float shadow = 1.-smoothstep(.66,1.21,max(abs(p.y),abs(p.x)-1.12));
		float taper = smoothstep(-.34,.33,x)*(1.-smoothstep(2.1,5.75,x));
		float edge = abs(y+.46*bend)-.54+.054*x;
		float tail = taper*(1.-smoothstep(-.17,.43,edge));
		// Внутри потока крупные хлопья, на внешней кромке загнутые перья пены.
		vec2 flow = q+vec2(.21*sin(7.*y+shift),.22*bend);
		float patches = wash(flow*vec2(3.1,5.7));
		float grit = wash(flow*vec2(17.,23.));
		float cloud = .57*patches+.27*grit+.16*wash(flow*56.);
		float curl = sin(edge*27.+bend*9.+sin(q.x*5.)*2.-shift);
		float field = cloud+.16*boil-.019*x*tail;
		float aa = clamp(fwidth(field)*.6,.008,.075);
		float clumps = smoothstep(.49-aa,.49+aa,field);
		float outline = 1.-smoothstep(.013,.013+aa,abs(field-.465));
		float lace = smoothstep(.47,.96,curl)*smoothstep(.28,.65,cloud);
		float foam = max(smoothstep(.03,.52,boil),tail)*max(clumps,.72*lace);
		float core = (1.-smoothstep(.54,.91,abs(p.y)))*(1.-smoothstep(1.1,1.62,abs(p.x)));
		foam = max(foam,core*smoothstep(.57,.74,cloud));
		float shade = .86*max(shadow,.54*tail);
		ALBEDO = mix(vec3(.002,.0014,.0008),vec3(.62,.49,.32)*(.76+.24*grit),foam);
		// Тушь только на границе хлопьев. Дальняя часть следа растворяется в воде.
		float rim = outline*max(boil,tail);
		ALBEDO = mix(ALBEDO,vec3(.008,.004,.002),rim);
		ALPHA = bank*max(max(shade,.98*foam),rim);
	}
}
