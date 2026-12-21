shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform float strength = .5;
void fragment() {
	vec2 p = UV*2.-1.;
	float edge = max(0.,1.-length(p));
	ALBEDO = vec3(.66,.219,.039);
	ALPHA = edge*edge*strength;
}
