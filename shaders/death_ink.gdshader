shader_type canvas_item;
// Показ смерти (DeathShow): экран уходит в чернила. amount 0 — как было, 1 — две краски
// (чернило и бумага), тёмное сливается, края затягивает. Только интерфейс.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ink : source_color = vec3(0.06, 0.05, 0.045);
uniform vec3 paper : source_color = vec3(0.62, 0.56, 0.46);

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// Цвет уходит: сначала серое, потом два тона с мягкой границей.
	float tone = smoothstep(0.22 + 0.2 * amount, 0.62, l);
	vec3 inked = mix(ink, paper, tone);
	vec3 grey = vec3(l);
	vec3 col = mix(c, grey, smoothstep(0.0, 0.5, amount));
	col = mix(col, inked, smoothstep(0.3, 1.0, amount));
	// Края затягивает чернилом — к концу почти до центра.
	float r = length((UV - 0.5) * vec2(1.0, 0.8));
	float edge = smoothstep(0.75 - 0.55 * amount, 0.95 - 0.35 * amount, r);
	col = mix(col, ink, edge * amount);
	COLOR = vec4(col, 1.0);
}
