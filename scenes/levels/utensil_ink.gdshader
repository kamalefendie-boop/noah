shader_type spatial;
render_mode cull_back;
uniform sampler2D oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dye : source_color;
uniform bool iron;
uniform bool liquid;
uniform bool round_body;
varying vec3 local;
varying vec3 axis;
void vertex(){
	local = VERTEX;
	axis = NORMAL;
}
void fragment(){
	bool cap = abs(axis.y)>.71;
	vec2 coord = cap ? local.xz : (round_body ? vec2(UV.x*1.7,local.y+.44) : vec2(local.x+local.z,local.y)*1.6);
	vec3 grain = texture(oak,coord).rgb;
	float grain_l = dot(grain,vec3(.27,.62,.11));
	float rim = smoothstep(.08,.38,abs(dot(NORMAL,VIEW)));
	float h = dot(local,vec3(73.,101.,46.));
	float nick = smoothstep(.08,.28,grain_l);
	float hatch = (1.-smoothstep(.15,.55,abs(sin(h))))*(1.-smoothstep(.7,1.9,fwidth(h)));
	vec3 col = mix(dye.rgb*.62,grain*vec3(.97,.82,.71),.61);
	if (iron) {
		col = mix(vec3(.026,.019,.016),vec3(.27,.221,.162),nick*.72);
		col += vec3(.14,.126,.091)*smoothstep(.92,.99,abs(axis.y));
	} else if (liquid) {
		float r = length(local.xz);
		float broth = .53+.32*grain_l+.17*sin(34.*r+grain_l);
		col = dye.rgb*broth+vec3(.14,.063,.012)*nick;
	}
	ALBEDO = col * (.35+.65*rim) * (1.-.26*hatch);
	ROUGHNESS = iron ? .47 : .92;
	METALLIC = iron ? .43 : 0.;
	SPECULAR = iron ? .56 : .14;
}
