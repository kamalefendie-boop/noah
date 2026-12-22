shader_type spatial;
// Предметы лагеря принимают свет так же, как роспись (plaza.gdshader): днём и ночью тон общий.
render_mode ambient_light_disabled, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float glow = 1.;

void fragment() {
	vec3 pigment = texture(paint, UV).rgb;
	// Форма уходит в тушь у краёв силуэта, верх чуть светлее.
	float facing = abs(dot(NORMAL, VIEW));
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.)).xyz;
	pigment *= mix(.52, 1., smoothstep(.04, .52, facing)) * mix(.86, 1.08, smoothstep(-.2, .9, up.y));
	ALBEDO = .43 * pigment;
	EMISSION = pigment * glow;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float wrap = .16 + .84 * max(dot(NORMAL, LIGHT), 0.);
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 1.65 * wrap / PI;
	}
}
