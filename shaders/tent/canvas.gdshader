shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D canvas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D patch1 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D patch2 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D patch3 : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.);
uniform bool stripes = false;
uniform bool clean = false;
uniform float length_m = 4.5;
uniform vec4 sew1 = vec4(1.48,1.66,1.,.22);
uniform vec4 sew2 = vec4(3.55,1.12,1.,-.14);
uniform vec4 sew3 = vec4(.52,.9,1.,-.18);
uniform bool repairs = false;
uniform bool timber = false;
uniform float cut = 0.0;
uniform float rim = 0.4;
uniform float cut_top = 3.0;
varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.)).y;
}

vec3 repair(vec3 cloth, sampler2D patch_tex, vec2 p, vec4 sew, vec2 extent) {
	if (sew.z <= 0.) { return cloth; }
	vec2 center = sew.xy;
	float angle = sew.w;
	extent *= sew.z;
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
	vec2 uv = UV;
	if (!timber) {
		float wave = sin(2.6*UV2.x+1.3*UV2.y-TIME*1.85);
		uv.x += .0018*wave*smoothstep(.12,.68,height)*(1.-smoothstep(1.45,2.25,height));
	}
	if (clean && !timber) { uv.y -= .16; }
	vec3 albedo = texture(canvas, uv).rgb;
	if (repairs) {
		albedo = repair(albedo, patch1, UV2, sew1,vec2(.47,.49));
		albedo = repair(albedo, patch2, UV2, sew2,vec2(.74,.37));
		albedo = repair(albedo, patch3, UV2, sew3,vec2(.27,.5));
	}
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	if (!timber) {
		// Подчёркиваем крапинки, не запекая освещение складок.
		albedo *= mix(.39, .70,smoothstep(.04,.44,albedo.r));
		float hem = min(UV2.x,length_m-UV2.x);
		albedo *= mix(.23,1.,smoothstep(.006,.026,hem));
		albedo *= tint;
		if (stripes) {
			float stripe = abs(fract(UV2.x*1.9)-.5);
			float thread = 1.-smoothstep(.012,.034,abs(stripe-.07));
			albedo *= 1.+vec3(.95,.66,.48)*thread;
		}
		if (!clean) { albedo *= .82 + .18 * smoothstep(.02,.85,height); }
	}
	ALBEDO = albedo * COLOR.rgb;
}
