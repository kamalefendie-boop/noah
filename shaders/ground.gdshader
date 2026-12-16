shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D weights0 : filter_linear, repeat_disable;
uniform sampler2D weights1 : filter_linear, repeat_disable;
uniform sampler2D earth_dry : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_floor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bank : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool grid = false;
uniform vec2 extent;
uniform vec2 margin;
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

vec3 layer(sampler2D tex, vec2 uv, float mix_factor, float bias) {
	vec2 second = mat2(vec2(.63,.777), vec2(-.777,.63)) * uv * 1.24 + vec2(.33, .71);
	return mix(texture(tex, uv, bias).rgb, texture(tex, second, bias).rgb, mix_factor);
}

void fragment() {
	vec2 p = ground;
	vec2 q = (p + margin) / extent;
	vec2 warp = vec2(noise2(p*.72), noise2(p*.73+41.0)) - .5;
	vec2 edge = (warp*.27 + (vec2(noise2(p*4.0), noise2(p*4.0+13.0))-.5)*.10) / extent;
	vec4 a = texture(weights0, q+edge);
	vec4 b = texture(weights1, q+edge);
	float total = max(dot(a+b, vec4(1.0)), .0001);
	a /= total;
	b /= total;
	vec2 uv = (p + warp*.31) / 6.0;
	float second = smoothstep(.12,.88,noise2(p*.42+5.3));
	vec3 dirt = layer(earth_dry, uv, second, 0.0);
	vec3 wet = layer(mud, uv, second, 0.0);
	vec3 path = layer(earth_dry, uv*1.36, second, 0.0)*.70;
	vec3 ink = dirt*a.r + wet*(a.g + b.a*.38) + path*b.b;
	ink += layer(grass, uv, second, .39)*a.b;
	ink += layer(forest_floor, uv, second, 0.0)*a.a;
	ink += layer(bank, uv, second, 0.0)*b.r;
	ink += layer(rock, uv, second, 0.0)*b.g;
	ink *= .9 + .2*noise2(p*.16);
	if (grid) {
		vec2 lines = abs(fract(p+.5)-.5) / fwidth(p);
		ink = mix(ink, vec3(.9,.71,.42), .52*(1.0-smoothstep(.3,1.1,min(lines.x,lines.y))));
	}
	vec2 borders = min(q, 1.0-q)*extent;
	float fade = smoothstep(0.,10.,min(borders.x,borders.y));
	ALBEDO = mix(vec3(.011,.007,.005), ink, fade);
}
