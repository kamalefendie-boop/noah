shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D cover : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D room : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform bool stencil;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 cell;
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
	// За стойкой и щитом оставляем глубину пола по силуэту исходного предмета.
	if (stencil) {
		vec3 stamp = texture(sheet,(cell+mix(vec2(.006),vec2(.994),UV))*.25).rgb;
		if (min(stamp.r,min(stamp.g,stamp.b))>.64) { discard; }
	}
	vec3 delta = mat3(VIEW_MATRIX)*(world-actor);
	float distance_to_rim = length(delta.xy*vec2(1.,.82))-radius;
	float circle = step(distance_to_rim,0.);
	float stroke = (1.-smoothstep(.012,.029,distance_to_rim))*step(0.,distance_to_rim);
	float rank = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	float cut = (near_wall ? inside : 0.) + outside*circle*step(-.65,delta.z);
	if (world.y>rim && rank<cut) { discard; }
	bool opened = rank<inside+outside*circle;
	if (floor_layer && !opened) { discard; }
	vec3 linen = texture(cover,sheet_uv).rgb;
	// Высветляем ткань и сохраняем чёрную линию. У земли оставляем сырой подол.
	float body = smoothstep(.015,.102,linen.r)*smoothstep(.12,.87,world.y);
	float soot = 1.-smoothstep(.15,1.,length((sheet_uv-vec2(.237,.52))*vec2(8.,6.)));
	float grey = dot(linen,vec3(.30,.58,.12));
	vec3 pale = mix(linen,grey*vec3(1.46,.90,.48),.58);
	linen = mix(linen,pale*(1.46-.53*soot),body);
	ALBEDO = opened ? texture(room,sheet_uv).rgb : linen;
	if (rank<outside) {
		ALBEDO = mix(ALBEDO,vec3(.008,.004,.002),stroke);
	}
}
