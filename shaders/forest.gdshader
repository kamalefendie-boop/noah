shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.);
uniform float wind_time = -1.;
varying flat float fade;
varying flat float tone;
varying float crown;

void vertex() {
	float t = wind_time < 0. ? TIME : wind_time;
	float wave = t*1.41+INSTANCE_CUSTOM.x;
	float gust = sin(wave+VERTEX.y*.36)+.32*sin(wave*2.15+VERTEX.x);
	float flex = UV2.x*.025;
	VERTEX.x += flex*gust;
	VERTEX.z += flex*.54*sin(wave*1.14+VERTEX.z);
	fade = dot(INV_VIEW_MATRIX[2].xyz,MAIN_CAM_INV_VIEW_MATRIX[2].xyz)>.999 ? INSTANCE_CUSTOM.z : 0.;
	tone = INSTANCE_CUSTOM.y;
	crown = UV2.y;
}

void fragment() {
	vec3 paint = texture(sheet,UV).rgb;
	// Бумага уходит в просветах, полутон у тонких веток переходит в тушь.
	if (paint.b>.51) { discard; }
	float edge = smoothstep(.16,.51,paint.b);
	vec3 colour = mix(paint*tint*tone,vec3(.008,.005,.003),edge);
	if (fade>.0 && crown>.0) {
		vec2 px = 1.4/vec2(textureSize(sheet,0));
		float outline = max(max(texture(sheet,UV+vec2(px.x,0.)).b,texture(sheet,UV-vec2(px.x,0.)).b),
			max(texture(sheet,UV+vec2(0.,px.y)).b,texture(sheet,UV-vec2(0.,px.y)).b));
		float rim = smoothstep(.44,.9,outline);
		float rank = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if (rank<fade*crown*(.75-.69*rim)) { discard; }
		colour = mix(colour,vec3(.004,.002,.001),rim*fade);
	}
	ALBEDO = colour;
}
