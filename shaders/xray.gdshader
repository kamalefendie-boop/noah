// Силуэт Ноя сквозь стены: рисуется только там, где его закрывает что-то ближе к камере.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 ink : source_color = vec3(0.12, 0.09, 0.08);

void fragment() {
	float scene = texture(depth_tex, SCREEN_UV).r;
	// Глубина в Godot 4 обратная: больше — ближе. Сцена ближе Ноя — значит, он за стеной.
	if (scene <= FRAGCOORD.z + 0.0004) {
		discard;
	}
	float lines = step(fract((FRAGCOORD.x + FRAGCOORD.y) / 5.0), 0.45);
	ALBEDO = ink;
	ALPHA = 0.3 + 0.45 * lines;
}
