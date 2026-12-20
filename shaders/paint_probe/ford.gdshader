shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D ink : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 rest;
uniform vec2 center_px;
uniform bool stencil;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 cell;
uniform bool tree;
uniform vec3 actor;
uniform float cut;
varying vec3 world;
varying vec2 coord;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// При колебаниях белья и верёвки краска следует за исходным мешем.
	vec3 p = (rest*vec4(VERTEX,1.)).xyz;
	vec2 q = vec2(.707106781*(p.x-p.z),.54167522*(p.x+p.z)-.64278761*p.y);
	coord = (center_px+q*160.)/vec2(textureSize(ink,0));
}

void fragment() {
	if (stencil) {
		vec3 stamp = texture(sheet,(cell+mix(vec2(.006),vec2(.994),UV))*.25).rgb;
		if (min(stamp.r,min(stamp.g,stamp.b))>.64) { discard; }
	}
	if (tree && cut>0. && world.y>.22) {
		vec3 d = mat3(VIEW_MATRIX)*(world-actor);
		float k = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		float radius = length(vec2(d.x,d.y*.60));
		if (d.z>-.25 && k<cut*(1.-smoothstep(.39,.92,radius))) { discard; }
	}
	ALBEDO = texture(ink,coord).rgb;
	if (tree) {
		ALBEDO *= coord.x>.713 ? vec3(.51,.52,.49) : mix(vec3(.30,.23,.17),vec3(1.),smoothstep(0.,.21,world.y));
	}
}
