shader_type spatial;
render_mode cull_disabled, unshaded;
// Только видимые листья закрывают силуэт из noah_xray.gdshader.
stencil_mode write, compare_always, 9;
#define BUSH_FALL
uniform bool fern = false;
uniform float bush_view = 0.;
uniform vec2 look_dir = vec2(1.,0.);

#include "forest_paint.gdshaderinc"
