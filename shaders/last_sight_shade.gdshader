shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_always;

// Человек в памяти умирающего (LastSight, #598): почти тень с бледным краем от тумана за спиной.
// Грубая лепка и ровный свет игры не видны; лицо и руки едва проступают. Своё тело Ноя — светлее (own).

uniform sampler2D diffuse : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
// Цвет в точках модели, а не в рисунке (ножи и ножны на теле).
uniform bool painted = false;
uniform bool painted_srgb = false;
uniform vec3 mist : source_color = vec3(0.47, 0.50, 0.53);
uniform float show_through : hint_range(0.0, 1.0) = 0.16;
// Свой туман: фигура рисуется после тумана (LastSight) и дальняя тает в нём сама.
uniform float near = 2.0;
uniform float deep = 3.5;
uniform float rim : hint_range(0.0, 1.0) = 0.42;
// Кровь: wound — рана в мире и её размер (своё тело), wet — всё оружие.
uniform vec3 wound = vec3(0.0);
uniform float wound_size = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
varying vec3 up_normal;
varying vec3 place;
varying vec3 spot;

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
	float a = mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y);
	i.z += 1.0;
	float b = mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Узор пятен держится за тело (UV2 — место точки в покое) или за само оружие: от мирового места он бежал бы по движущейся руке.
	spot = wound_size > 0.001 ? vec3(UV2, 0.0) : VERTEX * length(MODEL_MATRIX[0].xyz);
	up_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 base = texture(diffuse, UV) * tint;
	if (painted) {
		base.rgb *= painted_srgb ? pow(COLOR.rgb, vec3(2.2)) : COLOR.rgb;
	}
	if (base.a < 0.35) {
		discard;
	}
	vec3 skin = mix(vec3(dot(base.rgb, vec3(0.299, 0.587, 0.114))), base.rgb, 0.55);
	// Свет только сверху: глазницы, щёки и складки уходят в черноту.
	float top = smoothstep(-0.25, 0.95, up_normal.y);
	vec3 body = skin * show_through * (0.25 + 1.6 * top);
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	body += mist * rim * pow(edge, 3.2) * (0.35 + 0.65 * top);
	float ragged = noise(spot * 26.0) * 0.6 + noise(spot * 61.0) * 0.4;
	float stain = wound_size > 0.001 ? 1.0 - smoothstep(0.55, 1.0, distance(place, wound) / wound_size + (ragged - 0.5) * 0.9) : 0.0;
	// Брызги вокруг раны: на ногах и руках.
	float spots = wound_size > 0.001 ? smoothstep(0.60, 0.66, noise(spot * 19.0) * 0.55 + noise(spot * 47.0) * 0.30 + noise(spot * 103.0) * 0.15) * (1.0 - smoothstep(0.35, 0.95, distance(place, wound))) : 0.0;
	// На кистях (COLOR.r — доля веса предплечья и кисти) только мелкие капли: сплошное пятно у края рукава
	// читается как отрезанная рука.
	if (wound_size > 0.001) {
		float arm = smoothstep(0.30, 0.70, COLOR.r);
		stain *= 1.0 - arm;
		spots = mix(spots, smoothstep(0.84, 0.87, noise(spot * 110.0)) * (1.0 - smoothstep(0.35, 0.95, distance(place, wound))), arm);
	}
	stain = max(max(stain, spots), wet * smoothstep(0.30, 0.62, ragged));
	float shine = pow(clamp(1.0 - abs(edge - 0.45) * 2.2, 0.0, 1.0), 6.0) * 0.35;
	body = mix(body, vec3(0.13, 0.004, 0.007) * (0.45 + 1.1 * top) + vec3(0.5, 0.28, 0.27) * shine, stain * 0.92);
	float thick = 0.85 * smoothstep(near + 0.4, near + deep + 0.4, length(VERTEX));
	ALBEDO = body;
	ALPHA = 1.0 - thick;
}
