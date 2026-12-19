shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 cell;
uniform float shade = 1.0;

void fragment() {
	vec3 pigment = texture(sheet, (cell + mix(vec2(.006),vec2(.994),UV))*.25).rgb;
	if (min(pigment.r,min(pigment.g,pigment.b)) > .64) { discard; }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = pigment * shade;
	ROUGHNESS = 1.;
}
