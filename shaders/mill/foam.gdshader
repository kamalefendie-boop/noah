shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float angle;

void fragment() {
	vec2 p = (UV-.5)*vec2(5.,2.26);
	float shift = angle * 28.;
	float x = abs(p.x)-1.32;
	float crest = x-.07*sin(shift+9.*p.y)-.055*sin(19.*p.y+4.*p.x);
	float edge = max(0.,abs(p.y)-.58);
	float dist = length(vec2(crest,edge*2.7));
	float line = sin(dist*40.-shift+sin(p.y*37.));
	float mask = smoothstep(.28,1.,line) * (1.-smoothstep(.0,.56,dist));
	float grain = fract(52.982 * fract(dot(floor(p*145.),vec2(.0671,.00584))));
	ALBEDO = vec3(.51,.43,.32);
	ALPHA = mask*(.34+.42*grain);
}
