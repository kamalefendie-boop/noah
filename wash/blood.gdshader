shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Окончательный силуэт — рисованный оттиск. Фронт движется внутри него,
// поэтому уже намокшие волокна не «плывут» вместе с кромкой.
uniform sampler2D stamp : filter_linear_mipmap, repeat_disable;
uniform sampler2D weights0 : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D weights1 : hint_default_black, filter_linear, repeat_disable;
uniform vec2 extent = vec2(1.);
uniform vec2 margin;
uniform int outline = 0;
uniform float progress = 0.;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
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

void fragment() {
	vec2 q = (ground+margin)/extent;
	float grass = texture(weights0,q).b;
	float stone = texture(weights1,q).g;
	vec2 p = UV - .5;
	float n = wash(ground*10.)-.5;
	float fibres = wash(ground*vec2(66.,29.))-.5;
	float rough = 1. + grass*.65 - stone*.55;
	// Широкий разлив, косой подтёк или две расходящиеся струйки.
	vec2 axis = outline == 0 ? vec2(.94,.34) : vec2(.7071,-.7071);
	vec2 r = vec2(dot(p,axis),dot(p,vec2(-axis.y,axis.x)));
	float d = length(r*vec2(.97,1.10));
	if (outline == 1) {
		d = length(vec2(r.x*.91,(r.y+.035*sin(r.x*16.))*1.54)) - .17*r.x;
	} else if (outline == 2) {
		float fork = max(0.,r.y-.025);
		d = length(vec2((abs(r.x)-fork*.81)*1.92,r.y*.89));
	}
	d += rough*(.10*n+.032*fibres);
	float t = clamp(progress*(1.+.14*stone-.12*grass),0.,1.);
	float front = .039+.37*t*(1.32-.32*t);
	float edge = max(.006,fwidth(d)*.7);
	float fill = 1.-smoothstep(front-edge,front+edge,d);
	float a = texture(stamp,UV).a;
	float rim = max(0.,a-texture(stamp,UV+vec2(-.006,.006)).a);
	float line = 1.-smoothstep(0.,edge*1.4,abs(front-d-.009));
	float wet = (.4+.6*smoothstep(-.22,.26,n))*(1.+.32*stone-.42*grass);
	float depth = smoothstep(.04,.38,d);
	vec3 pigment = mix(vec3(.048,.004,.005),vec3(.085,.008,.007),depth);
	pigment *= 1.+n*.26+fibres*.21;
	pigment += vec3(.044,.013,.009)*wet*max(rim,line);
	ALBEDO = pigment;
	ALPHA = a*fill*(.88-.13*grass+.035*stone+.13*fibres);
}
