shader_type canvas_item;
// Живой кадр лагеря (#347): снимок настоящей игры, а движутся огонь, искры, дым и камера.
// Время своё, с нуля при каждом открытии меню: один и тот же миг начинается одинаково.
uniform sampler2D paint : filter_linear_mipmap, repeat_disable;
uniform vec2 view_size = vec2(1152.0, 648.0);
uniform float art_ratio = 1.7778;
uniform float t = 0.0;
uniform vec2 drift = vec2(0.0);
uniform float shown = 0.93;
uniform vec2 focus = vec2(0.56, 0.5);
// xy — место на кадре, z — докуда светит (доля высоты кадра), w — сила.
uniform vec4 fire_a = vec4(0.658, 0.51, 0.34, 1.0);
uniform vec4 fire_b = vec4(0.948, 0.337, 0.2, 0.7);
uniform float glow = 1.0;
uniform float veil = 0.88;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float flicker(float seed) {
	return 0.55 * noise(vec2(t * 5.0, seed)) + 0.45 * noise(vec2(t * 11.0, seed + 7.0)) - 0.5;
}

vec2 way(vec2 uv, vec4 fire) {
	return (uv - fire.xy) * vec2(art_ratio, 1.0);
}

vec3 warm(vec3 col, vec2 uv, vec4 fire, float seed) {
	float d = length(way(uv, fire)) / fire.z;
	float fall = exp(-d * d * 2.4) * fire.w * glow;
	return col * (1.0 + vec3(1.0, 0.66, 0.38) * fall * (0.16 + 0.55 * flicker(seed)));
}

float shimmer(vec2 uv, vec4 fire) {
	vec2 p = way(uv, fire) / (fire.z * 0.16);
	return exp(-dot(p, p) * 1.3) * sin(uv.y * 210.0 + t * 13.0 + 3.0 * noise(vec2(t * 4.0, uv.y * 40.0)));
}

float sparks(vec2 uv, vec4 fire) {
	vec2 p = way(uv, fire);
	float sum = 0.0;
	for (int i = 0; i < 16; i++) {
		float s = float(i) + fire.x * 31.0;
		float turn = t / mix(2.2, 4.6, hash(s)) + hash(s + 3.0);
		float a = fract(turn);
		float side = hash(s + floor(turn) * 5.0) - 0.5;
		vec2 at = vec2(side * fire.z * (0.22 + 0.5 * a) + sin(a * 9.0 + s) * 0.006,
				-a * fire.z * mix(0.6, 1.25, hash(s + 9.0)));
		float r = mix(0.0016, 0.0007, a);
		sum += smoothstep(r * 2.2, r * 0.4, length(p - at)) * (1.0 - a) * smoothstep(0.0, 0.08, a);
	}
	return sum * fire.w;
}

float smoke(vec2 uv, vec4 fire) {
	vec2 p = way(uv, fire) / fire.z;
	float up = -p.y;
	float width = 0.10 + 0.34 * max(up, 0.0);
	float lean = 0.20 * up * up + 0.07 * sin(up * 5.0 - t * 0.7) * up;
	float side = (p.x - lean) / width;
	float body = exp(-side * side) * smoothstep(0.08, 0.5, up) * smoothstep(2.1, 0.7, up);
	float puff = noise(vec2(p.x * 5.0 - lean * 3.0, up * 3.4 - t * 0.55)) * 0.65
			+ noise(vec2(p.x * 11.0, up * 8.0 - t * 0.9)) * 0.35;
	return body * smoothstep(0.38, 0.95, puff) * fire.w;
}

void fragment() {
	float view_ratio = view_size.x / max(view_size.y, 1.0);
	vec2 part = view_ratio > art_ratio ? vec2(1.0, art_ratio / view_ratio) : vec2(view_ratio / art_ratio, 1.0);
	part *= shown;
	vec2 center = clamp(focus, part * 0.5, 1.0 - part * 0.5);
	vec2 room = min(center - part * 0.5, 1.0 - center - part * 0.5);
	vec2 uv = center + (UV - 0.5) * part + drift * room;
	vec2 seen = uv + vec2((shimmer(uv, fire_a) + shimmer(uv, fire_b)) * 0.0011, 0.0);
	vec3 col = texture(paint, seen).rgb;
	col = warm(col, uv, fire_a, 1.0);
	col = warm(col, uv, fire_b, 5.0);
	float haze = (smoke(uv, fire_a) + smoke(uv, fire_b)) * 0.20;
	col = mix(col, vec3(0.36, 0.30, 0.27) * mix(1.5, 0.75, glow), haze);
	col += vec3(1.0, 0.62, 0.25) * (sparks(uv, fire_a) + sparks(uv, fire_b)) * mix(0.5, 1.0, glow);
	// Под столбцом кнопок темнее: надписи читаются при любом свете.
	col *= mix(1.0, smoothstep(-0.12, 0.62, UV.x), veil);
	col *= mix(1.0, 0.55, smoothstep(0.42, 0.85, length((UV - vec2(0.56, 0.5)) * vec2(1.0, 0.9))));
	COLOR = vec4(col, 1.0);
}
