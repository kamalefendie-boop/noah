shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

// Контактная тень только у самой земли. Лампа и тень от солнца остаются у движка.
uniform vec3 start;
uniform vec3 finish;
uniform float width;
uniform float opacity;
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}
void fragment() {
	vec2 span = finish.xz - start.xz;
	float u = clamp(dot(point-start.xz,span)/max(.0001,dot(span,span)),0.,1.);
	float height = max(.0,mix(start.y,finish.y,u));
	float dist = length(point-mix(start.xz,finish.xz,u))/(width+.38*height);
	float fade = 1.-smoothstep(.0,.68,height);
	float shade = .55*exp(-dist*dist*2.8)+.45*exp(-dist*dist*.91);
	ALBEDO = vec3(.005,.0025,.001);
	ALPHA = opacity*fade*shade;
}
