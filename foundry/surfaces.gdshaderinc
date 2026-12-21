// Срезы одного массива. В RG наклон нормали, в B локальная шероховатость,
// в A отклонение от среднего тона. Исходная краска персонажа остаётся в ALBEDO.
uniform sampler2DArray swatches : repeat_enable,filter_linear_mipmap;
uniform bool tactile=false;
varying vec4 fibre_weights; // сталь, ременная кожа, дерево, мех. Остаток — полотно
varying vec4 finish_data; // контакт, шероховатость, рельеф, кольчуга

vec4 material_zones(vec4 m) {
	m=clamp(m,vec4(0.),vec4(1.));
	m.y*=1.-m.x;
	m.z*=1.-m.x-m.y;
	m.w*=1.-m.x-m.y-m.z;
	return m;
}
vec4 read_surface(vec3 point,vec4 mask,float strength,float rings){
	// Проекция в локальных координатах до скиннинга. Для каждой точки одна
	// профильная проба и одна крупная маска потёртостей. Производные до выбора слоя.
	vec2 p=vec2(point.x+.63*point.z,point.y-.32*point.z);
	vec2 dx=dFdx(p),dy=dFdy(p);
	float layer=mask.x>.46 ? 0. : (mask.y>.43 ? 1. : (mask.z>.4 ? 3. : (mask.w>.34 ? 4. : 2.)));
	vec2 freq=vec2(1.08);
	if(layer==1.) freq=vec2(1.43);
	if(layer==2.) freq=vec2(1.65);
	if(layer==3.) freq=vec2(1.45,.64);
	if(layer==4.) freq=vec2(1.31,1.05);
	vec4 scan=textureGrad(swatches,vec3(p*freq,layer),dx*freq*2.7,dy*freq*2.7);
	float stain=textureGrad(swatches,vec3(p*1.57,5.),dx*2.9,dy*2.9).a-.5;
	float chip=clamp((scan.a-.5)*1.9+.38*stain,-.48,.48);
	float rough=clamp((scan.b-.5)*1.55+.25*stain,-.4,.4);
	float slope=dot(scan.rg-.5,vec2(.65,-.84));
	return vec4(strength,rough,clamp(chip+slope,-.52,.52),rings);
}
vec3 surface_dye(vec3 dye,vec4 m,vec4 data){
	float rough=data.y;
	float mark=data.z;
	float ink=smoothstep(.005,.042,dot(dye,vec3(.27,.64,.09)));
	float contrast=.12+.62*m.z+.31*m.w+.18*m.y;
	float value=1.+mark*contrast-rough*.16;
	// На металле оставляем запас под световую полосу.
	float linen=1.-clamp(dot(m,vec4(1.)),0.,1.);
	value*=1.-.33*m.x-.19*m.y+.16*m.w+.055*m.z;
	// Сухая ткань сохраняет читаемый локальный цвет и в полутени.
	value+=linen*(.24-.31*smoothstep(.04,.31,dot(dye,vec3(.27,.64,.09))));
	return dye*mix(1.,value,data.x*ink);
}
vec3 surface_light(vec3 n,vec3 v,vec3 l,vec3 dye,vec3 radiance,float visibility,bool sun_source,
		vec3 previous,vec4 m,vec4 data){
	float cover=data.x;
	if(cover<.001)return previous;
	float d=dot(n,l);
	float eye=max(0.,dot(n,v));
	float h=dot(n,(v+l)*inversesqrt(max(.001,2.+2.*dot(v,l))));
	float y=dot(dye,vec3(.27,.64,.09));
	float paper=smoothstep(.004,.043,y);
	float rough=data.y;
	float pit=data.z;
	float key=h+.042*pit-.031*rough;
	float sweep=dot(reflect(-v,n),normalize(vec3(.24,.91,.34)+l*.52));
	float sky=smoothstep(.025,.16,sweep)*(1.-smoothstep(.19,.42,sweep));
	float edge=1.-smoothstep(.15,.55,eye);
	float lit=smoothstep(-.25,.25,d);
	// Перекат узкой кромки по большой матовой грани. Второй, слабый блик
	// заметен на повороте. Обе ступени следуют за реальным источником света.
	float polish=smoothstep(.913,.978,key);
	float band=smoothstep(.68,.748,key)*(1.-smoothstep(.78,.847,key));
	float flash=smoothstep(.969,.995,key);
	float iron=(.18*band+.43*polish+.29*flash+.19*edge+.225*sky)*(1.-rough*.68);
	float mail=(.044+.19*smoothstep(.56,.94,key)+.15*edge+.082*sky)*(1.+pit);
	float hide=(.083*smoothstep(.54,.91,key)+.184*smoothstep(.88,.985,key)+.088*edge+.044*sky)*(1.-rough+.36*pit);
	float timber=(.013+.062*smoothstep(.71,.95,key))*(1.+.8*pit);
	float soft=1.-clamp(dot(m,vec4(1.)),0.,1.);
	float weave=(.010+.039*edge)*soft;
	float fleece=(.033+.206*edge+.088*(1.-smoothstep(.09,.62,d)))*(1.+pit*.85);
	vec3 steel_tint=sun_source ? vec3(.59,.83,1.19) : vec3(.96,.97,1.);
	vec3 shine=steel_tint*mix(iron,mail,data.w)*m.x;
	shine+=vec3(1.,.72,.44)*hide*m.y+vec3(1.,.78,.53)*timber*m.z;
	shine+=vec3(1.,.91,.73)*(weave+fleece*m.w);
	float contact=mix(lit,smoothstep(-.72,.12,d),m.w*.9);
	vec3 bounce=shine*radiance*visibility*contact*paper*(sun_source ? 1. : 1.36)/PI;
	return mix(previous,bounce,cover);
}
float surface_fill(vec3 n,vec3 l,vec4 m,vec4 data){
	float d=dot(n,l);
	float soft=1.-clamp(dot(m,vec4(1.)),0.,1.);
	float result=1.+soft*(.37-.39*smoothstep(-.22,.55,d));
	result+=m.w*(.29-.24*smoothstep(-.45,.64,d));
	result-=m.x*(.18-.11*smoothstep(.1,.77,d));
	result+=data.z*(.087+.28*m.w+.24*m.z);
	return mix(1.,result,data.x);
}

// Optional two-tone shadow proof. Paper stays in rest space like the material scans.
uniform sampler2D paper_fibre : repeat_enable,filter_linear_mipmap;
uniform bool proof_ink=false;
vec3 ink_proof(vec3 dye,vec3 p,vec3 wp,vec3 wn,vec4 key_def,float cover,vec4 m){
	if(!proof_ink || cover<.001)return dye;
	vec2 grain=texture(paper_fibre,vec2(p.x+.56*p.z,p.y-.32*p.z)*.32).rg-vec2(.4937,.4981);
	vec3 key=key_def.xyz-wp*key_def.w;
	float d=dot(wn,key*inversesqrt(max(.00001,dot(key,key))));
	float fibre=clamp(dot(grain,vec2(215.,203.)),-1.,1.);
	float cut=d+.092*fibre;
	float half_tone=smoothstep(-.095,.075,cut);
	float light_tone=smoothstep(.43,.58,cut);
	float dark=smoothstep(.006,.04,dot(dye,vec3(.27,.64,.09)));
	float value=.64+.34*half_tone+.27*light_tone+.046*fibre;
	value=mix(value,1.,.28*key_def.w);
	return dye*mix(1.,value,cover*dark*(1.-.55*m.x));
}
