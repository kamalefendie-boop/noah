shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Туман памяти (LastSight, #598): плоскость на весь кадр камеры глаз. Всё дальше убийцы тонет в бледной
// мгле, ближнее гаснет: простые предметы и земля не видны, а люди рисуются поверх силуэтами
// (last_sight_shade, очередь позже). dust — пыль от падения тела у земли. Главная камера слой не видит.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 mist : source_color = vec3(0.47, 0.50, 0.53);
// Куда смотреть просвету: направление на убийцу от глаз; длина 0 — просвета нет, только мгла.
uniform vec3 behind = vec3(0.0);
uniform vec3 gloom : source_color = vec3(0.045, 0.042, 0.045);
uniform float near = 2.0;
uniform float deep = 3.5;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float dust : hint_range(0.0, 1.0) = 0.0;
uniform float dim : hint_range(0.0, 1.0) = 0.30;
uniform float clock = 0.0;
uniform float ground = 0.0;

// Хеш целочисленный: fract(sin(…)) у соседних клеток шума на видеокарте расходится, и по их границам видны квадраты (#621).
float hash(vec3 p) {
	uvec3 q = uvec3(ivec3(floor(p + 0.5))) * uvec3(1597334677u, 3812015801u, 2798796415u);
	uint n = (q.x ^ q.y ^ q.z) * 1597334677u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) >> 8u) / 16777216.0;
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	vec4 low = vec4(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)));
	i.z += 1.0;
	vec4 high = vec4(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)));
	vec4 mid = mix(low, high, f.z);
	return mix(mix(mid.x, mid.y, f.x), mix(mid.z, mid.w, f.x), f.y);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = textureLod(depth_map, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
#else
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	vec3 point = seen.xyz / seen.w;
	float away = min(length(point), 40.0);
	vec3 way = normalize((INV_VIEW_MATRIX * vec4(normalize(point), 0.0)).xyz);
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 at = eye + way * min(away, near + deep);
	float puff = noise(at * 1.3 + vec3(clock * 0.22, -clock * 0.1, 0.0)) * 0.6 + noise(at * 3.4 - vec3(0.0, clock * 0.3, clock * 0.2)) * 0.4;

	vec3 col = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float thick = smoothstep(near, near + deep, away + (puff - 0.5) * 1.6);
	// Просвет за спиной убийцы и темнота по верху и у земли.
	float glow = 0.30 * smoothstep(-0.30, 0.15, way.y) * (1.0 - 0.6 * smoothstep(0.3, 0.95, way.y));
	float lit = length(behind);
	if (lit > 0.01) {
		glow += 0.75 * lit * exp(-pow(acos(clamp(dot(way, behind / lit), -1.0, 1.0)) / 0.42, 2.0));
	}
	vec3 fog = mix(gloom, mist, clamp((0.10 + 0.90 * glow) * (0.45 + 0.85 * puff), 0.0, 1.0));
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 out_col = mix(mix(vec3(min(grey, 0.5)), min(col, vec3(0.5)), 0.35) * dim, fog, thick);
	// Пыль стелется по земле и сразу редеет.
	float low = 1.0 - smoothstep(0.0, 0.7, at.y - ground);
	float cloud = dust * smoothstep(0.25, 0.75, puff) * smoothstep(0.25, 1.2, away) * (0.45 + 0.55 * low);
	out_col = mix(out_col, mist * 0.62, cloud);
	ALBEDO = mix(col, out_col, amount);
}
