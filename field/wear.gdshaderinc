// Координаты позы привязки — отпечаток движется вместе с тканью.
varying vec3 rest_p;
uniform vec3 fit = vec3(.8,1.4,0.);
uniform vec4 condition = vec4(0.); // рана, грязь, перевязка, брызги
uniform sampler2D stamp : filter_linear_mipmap,repeat_disable;
uniform int kit = 0;
uniform float hem_wear=0.;
uniform float baldric=0.;
uniform vec3 boot_mud = vec3(0.);
float imprint(vec2 p) {
	return texture(stamp,clamp(.5+p,.002,.998)).a;
}
#include "res://sable/cut.gdshaderinc"
vec3 wear(vec3 base, vec3 r, float face_mask) {
	float k=max(.37,fit.y-fit.x);
	vec3 p=vec3(r.x/k,(r.y-fit.x)/k,(r.z-fit.z)/k);
	vec2 uv=p.xy;
	float bright=dot(base,vec3(.26,.64,.10));
	float front=smoothstep(-.06,.08,p.z);
	if ((kit>0 && kit!=2) || baldric>.0) {
		float slope=baldric>0. ? -1. : (kit==1 ? 1. : -1.);
		float strap=abs(p.x*slope-.67*p.y+.323);
		if (baldric>0.) strap=abs(p.x*slope-.63*p.y+.31);
		float edge=(1.-smoothstep(.043,.052,strap))*smoothstep(.18,.27,p.y)*(1.-smoothstep(.71,.782,p.y));
		edge*=1.-smoothstep(.279,.33,abs(p.x));
		vec3 hide=mix(vec3(.156,.065,.028),vec3(.029,.013,.008),smoothstep(.031,.039,strap));
		float stud=smoothstep(.86,.99,cos(p.y*52.))*(1.-smoothstep(.007,.012,strap));
		hide=mix(hide,vec3(.46,.29,.098),stud);
		float thread=smoothstep(.79,.96,cos(p.y*94.))*(1.-smoothstep(.002,.006,abs(strap-.03)));
		hide=mix(hide,vec3(.51,.28,.112),thread*.57);
		float tongue=1.-smoothstep(.024,.03,abs(p.y-.38));
		hide=mix(hide,vec3(.38,.216,.072),tongue*smoothstep(.019,.023,max(abs(p.y-.38),strap*.7)));
		base=mix(base,hide*(.48+min(1.03,bright*4.)),edge);
	}
	if (hem_wear>0.) {
		float h=r.y/max(.25,fit.x);
		float fray=sin(p.x*34.+p.z*39.)+.37*sin(61.*p.x-53.*p.z+1.6);
		float lower=1.-smoothstep(.24,.57,h+.064*fray);
		float fleck=imprint(vec2(fract(1.74*p.x+1.21*p.z)-.5,fract(2.2*h+.071*fray)-.5));
		float dust=clamp(lower*(.48+.38*fleck+.14*fray)+.24*fleck*(1.-smoothstep(.52,.79,h)),0.,1.);
		vec3 earth=mix(vec3(.073,.035,.017),vec3(.219,.123,.062),smoothstep(.01,.21,bright));
		base=mix(base,earth*(.61+bright*.78),dust*hem_wear);
	}
	// Прилипает к ткани в позе привязки, по отдельности на каждой ноге.
	if (boot_mud.x+boot_mud.y>.0 && r.y < fit.x && face_mask<.05) {
		float dirt = mix(boot_mud.y,boot_mud.x,smoothstep(-.045,.045,r.x));
		float h = r.y/max(.35,fit.x);
		vec2 lay = vec2(r.x+.56*r.z,r.y+.33*r.z);
		float stain = imprint(fract(lay*vec2(2.7,2.15))-.5);
		float spatter = imprint(fract(lay*vec2(8.4,5.3)+.15)-.5);
		float hem = .59*dirt+.15*stain+.13*spatter;
		float coat = (1.-smoothstep(hem-.095,hem+.05,h))*(.60+.37*stain);
		coat += .84*spatter*stain*(1.-smoothstep(hem+.08,hem+.29,h));
		vec3 earth = mix(vec3(.155,.074,.030),vec3(.048,.022,.011),boot_mud.z);
		earth *= .55+min(1.08,bright*4.7);
		base = mix(base,earth,clamp(coat*smoothstep(.0,.27,dirt),0.,.94));
	}
	if (condition.y>.0) {
		float low=1.-smoothstep(.21,.57,r.y/fit.x);
		float scuff=imprint(vec2((abs(p.x)-.17)*2.65,(r.y/fit.x-.49)*2.28));
		float elbow=imprint(vec2((abs(p.x)-.73)*2.45,(p.y-.69)*3.1));
		float dust=max(low*.84,max(scuff,elbow)) * condition.y;
		base=mix(base,vec3(.145,.076,.029)*(.31+bright*4.4),dust*.86);
	}
	if (condition.x+condition.w>.0) {
		float power=abs(wound0.w)>.001 ? 0. : condition.x;
		float shoulder=imprint((uv-vec2(-.18,.56))/vec2(.63,.67));
		float side=imprint((uv-vec2(.18,.27))/vec2(-.59,.78));
		float slit=1.-smoothstep(.014,.028,abs(p.y-.565-.54*(p.x+.18)));
		slit*=1.-smoothstep(.094,.16,abs(p.x+.18));
		float dry=smoothstep(.22,.62,power);
		float drop=imprint((uv-vec2(.08,1.035))/vec2(-.176,.214))*face_mask;
		float sleeve=imprint(vec2((p.x+.54)*2.71,(p.y-.625)*3.24));
		float bleed=(shoulder*.91+slit)*dry*mix(.36,1.,front);
		bleed+=side*smoothstep(.53,1.,power);
		float mist=max(condition.w,.84*dry);
		bleed=max(bleed,max(drop*.84,sleeve)*mist);
		float line=1.-smoothstep(.012,.06,bright);
		vec3 madder=mix(vec3(.235,.009,.005),vec3(.077,.002,.002),.36+line*.64);
		madder*=.66+min(1.25,bright*5.);
		base=mix(base,madder,min(.96,bleed));
		base*=1.-.73*slit*dry*front;
		if (condition.z>.0) {
			float h=p.x+.414+.06*(p.y-.6);
			float band=1.-smoothstep(.074,.086,abs(h));
			band*=smoothstep(.4,.51,p.y)*(1.-smoothstep(.84,.9,p.y));
			float fold=smoothstep(.71,.91,fract((h+p.z*.077)*21.));
			vec3 linen=vec3(.56,.44,.28)*(.52+min(.9,bright*3.))*(1.-fold*.52);
			base=mix(base,mix(linen,madder,sleeve*.45),band);
		}
	}
	if (abs(wound0.w)>.001) {
		base=incision(base,r,wound2,.73);
		base=incision(base,r,wound1,.45);
		base=incision(base,r,wound0,.08);
	}
	return base;
}
// В тени немного шире полутон кожи. Нет свечения в полной темноте.
float skin_light(float old_value,float incidence,float mask) {
	float soft=.27+.35*smoothstep(-.62,.24,incidence)+.29*smoothstep(.18,.72,incidence);
	return mix(old_value,soft,mask*.73);
}
