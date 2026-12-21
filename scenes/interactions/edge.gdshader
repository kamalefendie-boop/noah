shader_type canvas_item;
render_mode unshaded;

// Красный канал — пока нельзя, зелёный — рядом, синий — обзор, белый — курсор.
void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE;
	vec4 source = texture(TEXTURE, UV);
	vec3 edge = vec3(0.0);
	float under = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.78539816;
		vec2 d = vec2(cos(angle), sin(angle)) * step_uv;
		edge = max(edge, texture(TEXTURE, UV + d * 1.55).rgb);
		under = max(under, texture(TEXTURE, UV + d * 2.55).a);
	}
	float hover = min(edge.b,edge.g);
	float light = max(edge.g * 0.58, edge.b * 0.84) + 0.16 * hover;
	// Красный с примесью зелёного кодирует только недоступный ночью предмет.
	float unavailable = edge.r * mix(0.45, 0.56, smoothstep(0.02, 0.08, edge.g));
	float ink = max(light, unavailable);
	vec3 tone = mix(vec3(0.62,0.84,0.78), vec3(0.52,1.0,0.85), light);
	tone = mix(tone,vec3(0.86,1.0,0.91), hover);
	vec3 rim = mix(vec3(0.035,0.09,0.085), tone, clamp(ink * 1.55,0.0,1.0));
	COLOR = vec4(rim, (1.0 - source.a) * max(ink, under * 0.30));
}
