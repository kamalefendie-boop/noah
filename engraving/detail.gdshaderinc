// Цвет и рисунок разделены. В R8 хранятся исходные значения альфы. Старые карты оставляем совместимыми.
uniform bool single_channel_ink=false;
uniform sampler2D engraving_mask : filter_linear_mipmap_anisotropic,hint_default_white;
float seam_ink(vec2 uv){
	vec4 coverage=texture(engraving_mask,uv,.38);
	return (1.-(single_channel_ink ? coverage.r : coverage.a))*clamp(.5*plate_level,0.,1.22);
}
// Все координаты прядей и складок принадлежат самой модели.
// Считываем исходные черты и швы с двух масштабов печатной текстуры.
float paper_value(vec3 c){
	return dot(c,vec3(.26,.64,.10));
}
vec3 carve_detail(vec3 base,vec3 p,vec3 joint,vec3 tone,vec3 broad,
		float pen,float face_zone,float locks_zone,float weave,vec3 normal,vec3 view){
	float mid=paper_value(tone);
	float local=max(.014,paper_value(broad));
	float ratio=mid/local;
	float crease=1.-smoothstep(.42,.93,ratio);
	float ridge=smoothstep(1.05,1.52,ratio);
	float grain=smoothstep(.03,.34,length(fwidth(normal)));
	float textile=clamp(weave,0.,1.)*(1.-face_zone)*(1.-locks_zone);
	float seam=smoothstep(.18,.69,pen);
	// Большие складки имеют светлую грань, шов остаётся с теневой стороны.
	float trough=smoothstep(.07,.53,.74*crease+.55*seam);
	float drape=1.02+.14*ridge-.38*trough;
	vec3 cloth_tint=base*drape;
	cloth_tint*=1.-.09*trough;
	vec3 result=mix(base,cloth_tint,textile);
	// Пучки расходятся от макушки, боковые пряди загибаются к подбородку.
	// Направление задаёт форма головы. Нет привязки к экрану или времени.
	vec3 q=p-vec3(0.,joint.y,joint.z);
	float bend=.27*sin(23.*q.y+6.*q.z)+.17*sin(21.*q.z-13.*q.x);
	float phase=24.*q.x+5.*q.z+2.7*q.y+9.*q.x*q.y+bend;
	float bunch=incise(phase,.114);
	float cut=incise(phase+.18,.042);
	float dark=clamp(.46*crease+.43*bunch+.16*cut+.32*seam,0.,.77);
	float group=.83+.30*smoothstep(.49,1.35,ratio);
	float light=smoothstep(.28,.92,dot(normal,view))*(1.-dark);
	vec3 hair=base*group*(1.-dark);
	hair*=1.+.21*light*(.28+.72*ridge);
	result=mix(result,hair,locks_zone);
	// Усиливаем существующий рисунок бровей, век, рта и носа.
	// Середину лица оставляем светлее, нижнюю кромку скулы темнее.
	float mark=smoothstep(.095,.58,.77*crease+.71*seam);
	float cheek=smoothstep(.08,.99,dot(normal,view));
	vec3 skin_tint=base*(1.11+.17*cheek+.11*ridge-.68*mark);
	skin_tint*=1.-.12*mark;
	skin_tint/=1.+.62*max(0.,paper_value(skin_tint)-.26);
	result=mix(result,skin_tint,face_zone*(1.-locks_zone));
	// Гасим блики на субпиксельных гранях без размытия всей фигуры.
	return result*(1.-.065*grain);
}
