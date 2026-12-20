shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D cover : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D room : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform bool near_wall;
uniform bool floor_layer;
uniform vec3 actor;
uniform float inside;
uniform float outside;
uniform float rim;
uniform float radius;
varying vec3 world;
varying vec2 sheet_uv;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 d = world - anchor;
	vec2 screen = vec2(.707106781*(d.x-d.z),.54167522*(d.x+d.z)-.64278761*d.y+.35);
	sheet_uv = .5 + screen/9.6;
}

void fragment() {
	vec3 delta = mat3(VIEW_MATRIX)*(world-actor);
	float circle = (1.-smoothstep(radius-.22,radius+.08,length(delta.xy)));
	float rank = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	float cut = (near_wall ? inside : 0.) + outside*circle*step(-.65,delta.z);
	if (world.y>rim && rank<cut) { discard; }
	bool opened = rank<inside+outside*circle;
	if (floor_layer && !opened) { discard; }
	ALBEDO = opened ? texture(room,sheet_uv).rgb : texture(cover,sheet_uv).rgb;
}
