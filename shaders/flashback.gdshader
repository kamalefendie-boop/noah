shader_type canvas_item;
#include "res://shaders/ink_edge.gdshaderinc"
uniform bool passage = false;
// Флешбек при возврате (DeathShow): вид глазами Ноя через чернила — сильнее игрового
// paper_post. 2–3 тона с размытыми гранями, тёмное сливается в силуэты, чернила растекаются
// по краям (bleed растёт со стадией стресса). Только интерфейс.
// Память держит только середину взгляда: лицо мягкое, всё вокруг плывёт, двоится и тонет в дымке;
// к концу (vignette) мягко всё, но своё тело ещё узнаётся. Заодно прячет грубые модели и крупные точки кадра.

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
const float BASE = 448.0;
// Размытие в точках кадра: в середине взгляда, по краям и прибавка к концу.
uniform float haze_near : hint_range(0.0, 6.0) = 0.15;
uniform float haze_far : hint_range(0.0, 24.0) = 4.2;
uniform float haze_end : hint_range(0.0, 12.0) = 1.0;
uniform float smoke : hint_range(0.0, 1.0) = 0.7;
uniform vec3 ink : source_color = vec3(0.05, 0.04, 0.035);
uniform vec3 mid : source_color = vec3(0.32, 0.27, 0.22);
uniform vec3 paper : source_color = vec3(0.78, 0.71, 0.58);

