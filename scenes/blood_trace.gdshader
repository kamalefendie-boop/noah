shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color;
uniform float seed;

// Сухой след ранения на земле. Рисунок постоянен для клетки.
float stain(vec2 p, float phase) {
	float a = atan(p.y, p.x + .00001);
	float edge = .77 + .13*sin(3.*a + phase) + .10*cos(7.*a - phase)
		+ .064*sin(13.*a + 2.*phase) + .036*cos(23.*a);
	return 1.-smoothstep(edge-.105, edge+.035, length(p));
}
void fragment() {
	vec2 p = UV - .5;
	float s = sin(seed);
	float c = cos(seed);
	p = mat2(vec2(c,s),vec2(-s,c))*p;
	float mark = stain(p/vec2(.30,.203),seed);
	mark = max(mark,stain((p-vec2(.154,.094))/vec2(.157,.117),seed+2.));
	mark = max(mark,stain((p+vec2(.195,.076))/vec2(.138,.064),seed+4.));
	mark = max(mark,stain((p-vec2(.266,-.127))/.046,seed));
	mark = max(mark,stain((p-vec2(.332,-.151))/.019,seed));
	mark = max(mark,stain((p+vec2(.122,-.211))/.026,seed));
	float grain = sin(51.*p.x + 31.*p.y + seed)*cos(27.*p.y - 12.*p.x);
	ALBEDO = tint.rgb * (.69 + .12*grain);
	ALPHA = tint.a * mark * (.87 + .075*grain);
}
