shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float age = 0.;

void fragment() {
	vec2 p = (UV-.5)*2.;
	p.x -= .36*age;
	float radius = length(p);
	float aa = max(.004,fwidth(radius)*.6);
	float ink = 0.;
	float spark = 0.;
	for (int i=0; i<3; i++) {
		float a = age-.145*float(i);
		float phase = a*5.+float(i)*2.1;
		float rough = .018*sin(28.*p.y+phase)+.013*sin(41.*p.x-phase);
		float d = radius+rough-.062-.51*a;
		float fleck = sin(14.*p.x+sin(19.*p.y)+phase)+.65*cos(23.*p.y-phase);
		float fade = smoothstep(.0,.105,a)*(1.-smoothstep(.46,1.,age));
		float line = 1.-smoothstep(.016-aa,.016+aa,abs(d));
		ink = max(ink,line*smoothstep(-1.16,.16,fleck)*fade);
		float shine = 1.-smoothstep(.008-aa,.008+aa,abs(d+.024));
		spark = max(spark,shine*smoothstep(.80,1.37,fleck)*fade);
	}
	ALBEDO = mix(vec3(.0015,.0009,.0004),vec3(.54,.44,.28),spark);
	ALPHA = max(ink,.78*spark);
}
