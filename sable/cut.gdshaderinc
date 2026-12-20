uniform vec4 wound0=vec4(0.);
uniform vec4 wound1=vec4(0.);
uniform vec4 wound2=vec4(0.);
// Радиус ограничивает отпечаток по глубине и не даёт ему пройти сквозь торс.
vec3 incision(vec3 base, vec3 r, vec4 mark, float age) {
	if(abs(mark.w)<.001) return base;
	vec3 q=(r-mark.xyz)/abs(mark.w);
	float d=length(q);
	if (d>1.49) return base;
	float h=sign(mark.w)*(q.x+.54*q.z);
	vec2 uv=vec2(h,q.y);
	float nick=abs(q.y-.39*h+.07*sin(h*5.));
	float line=(1.-smoothstep(.032,.086,nick))*(1.-smoothstep(.29,.64,d));
	float spill=imprint(vec2(.43*h,-.41*q.y));
	float run=1.-smoothstep(.022,.061,abs(h-.081*sin(7.*q.y)+.07));
	run*=smoothstep(-1.28,-.89,q.y)*(1.-smoothstep(-.32,.04,q.y));
	float body=(1.-smoothstep(.18,.67,d))*.84;
	float opacity=max(max(body,run),spill)*(1.-smoothstep(.69,1.4,d));
	float value=dot(base,vec3(.29,.6,.11));
	vec3 dye=mix(vec3(.30,.007,.012),vec3(.083,.003,.006),age);
	dye*=.64+min(.77,value*2.7);
	vec3 stain=mix(base,dye,opacity*.94);
	stain=mix(stain,vec3(.022,.002,.003),line);
	float edge=abs(q.y-.39*h+.07*sin(h*5.)-.082);
	return mix(stain,vec3(.49,.037,.021),.53*(1.-smoothstep(.009,.032,edge))*(1.-smoothstep(.21,.41,d)));
}
