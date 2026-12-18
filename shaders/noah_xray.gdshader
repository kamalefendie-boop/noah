shader_type spatial;
// Силуэт Ноя сквозь преграду (#350), проход 2 из 2: части Ноя за чужой преградой — штриховкой
// в два тона, тушь и бумага (читается и на светлой, и на тёмной преграде). Обратная проверка
// глубины — только закрытое; трафарет — не там, где Ной виден сам (своя рука не просвечивает туловище).
render_mode unshaded, depth_draw_never, depth_test_inverted, cull_back, shadows_disabled;
stencil_mode read, compare_not_equal, 9;

uniform vec4 ink : source_color = vec4(0.129, 0.106, 0.098, 1.0);
uniform vec4 paper : source_color = vec4(1.0, 0.941, 0.749, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// Насколько ближе к камере сдвинуть силуэт (м): Ной не просвечивает сквозь землю под ногами.
uniform float bias = 0.12;
// Шаг штриха «/» в пикселях экрана и доля туши в нём.
uniform float step_px = 5.0;
uniform float ink_share : hint_range(0.0, 1.0) = 0.6;

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_pos.z += bias;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	float on_ink = step(fract((FRAGCOORD.x + FRAGCOORD.y) / step_px), ink_share);
	ALBEDO = mix(paper.rgb, ink.rgb, on_ink);
	ALPHA = strength * mix(0.8, 0.9, on_ink);
}
