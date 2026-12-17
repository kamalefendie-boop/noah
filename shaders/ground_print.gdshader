shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform float ink : hint_range(0.,1.) = .66;
uniform float grain : hint_range(0.,.1) = .037;

float fibre(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031,.1030,.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x+h.y)*h.z);
}

float paper(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(fibre(cell), fibre(cell+vec2(1,0)), f.x),
		mix(fibre(cell+vec2(0,1)), fibre(cell+1.), f.x), f.y);
}

float value(vec3 c) {
	return dot(c,vec3(.26,.64,.10));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dx = vec2(SCREEN_PIXEL_SIZE.x,0.);
	vec2 dy = vec2(0.,SCREEN_PIXEL_SIZE.y);
	vec3 rgb = texture(scene,uv).rgb;
	float l = value(rgb);
	float a = value(texture(scene,uv+dx).rgb);
	float b = value(texture(scene,uv-dx).rgb);
	float c = value(texture(scene,uv+dy).rgb);
	float d = value(texture(scene,uv-dy).rgb);
	// Линия остаётся внутри тёмной стороны границы, без светлого ореола.
	float dark_edge = max(max(a,b),max(c,d))-l;
	float stroke = smoothstep(.035,.17,dark_edge);
	vec3 pigment = mix(rgb, l*vec3(1.22,1.0,.71),.21);
	pigment = (pigment - vec3(.22))*1.26 + vec3(.239,.218,.194);
	vec3 black = vec3(.053,.039,.026);
	pigment = mix(max(black,pigment),black,ink*stroke);
	// Неподвижная бумага. Зерно при движении камеры не обновляется.
	vec2 p = floor(FRAGCOORD.xy);
	float n = fibre(p)-.5 + .59*(paper(p/vec2(5.,1.6))-.5);
	n += .34*(paper(p/22.)-.5) + .24*(paper(p/89.)-.5);
	COLOR = vec4(pigment+grain*n,1.);
}
