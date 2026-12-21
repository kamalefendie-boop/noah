shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool weave;
uniform vec3 dye = vec3(1.);
uniform vec3 actor;
uniform float inside;
uniform float outside;
uniform bool near_wall;
uniform float radius;
uniform float rim;
uniform bool river_wheel;
uniform bool iron;
uniform vec2 meal;
varying vec3 world_pos;
varying vec2 plan;

void vertex() {
	plan = VERTEX.xz;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

// Пыль связывает предметы склада с полом. Отпечатки оставляют тёмные просветы.
float flour(vec2 p, float grain) {
	float patch = 1. - smoothstep(.18,1.,length(p*vec2(.73,1.3)));
	vec2 tread = vec2(p.x+.62,p.y-.03);
	tread.y += .10*sign(tread.x);
	tread.x = abs(tread.x)-.24;
	float heel = length((tread-vec2(.106,0.))*vec2(17.,20.));
	float toe = length((tread+vec2(.043,0.))*vec2(9.6,15.));
	float boot = 1.-smoothstep(.85,1.1,min(heel,toe));
	return patch * smoothstep(.26,.94,grain) * (1.-.86*boot);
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
		float grain = fract(52.982 * fract(dot(floor(plan*95.),vec2(.06711,.005837))));
		float dust = flour(plan-meal, grain) + flour((plan+vec2(2.84,-2.42))*1.13, grain);
		ink = mix(ink,vec3(.88,.7,.47),dust*.61);
	}
	if (iron) {
		ink = mix(vec3(.166, .153, .139), ink.bgr, .33);
		ink *= .81 + .55 * pow(1.0 - abs(dot(VIEW, NORMAL)), 3.0);
	}
	if (weave) {
		vec2 thread = UV*vec2(43.,38.);
		vec2 line = smoothstep(vec2(.24),vec2(.47),abs(fract(thread)-.5));
		float over_thread = step(.5,fract((floor(thread.x)+floor(thread.y))*.5));
		float detail = 1.-smoothstep(.32,1.05,length(fwidth(thread)));
		ink *= .97 - detail*.46*mix(line.x,line.y,over_thread);
	}
	if (river_wheel) {
		ink *= mix(.37, 1., smoothstep(.025,.66,world_pos.y));
	}
	ALBEDO = ink * UV2.x * dye;
	ROUGHNESS = 1.;
}
