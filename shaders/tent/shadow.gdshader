shader_type spatial;
render_mode depth_draw_never, ambient_light_disabled, specular_disabled;
// Земля использует собственную нелитовую отрисовку. Принимаем тень
// направленного света над ней, сохраняя исходные цвета между тенями.
void fragment() {
	ALBEDO = vec3(.0);
	ALPHA = .60;
}
void light() {
	// Точечный свет костров не должен закрашивать область своего действия.
	if (LIGHT_IS_DIRECTIONAL) {
		ALPHA = .60 * (1. - ATTENUATION);
	}
}
