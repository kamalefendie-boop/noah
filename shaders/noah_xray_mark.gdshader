shader_type spatial;
// Силуэт Ноя сквозь преграду (#350), проход 1 из 2: где Ной виден сам, ставим метку трафарета.
// Идёт после всей непрозрачной геометрии (прозрачная очередь), поэтому глубина уже итоговая.
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;
stencil_mode write, compare_always, 9;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
