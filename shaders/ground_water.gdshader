shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D water : filter_linear, repeat_disable;
uniform sampler2D bank : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 extent;
uniform vec2 margin;
uniform bool grid;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1,0)), t.x),
		mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), t.x), t.y);
}

void fragment() {
	vec2 p = ground;
	vec2 uv = (p + margin) / extent;
	float t = TIME*.22;
	float grain = texture(bank, p*vec2(.14,.31)).r;
	float drift = noise2(p*vec2(2.,4.)-vec2(t,0.));
	float ripples = noise2(p*vec2(7.,11.)-vec2(t*2.,0.));
	vec2 mask = texture(water, uv+vec2(.0,((drift-.5)*.23+(ripples-.5)*.075)/extent.y)).rg;
	float depth = smoothstep(.12,1.,mask.x)*(1.-.84*mask.y);
	// Короткие штрихи течения. На мелководье дно и камни остаются видны.
	vec2 flow_uv = vec2(p.x*3.3-t, p.y*15.+drift*2.7+ripples*.93);
	float wave = noise2(flow_uv);
	float stripe = 1.-smoothstep(.025,.17,abs(wave-.56));
	float glint = stripe*smoothstep(.48,.85,noise2(flow_uv*.47+34.));
	float foam = smoothstep(.28,.55,mask.x)*(1.-smoothstep(.56,.76,mask.x));
	foam *= smoothstep(.4,.85,ripples)*smoothstep(.1,.42,grain);
	vec3 river = mix(vec3(.009,.012,.011),vec3(.061,.073,.069),smoothstep(.29,.67,wave));
	river *= .48+grain+drift*.32;
	river += vec3(.59,.48,.32)*(glint*.31+foam*.47);
	vec2 border = min(uv,1.-uv)*extent;
	ALBEDO = mix(vec3(.011,.007,.005),river,smoothstep(0.,10.,min(border.x,border.y)));
	ALPHA = smoothstep(.02,.64,mask.x)*clamp(.12+.67*depth+glint*.46+foam,.0,.94)*(grid ? .61 : 1.);
}
