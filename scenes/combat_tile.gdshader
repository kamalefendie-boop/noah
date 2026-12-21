shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

uniform vec4 fill : source_color;
uniform vec4 rim : source_color;
uniform float width;
uniform float opacity = 0.0;

void fragment() {
	vec2 uv = abs(UV - vec2(0.5));
	float edge = 0.5 - max(uv.x, uv.y);
	float aa = fwidth(edge) * 0.5;
	float line = 1.0 - smoothstep(width - aa, width + aa, edge);
	vec4 tint = mix(fill, rim, line);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * opacity;
}
