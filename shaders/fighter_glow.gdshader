shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;
// Обводка бойца, на чей портрет навели (#569): тело чуть шире себя, видна только кромка.
uniform vec3 tint : source_color = vec3(0.62, 0.90, 0.85);
uniform float width = 2.6;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 side = (MODELVIEW_NORMAL_MATRIX * NORMAL).xy;
	// Толщина — в пикселях экрана: у моделей разный внутренний масштаб.
	clip.xy += normalize(side + vec2(0.00001)) * 2.0 * width / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = tint;
}
