shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float wet;
uniform float phase;
varying vec3 rock;
varying vec4 state;

void vertex(){
	state = INSTANCE_CUSTOM;
	rock = VERTEX;
	// Разлом угля остаётся на своём месте при кувырке.
	float seed = state.y * 51.;
	VERTEX *= 1. + .19*sin(dot(VERTEX,vec3(7.,5.,9.))+seed);
	VERTEX.x += VERTEX.y*.24*sin(seed);
}

void fragment(){
	float seed = state.y * 51.;
	float air = sin(phase*3.8 + seed) * .067 + .057*sin(phase*6.8 - seed);
	vec3 p = rock * vec3(5.,7.,8.);
	float grain = sin(p.z+seed+1.17*sin(p.x+p.y))+.63*sin(p.x*2.64-p.y+seed)+.27*cos(3.*p.z-2.*p.y);
	float seam = 1.-smoothstep(.05,.48,abs(grain));
	float skin = smoothstep(.03,.66,grain+.27*cos(p.y-seed));
	float fire = (state.x+air)*(1.-wet*state.w*.54);
	float hot = fire*(.82+.27*rock.y-.58*skin+.53*seam);
	// Красный просвет, охристый излом, тёмные островки золы.
	vec3 ash = vec3(.022,.011,.007) * (.72+.45*sin(2.*p.z-p.x+seed));
	vec3 c = mix(ash,vec3(.40,.023,.001),smoothstep(.12,.49,hot));
	c = mix(c,vec3(1.35,.157,.009),smoothstep(.43,.73,hot));
	c = mix(c,vec3(2.25,.93,.173),smoothstep(.69,1.01,hot));
	ALBEDO = mix(c,vec3(2.4,1.05,.31)*fire,state.z);
}
