shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float angle;
uniform float contact;
uniform float entry;
uniform sampler2D splash : filter_linear_mipmap, repeat_disable;
varying flat float spray;
varying vec2 local;

void vertex() {
	// Вертикальный лист обращён к камере, пена лежит на воде.
	local = VERTEX.xz+vec2(1.5,0.);
	spray = abs(NORMAL.z);
	if (spray>.5) {
		MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),
			vec4(0.,0.,1.,0.),MODELVIEW_MATRIX[3]);
	}
}

void fragment() {
	float shift = (angle-entry)*28.;
	ALBEDO = vec3(.56,.47,.33);
	if (spray>.5) {
		float frame = floor(fract(shift/TAU)*TAU/(28.*.105)*12.);
		ALPHA = frame<6. ? texture(splash,vec2((UV.x+frame)/6.,UV.y)).a : 0.;
	} else {
		vec2 p = local;
		float churn = sin(27.*p.y+13.*p.x-shift*2.)+.5*sin(p.y*59.-shift*3.);
		float crest = abs(p.x)-contact-.084*churn;
		float dist = length(vec2(crest,max(0.,abs(p.y)-.54)*2.7));
		float line = sin(dist*41.-shift+sin(p.y*37.)+churn);
		float foam = smoothstep(-.23,.96,line)*(1.-smoothstep(.0,.63,dist));
		float x = p.x-contact;
		float spread = abs(p.y+.075*churn)-.49-.084*x;
		float wake = smoothstep(-.7,-.51,p.y)*smoothstep(-.2,.26,x)*(1.-smoothstep(.1,3.8,x))
			*(1.-smoothstep(-.26,.34,spread));
		float curl = sin(41.*spread+3.*sin(x*7.-shift*3.)+churn*2.);
		float grain = fract(52.982*fract(dot(floor(p*145.),vec2(.0671,.00584))));
		ALPHA = max(foam,wake*smoothstep(.15,.98,curl))*(.21+.53*grain);
	}
}
