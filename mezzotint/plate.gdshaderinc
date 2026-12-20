// Настройки экземпляра. При plate_level=0 остаётся прежняя штриховка Burin.
instance uniform float plate_offset : instance_index(8) = 0.;
instance uniform float plate_level : instance_index(11) = 0.;
instance uniform float plate_contact : instance_index(12) = 0.;
instance uniform vec4 plate_key : instance_index(13) = vec4(0.,1.,0.,0.);
instance uniform vec4 plate_belt : instance_index(14) = vec4(0.);
instance uniform vec4 plate_palm : instance_index(15) = vec4(0.);

// Пояс наклонён и центрирован точно так же, как геометрия field/belt.gd.
float belt_occlusion(vec3 p){
	vec2 radius=max(plate_belt.xy,vec2(.01));
	float level=p.y+.046*p.x-plate_belt.z;
	float band=1.-smoothstep(.007,.058,abs(level+.037*plate_belt.w));
	float rim=1.-smoothstep(.10,.51,abs(length((p.xz-vec2(0.,plate_offset))/radius)-1.));
	return band*rim*step(.01,plate_belt.x);
}
float palm_occlusion(vec3 world){
	float d=length(world-plate_palm.xyz);
	return (1.-smoothstep(.027,.105,d))*plate_palm.w;
}
vec3 plate_print(vec3 dye,vec3 p,vec3 wp,vec3 wn,vec3 materials,float face_mask,float contact){
	float mode=plate_level;
	if(mode<=0. && plate_contact<=0.) return dye;
	vec3 key=normalize(plate_key.xyz-wp*plate_key.w);
	float side=dot(wn,key);
	// Конец линии заостряется и пропадает, когда поверхность выходит на свет.
	float penumbra=1.-smoothstep(-.16,.71,side);
	float shade=1.-smoothstep(-.62,.29,side);
	float lum=dot(dye,vec3(.26,.64,.10));
	float gather=1.-smoothstep(.022,.18,lum);
	float value=clamp(.72*penumbra+.28*gather+.30*contact,0.,1.);
	float fine=1.-step(1.5,mode);
	float dark=step(2.5,mode);
	// Тонкие и толстые резы чередуются, встречный штрих короче основного.
	float arch=.29*sin(dot(p,vec3(11.,-12.,18.)))+.17*sin(26.*p.y+14.*p.x-8.*p.z);
	float one=dot(p,vec3(17.,-23.,12.))+arch;
	float two=dot(p,vec3(12.,17.,-19.))-.71*arch+.16*sin(p.x*32.+p.z*20.);
	float grain=dot(p,vec3(48.,27.,-18.))+.67*sin(p.y*67.-p.x*15.);
	float taper=.5+.5*sin(grain+2.3*sin(one*1.17));
	float flake=.5+.5*sin(29.*p.x-37.*p.y+17.*p.z+arch*3.+1.8*sin(1.7*two));
	float weight=.132+.032*dark-.034*fine;
	float a=incise(one,weight*(.67+.55*taper));
	float b=incise(two,weight*.79);
	float sliver=incise(one-.31,.062);
	float cut=a*smoothstep(.04,.77,value+.13*dark-.11*fine)*(.64+.36*taper);
	float crosscut=b*smoothstep(.34,.95,value+.18*shade+.13*dark-.18*fine)*smoothstep(.06,.68,flake);
	float echo=sliver*smoothstep(.29,.83,value)*(.22+.63*dark)*smoothstep(.24,.81,taper);
	float marks=1.-(1.-cut)*(1.-crosscut)*(1.-echo);
	float resist=(1.-.98*face_mask)*(1.-.76*materials.z)*(1.-.47*materials.x);
	float darkness=(.85+.14*dark-.24*fine)*resist*marks*step(.5,mode);
	vec3 result=mix(dye,dye*vec3(.075,.052,.045),darkness);
	return result*max(.34,1.-.65*plate_contact*contact);
}
