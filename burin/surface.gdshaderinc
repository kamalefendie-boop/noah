// Рельеф в пространстве исходной сетки. Координаты не зависят от движения камеры.
// Три маски по порядку — сталь, дублёная кожа, ворс. Остальное матовое.
varying vec3 stock;
varying vec2 strokes;

// Площадь штриха внутри пикселя по обе стороны от стыка периодов.
// Когда шаг штрихов меньше двух пикселей, остаётся средняя плотность туши.
float ink_area(float x,float width){
	return floor(x)*2.*width+clamp(fract(x)-.5+width,0.,2.*width);
}
float incise(float phase,float width){
	float footprint=clamp(fwidth(phase)*1.13,.052,1.);
	float center=phase+.5;
	float coverage=(ink_area(center+footprint*.5,width)-ink_area(center-footprint*.5,width))/footprint;
	return mix(clamp(coverage,0.,1.),2.*width,smoothstep(.22,.51,footprint));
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

// Тон печати сохраняется под солнцем. От близкой лампы полутон шире,
// особенно на открытой коже. Цвет и дальность по-прежнему задаёт Light3D.
float relief_diffuse(float tone,float nl,bool distant,float skin_mask,float iron){
	if(distant) return tone*(1.+.12*skin_mask-.085*iron);
	float wrap=smoothstep(-.40-.26*skin_mask,.42,nl);
	float front=smoothstep(.04,.77,nl);
	float bounce=(.72*wrap+.62*front)*mix(1.0,1.31,skin_mask);
	return mix(tone,bounce,.83)*(1.-.18*iron);
}

// Мягкий рефлекс сукна, полоса на латунах и отдельные отблески колец.
// Тёмные штрихи защищены маской плотности краски.
vec3 relief_spec(vec3 n,vec3 v,vec3 l,vec3 pigment,vec3 m,vec3 energy,float fade,bool distant,float skin_mask,float rings){
	float nl=dot(n,l);
	float eye=max(dot(n,v),0.);
	float edge=1.-smoothstep(.08,.51,eye);
	vec3 half_dir=(v+l)*inversesqrt(max(.001,2.+2.*dot(v,l)));
	float shine=max(dot(n,half_dir),0.);
	float grey=dot(pigment,vec3(.25,.65,.1));
	float clear_ink=smoothstep(.006,.068,grey);
	float lit=smoothstep(-.15,.36,nl);
	float broad=smoothstep(.59,.87,shine);
	float plate=smoothstep(.82,.90,shine)+.96*smoothstep(.953,.99,shine);
	float roll=smoothstep(.54,.65,shine)*(1.-smoothstep(.69,.78,shine));
	float metal=(.081*roll+.255*plate+.18*edge)*m.x*(1.-rings);
	float chain=rings*(.033+.19*broad+.095*edge)*smoothstep(.018,.119,grey);
	float hide=(.044*broad+.083*smoothstep(.85,.98,shine)+.095*edge)*m.y;
	float cloth=1.-clamp(max(rings,m.x)+m.y+skin_mask,0.,1.);
	float wool=cloth*(.009+.035*m.z+(.043+.046*m.z)*edge);
	float cheek=skin_mask*(.015+.028*broad);
	vec3 gleam=mix(vec3(.92,.98,1.),vec3(.65,.85,1.08),float(distant))*(metal+chain);
	gleam+=vec3(1.,.61,.34)*hide+vec3(1.,.81,.61)*wool+vec3(1.,.67,.43)*cheek;
	if(!distant){
		gleam*=1.33;
		gleam+=vec3(1.,.83,.64)*(.059*cloth+.112*skin_mask+.037*m.y)*smoothstep(-.32,.56,nl);
	}
	return energy*fade*clear_ink*lit*gleam/PI;
}
