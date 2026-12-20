shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool wind = true;
uniform bool press = true;
uniform float seconds = 0.;
uniform int count = 0;
uniform vec2 feet[16];
uniform vec4 history[256];
uniform vec4 areas[16];
uniform int protected_count = 0;
uniform vec2 markers[16];
varying flat float tint;
varying float blade;

void vertex() {
	vec2 p = MODEL_MATRIX[3].xz;
	float h = INSTANCE_CUSTOM.z;
	float f = 1.-UV.y;
	blade = f;
	float tile = INSTANCE_CUSTOM.x;
	float row = floor(tile/3.);
	vec2 lo = vec2(mod(tile,3.)/3.+.005, row<.5 ? .058 : (row<1.5 ? .339 : .637));
	vec2 hi = vec2(lo.x+.317,row<.5 ? .303 : (row<1.5 ? .615 : .916));
	UV = mix(lo,hi,vec2(INSTANCE_CUSTOM.w>.5 ? 1.-UV.x : UV.x,UV.y));
	tint = INSTANCE_CUSTOM.y;
	float weight = 0.;
	vec2 push = vec2(0.);
	if (press) {
		for (int i=0;i<count;i++) {
			vec2 d = p-feet[i];
			float nearby = 1.-smoothstep(.10,.52,length(d));
			if (nearby>weight) {
				weight = nearby;
				push = d;
			}
			if (any(lessThan(p,areas[i].xy)) || any(greaterThan(p,areas[i].zw))) { continue; }
			for (int j=0;j<16;j++) {
				vec4 mark = history[i*16+j];
				if (mark.w<.5) { break; }
				vec2 offset = p-mark.xy;
				float strength = (1.-smoothstep(.10,.52,length(offset)))*(1.-smoothstep(0.,1.5,seconds-mark.z));
				if (strength>weight) {
					weight = strength;
					push = offset;
				}
			}
		}
	}
	float tall = 1.-.86*weight;
	for (int i=0;i<protected_count;i++) {
		tall = min(tall,smoothstep(.22,.54,distance(p,markers[i])));
	}
	vec2 lean = push/max(.12,length(push))*weight*.83;
	if (wind) {
		float wave = seconds*1.41-dot(p,vec2(.91,.22));
		float gust = sin(wave)+.31*sin(wave*2.15+p.y*.46+tile*.24);
		lean += vec2(.26*gust,.067*sin(wave*1.14))*tall;
	}
	// Отклонение в мировых осях при любом повороте пучка.
	VERTEX.y *= tall*h;
	VERTEX.x *= h*1.52;
	vec3 offset = vec3(lean.x,0.,lean.y)*h*f*f;
	VERTEX += transpose(mat3(MODEL_MATRIX))*offset;
}

void fragment() {
	vec4 ink = texture(atlas,UV,-.35);
	ALPHA = ink.a;
	ALPHA_SCISSOR_THRESHOLD = .46;
	ALBEDO = ink.rgb*vec3(.94,1.08,.61)*tint*mix(.18,1.85,smoothstep(.02,.85,blade))*smoothstep(.2,.79,ink.a);
}
