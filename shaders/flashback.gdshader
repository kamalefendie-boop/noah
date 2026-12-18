shader_type canvas_item;
// Флешбек при возврате (DeathShow): вид глазами Ноя через чернила — сильнее игрового
// paper_post. 2–3 тона с размытыми гранями, тёмное сливается в силуэты, чернила растекаются
// по краям (bleed растёт со стадией стресса). Только интерфейс.

uniform float tones : hint_range(2.0, 3.0) = 3.0;
uniform float softness : hint_range(0.0, 0.3) = 0.08;
uniform float blur_px : hint_range(0.0, 6.0) = 2.0;
uniform float bleed : hint_range(0.0, 1.0) = 0.35;
uniform sampler2D next_frame : source_color, filter_linear, repeat_disable;
uniform float frame_mix = 0.0;
uniform bool cinema = false;
uniform float shock = 0.0;
uniform float blink = 0.0;
uniform float vignette = 0.0;
uniform sampler2D echo_frame : source_color, filter_linear, repeat_disable;
uniform float echo_mix = 0.0;
uniform float seed = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float ink_strength : hint_range(0.0, 1.0) = 1.0;
uniform float shadow_lift : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ink : source_color = vec3(0.05, 0.04, 0.035);
uniform vec3 mid : source_color = vec3(0.32, 0.27, 0.22);
uniform vec3 paper : source_color = vec3(0.78, 0.71, 0.58);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 sample_frame(vec3 base, vec2 uv) {
	if (frame_mix > 0.0) {
		base = mix(base, texture(next_frame, uv).rgb, frame_mix);
	}
	return base;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * blur_px;
	if (cinema) {
		px *= 1.0 + 3.2 * shock;
	}
	// Чернила дрожат по краю: координаты чуть ведёт шумом.
	vec2 wob = (vec2(noise(UV * 9.0), noise(UV * 9.0 + 4.7)) - 0.5) * 0.006 * (1.0 + bleed * 2.0);
	// Размытие 3×3 — грани мягкие, мелочь пропадает.
	float l = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 uv = UV + wob + vec2(float(x), float(y)) * px;
			l += dot(sample_frame(texture(TEXTURE, uv).rgb, uv), vec3(0.299, 0.587, 0.114));
		}
	}
	l /= 9.0;
	// Тёмное сливается: поднимаем порог тьмы.
	float t1 = 0.30 + 0.08 * bleed;
	float t2 = 0.62;
	float a = smoothstep(t1 - softness, t1 + softness, l);
	float b = smoothstep(t2 - softness, t2 + softness, l);
	vec3 col = tones < 2.5 ? mix(ink, paper, a) : mix(mix(ink, mid, a), paper, b);
	// Края растекаются: рваная виньетка из шума.
	float r = length((UV - 0.5) * vec2(1.0, 0.85));
	float n = noise(UV * 6.0) * 0.5 + noise(UV * 17.0) * 0.25;
	float edge = smoothstep(0.42 - 0.18 * bleed, 0.62 - 0.12 * bleed, r + (n - 0.35) * (0.25 + 0.35 * bleed));
	col = mix(col, ink, edge);
	// Доля чернил регулируется отдельно от затухания, чтобы были видны пальцы даже в тени.
	vec3 source = sample_frame(texture(TEXTURE, UV).rgb, UV);
	float detail = dot(source, vec3(0.299, 0.587, 0.114)) - l;
	source += shadow_lift * source * (1.0 - source);
	vec3 painted = mix(source, col, ink_strength);
	if (cinema) {
		// В тенях оставляем холодный цвет, на коже и на свету — тёплый.
		// Локальный контраст возвращает детали пальцев без ореола на силуэте.
		float light = smoothstep(0.08, 0.54, l);
		vec3 tint = mix(vec3(0.76, 1.03, 1.18), vec3(1.13, 1.01, 0.85), light);
		vec3 clean = mix(source, painted, 0.55);
		clean += clamp(detail, -0.07, 0.07) * 0.48 * (1.0 - shock);
		painted = max(clean, vec3(0.0)) * tint + vec3(0.012, 0.022, 0.032) * (1.0 - light);
		painted += vec3(0.14, 0.026, 0.012) * shock * (0.32 + r);
		painted /= 1.0 + max(painted - 0.78, vec3(0.0)) * 0.65;
		vec2 drag = vec2(0.021, -0.009) * shock;
		vec3 ghost = sample_frame(texture(TEXTURE, UV + drag).rgb, UV + drag);
		painted = mix(painted, ghost * 0.65 + vec3(l) * 0.35, shock * 0.46);
		// Воспоминание проступает сквозь волокна бумаги, без белой вспышки.
		float tooth = hash(floor(UV * vec2(680.0, 760.0)));
		float lines = smoothstep(0.4, 0.68, sin((UV.x + UV.y * 1.5) * 950.0 + n * 9.0));
		painted *= 1.0 - lines * shock * (1.0 - l) * 0.27;
		if (echo_mix > 0.0) {
			vec3 memory = texture(echo_frame, UV + wob * 1.8).rgb;
			painted = mix(painted, memory * vec3(1.13, 0.95, 0.79), echo_mix * (0.65 + n * 0.55));
		}
		painted += (tooth - 0.5) * 0.021;
		float stain = smoothstep(0.48 - vignette * 0.22, 0.72 - vignette * 0.15, r + (n - 0.39) * 0.22);
		float lids = smoothstep(0.0, 0.065, abs(UV.y - 0.5) + 0.13 * pow(abs(UV.x - 0.5), 2.0) + blink * 0.65 - 0.58);
		painted = mix(painted, ink * 0.32, max(lids, stain * 0.92));
	}
	COLOR = vec4(painted, fade * COLOR.a);
}