// Хеш целочисленный: fract(sin(…)) у соседних клеток шума на видеокарте расходится, и по их границам видны квадраты (#621).
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5))) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y ^ (uint(int(seed * 1000.0)) * 2654435769u)) * 1597334677u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) >> 8u) / 16777216.0;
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
	// Чернила дрожат по краю: координаты чуть ведёт шумом.
	vec2 wob = (vec2(noise(UV * 9.0), noise(UV * 9.0 + 4.7)) - 0.5) * 0.006 * (1.0 + bleed * 2.0);
	vec2 from_face = (UV - vec2(0.5, 0.45)) * vec2(1.0, 1.25);
	float out_of_focus = smoothstep(0.04, 0.42, length(from_face));
	// Середина чёткая настолько, насколько подробен кадр; туман по краям на экране одинаков при любом
	// размере кадра (числа подобраны при BASE точках).
	float fine = 1.0 / (TEXTURE_PIXEL_SIZE.x * BASE);
	float radius = blur_px + mix(haze_near, haze_far * (1.0 - 0.5 * vignette) * fine, out_of_focus) + haze_end * vignette * vignette;
	radius += 1.2 * shock * shock * fine;
	vec2 away = from_face / max(length(from_face), 0.001) * out_of_focus;
	vec2 twin = cinema ? vec2(0.016, -0.005) * (vignette * 0.3 + out_of_focus * 0.35) : vec2(0.0);
	// Мягкий кадр: 32 пробы по спирали, вытянутых от середины. Дальние от середины пробы краснее,
	// ближние синее — цветная кайма даром; каждая третья сдвинута на twin — двоение.
	// Цикл здесь, а не в функции: TEXTURE в свою функцию передавать нельзя на всех видеодрайверах.
	vec3 sum = vec3(0.0);
	vec3 weights = vec3(0.0);
	float turn = hash(floor(UV * 1100.0)) * 6.2831;
	for (int i = 0; i < 32; i++) {
		float angle = float(i) * 2.399963 + turn;
		vec2 probe = vec2(cos(angle), sin(angle)) * sqrt((float(i) + 0.5) / 32.0);
		float along = dot(probe, away);
		probe += away * along * 0.9;
		vec3 w = vec3(1.0 + 0.55 * along, 1.0, 1.0 - 0.55 * along);
		vec2 at = UV + wob * 0.6 + probe * radius * TEXTURE_PIXEL_SIZE + (i % 3 == 0 ? twin : vec2(0.0));
		vec3 c = sample_frame(texture(TEXTURE, at).rgb, at);
		// Светлое расплывается сильнее тёмного, как засвет на плёнке.
		w *= 0.6 + 1.1 * dot(c, vec3(0.299, 0.587, 0.114));
		sum += c * w;
		weights += w;
	}
	vec3 source = sum / weights;
	float l = dot(source, vec3(0.299, 0.587, 0.114));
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
	source += shadow_lift * source * (1.0 - source);
	vec3 painted = mix(source, col, ink_strength);
	if (cinema) {
		// В тенях оставляем холодный цвет, на коже и на свету — тёплый.
		float light = smoothstep(0.08, 0.54, l);
		vec3 tint = mix(vec3(0.76, 1.03, 1.18), vec3(1.13, 1.01, 0.85), light);
		vec3 clean = mix(source, painted, 0.55);
		painted = max(clean, vec3(0.0)) * tint + vec3(0.012, 0.022, 0.032) * (1.0 - light);
		painted += vec3(0.05, 0.05, 0.052) * shock * (0.32 + r);
		painted /= 1.0 + max(painted - 0.78, vec3(0.0)) * 0.65;
		vec2 drag = vec2(0.021, -0.009) * shock;
		vec3 ghost = sample_frame(texture(TEXTURE, UV + drag).rgb, UV + drag);
		painted = mix(painted, ghost * 0.65 + vec3(l) * 0.35, shock * 0.26);
		// Воспоминание проступает сквозь волокна бумаги, без белой вспышки.
		float tooth = hash(floor(UV * vec2(680.0, 760.0)));
		float lines = smoothstep(0.4, 0.68, sin((UV.x + UV.y * 1.5) * 950.0 + n * 9.0));
		painted *= 1.0 - lines * shock * (1.0 - l) * 0.27;
		if (echo_mix > 0.0) {
			// Прошлая смерть проступает таким же мягким пятном, не резким кадром.
			vec3 memory = vec3(0.0);
			for (int i = 0; i < 12; i++) {
				float angle = float(i) * 2.399963;
				vec2 spot = vec2(cos(angle), sin(angle)) * sqrt((float(i) + 0.5) / 12.0);
				memory += texture(echo_frame, UV + wob * 1.8 + spot * (haze_near + 1.5 + 4.0 * out_of_focus) * fine * TEXTURE_PIXEL_SIZE).rgb;
			}
			memory /= 12.0;
			painted = mix(painted, memory * vec3(1.13, 0.95, 0.79), echo_mix * (0.65 + n * 0.55));
		}
		// Память выцвела: светлое приглушено, цвет уходит к концу — убийца темнее, почти тень.
		float glow = dot(painted, vec3(0.299, 0.587, 0.114));
		// Кровь цвета не теряет: в выцветшей памяти красным остаётся только она.
		float gore = smoothstep(0.05, 0.16, painted.r - 1.25 * max(painted.g, painted.b));
		painted = mix(vec3(glow), painted, mix(0.80 - 0.32 * vignette, 1.25, gore));
		painted *= mix(0.74, 1.04, smoothstep(0.02, 0.2, glow)) - 0.27 * smoothstep(0.3, 0.8, glow);
		// Дымка: три слоя плывут навстречу, гуще вдали от лица и к концу; за головой — бледный просвет.
		vec2 drift = vec2(TIME * 0.05, -TIME * 0.022);
		float cloud = noise(UV * vec2(2.6, 4.4) + drift) * 0.5 + noise(UV * vec2(6.5, 10.0) - drift * 1.7) * 0.32
				+ noise(UV * vec2(15.0, 22.0) + drift * 2.6) * 0.18;
		cloud = smoothstep(0.28, 0.72, cloud);
		float behind = exp(-dot(from_face, from_face) * 14.0) * (1.0 - 0.5 * vignette);
		float veil = smoke * (cloud * (0.25 + 0.5 * out_of_focus) * (0.7 + 0.3 * vignette) + behind * (0.12 + 0.28 * cloud));
		painted = mix(painted, vec3(0.46, 0.44, 0.40), veil * (1.0 - 0.6 * smoothstep(0.1, 0.4, glow)));
		// Пепел: редкие мягкие хлопья медленно всплывают.
		vec2 field = UV * vec2(15.0, 11.0) + vec2(sin(TIME * 0.6 + UV.y * 9.0) * 0.25, TIME * 0.55);
		vec2 cell = floor(field);
		float who = hash(cell);
		vec2 spot = vec2(0.25) + 0.5 * vec2(hash(cell + 3.1), hash(cell + 8.7));
		float size = 0.05 + 0.17 * hash(cell + 5.3) * hash(cell + 5.3);
		float flake = step(0.80, who) * (1.0 - smoothstep(0.0, size, length(fract(field) - spot)));
		painted += vec3(0.19, 0.16, 0.12) * flake * (0.4 + 0.6 * out_of_focus);
		painted += (tooth - 0.5) * 0.045;
		float stain = smoothstep(0.48 - vignette * 0.22, 0.72 - vignette * 0.15, r + (n - 0.39) * 0.22);
		float lids = smoothstep(0.0, 0.065, abs(UV.y - 0.5) + 0.13 * pow(abs(UV.x - 0.5), 2.0) + blink * 0.65 - 0.58);
		painted = mix(painted, ink * 0.32, max(lids, stain * 0.92));
	}
	float reveal = passage ? 1.-ink_edge(UV,1.-fade) : fade;
	COLOR = vec4(painted, reveal * COLOR.a);
}
