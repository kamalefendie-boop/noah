shader_type spatial;
// Силуэт Ноя сквозь преграду (#350), проход 1 из 2: где Ной виден сам, ставим метку трафарета.
// Идёт после всей непрозрачной геометрии (прозрачная очередь), поэтому глубина уже итоговая.
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;
stencil_mode write, compare_always, 9;

// Запас на глубину собственной одежды, рук и снаряжения в проекции камеры.
// Сдвиг меньше, чем у силуэта. Стена перед героем по-прежнему закрывает метку.
void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_pos.z += 0.30;
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
