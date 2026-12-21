shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D stamp : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 pigment : source_color;
uniform float wet;
uniform float opacity = 1.;
void fragment() {
	float a = texture(stamp, UV).a;
	// Сухая кромка оттиска и отблеск с одной стороны лужи. Плоскость лежит на земле.
	vec2 side = normalize(vec2(.75,.49)+VIEW.xy*.35);
	float bead = max(0.,a-texture(stamp,UV+side*.009).a);
	float rim = max(0.,a-texture(stamp,UV-side*.004).a);
	vec3 shine = vec3(.18,.12,.066)*bead+vec3(.048,.026,.014)*rim;
	ALBEDO = pigment.rgb + wet*shine*(.5+.5*abs(dot(VIEW,NORMAL)));
	if (wet < .01) {
		// Влажный след с тонким валиком вытесненной земли по краю.
		float edge = max(0.,texture(stamp,UV+vec2(.024,.012)).a - a);
		ALBEDO = mix(pigment.rgb,vec3(.37,.19,.08),edge*.91);
		a = max(a,edge*.94);
	} else {
		ALBEDO += vec3(.24,.17,.092)*bead*wet;
	}
	ALPHA = a*opacity*pigment.a;
}
