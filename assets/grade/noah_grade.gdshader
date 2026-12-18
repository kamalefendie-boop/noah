// Общий слой «Ной»: палитра (LUT) и бумажное зерно поверх всей игры, включая интерфейс.
// Ставится на ColorRect во весь экран в CanvasLayer с самым верхним layer.
// Godot 4: noah_grade_lut_32.png — Texture2D, Lossless, без mipmaps (фильтр — в sampler ниже).
// paper_grain_512.png — Texture2D, Lossless, repeat Enabled.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D lut : filter_linear, repeat_disable;          // 1024x32: 32 среза по синему, слева направо
uniform sampler2D paper : filter_linear, repeat_enable;         // серая бесшовная бумага 512x512
uniform float lut_strength : hint_range(0.0, 1.0) = 1.0;        // 0 — без палитры
uniform float grain_strength : hint_range(0.0, 0.3) = 0.10;     // 0 — без зерна
uniform float paper_px = 512.0;                                 // размер плитки бумаги на экране, пикселей

vec3 sample_lut(vec3 c) {
	const float N = 32.0;
	c = clamp(c, 0.0, 1.0);
	float b = c.b * (N - 1.0);
	float b0 = floor(b);
	float b1 = min(b0 + 1.0, N - 1.0);
	float x = c.r * (N - 1.0) + 0.5;
	float y = (c.g * (N - 1.0) + 0.5) / N;
	vec3 s0 = texture(lut, vec2((b0 * N + x) / (N * N), y)).rgb;
	vec3 s1 = texture(lut, vec2((b1 * N + x) / (N * N), y)).rgb;
	return mix(s0, s1, b - b0);
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	c = mix(c, sample_lut(c), lut_strength);
	float p = texture(paper, FRAGCOORD.xy / paper_px).r;
	c *= 1.0 + (p - 0.5) * 2.0 * grain_strength;
	COLOR = vec4(c, 1.0);
}
