shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform sampler2D cover : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D room : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform bool stencil;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 cell;
uniform bool near_wall;
uniform bool awning;
uniform bool regalia;
uniform bool floor_layer;
uniform vec3 actor;
uniform float inside;
uniform float outside;
uniform float rim;
uniform float radius;
varying vec3 world;
varying vec2 sheet_uv;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 d = world - anchor;
	vec2 screen = vec2(.707106781*(d.x-d.z),.54167522*(d.x+d.z)-.64278761*d.y+.35);
	sheet_uv = .5 + screen/9.6;
}

void fragment() {
	// За стойкой и щитом оставляем глубину пола по силуэту исходного предмета.
	if (stencil) {
		vec3 stamp = texture(sheet,(cell+mix(vec2(.006),vec2(.994),UV))*.25).rgb;
		if (min(stamp.r,min(stamp.g,stamp.b))>.64) { discard; }
	}
	vec3 delta = mat3(VIEW_MATRIX)*(world-actor);
	// Узкая просветлённая полоса по силуэту героя. Край уходит в складки
	// полотна, без чёрной дуги поперёк клиньев.
	vec2 gap = vec2(delta.x, max(abs(delta.y)-.34,0.));
	float fold = sin(dot(sheet_uv,vec2(71.,-43.))) * .035;
	float fade = 1. - smoothstep(radius-.12,radius+.31,length(gap)+fold);
	float rank = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	float cut = (near_wall ? inside : 0.) + outside*fade*step(-.65,delta.z);
	if (world.y>rim && rank<cut) { discard; }
	bool opened = rank<inside+outside*fade;
	if ((floor_layer || awning) && !opened) { discard; }
	if (regalia && opened) { discard; }
	vec3 linen = texture(cover,sheet_uv).rgb;
	vec3 local = world-anchor;
	float canopy = .18;
	if (!opened && local.y>2.33) {
		// Крутизну клиньев задаёт наклон нормали к солнцу. Альбедо
		// принимает тень шеста и полотнища от той же лампы, что и грунт.
		float r = length(local.xz);
		vec2 radial = local.xz/max(.01,r);
		float side = dot(radial,vec2(.707107,-.707107));
		float far = smoothstep(-.86,.8,side);
		float hem = smoothstep(3.32,3.54,r);
		float tip = 1.-smoothstep(.06,.68,r);
		float seam = 1.-smoothstep(.012,.065,linen.r);
		float hatch = smoothstep(.72,.98,sin(326.*r+11.*side+3.*sin(14.*r)));
		linen *= (1.10-.32*far)*(1.-.64*hem)*(1.-.45*tip);
		linen *= 1.-seam*.38-hatch*(.07*far+.26*tip+.17*hem);
		canopy = .65;
	}
	vec3 pigment = opened ? texture(room,sheet_uv).rgb : linen;
	ALBEDO = pigment*canopy;
	EMISSION = pigment-ALBEDO;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(ATTENUATION);
	} else {
		float wrap = .22 + .78 * max(dot(NORMAL, LIGHT), 0.);
		DIFFUSE_LIGHT += min(LIGHT_COLOR * ATTENUATION / PI, vec3(1.6)) * wrap;
	}
}
