// Плотность влияет на тушь швов, направление света — на тон. Без сетки в координатах тела.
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
vec3 plate_print(vec3 dye,vec3 wp,vec3 wn,vec3 materials,float face_mask,float contact){
	vec3 key=plate_key.xyz-wp*plate_key.w;
	float side=dot(wn,key*inversesqrt(max(.00001,dot(key,key))));
	float shade=(1.-smoothstep(-.43,.47,side))*(1.-face_mask)*(1.-.66*materials.x);
	float tone=1.-.083*shade*step(.5,plate_level);
	// Дальняя фигура. Отделяем большие освещённые плоскости от швов.
	float clarity=1.-smoothstep(68.,125.,1./max(.0001,min(length(dFdx(wp)),length(dFdy(wp)))));
	float shape=mix(.93,1.19,smoothstep(-.38,.45,side));
	tone*=mix(1.,shape,clarity*(1.-.68*face_mask));
	return dye*tone*max(.34,1.-.65*plate_contact*contact);
}
