// Печатный блик от каждого источника. Учитывает occlusion через ATTENUATION.
// Параметр задан на экземпляре, соседние фигуры могут использовать ту же сетку.
instance uniform vec4 press : instance_index(9) = vec4(0.);
instance uniform float crowd : instance_index(10) = 0.;
vec3 accent(vec3 pigment,vec3 normal,vec3 eye) {
	float lightness=dot(pigment,vec3(.27,.64,.09));
	float paper=smoothstep(.008,.088,lightness);
	float turn=smoothstep(.10,.55,dot(normal,eye));
	return press.rgb * press.a * (.07+.93*paper)*(.65+.35*turn);
}
vec3 grazing(vec3 n,vec3 v,vec3 l,vec3 color,float fade,vec3 ink) {
	float outer=1.-smoothstep(.12,.43,max(dot(n,v),0.));
	float grazing_light=smoothstep(-.075,.45,dot(n,l));
	float back=1.-smoothstep(.05,.70,dot(v,l));
	// Холодный рассеянный свет на верхних гранях. В полной тени вклад нулевой.
	float moon=smoothstep(.15,.55,(color.b-color.r)/max(.001,color.b));
	float up=smoothstep(-.4,.62,n.y);
	float line=outer*grazing_light*(.022+.245*back+crowd*.105);
	float sky=moon*(.009+.042*up+.15*outer*(.32+.68*up));
	float tone=smoothstep(.011,.19,dot(ink,vec3(.29,.62,.09)));
	// Сохраняем тёмную гравировку. Полутон заимствует локальную краску ткани.
	vec3 paper=mix(color,vec3(color.b),.42);
	vec3 mid=(.17*tone+ink*.63)*(.55+.45*up)*moon;
	return fade*(color*(line+sky)+paper*mid)/PI;
}
