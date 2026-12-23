shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
// Призрак бойца, которого Ной больше не видит: холодный контур и редкая штриховка.

void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.0);
	float hatch = smoothstep(0.55, 0.9, sin((FRAGCOORD.x + FRAGCOORD.y) * 0.9));
	ALBEDO = mix(vec3(0.30, 0.36, 0.42), vec3(0.78, 0.88, 0.95), clamp(edge + hatch * 0.35, 0.0, 1.0));
	ALPHA = 0.16 + edge * 0.5 + hatch * 0.12;
}
