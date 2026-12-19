shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform vec2 center_px;
uniform vec2 extent_px;
uniform bool floor_layer;
uniform bool cutout;
varying vec2 coords;

void vertex() {
	vec3 d = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz - anchor;
	vec2 screen = vec2(.707106781*(d.x-d.z),.54167522*(d.x+d.z)-.64278761*d.y);
	coords = (center_px + screen*160.)/extent_px;
}

void fragment() {
	vec4 pigment = texture(paint,coords);
	if (floor_layer) {
		// Внешний край пробы постепенно переходит в пол NO-397.
		vec2 margin = min(coords,1.-coords)*extent_px;
		float rank = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if (min(margin.x,margin.y) <= rank*135.) { discard; }
	} else {
		if (cutout && pigment.a<.48) { discard; }
		pigment.rgb = mix(vec3(.011,.006,.003),pigment.rgb,smoothstep(.03,.74,pigment.a));
	}
	ALBEDO = pigment.rgb;
}
