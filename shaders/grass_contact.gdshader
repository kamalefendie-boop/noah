shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D meadow : filter_linear, repeat_disable;
uniform vec4 history[256];
uniform float seconds;
uniform float recovery;
varying flat int first;
varying vec2 world;

void vertex() {
	first = INSTANCE_ID*16;
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

void fragment() {
	float cover = texture(meadow,world/vec2(textureSize(meadow,0))).r;
	if (cover<.01) { discard; }
	float pressure = 0.;
	for (int j=0;j<16;j++) {
		vec4 mark = history[first+j];
		if (mark.w<.5) { break; }
		float contact = 1.-smoothstep(.085,.51,distance(world,mark.xy));
		pressure = max(pressure,contact*(1.-smoothstep(0.,recovery,seconds-mark.z)));
	}
	// Редкие разрывы тушевого штриха вместо ровного края.
	float stroke = sin(dot(world,vec2(57.,91.))+2.*sin(world.y*39.+world.x*27.));
	ALBEDO = vec3(.005,.003,.001);
	ALPHA = cover*pressure*(.30+.04*stroke);
}
