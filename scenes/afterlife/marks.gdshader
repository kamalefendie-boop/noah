shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform int kind = 0;
uniform float amount = 1.;
uniform float phase = 0.;

void vertex() {
	if (kind >= 3) {
		float t = TIME+phase;
		if (kind == 3) { VERTEX.x += .65*sin(t*.34); }
		if (kind == 4) {
			VERTEX.x += .14*cos(3.4*t)+.32*sin(t*1.7);
			VERTEX.z += .19*sin(3.1*t);
			VERTEX.y += .15*sin(2.5*t)+.03*cos(11.*t);
		}
		if (kind == 5) { VERTEX.x += .14*sin(t*4.3); }
	}
}
void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	float alpha = .52*pow(max(0.,1.-r*r),3.);
	vec3 tint = vec3(.016,.007,.003);
	if (kind == 1) {
		float toe = length((p-vec2(.04,-.28))/vec2(.75,.57));
		float heel = length((p-vec2(0.,.57))/vec2(.59,.31));
		alpha = .44*(1.-smoothstep(.56,1.,min(toe,heel)));
	}
	if (kind == 2) {
		alpha = .54*(1.-smoothstep(.08,.24,abs(r-.63)))*(1.-smoothstep(.3,.55,p.y));
	}
	if (kind == 3 || kind == 5) {
		float fray = .78+.22*sin(7.*p.y+sin(13.*p.x+TIME*.74));
		alpha = (.08+.03*sin(TIME*.52+phase))*fray*(1.-smoothstep(.1,1.,r));
		tint = kind == 3 ? vec3(.48,.46,.41) : vec3(.67,.46,.23);
	}
	if (kind == 4) {
		alpha = .74*(1.-smoothstep(.55,1.,r));
		tint = mix(tint,vec3(.79,.58,.19),smoothstep(.35,.95,sin(14.*TIME+phase)));
	}
	ALBEDO = tint;
	ALPHA = alpha*amount;
}
