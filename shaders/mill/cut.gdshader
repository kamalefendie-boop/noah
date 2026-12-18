shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 actor;
uniform float inside;
uniform float outside;
uniform bool near_wall;
uniform float radius;
uniform float rim;
uniform bool river_wheel;
uniform bool iron;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	vec3 offset = mat3(VIEW_MATRIX) * (world_pos - actor);
	float local = (1.0 - smoothstep(radius-.22, radius+.08, length(offset.xy))) * step(-.65, offset.z);
	float cut = (near_wall ? inside : 0.) + outside * local;
	float rank = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	if (world_pos.y > rim && rank < cut) { discard; }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 ink = texture(paint, UV).rgb;
	// Блики и цвет туши берём из плитки. UV2 хранит коэффициент яркости без ограничения в 1.
	if (UV2.y > .5) {
		ink = mix(ink, texture(paint, UV.yx * 1.41).rgb, .48);
	}
	if (iron) {
		ink = mix(vec3(.166, .153, .139), ink.bgr, .33);
		ink *= .81 + .55 * pow(1.0 - abs(dot(VIEW, NORMAL)), 3.0);
	}
	if (river_wheel) {
		ink *= mix(.37, 1., smoothstep(.025,.66,world_pos.y));
	}
	ALBEDO = ink * UV2.x;
	ROUGHNESS = 1.;
}
