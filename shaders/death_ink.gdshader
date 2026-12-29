shader_type canvas_item;
#include "res://shaders/ink_edge.gdshaderinc"
uniform bool passage = false;
// Показ смерти (DeathShow): экран уходит в чернила. amount 0 — как было, 1 — две краски
// (чернило и бумага), тёмное сливается, края затягивает. Только интерфейс.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float shock = 0.0;
uniform float black = 0.0;
uniform vec3 ink : source_color = vec3(0.06, 0.05, 0.045);
uniform vec3 paper : source_color = vec3(0.62, 0.56, 0.46);
// Лужа под Ноем: её рисунок и как экран ложится на него. Из мира уходит весь цвет, кроме крови: серая лужа
// читалась бы пятном.
uniform sampler2D blood_stamp : hint_default_transparent, filter_linear, repeat_disable;
uniform vec2 blood_at = vec2(0.0);
uniform vec2 blood_u = vec2(0.0);
uniform vec2 blood_v = vec2(0.0);
uniform float blood = 0.0;

void fragment() {
	vec2 drift = (SCREEN_UV - 0.5) * 0.026 * shock;
	vec3 c = textureLod(screen_tex, SCREEN_UV, 2.2 * shock).rgb;
	c = mix(c, textureLod(screen_tex, SCREEN_UV + drift, 1.0).rgb, shock * 0.37);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// Цвет уходит: сначала серое, потом два тона с мягкой границей.
	float tone = smoothstep(0.22 + 0.2 * amount, 0.62, l);
	vec3 inked = mix(ink, paper, tone);
	vec3 grey = vec3(l);
	vec3 col = mix(c, grey, smoothstep(0.0, 0.5, amount));
	col = mix(col, inked, smoothstep(0.3, 1.0, amount));
	if (blood > 0.0) {
		vec2 off = UV - blood_at;
		vec2 on = vec2(0.5) + vec2(dot(off, blood_u), dot(off, blood_v));
		// Лежащее поверх лужи тело гаснет вместе со всем.
		float red = (c.r - max(c.g, c.b)) / max(c.r, 0.001);
		col = mix(col, c, blood * texture(blood_stamp, on).a * smoothstep(0.38, 0.52, red));
	}
	// Края затягивает чернилом — к концу почти до центра.
	float r = length((UV - 0.5) * vec2(1.0, 0.8));
	float edge = smoothstep(0.75 - 0.55 * amount, 0.95 - 0.35 * amount, r);
	col = mix(col, ink, edge * amount);
	// В момент затухания тушь от центра соединяется с уже тёмным краем.
	vec2 p = (UV-.5)*vec2(1.,.64);
	float a = atan(p.y, p.x+.00001);
	float fiber = .018*sin(a*7.+.4) + .015*sin(a*13.) + .008*sin(a*31.+.3);
	float d = length(p) + fiber * smoothstep(.01,.19,length(p));
	float front = smoothstep(.04,.98,black)*.67;
	float fill = 1.-smoothstep(front-.05,front+.04,d);
	float darkness = max(smoothstep(0.0, 1.0, black * (1.0 + r * 0.45)),fill*smoothstep(.04,.52,black));
	if (passage) { darkness = ink_edge(UV, black); }
	COLOR = vec4(mix(col, vec3(0.009, 0.007, 0.007), darkness), 1.0);
}
