shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Веки (LastSight, #598): поверх всего кадра камеры глаз. shut — глаза закрыты от удара о землю.

uniform float shut : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float middle = abs(SCREEN_UV.y - 0.5) * 2.0;
	ALBEDO = vec3(0.006, 0.005, 0.005);
	ALPHA = clamp(smoothstep(1.0 - shut * 1.25, 1.35 - shut * 1.25, middle) + shut * shut, 0.0, 1.0) * step(0.001, shut);
}
