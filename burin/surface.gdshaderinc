// Рельеф в пространстве исходной сетки. Координаты не зависят от движения камеры.
// Три маски по порядку — сталь, дублёная кожа, ворс. Остальное матовое.
varying vec3 stock;
varying vec2 strokes;

float incise(float phase,float width){
	// Сужающиеся штрихи сходятся в среднюю плотность туши на дальнем плане.
	float u=abs(fract(phase+.5)-.5);
	float footprint=fwidth(phase);
	float aa=clamp(footprint*.46,.018,.23);
	float line=1.-smoothstep(width-aa,width+aa,u);
	return mix(line,width*2.,smoothstep(.21,.59,footprint));
}
vec2 cut_lines(vec3 p){
	float bend=.22*sin(dot(p,vec3(15.,-10.,11.)))+.11*sin(27.*p.y+13.*p.z);
	float first=dot(p,vec3(14.,-21.,11.))+bend;
	float second=dot(p,vec3(16.,13.,-14.))-.81*bend;
	return vec2(incise(first,.132),incise(second,.091));
}
vec3 block_color(vec3 pigment,vec3 m){
	float grey=dot(pigment,vec3(.26,.64,.10));
	// Воронёная сталь, сохранившая следы патины.
	vec3 plate=mix(vec3(.029,.044,.063),vec3(.146,.204,.279),smoothstep(.022,.24,grey));
	plate*=.40+.60*smoothstep(.002,.047,grey);
	vec3 result=mix(pigment,plate,.81*m.x);
	result*=mix(vec3(1.),vec3(1.09,.86,.72),m.y);
	return result;
}
float shadow_ink(float n,vec2 cuts,vec3 m,float cover){
	float half_tone=1.-smoothstep(.055,.54,n);
	float low=1.-smoothstep(-.36,.16,n);
	float amount=(.42*cuts.x*half_tone+.27*cuts.y*low);
	return 1.-cover*(1.-.77*m.x)*(1.-.58*m.z)*amount;
}
vec3 glint(vec3 n,vec3 v,vec3 l,vec3 pigment,vec3 m,vec3 radiance,float fade){
	float nl=dot(n,l);
	float eye=max(dot(n,v),0.);
	vec3 half_dir=(v+l)*inversesqrt(max(.001,2.+2.*dot(v,l)));
	float shine=max(dot(n,half_dir),0.);
	float edge=1.-smoothstep(.08,.47,eye);
	float lit=smoothstep(-.08,.32,nl);
	float ink=smoothstep(.009,.079,dot(pigment,vec3(.25,.65,.1)));
	// Две ступени на пластинах, короткий тёплый отблеск на сгибе кожи.
	float plane=smoothstep(.69,.78,shine)*(1.-smoothstep(.80,.86,shine));
	float strip=smoothstep(.91,.952,shine);
	float high=smoothstep(.972,.995,shine);
	float metal=(.061*plane+.122*strip+.17*high+.14*edge)*m.x;
	float hide=(.055*smoothstep(.74,.97,shine)+.096*edge)*m.y;
	float nap=(.025+.085*edge)*m.z*smoothstep(-.19,.47,n.y);
	vec3 accent_color=vec3(.69,.87,1.08)*metal+vec3(1.,.51,.21)*hide+vec3(.92,.65,.38)*nap;
	return radiance*fade*ink*lit*accent_color/PI;
}
