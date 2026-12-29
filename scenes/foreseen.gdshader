shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, depth_test_disabled, blend_mix, fog_disabled;

// Растекающаяся кромка по модели, без экранной сетки. Вооружённая рука и клинок теплее.
uniform float density = 0.0;
uniform float release = 0.0;
uniform bool steel = false;
varying vec3 paper;

void vertex() {
	paper = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = 1.0 - abs(dot(n, VIEW));
	float tone = dot(n, vec3(-0.46, 0.74, 0.48));
	float ink = 0.19 + 0.34 * smoothstep(-0.10, -0.06, tone) + 0.37 * smoothstep(0.54, 0.60, tone);
	float edge = smoothstep(0.55, 0.94, rim);
	float wave = dot(paper,vec3(4.0,12.0,7.0));
	float tooth = 0.5 + 0.23*sin(wave + sin(paper.y * 31.0)) + 0.22*sin(2.38*wave - paper.x*21.0);
	float veil = smoothstep(release-0.16, release+0.04, tooth);
	vec3 wash = mix(vec3(.013,.066,.063),vec3(.39,.81,.69),ink);
	vec3 glint = vec3(.91,.79,.48);
	ALBEDO = steel ? mix(vec3(.51,.27,.093),glint,ink) : mix(wash, vec3(.68,.93,.74), edge);
	ALPHA = density * veil * (steel ? 0.84 : 0.235 + 0.47 * edge);
}
