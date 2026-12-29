shader_type canvas_item;
render_mode unshaded;

// Расстояние в метрах до отрезка между бойцами. У обоих одинаковый запас
// вокруг оружия, при отдалении камеры он уменьшается вместе с фигурами.
uniform vec2 first;
uniform vec2 second;
uniform float span = 7.0;
uniform float weight = 0.0;
uniform float memory = 0.0;
uniform float shock = 0.0;

void fragment() {
	vec2 k = span * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 p = (SCREEN_UV-first)*k;
	vec2 axis = (second-first)*k;
	float t = clamp(dot(p,axis)/max(dot(axis,axis),0.00001),0.,1.);
	vec2 q = p - axis*t;
	float d = length(q*vec2(1.0,0.94));
	float border = .072*sin(p.x*6.1+p.y*4.0)*sin(p.y*9.3-p.x*2.0);
	float vignette = smoothstep(.77, 3.6 - shock*.78, d+border);
	vec3 ink = mix(vec3(.031,.018,.023),vec3(.012,.046,.053),memory);
	COLOR = vec4(ink, weight*vignette);
}
