shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float heat = 1.;
uniform float amount = 1.;
uniform float salt = 0.;
uniform float dark = 0.;
varying vec2 field;
void vertex(){
	field=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
float scratch(vec2 p){
	vec2 f=fract(p);
	vec2 i=floor(p);
	f=f*f*(3.-2.*f);
	vec4 t=dot(i,vec2(18.72,7.13))+vec4(0.,18.72,7.13,25.85);
	vec4 v=fract(sin(t)*137.6);
	return mix(mix(v.x,v.y,f.x),mix(v.z,v.w,f.x),f.y);
}
void fragment(){
	vec2 q=UV*2.-1.;
	float rag=scratch(field*7.+salt);
	// Разрываем края вдоль броска. Плавно обнуляем слой до границ плоскости.
	float streak = scratch(vec2(q.x*5.6+salt,q.y*2.1));
	float d=length(q*vec2(1.+.17*q.y,1.))+.21*(rag-.5)+.25*(streak-.5);
	float patch=(1.-smoothstep(.33,.86,d))*(1.-smoothstep(.79,.985,max(abs(q.x),abs(q.y))));
	float fleck=scratch(vec2(field.x*28.,field.y*93.+field.x*37.));
	float ash=smoothstep(.43,.63,d)*step(.54,fleck);
	vec3 carbon=mix(vec3(.009,.004,.002),vec3(.137,.096,.058),ash*.7+rag*.16);
	// Узкий жар в прогалинах золы, более широкое рассеянное пятно света.
	float s=scratch(field*19.+rag*1.32);
	float veins=smoothstep(.37,.65,s+.22*fleck);
	float center=(1.-smoothstep(.045,.59,d))*(.11+.89*veins);
	float sparks=smoothstep(.67,.82,fleck)*smoothstep(.52,.73,s);
	float fire=center*(.54+1.3*rag+sparks);
	vec3 live=vec3(.71,.056,.003)*fire+vec3(.82,.25,.025)*smoothstep(.84,1.34,fire);
	ALBEDO=carbon*mix(1.,.23,dark)+(live+vec3(.123,.025,.003)*(1.-smoothstep(.13,.86,d)))*heat;
	ALPHA=amount*patch*(.68+.27*fleck);
}
