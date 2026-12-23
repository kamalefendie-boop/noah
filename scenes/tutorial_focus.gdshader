shader_type canvas_item;
// Мягкое затемнение вокруг точки внимания обучения: окно — скруглённый прямоугольник.
uniform vec2 screen = vec2(1280.0, 720.0);
uniform vec4 window = vec4(640.0, 360.0, 60.0, 40.0); // центр и половины сторон, в пикселях
uniform float round_by = 20.0;
uniform float soft = 90.0;
uniform float strength = 0.0;

void fragment() {
	vec2 q = abs(UV * screen - window.xy) - window.zw + vec2(round_by);
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - round_by;
	COLOR = vec4(0.03, 0.025, 0.02, strength * smoothstep(0.0, soft, d));
}
