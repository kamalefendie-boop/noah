shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

// Один отсчёт на клетку. Ноль — не видно, половина — краем глаза, единица — прямо.
uniform sampler2D sight : filter_nearest, repeat_disable;
uniform sampler2D previous_sight : filter_nearest, repeat_disable;
uniform float reveal = 1.0;
uniform float opacity = 1.0;
uniform vec4 center_tint : source_color = vec4(0.87, 0.37, 0.24, 0.16);
uniform vec4 edge_tint : source_color = vec4(0.96, 0.67, 0.39, 0.10);
uniform vec4 rim : source_color = vec4(1.0, 0.77, 0.63, 0.90);
uniform vec4 ink : source_color = vec4(0.14, 0.08, 0.06, 0.70);

float level_at(ivec2 cell, ivec2 size) {
	if (any(lessThan(cell, ivec2(0))) || any(greaterThanEqual(cell, size))) {
		return 0.0;
	}
	return texelFetch(sight, cell, 0).r;
}

void fragment() {
	ivec2 size = textureSize(sight, 0);
	vec2 pos = UV * vec2(size);
	ivec2 cell = ivec2(floor(pos));
	vec2 local = fract(pos);
	// Ширину контура держим в пикселях, штрихи привязываем к земле.
	vec2 pixel = sqrt(dFdx(pos) * dFdx(pos) + dFdy(pos) * dFdy(pos));
	float phase = dot(pos, vec2(2.5, 0.5));
	float width = fwidth(phase);
	float level = level_at(cell, size);
	if (level < 0.25) {
		discard;
	}
	bool center = level > 0.75;
	vec4 paint = center ? center_tint : edge_tint;
	if (center) {
		float stroke = 1.0 - smoothstep(0.0, width, abs(fract(phase) - 0.5));
		paint = mix(paint, vec4(rim.rgb, 0.22), stroke);
	}

	// Обводим объединение взглядов. На стыке центра и края линия только со стороны центра.
	float distance_px = 1000.0;
	if (level_at(cell + ivec2(-1, 0), size) < level) {
		distance_px = min(distance_px, local.x / pixel.x);
	}
	if (level_at(cell + ivec2(1, 0), size) < level) {
		distance_px = min(distance_px, (1.0 - local.x) / pixel.x);
	}
	if (level_at(cell + ivec2(0, -1), size) < level) {
		distance_px = min(distance_px, local.y / pixel.y);
	}
	if (level_at(cell + ivec2(0, 1), size) < level) {
		distance_px = min(distance_px, (1.0 - local.y) / pixel.y);
	}
	// Пунктир поля отличим от сплошных рамок доступа даже без цвета.
	float gap = abs(fract((pos.x + pos.y) * 3.0) - 0.5);
	float dash = smoothstep(0.08, 0.18, gap);
	paint = mix(ink, paint, smoothstep(2.3, 3.3, distance_px));
	paint = mix(paint, rim, dash * (1.0 - smoothstep(1.2, 2.2, distance_px)));
	ALBEDO = paint.rgb;
	// Подсвечиваем новые клетки плавно, исчезнувшие исключены сразу.
	float old_level = texelFetch(previous_sight, cell, 0).r;
	ALPHA = paint.a * opacity * (level > old_level ? reveal : 1.0);
}
