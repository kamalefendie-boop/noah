shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Лёгкая заливка поверх фигуры, дышит вместе с обводкой (#569).
uniform vec3 tint : source_color = vec3(0.62, 0.90, 0.85);

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 1.6);
	ALBEDO = tint;
	ALPHA = 0.12 + 0.42 * rim + 0.07 * sin(TIME * 5.0);
}
