shader_type spatial;
// Силуэт за преградой (#350), проход 2. Трафарет защищает видимую часть Ноя.
render_mode unshaded, depth_draw_never, depth_test_inverted, cull_back, shadows_disabled;
stencil_mode read, compare_not_equal, 9;

uniform vec4 ink : source_color = vec4(0.129, 0.106, 0.098, 1.0);
uniform vec4 rim : source_color = vec4(0.61, 0.43, 0.245, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// Насколько ближе к камере сдвинуть силуэт (м): Ной не просвечивает сквозь землю под ногами.
uniform float bias = 0.34;

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_pos.z += bias;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	// Тон следует форме тела. Узкая кромка охры остаётся различимой на тёмном фоне.
	float edge = 1.0 - smoothstep(0.06, 0.45, abs(dot(NORMAL, VIEW)));
	ALBEDO = mix(ink.rgb, rim.rgb, edge);
	ALPHA = strength * mix(0.54, 0.72, edge);
}
