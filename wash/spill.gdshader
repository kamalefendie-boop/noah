shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 pigment : source_color;
uniform vec4 edges;   // мокрые соседи по −X, +X, −Z, +Z
uniform vec4 corners; // диагонали в порядке чтения
varying vec2 ground;
varying vec2 cell;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
	cell = sign(VERTEX.xz) * .5;
}

float grain(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x + v.y)*v.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(i),grain(i+vec2(1,0)),t.x),
		mix(grain(i+vec2(0,1)),grain(i+vec2(1)),t.x),t.y);
}

void fragment() {
	// Расстояние до сухой земли. На стыках мокрых клеток рисунок непрерывен.
	vec2 q = step(vec2(0.),cell);
	vec2 joined = mix(edges.xz,edges.yw,q);
	float diagonal = mix(mix(corners.x,corners.y,q.x),mix(corners.z,corners.w,q.x),q.y);
	vec2 d = .5 - abs(cell);
	float bank = .46 - length(max(.46 - d - joined,vec2(0.)));
	bank = min(bank,length(d) + diagonal);
	float curl = wash(ground * 4.7);
	float grit = wash(ground * 18.);
	float dist = bank - .19 + .32*(curl-.5) + .10*(grit-.5);
	// Мелкие брызги остаются со стороны скользкой клетки.
	float bead = .35 * (grit-.79) - .42*abs(dist+.085);
	dist = min(bank-.015,max(dist,bead));
	float aa = max(.006,fwidth(dist)*.65);
	float pool = smoothstep(-aa,aa,dist);
	// Разбитый светлый блик вдоль тёмного края и короткие штрихи на глади.
	vec2 axis = vec2(ground.x-ground.y,ground.x+ground.y);
	float stroke = wash(axis*vec2(4.,36.) + curl*2.);
	float lip = 1.-smoothstep(.004,.008+aa,abs(dist-.038));
	float glint = lip * smoothstep(.27,.69,curl+.32*(grit-.5));
	float dash = smoothstep(.72,.92,stroke) * smoothstep(.36,.78,curl);
	vec3 ink = mix(vec3(.003,.002,.002),pigment.rgb,smoothstep(.01,.065,dist));
	ink *= .66+.45*curl+.22*stroke;
	ALBEDO = ink + vec3(.82,.68,.41)*(glint*.90+dash*.68);
	ALPHA = pool * mix(.97,.75,smoothstep(.05,.29,dist));
}
