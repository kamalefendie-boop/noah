shader_type spatial;
render_mode unshaded, cull_disabled;

// Течение от ободка до земли. Голова и хвост пролива в полёте отдельно от чаши.
uniform bool boiling;
uniform vec3 lip;
uniform float seconds;
uniform vec4 stream[13];
varying float shade;
varying vec2 flow;

void vertex() {
	// Кольца следуют за выпущенными порциями, от края до земли.
	int i = int(round(clamp(.5 - VERTEX.y,0.,1.)*12.));
	float u = float(i)/12.;
	vec3 center = stream[i].xyz;
	if (i == 0 && distance(center,lip)<.006) center = lip;
	vec3 dir = stream[min(i+1,12)].xyz - stream[max(i-1,0)].xyz;
	vec3 n = normalize(vec3(-dir.y,dir.x,0.)+vec3(.00001,0.,0.));
	vec3 side = n*VERTEX.x+vec3(0.,0.,VERTEX.z);
	float arc = UV.x * 6.28318;
	flow = vec2(arc,u);
	float radius = stream[i].w*(1.+.045*sin(3.*arc+5.*u-17.*seconds));
	shade = .68+.28*side.y+.10*side.z;
	VERTEX = center+side*radius*vec3(.57,.57,1.+u*.86);
}

void fragment() {
	if (boiling) {
		// Отсветы вытянуты по течению, как на поверхности воды в чаше.
		float ripple = sin(7.*flow.x+.8*sin(5.*flow.y-19.*seconds+flow.x));
		float glint = smoothstep(.53,.99,ripple)*smoothstep(.52,.83,shade);
		float edge = smoothstep(.79,.97,cos(3.*flow.x+.42*sin(6.*flow.y-16.*seconds)));
		ALBEDO = mix(vec3(.035,.028,.021),vec3(.26,.22,.16),smoothstep(.36,.98,shade));
		ALBEDO += vec3(.35,.31,.24)*(glint+.36*edge);
	} else ALBEDO = mix(vec3(.26,.064,.016),vec3(.81,.41,.10),smoothstep(.51,1.,shade))*shade;
}
