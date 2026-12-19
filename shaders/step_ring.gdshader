shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float age = 0.;

void fragment() {
	vec2 p = (UV-.5)*2.;
	p.x -= .12*age;
	float radius = length(p);
	float rough = .013*sin(34.*p.y+age*7.)+.007*sin(55.*p.x-8.*age);
	float d = radius+rough-.1-.7*age;
	float aa = max(.004,fwidth(radius)*.6);
	float outer = 1.-smoothstep(.013-aa,.013+aa,abs(d));
	float inner = 1.-smoothstep(.009-aa,.009+aa,abs(d+.134));
	float edge = 1.-smoothstep(.011-aa,.011+aa,abs(d+.032));
	float fleck = smoothstep(-.8,.4,sin(11.*p.x+sin(17.*p.y)+age));
	ALBEDO = mix(vec3(.006,.005,.003),vec3(.53,.43,.31),edge);
	ALPHA = max(max(outer,inner*.78),edge*.86)*(.49+.51*fleck)
		*smoothstep(.0,.13,age)*(1.-smoothstep(.54,1.,age));
}
