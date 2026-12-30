// Мягко соединяем соседние потёки. Координаты учитывают сдвиг у шестов палатки.
uniform vec2 nearby[8];
uniform int count = 0;
uniform float spacing = 0.;
// x — расстояние до кромки, y — только один слой краски на стыке.
vec2 oil_shape(vec2 p, vec2 rel){
	float own=1.;
	float r2=dot(rel,rel);
	vec2 q=rel+.105*vec2(sin(p.y*5.7+.75*sin(8.3*p.x)),sin(p.x*4.9+sin(p.y*3.8)));
	float fill=pow(max(.0,.82-dot(q,q)),2.);
	for(int i=0;i<count;i++){
		vec2 other=rel-nearby[i];
		float d=dot(other,other);
		if(d<r2 || (d==r2 && dot(nearby[i],vec2(.31,1.))<0.)) own=0.;
		vec2 q2=q-nearby[i];
		fill+=pow(max(.0,.82-dot(q2,q2)),2.);
	}
	float ripple=.074*sin(dot(p,vec2(11.,8.))+.84*sin(p.y*17.));
	ripple+=.051*sin(p.y*20.3-p.x*15.1)+.022*sin(dot(p,vec2(58.,31.)));
	return vec2(fill-.304+ripple,own);
}
