shader_type canvas_item;
// Глаза открываются (#347): два века расходятся от середины экрана, край мягкий и неровный.
uniform float open : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float half_gap = open * 1.25 * (1.0 - 0.42 * x * x);
	float lash = 0.012 * sin(UV.x * 63.0) + 0.008 * sin(UV.x * 141.0 + 2.0);
	float y = abs(UV.y - 0.5) + lash * smoothstep(0.0, 0.2, open);
	float soft = 0.05 + 0.10 * open;
	float shut = open <= 0.0 ? 1.0 : smoothstep(half_gap - soft, half_gap + soft * 0.3, y);
	COLOR = vec4(0.0, 0.0, 0.0, open >= 1.0 ? 0.0 : shut);
}
