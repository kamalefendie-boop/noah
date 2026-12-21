shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

// Видимая сталь закрывает часть руки или ноги Ноя. Отмечаем её тем же
// трафаретом, что и модель, до прохода штриховки noah_xray.gdshader.
stencil_mode write, compare_always, 9;

uniform bool airborne = false;
uniform float strike = 0.0;
varying float metal;

void vertex() {
	// Координата вдоль ножа в исходной модели. Рукоять остаётся матовой.
	metal = smoothstep(0.052, 0.089, VERTEX.y);
}

void fragment() {
	float shine = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	// Узкий отблеск при развороте грани к свету. Тусклая фаза сохраняет силуэт.
	vec3 sun = normalize(mat3(VIEW_MATRIX) * vec3(-0.4, 0.85, 0.34));
	float glint = pow(abs(dot(normalize(NORMAL), normalize(VIEW + sun))), 12.0);
	ALBEDO = vec3(1.0, 0.92, 0.76);
	ALPHA = metal * (airborne ? 0.50 + 0.32 * shine + 0.52 * glint : 0.10 + 0.17 * shine + 0.33 * strike);
}
