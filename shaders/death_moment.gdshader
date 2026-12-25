shader_type canvas_item;
// Капли крови, повисшие в воздухе (DeathMoment, #636): один кадр рисованных брызг, повёрнутый и чуть размытый,
// если капля у самых глаз. Ничего не движется.

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float frames = 8.0;
uniform float frame = 3.0;
uniform float turn = 0.0;
uniform bool mirror = false;
uniform float soft : hint_range(0.0, 0.2) = 0.0;
uniform vec4 tint : source_color = vec4(0.42, 0.05, 0.04, 0.95);

float ink(vec2 uv) {
	if (uv.x <= 0.002 || uv.x >= 0.998 || uv.y <= 0.002 || uv.y >= 0.998) {
		return 0.0;
	}
	return textureLod(atlas, vec2((uv.x + frame) / frames, uv.y), soft * 40.0).a;
}

void fragment() {
	vec2 p = UV - 0.5;
	if (mirror) {
		p.x = -p.x;
	}
	p = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * p;
	float sum = 0.0;
	for (int i = 0; i < 16; i++) {
		float angle = float(i) * 2.399963;
		sum += ink(p + 0.5 + vec2(cos(angle), sin(angle)) * sqrt((float(i) + 0.5) / 16.0) * soft);
	}
	COLOR = vec4(tint.rgb, tint.a * sum / 16.0);
}
