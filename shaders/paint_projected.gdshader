// Рисунок, натянутый на модели с камеры (камера в игре не вращается, поэтому вид совпадает с картинкой).
// Два рисунка: A — снаружи, B — палатка со снятой крышей и верхом передних стен.
// Карта ids_a говорит, какая часть видна на рисунке A в этой точке: если не эта — берём B.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D paint_a : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D paint_b : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ids_a : filter_nearest, repeat_disable;
uniform mat4 paint_vp;
uniform vec2 paint_px = vec2(1536.0, 1024.0);
uniform float part_id = 0.0;
// 0 — земля и вещи снаружи; 1 — тело палатки (A, по мере стирания — B); 2 — стирается совсем; 3 — вещи внутри.
uniform int group = 0;
uniform float cut = 0.0;
uniform bool painted = true;
uniform vec3 flat_color : source_color = vec3(0.5);
uniform vec3 tint : source_color = vec3(1.0);
uniform bool receive_hatch = false;
// Пол внутри палатки (x0, z0, x1, z1): снаружи его видно только в проём — дальше он как вещи внутри.
uniform vec4 inside_rect = vec4(8.5, 6.5, 14.5, 11.5);

varying vec3 wpos;
varying vec3 wnormal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 paper_coord(vec3 p) {
	vec4 c = paint_vp * vec4(p, 1.0);
	vec2 uv = c.xy / c.w * 0.5 + 0.5;
	uv.y = 1.0 - uv.y;
	return uv;
}

// 1 — стёрто. Диагональные штрихи разной длины, как ластик по гравюре.
float erased(vec2 pc, float amount) {
	float stroke = floor((pc.x - pc.y) / 6.0);
	float along = (pc.x + pc.y) / 700.0;
	float t = hash(vec2(stroke, 3.0)) * 0.5 + fract(along + hash(vec2(stroke, 9.0))) * 0.5;
	return step(t, amount * 1.02);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = paper_coord(wpos);
	float e = erased(uv * paint_px, cut);
	if (group == 2 && e > 0.5) {
		discard;
	}
	vec3 col;
	bool in_frame = all(greaterThan(uv, vec2(0.002))) && all(lessThan(uv, vec2(0.998)));
	if (!painted || !in_frame) {
		col = flat_color * (0.62 + 0.38 * max(dot(wnormal, normalize(vec3(0.45, 0.8, 0.35))), 0.0));
	} else {
		vec3 a = texture(paint_a, uv).rgb;
		vec3 b = texture(paint_b, uv).rgb;
		// Своя часть на рисунке A — только если и соседи на 3 точки вокруг тоже свои:
		// иначе на краю попадётся контур соседней части (крыши), которой в разрезе уже нет.
		vec2 r = 3.0 / paint_px;
		bool mine = abs(texture(ids_a, uv).r * 255.0 - part_id) < 3.5
				&& abs(texture(ids_a, uv + vec2(r.x, 0.0)).r * 255.0 - part_id) < 3.5
				&& abs(texture(ids_a, uv - vec2(r.x, 0.0)).r * 255.0 - part_id) < 3.5
				&& abs(texture(ids_a, uv + vec2(0.0, r.y)).r * 255.0 - part_id) < 3.5
				&& abs(texture(ids_a, uv - vec2(0.0, r.y)).r * 255.0 - part_id) < 3.5;
		float use_b = e;
		bool floor_inside = wpos.x > inside_rect.x && wpos.x < inside_rect.z && wpos.z > inside_rect.y && wpos.z < inside_rect.w;
		if (group == 0 && floor_inside) {
			use_b = mine ? e : 1.0;
		} else if (group == 0) {
			use_b = mine ? 0.0 : 1.0;
		} else if (group == 3) {
			use_b = mine ? e : 1.0;
		}
		col = mix(a, b, use_b);
	}
	ALBEDO = col * tint;
}

// Свет не перекрашивает рисунок: там, где тень, — штриховка поверх, остальное как нарисовано.
void light() {
	float shade = 1.0;
	if (receive_hatch) {
		vec2 pc = paper_coord(wpos) * paint_px;
		float in_shadow = 1.0 - smoothstep(0.35, 0.65, ATTENUATION);
		float line = 1.0 - smoothstep(0.0, 1.2, abs(mod(pc.x + pc.y, 7.0) - 3.5) - 1.6);
		shade = 1.0 - in_shadow * (0.16 + 0.42 * line);
	}
	DIFFUSE_LIGHT += vec3(shade);
}
