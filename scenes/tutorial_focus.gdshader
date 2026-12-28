shader_type canvas_item;
// Затемнение вокруг точки внимания обучения: окно — скруглённый прямоугольник, reading — что надо прочесть.
uniform vec2 screen = vec2(1280.0, 720.0);
uniform vec4 window = vec4(640.0, 360.0, 60.0, 40.0); // центр и половины сторон, в пикселях
uniform float round_by = 20.0;
uniform vec4 reading = vec4(0.0);
uniform float soft = 28.0;
uniform float strength = 0.0;

float outside(vec2 at, vec4 box, float corner) {
	vec2 q = abs(at - box.xy) - box.zw + vec2(corner);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
}

void fragment() {
	float d = outside(UV * screen, window, round_by);
	if (reading.z > 0.0) {
		d = min(d, outside(UV * screen, reading, 8.0));
	}
	COLOR = vec4(0.03, 0.025, 0.02, strength * smoothstep(0.0, soft, d));
}
