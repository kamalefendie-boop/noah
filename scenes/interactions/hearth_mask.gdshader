shader_type spatial;
render_mode unshaded, cull_disabled;
// Очаг и скамьи запечены в общую геометрию. Сиденья лежат за кольцом камней.
uniform vec4 tint;
varying vec2 offset;
void vertex() {
	offset = VERTEX.xz;
}
void fragment() {
	if (length(offset) > 1.32) { discard; }
	ALBEDO = tint.rgb;
}
