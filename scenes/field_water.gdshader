shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform bool pool;
uniform vec3 section = vec3(1.,0.,.628);
varying vec2 plane;

void vertex() {
	plane = VERTEX.xz;
}

void fragment() {
	vec2 p = (UV-.5)*2.;
	float d = length(p);
	if (!pool) {
		// Внутренний профиль stew_cauldron из tools/art/props/build.py.
		float y = section.x*section.z-section.y*plane.x;
		if (y < .28 || y > .69) discard;
		float x = section.x*plane.x+section.y*section.z;
		float radius = .20 + .11*clamp((y-.28)/.12,0.,1.);
		radius += .015*clamp((y-.40)/.255,0.,1.);
		radius += .010*clamp((y-.655)/.035,0.,1.);
		p = vec2(x,plane.y)/radius;
		d = length(p);
	}
	float wave = sin(13.*p.x+6.*p.y+1.4*sin(12.*p.y));
	float shine = smoothstep(.82,1.,cos(19.*p.y-8.*p.x+wave));
	float rim = .82+.051*wave+.043*sin(16.*p.y);
	if (d>(pool ? rim : 1.)) discard;
	float foam = pool ? smoothstep(.74,.85,d+.82-rim) : .38*smoothstep(.9,.99,d);
	float bubbles = smoothstep(.92,.99,cos(47.*p.x)*sin(39.*p.y+TIME*4.));
	vec3 water = mix(vec3(.028,.018,.011),vec3(.22,.178,.117),.23+.10*wave+.28*shine);
	ALBEDO = water+vec3(.32,.274,.207)*(foam*.4+(pool ? .0 : bubbles*.84));
	if (pool) {
		float grain = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00583))));
		if (grain > .65) discard;
	}
}
