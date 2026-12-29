shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 pigment : source_color;
uniform vec4 edges;   // мокрые соседи по −X, +X, −Z, +Z
uniform vec4 corners; // диагонали в порядке чтения
varying vec2 ground;
uniform vec2 seat = vec2(-100.);
uniform vec2 mouth = vec2(-100.);
uniform float front = 1.;
varying vec2 cell;
varying vec2 center;
varying float side;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
	center = MODEL_MATRIX[3].xz;
	side = abs(VERTEX.x) * 2.;
	cell = VERTEX.xz / side;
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

// Мягкое объединение круглых пятен с разной толщиной на каждом участке.
// Приближение к краю соседней мокрой клетки не меняет форму берега.
float lobe(vec2 p, vec2 offset, float active_cell) {
	vec2 world = center + offset * side;
	float under = 1.-step(.02,distance(world,seat));
	vec2 drift = vec2(grain(world+3.2),grain(world-7.1))-.5;
	float r = mix(.44+.055*grain(world+1.7),.52,under);
	float d = length(p - offset - drift*.10);
	float w = max(0.,1.-d/(r*1.94));
	return max(under,active_cell)*w*w;
}

void fragment() {
	float broad = wash(ground * 3.1);
	float curl = wash(ground * 7.3);
	float grit = wash(ground * 19.);
	vec2 p = cell + .15*(vec2(broad,curl)-.5);
	float fill = lobe(p,vec2(0),1.);
	fill += lobe(p,vec2(-1,0),edges.x) + lobe(p,vec2(1,0),edges.y);
	fill += lobe(p,vec2(0,-1),edges.z) + lobe(p,vec2(0,1),edges.w);
	fill += lobe(p,vec2(-1,-1),corners.x) + lobe(p,vec2(1,-1),corners.y);
	fill += lobe(p,vec2(-1,1),corners.z) + lobe(p,vec2(1,1),corners.w);
	float dist = fill-.22 + .16*(broad-.5) + .14*(curl-.5) + .08*(grit-.5);
	// Подтёк у самого горла. Разлив идёт от него к краям, оставляя капли.
	float travel = distance(ground,mouth);
	dist = max(dist, .21-travel+.09*(curl-.5));
	float bead = .29*(grit-.82) - .44*abs(dist+.10);
	dist = max(dist,bead);
	// Не обрезаем мокрые края по прямой границе сухой соседней клетки.
	vec2 sign_cell = sign(cell);
	vec2 joined = mix(edges.xz,edges.yw,step(vec2(0.),cell));
	joined.x = max(joined.x,1.-step(.02,distance(center+vec2(sign_cell.x,0.)*side,seat)));
	joined.y = max(joined.y,1.-step(.02,distance(center+vec2(0.,sign_cell.y)*side,seat)));
	vec2 bound = .49 - abs(cell) + joined;
	float limit = .46 - length(max(.46 - bound,vec2(0.)));
	dist = min(dist,limit - .11*(1.-broad) - .06*grit);
	if (front < 1.) {
		dist = min(dist, front*2.85 - travel - .05 + .12*(curl-.5));
	}
	float aa = clamp(fwidth(dist)*.65,.005,.038);
	float pool = smoothstep(-aa,aa,dist);
	vec2 axis = vec2(ground.x-ground.y,ground.x+ground.y);
	float gleam = wash(axis*vec2(2.7,8.) + vec2(curl, broad)*1.42);
	float lip = 1.-smoothstep(.004,.011+aa,abs(dist-.032));
	float glint = lip * smoothstep(.18,.72,gleam+.32*(grit-.5));
	float wave = sin(37.*travel-18.*front+3.*broad);
	float ripple = smoothstep(.70,1.,wave)*(1.-front)*smoothstep(.0,.16,front);
	float sky = smoothstep(.61,.95,gleam+.12*(broad-.5));
	float dash = smoothstep(.71,.90,wash(axis*vec2(5.,30.)+broad*4.)) * sky;
	vec3 ink = mix(vec3(.003,.002,.002),pigment.rgb,smoothstep(.008,.068,dist));
	ink *= .41+.72*broad+.43*curl;
	vec3 light = vec3(.88,.72,.49)*(glint*.93 + dash*.65 + ripple*.25);
	ALBEDO = ink + light + vec3(.225,.20,.16)*sky*sky;
	ALPHA = pool * mix(.94,.76,smoothstep(.05,.25,dist));
}
