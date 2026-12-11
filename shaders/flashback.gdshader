shader_type canvas_item;
// Флешбек при возврате (DeathShow): стоп-кадр глазами Ноя через чернила — сильнее игрового
// paper_post. 2–3 тона с размытыми гранями, тёмное сливается в силуэты, чернила растекаются
// по краям (bleed растёт со стадией стресса). Только интерфейс.

uniform float tones : hint_range(2.0, 3.0) = 3.0;
uniform float softness : hint_range(0.0, 0.3) = 0.08;
uniform float blur_px : hint_range(0.0, 6.0) = 2.0;
uniform float bleed : hint_range(0.0, 1.0) = 0.35;
uniform float seed = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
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

float lum(sampler2D tex, vec2 uv, vec2 px) {
	// Размытие 3×3 — грани мягкие, мелочь пропадает.
	float s = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			s += dot(texture(tex, uv + vec2(float(x), float(y)) * px).rgb, vec3(0.299, 0.587, 0.114));
		}
	}
	return s / 9.0;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * blur_px;
	// Чернила дрожат по краю: координаты чуть ведёт шумом.
	vec2 wob = (vec2(noise(UV * 9.0), noise(UV * 9.0 + 4.7)) - 0.5) * 0.006 * (1.0 + bleed * 2.0);
	float l = lum(TEXTURE, UV + wob, px);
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
	COLOR = vec4(col, fade);
}
