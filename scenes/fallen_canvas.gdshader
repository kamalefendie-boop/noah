shader_type spatial;
// Упавшее полотнище палатки (#609): складки, штрих в тени складок, рваный край.
render_mode cull_disabled;
uniform vec4 cloth : source_color = vec4(0.27, 0.235, 0.18, 1.0);
uniform vec2 extent = vec2(4.0, 5.0);
varying vec2 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float folds(vec2 p) {
	float warp = noise(p * 0.9) * 2.6;
	return 0.5 + 0.5 * sin((p.x * 0.8 + p.y * 1.5 + warp) * 2.3) * (0.55 + 0.45 * noise(p * 1.7 + 4.0));
}
void vertex() {
	at = VERTEX.xz;
	VERTEX.y += folds(at) * 0.16;
}
void fragment() {
	vec2 edge = extent * 0.5 - abs(at);
	if (min(edge.x, edge.y) < 0.10 + 0.38 * noise(at * 1.6 + 9.0)) discard;
	float h = folds(at);
	float slope = h - folds(at + vec2(0.10, 0.07));
	float line = abs(fract((at.x + at.y * 0.6) * 9.0 + noise(at * 3.0) * 0.6) - 0.5) * 2.0;
	float shade = smoothstep(0.0, 0.22, slope) * 0.75 + (1.0 - h) * 0.28;
	float hatch = step(line, shade * 0.75);
	float weave = 0.86 + 0.2 * noise(at * 22.0);
	float rim = 1.0 - smoothstep(0.12, 0.62, min(edge.x, edge.y));
	ALBEDO = cloth.rgb * weave * (0.62 + 0.5 * h) * (1.0 - 0.62 * hatch) * (1.0 - 0.25 * rim);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
