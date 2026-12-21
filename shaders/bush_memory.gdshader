shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled;

// Контур на бумаге, без освещения и теней живого бойца.
void fragment() {
	float rim = pow(1. - abs(dot(normalize(NORMAL), VIEW)), 2.);
	float line = smoothstep(.5,.93,sin((FRAGCOORD.x+FRAGCOORD.y)*1.1));
	ALBEDO = mix(vec3(.56,.34,.12),vec3(1.,.85,.54),rim);
	ALPHA = .055 + .38*rim + .16*line;
}
