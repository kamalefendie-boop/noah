shader_type spatial;
render_mode unshaded, cull_disabled;
// Та же проекция и порог бумаги, что у стойки в paint_probe/plaza.gdshader.
uniform vec4 tint;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform vec2 center_px;
uniform vec2 extent_px;
varying vec2 coords;

void vertex() {
	vec3 d = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz - anchor;
	vec2 screen = vec2(.707106781*(d.x-d.z),.54167522*(d.x+d.z)-.64278761*d.y);
	coords = (center_px + screen*160.)/extent_px;
}

void fragment() {
	if (texture(paint,coords).a < .48) { discard; }
	ALBEDO = tint.rgb;
}
