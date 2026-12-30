shader_type spatial;
render_mode unshaded, cull_disabled;

// Течение от ободка до земли. Голова и хвост пролива в полёте отдельно от чаши.
uniform bool boiling;
uniform vec3 lip;
uniform float seconds;
uniform vec4 timing;
varying float shade;

void vertex() {
	float t = seconds;
	float head = clamp((t-timing.x)/(timing.y-timing.x),0.,1.);
	float tail = smoothstep(timing.z,timing.w,t);
	float u = mix(tail, head, .5-VERTEX.y);
	float flow = smoothstep(timing.x,timing.x+.12,t)*(1.-smoothstep(timing.z-.08,timing.w-.02,t));
	float reach = max(-lip.x+.12,mix(.78,1.08,smoothstep(timing.y-.06,timing.z,t)));
	vec3 center = vec3(mix(lip.x,-reach,u),mix(lip.y,.027,u*u),.012*sin(14.*u-31.*t)*u);
	vec3 n = normalize(vec3(2.*lip.y*max(u,.001),-lip.x-reach,0.));
	vec3 side = n*VERTEX.x+vec3(0.,0.,VERTEX.z);
	float radius = (.092-.019*u)*flow*(1.+.1*sin(22.*u-40.*t));
	shade = .79+.34*side.y+.13*sin(26.*u-40.*t+6.28318*UV.x);
	VERTEX = center+side*radius*vec3(.84,.84,1.+u*.94);
}

void fragment() {
	if (boiling) {
		ALBEDO = mix(vec3(.066,.053,.043),vec3(.53,.44,.31),smoothstep(.63,1.17,shade))*shade;
	} else ALBEDO = mix(vec3(.26,.064,.016),vec3(.81,.41,.10),smoothstep(.51,1.,shade))*shade;
}
