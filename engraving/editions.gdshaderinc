// 0 — текущий материал, 1 — гравюра, 2 — плоская живопись.
// Преобразования яркости сохраняют соотношение каналов исходной краски.
uniform int print_mode : hint_enum("Original","Woodcut","Paint") = 0;
uniform float night_fill : hint_range(0.,1.) = 0.;
float folio_transition(float center,float spread,float x){
	return smoothstep(center-spread,center+spread,x);
}
vec3 folio_color(vec3 old,vec3 tone,vec3 wide,vec3 n,vec3 v,vec3 wp,vec3 wn,float mark,float outline){
	vec3 key=plate_key.xyz-wp*plate_key.w;
	float incidence=dot(normalize(wn),key*inversesqrt(max(.0001,dot(key,key))));
	float facing=clamp(dot(n,v),0.,1.);
	float y=paper_value(tone);
	float local_y=paper_value(wide);
	float ratio=(y+.01)/(local_y+.01);
	float connected=1.-smoothstep(.24,.62,abs(1.-ratio));
	float feather=clamp(.65*fwidth(incidence),.048,.17);
	float ridge=folio_transition(1.22,.14,ratio);
	float groove=1.-folio_transition(.69,.16,ratio);
	float seam=max(outline,folio_transition(.32,.23,mark));
	float edge=1.-folio_transition(.35,.085,facing);
	if(print_mode==1){
		// Впадины объединяются с тенью. На светлой стороне остаётся резкий срез.
		float cut=incidence+.145*(ratio-1.)+.14*(facing-.58);
		float half_cut=folio_transition(.075,feather,cut);
		float full_cut=folio_transition(.52,feather,cut);
		float relief=.34+.46*half_cut+.45*full_cut;
		float cavity=max(.62*groove,.73*seam);
		float black=max(cavity,.68*edge);
		float highlight=1.+.27*ridge*half_cut;
		vec3 mass=mix(old,tone,.26);
		vec3 result=mass*relief*(1.-black)*highlight;
		// Поднимаем низкие полутона только у тёмной части формы.
		// Глубокие штрихи защищены, блеск и дневная краска остаются прежними.
		float shade=1.-smoothstep(.028,.155,paper_value(result));
		float lift=.39*shade+.13*(1.-full_cut);
		return result*(1.+night_fill*lift*(1.-.78*black));
	}
	// Два перехода между большими локальными пятнами. Не смешиваем соседние
	// участки UV с резким перепадом цвета. Материал сохраняет свой исходный тон.
	float plane_y=mix(y,local_y,.88*connected);
	float terraced=.068+.12*folio_transition(.081,.019,plane_y)
		+.161*folio_transition(.225,.031,plane_y);
	float level=clamp(terraced/max(.008,y),.62,2.85);
	vec3 painted=mix(tone,wide,connected*.61)*level;
	float cut=folio_transition(.24,feather,incidence+.12*facing);
	float shadow=.64+.64*cut;
	float trace=max(.66*seam,.26*groove);
	float rim=1.-smoothstep(.095,.27,facing);
	return mix(painted,old,.06)*shadow*(1.-max(.62*rim,trace));
}
// Вся освещённость приходит от источников сцены. ATTENUATION сохраняет
// заслонение, цвет костра и затухание по расстоянию.
vec3 folio_light(vec3 n,vec3 l,vec3 radiance,float visibility,bool sun_source){
	float d=dot(n,l);
	float fill,plane;
	if(print_mode==1){
		fill=.17+.66*smoothstep(-.31,-.06,d);
		plane=.40*smoothstep(.35,.49,d);
	} else {
		fill=.47+.51*smoothstep(-.51,-.14,d);
		plane=.19*smoothstep(.39,.61,d);
	}
	float power=sun_source ? 1. : (print_mode==1 ? 1.09 : 1.10);
	return radiance*visibility*(fill+plane)*power/PI;
}
vec3 folio_shine(vec3 n,vec3 v,vec3 l,vec3 dye,vec3 radiance,float visibility,vec3 surface){
	float glossy=dot(n,(v+l)*inversesqrt(max(.001,2.+2.*dot(v,l))));
	float exposed=smoothstep(-.26,.28,dot(n,l));
	float side=1.-smoothstep(.17,.43,dot(n,v));
	float plate=surface.x;
	float leather=surface.y;
	float border=smoothstep(.009,.051,paper_value(dye));
	float reflection=0.;
	if(print_mode==1){
		reflection=plate*(.58*smoothstep(.92,.958,glossy)+.26*side)
			+leather*.156*smoothstep(.946,.99,glossy);
	} else {
		reflection=plate*(.28*smoothstep(.79,.85,glossy)+.30*smoothstep(.949,.981,glossy))
			+.18*leather*smoothstep(.83,.91,glossy)+.16*side;
	}
	return visibility*radiance*exposed*reflection*border/PI;
}
