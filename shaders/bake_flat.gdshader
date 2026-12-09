// Серые кадры для перерисовки: плоский цвет с мягкой светотенью без теней от предметов.
// id_mode — карта «какая часть видна в этой точке кадра» (номер части в красном канале).
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 color : source_color = vec3(0.5);
uniform bool id_mode = false;
uniform float part_id = 0.0;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	if (id_mode) {
		ALBEDO = srgb_to_linear(vec3(part_id / 255.0, 0.0, 0.0));
	} else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 l = normalize(vec3(0.45, 0.8, 0.35));
		ALBEDO = color * (0.62 + 0.38 * max(dot(n, l), 0.0));
	}
}
