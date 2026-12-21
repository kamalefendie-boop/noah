shader_type spatial;
render_mode cull_disabled, unshaded;
// Только видимые листья закрывают силуэт из noah_xray.gdshader.
stencil_mode write, compare_always, 9;
#define BUSH_FALL
uniform bool fern = false;
uniform float fall_pressure = 0.;
uniform vec2 fall_base;
uniform vec2 fall_hips;
uniform vec2 fall_head;
uniform int body_count = 0;
uniform vec4 body_axes[16];
uniform vec4 body_tips[16];
uniform float bush_view = 0.;
uniform vec2 look_dir = vec2(1.,0.);

float body_distance(vec2 pos, vec2 a, vec2 b) {
	vec2 axis = b-a;
	float along = clamp(dot(pos-a,axis)/max(.0001,dot(axis,axis)),0.,1.);
	return length(pos-a-along*axis);
}

#include "forest_paint.gdshaderinc"
