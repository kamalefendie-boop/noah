// Профили 1–4 соответствуют Ною, Агнес, Сивому и латнику.
// В остальных материалах печать отключена. Цвет остаётся за исходным GLB.
uniform int accent_id = 0;
uniform sampler2D accents : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
varying vec3 accent_response; // лицо, материал, защита тёмных штрихов
vec3 print_accents(vec3 original,vec3 tone,vec3 broad,vec3 p,float seam,float edge,
		vec3 material,float locks_mask,float flesh,float art_rings,out vec3 response){
	response=vec3(0.);
	if(accent_id==0) return original;
	// Штрихи спроецированы в координатах модели до скиннинга и симуляции ткани.
	vec2 uv=vec2(.5+p.x/.8,1.-p.y/2.048);
	vec4 brush=texture(accents,uv,-.16)*smoothstep(.012,.079,p.z);
	float art_head=brush.b;
	float art_ink=brush.r;
	float trim=brush.g;
	float plate=brush.a;
	float art_skin=max(flesh,art_head);
	float steel=material.x;
	float hide=material.y;
	if(accent_id==1) hide=max(hide,plate);
	if(accent_id==3) art_rings=max(art_rings,plate);
	if(accent_id==4) steel=max(steel,plate);
	float hard=max(steel,hide);
	float locks_here=clamp(locks_mask,0.,1.);
	float patches=(1.-art_skin)*(.78-.23*hard-.22*locks_here);
	// Не тянем соседний цвет через границу острова UV. Объединяем только близкие тона.
	float grey=paper_value(tone);
	float local=paper_value(broad);
	float change=abs(grey-local)/(.025+max(grey,local));
	float keep=1.-smoothstep(.25,.55,change);
	vec3 block=mix(tone,broad,keep*.84);
	float value=paper_value(block);
	float low=smoothstep(.031,.085,value);
	float high=smoothstep(.156,.26,value);
	float band=.052+.09*low+.162*high;
	float contrast=clamp(band/max(.012,value),.66,1.34);
	block*=mix(1.,contrast,.81-.31*hard);
	block*=1.-.44*edge;
	float tissue=clamp(patches+.10*art_rings+.10*locks_here,0.,.86);
	if(accent_id==3) tissue*=1.-.75*smoothstep(.22,.38,abs(p.x))*smoothstep(.98,1.25,p.y);
	vec3 paint=mix(original,block,tissue*(1.-.64*smoothstep(.19,.62,seam)));
	// Не закрываем рисунок рта, глаз и бровей общей тенью от волос.
	float light_room=1.-smoothstep(.085,.41,paper_value(original));
	paint*=1.+art_head*(.23+.46*light_room)*(1.-.54*art_ink);
	float score=clamp(art_ink*(.83-.10*art_head),0.,.93);
	paint*=1.-score;
	paint*=1.+trim*(.78+.36*hard)*(1.-.78*art_head)*(1.-art_ink);
	response=vec3(art_head,plate,score);
	return paint;
}

// Прямой свет ведёт кромку блика вдоль стали. На сукне остаётся широкая матовая грань.
vec3 material_gloss(vec3 previous,vec3 n,vec3 v,vec3 l,vec3 dye,vec3 energy,float visibility){
	if(accent_id==0) return previous;
	float brow=accent_response.x;
	float focus=accent_response.y;
	float mark=accent_response.z;
	float nl=dot(n,l);
	float glint_angle=max(0.,dot(n,(v+l)*inversesqrt(max(.001,2.+2.*dot(v,l)))));
	float iron=accent_id==4 ? max(focus,stock.x)*(1.-brow) : 0.;
	float mail=accent_id==3 ? max(focus,stock.x) : 0.;
	float leather=accent_id==1 ? max(stock.y,focus) : stock.y;
	float mat=clamp(1.-max(max(iron,mail),leather)-brow,0.,1.);
	float rim=1.-smoothstep(.08,.56,dot(n,v));
	float satin=smoothstep(.71,.95,glint_angle);
	// Широкая грань вместо одиночных блестящих пикселей на шлеме.
	float band=smoothstep(.73,.865,glint_angle)*(1.-smoothstep(.89,.991,glint_angle));
	float mirror=smoothstep(.924,.995,glint_angle);
	float reflection=iron*(.17*band+.30*mirror+.081*rim);
	reflection+=mail*(.075*satin+.08*rim+.105*mirror);
	reflection+=leather*(.065*satin+.091*mirror);
	float cover=smoothstep(.009,.058,paper_value(dye))*smoothstep(-.16,.33,nl);
	float grain=1.-.19*mat-.12*mail-.38*iron;
	return (previous*grain+energy*visibility*cover*reflection/PI)*(1.-.87*mark);
}
float face_bounce(float amount,float nl,bool distant){
	if(accent_id==0) return amount;
	float wrap=.29+.75*smoothstep(-.53,.81,nl);
	float lifted=mix(amount,max(amount,wrap),.57*accent_response.x);
	return lifted*(1.+accent_response.x*(distant ? .13 : .055));
}
