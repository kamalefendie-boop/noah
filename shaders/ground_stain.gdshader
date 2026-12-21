shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform vec4 tint : source_color;
uniform float seed;
uniform bool ring = false;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float radius = length(p);
	float a = atan(p.y, p.x + 0.00001) + seed;
	float contour = 0.32 + 0.048 * sin(5.0 * a) + 0.024 * cos(9.0 * a) + 0.013 * sin(21.0 * a);
	float shape = 1.0 - smoothstep(contour - 0.028, contour + 0.008, radius);
	if (ring) {
		shape = 1.0 - smoothstep(0.012, 0.023, abs(radius - 0.37));
	} else {
		float droplet = length(p - vec2(0.32, -0.23));
		shape = max(shape, 1.0 - smoothstep(0.034, 0.05, droplet));
	}
	ALBEDO = tint.rgb;
	ALPHA = tint.a * shape;
}
