shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D room : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform vec2 sheet_size;
uniform float lift;
uniform bool hole;
uniform sampler2D stencil : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 cell;
uniform bool straighten;
uniform bool terrain;
uniform bool wagon;
uniform bool tent;
uniform bool near_side;
uniform bool door_post;
uniform bool furnishings;
uniform float peak;
uniform float opening;
uniform float post_cut;
uniform vec3 actor;
uniform float outside;
varying vec3 world;
varying vec2 sheet_uv;

void vertex() {
	// На скате, видимом с ребра, провис между оттяжками даёт зубцы.
	// Убираем поперечные складки на кромке и оставляем один лёгкий провис.
	if (straighten) {
		float t = (VERTEX.x+2.25)/4.5;
		float pull = sin(t*PI*3.);
		float crease = .025*sin(t*PI*18.)+.012*sin(t*PI*30.);
		float drape = (crease-.042*pull*pull+.023+.005*sin(PI*t))*smoothstep(0.,.5,VERTEX.y)*smoothstep(1.1,1.58,abs(VERTEX.z));
		VERTEX.z -= sign(VERTEX.z)*drape;
		VERTEX.y -= .56*drape;
	}
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 p = world - anchor;
	// Экранные оси камеры (−50°, 45°, 0°), Y изображения направлен вниз.
	vec2 screen = vec2(.707106781*(p.x-p.z), .54167522*(p.x+p.z)-.64278761*p.y+lift);
	sheet_uv = .5 + 160.*screen/sheet_size;
}

void fragment() {
	float rank = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	vec4 sample_ink = texture(artwork,sheet_uv);
	if (hole) {
		vec3 stamp = texture(stencil,(cell+mix(vec2(.006),vec2(.994),UV))*.25).rgb;
		if (min(stamp.r,min(stamp.g,stamp.b))>.64) { discard; }
	}
	if (terrain) {
		vec2 margin = min(sheet_uv,1.-sheet_uv)*sheet_size/160.;
		vec2 border = vec2(11.,15.)-abs(world.xz-vec2(94.,91.));
		if (min(min(margin.x,margin.y),min(border.x,border.y)) < rank*.9) { discard; }
	} else if (wagon) {
		vec3 delta = mat3(VIEW_MATRIX)*(world-actor);
		float local = (1.-smoothstep(1.78,2.08,length(delta.xy)))*step(-.65,delta.z);
		if (world.y>.50 && rank<outside*local) { discard; }
	} else if (tent) {
		if (door_post && rank<post_cut && world.y<peak-.1) { discard; }
		if (near_side && rank<opening && world.y>.4) { discard; }
		if (furnishings && rank>=opening) { discard; }
		if (rank<opening) { sample_ink = texture(room,sheet_uv); }
	}
	// На субпиксельных верёвках и спицах край туши остаётся тёмным.
	ALBEDO = mix(vec3(.010,.006,.003),sample_ink.rgb,smoothstep(.05,.79,sample_ink.a));
}
