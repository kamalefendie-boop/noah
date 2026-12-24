shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Веки и кровь в глазах (LastSight, #598): поверх всего кадра камеры глаз. shut — глаза закрыты от удара
// о землю; blood — брызги от удара (0..1), since — секунды с удара: капли разлетаются и медленно стекают.

uniform float shut : hint_range(0.0, 1.0) = 0.0;
uniform float blood : hint_range(0.0, 1.0) = 0.0;
uniform float since = 0.0;

// Хеш целочисленный: fract(sin(…)) у соседних клеток шума на видеокарте расходится, и по их границам видны квадраты (#621).
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p * 10.0 + 0.5))) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) >> 8u) / 16777216.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	// Мелкие брызги снизу, оттуда, куда вошёл удар.
	float cover = 0.0;
	float lit = 0.0;
	float open = smoothstep(0.0, 0.05, since);
	for (int i = 0; i < 64; i++) {
		float n = float(i);
		vec2 way = vec2(hash(vec2(n, 1.7)) * 2.0 - 1.0, hash(vec2(n, 5.3)));
		// Середину кадра обходят: там лицо убийцы.
		float side = sign(way.x) * (0.11 + 0.39 * abs(way.x));
		vec2 at = vec2(0.5 + side, 0.84 - way.y * 0.62);
		at = mix(vec2(0.5, 0.92), at, open);
		float big = pow(hash(vec2(n, 9.1)), 4.0);
		float size = 0.0034 + 0.0200 * big;
		float ragged = 1.0 + (noise(SCREEN_UV * 90.0 + n) - 0.5) * 0.8;
		vec2 d = SCREEN_UV - at;
		// Крупные капли тяжелеют и ползут вниз, оставляя тонкий след.
		float run = big > 0.12 ? min(since * 0.07 * big, 0.10) : 0.0;
		vec2 low = d - vec2(0.0, run);
		float grown = clamp(run / 0.05, 0.0, 1.0);
		float r = length(d) / (size * ragged * (1.0 - 0.45 * grown));
		r = min(r, length(low) / (size * 0.8));
		float trail = abs(d.x + (noise(vec2(SCREEN_UV.y * 40.0, n)) - 0.5) * size * 0.5) / (size * mix(0.42, 0.20, clamp(d.y / max(run, 0.001), 0.0, 1.0)));
		r = d.y > 0.0 && d.y < run ? min(r, trail) : r;
		float drop = (1.0 - smoothstep(0.70, 1.1, r)) * step(n / 64.0, blood);
		cover = max(cover, drop);
		lit = max(lit, drop * (1.0 - smoothstep(0.0, 0.4, length(low / size + vec2(0.3, 0.35)))));
	}
	// Первая волна: мелкая взвесь летит из раны и сразу гаснет.
	float burst = exp(-since * 7.0) * step(0.001, blood);
	vec2 from = (SCREEN_UV - vec2(0.5, 0.95)) * vec2(1.2, 1.0);
	float angle = atan(from.x, -from.y);
	float ray = noise(vec2(angle * 9.0, 3.0)) * noise(vec2(angle * 31.0, length(from) * 9.0 - since * 26.0));
	float spray = smoothstep(0.30, 0.55, ray) * (1.0 - smoothstep(0.25 + since * 3.0, 0.45 + since * 3.0, length(from)));
	cover = max(cover, spray * burst * blood);
	vec3 red = mix(vec3(0.20, 0.004, 0.008), vec3(0.62, 0.16, 0.15), lit * 0.6);
	float middle = abs(SCREEN_UV.y - 0.5) * 2.0;
	float lids = clamp(smoothstep(1.0 - shut * 1.25, 1.35 - shut * 1.25, middle) + shut * shut, 0.0, 1.0) * step(0.001, shut);
	float drops = cover * 0.90 * step(0.001, blood) * (1.0 - lids);
	ALPHA = drops + lids;
	// Красят кадр только сами капли: полуоткрытые веки просто тёмные.
	ALBEDO = mix(vec3(0.006, 0.005, 0.005), red, drops / max(ALPHA, 0.001));
}
