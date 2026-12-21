shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.4);
	float light = max(0.0, dot(NORMAL, normalize(vec3(-0.6, 0.8, 0.45))));
	float hatch = smoothstep(0.62, 0.94, sin((FRAGCOORD.x - FRAGCOORD.y) * 1.12));
	ALBEDO = mix(vec3(0.32, 0.18, 0.07), vec3(1.0, 0.82, 0.48), clamp(edge + light * 0.8 + hatch * 0.25, 0.0, 1.0));
	ALPHA = 0.19 + edge * 0.4 + hatch * 0.11;
}
