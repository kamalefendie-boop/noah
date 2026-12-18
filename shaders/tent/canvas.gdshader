shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D canvas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D patch1 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D patch2 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D patch3 : source_color, filter_linear_mipmap, repeat_disable;
uniform bool repairs = false;
uniform bool timber = false;
uniform float cut = 0.0;
uniform float rim = 0.4;
uniform float cut_top = 3.0;
varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.)).y;
}

vec3 repair(vec3 cloth, sampler2D patch_tex, vec2 p, vec2 center, vec2 extent, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	vec2 uv = mat2(vec2(c,s),vec2(-s,c)) * (p-center) / extent + .5;
	vec4 linen = texture(patch_tex, uv);
	float mask = step(max(abs(uv.x-.5),abs(uv.y-.5)),.499);
	return mix(cloth, linen.rgb*1.48, linen.a * mask);
}

void fragment() {
	// Постоянный для пикселя порог. Непрозрачные грани пишут глубину и при переходе.
	float rank = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	if (height > rim && height < cut_top && rank < cut) { discard; }
	vec3 albedo = texture(canvas, UV).rgb;
	if (repairs) {
		albedo = repair(albedo, patch1, UV2, vec2(1.48,1.66),vec2(.47,.49),.22);
		albedo = repair(albedo, patch2, UV2, vec2(3.55,1.12),vec2(.74,.37),-.14);
		albedo = repair(albedo, patch3, UV2, vec2(.52,.9),vec2(.27,.5),-.18);
	}
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	if (!timber) {
		// Подчёркиваем крапинки, не запекая освещение складок.
		albedo *= mix(.39, .70,smoothstep(.04,.44,albedo.r));
		float hem = min(UV2.x,4.5-UV2.x);
		albedo *= mix(.23,1.,smoothstep(.006,.026,hem));
		albedo *= .82 + .18 * smoothstep(.02,.85,height);
	}
	ALBEDO = albedo * COLOR.rgb;
}
