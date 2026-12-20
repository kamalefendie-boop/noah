shader_type spatial;
render_mode specular_disabled;
#include "res://quill/rim.gdshaderinc"
#include "res://burin/surface.gdshaderinc"
#include "res://mezzotint/plate.gdshaderinc"
#include "res://field/wear.gdshaderinc"
uniform float engraved = 0.;
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic;
uniform int profile;
uniform vec3 skull;
uniform vec4 bounds;
uniform vec3 head;
uniform float gain;
uniform float complexion;
uniform float ink;
uniform bool wrist_band;
varying vec3 pos;
varying float portrait;
float L(vec3 c){return dot(c,vec3(.26,.64,.10));}
float ramp(float a,float b,float x){return smoothstep(a,b,x);}
float span(float x,float a,float b,float f){return ramp(a-f,a,x)*(1.-ramp(b,b+f,x));}
vec3 dye(vec3 dark,vec3 lit,float b){
	return mix(dark,lit,ramp(.021,.173,b))*(.60+.4*ramp(.008,.042,b)+.35*ramp(.192,.35,b));
}
vec3 steel(float b,float rust){
	vec3 iron = dye(vec3(.034,.033,.036),vec3(.178,.174,.17),b);
	vec3 patina = dye(vec3(.074,.032,.019),vec3(.225,.117,.066),b);
	return mix(iron,patina,rust);
}
#include "res://shaders/fabric_uniforms.gdshaderinc"
void vertex(){
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}
rest_p=CUSTOM1.xyz;pos=CUSTOM0.xyz;}
void fragment(){
	vec3 raw=texture(pigment,UV,.03).rgb;
	vec3 mid=texture(pigment,UV,.58).rgb;
	vec3 broad=texture(pigment,UV,1.94).rgb;
	float y=L(mid), d=L(raw), b=L(broad);
	float stroke=ramp(.16,.56,1.-d/max(.008,y));
	float groove=ramp(.155,.56,1.-y/max(.011,b));
	float red=(broad.r-broad.g)/max(.015,b);
	float yellow=(broad.g-broad.b)/max(.015,b);
	float rust=ramp(.32,.89,red);
	float v=y*gain;
	float tone=.032+.104*ramp(.032,.087,v)+.205*ramp(.145,.28,v);
	vec3 paint=mix(mid,raw,.3264)*mix(gain,tone/max(.011,y),.64);
	float x=abs(pos.x), h=pos.y, z=pos.z;
	vec3 q=pos-skull;
	float face=span(q.y,bounds.x,bounds.y,.018)*ramp(bounds.z-.033,bounds.z,q.z)*(1.-ramp(bounds.w-.01,bounds.w+.02,x));
	float cap=ramp(bounds.y-.014,bounds.y+.017,q.y)*(1.-ramp(.128,.205,x));
	float crown=ramp(-.014,.036,q.y)*(1.-ramp(.122,.19,x))*(1.-face);
	float fabric=0.;
	float iron=0.,hide=0.,nap=0.;
	vec3 shade=paint;
	float cloth_accent=0.;
	float mix_strength=.78;
	if(profile==0){
		// Сливовый платок, землистый холст, тёмная кровь на фартуке.
		float scarf=crown*(1.-ramp(-.036,.09,yellow))*ramp(.012,.104,broad.r-broad.g);
		float apron=span(h,.23,1.262,.07)*(1.-ramp(.19,.273,x))*ramp(.015,.103,z);
		fabric=max(apron,span(h,.17,1.312,.04)*(1.-ramp(.318,.428,x)));
		shade=dye(vec3(.055,.042,.036),vec3(.204,.155,.114),b);
		shade=mix(shade,dye(vec3(.11,.057,.033),vec3(.33,.198,.115),b),apron);
		shade=mix(shade,vec3(.082,.017,.012)*(.52+1.45*ramp(.006,.107,b)),apron*ramp(.77,1.43,red));
		shade=mix(shade,dye(vec3(.052,.014,.026),vec3(.175,.042,.065),b),scarf);
		fabric=max(fabric,scarf);
		cloth_accent=scarf;
	}else if(profile==1){
		// Тёмный зелёный бархат, узорная кайма и полоса на правой манжете.
		float hem=span(h,.124,1.357,.048);
		float trim=ramp(.12,.39,red)*ramp(.13,.38,yellow);
		float lace=ramp(1.16,1.244,h)*(1.-ramp(.109,.162,x))*ramp(.095,.192,b);
		float sleeve=span(x,.165,.538,.034)*span(h,1.18,1.345,.055);
		fabric=max(hem*(1.-ramp(.335,.396,x)),sleeve)*(1.-lace);
		shade=dye(vec3(.016,.036,.026),vec3(.066,.123,.068),b);
		shade=mix(shade,dye(vec3(.056,.019,.012),vec3(.157,.057,.025),b),trim);
		shade=mix(shade,vec3(.318,.177,.051),trim*ramp(.033,.151,y));
		float ribbon=span(-pos.x,.53,.566,.004)*span(h,1.20,1.36,.02);
		shade=mix(shade,vec3(.169,.02,.014)*(.62+ramp(.014,.128,b)),ribbon);
		fabric=max(fabric,ribbon);
		cloth_accent=trim;
	}else if(profile==2){
		// Жилет из рыжей кожи, выгоревшая юбка, грубая косынка.
		float skirt=span(h,.148,.795,.045);
		float vest=span(h,.735,1.34,.046)*(1.-ramp(.211,.266,x))*ramp(.225,.56,red)*(1.-ramp(.114,.242,b));
		float wrap=crown*ramp(.039,.113,b);
		shade=dye(vec3(.127,.08,.057),vec3(.377,.275,.186),b);
		shade=mix(shade,dye(vec3(.079,.027,.014),vec3(.233,.092,.035),b),vest);
		shade=mix(shade,dye(vec3(.131,.091,.057),vec3(.286,.22,.153),b),wrap);
		hide=vest;
		fabric=max(max(skirt,vest),wrap);
		cloth_accent=wrap;
	}else if(profile==3){
		// Косы, лиф, полотняные рукава и заштопанная юбка.
		float braid=max(crown,span(x,.064,.194,.042)*span(h,.79,1.416,.025)*ramp(.081,.133,z))*(1.-ramp(.038,.077,b));
		float dress=span(h,.284,1.09,.034)*(1.-ramp(.286,.347,x));
		float blouse=span(x,.19,.386,.029)*span(h,1.13,1.286,.024)*ramp(.104,.219,b);
		shade=dye(vec3(.077,.045,.035),vec3(.243,.161,.108),b);
		shade=mix(shade,shade*vec3(.62,.54,.57),span(h,.844,1.089,.044));
		shade=mix(shade,dye(vec3(.147,.097,.069),vec3(.448,.348,.227),b),blouse);
		shade=mix(shade,dye(vec3(.021,.011,.01),vec3(.117,.045,.022),b),braid);
		fabric=max(braid,max(blouse,dress));
		cloth_accent=braid;
	}else if(profile==4){
		// Золотистые локоны, пепельный лён и тёмные прорези рукавов.
		float locks=max(crown,span(h,1.276,1.529,.034)*span(x,.068,.196,.048)*ramp(.28,.55,yellow))*(1.-face);
		float skirt=span(h,.165,.898,.058);
		float corset=span(h,.892,1.181,.04)*(1.-ramp(.146,.203,x));
		float sleeves=span(h,1.231,1.406,.034)*span(x,.198,.417,.036);
		shade=dye(vec3(.109,.074,.059),vec3(.306,.229,.171),b);
		shade=mix(shade,shade*vec3(.74,.656,.59),corset);
		shade=mix(shade,vec3(.042,.04,.046),sleeves*(1.-ramp(.035,.112,b)));
		shade=mix(shade,dye(vec3(.129,.074,.034),vec3(.351,.228,.122),b),locks);
		fabric=max(max(skirt,corset),max(sleeves,locks));
		cloth_accent=locks;
	}else if(profile==5){
		// Холодная сталь, потёртые кромки и ржавчина без зеркального блеска.
		float cuirass=span(h,.699,1.56,.034)*(1.-ramp(.184,.248,x));
		float arms=span(x,.188,.374,.055)*span(h,1.344,1.552,.045);
		float bracer=span(x,.495,.673,.025)*span(h,1.309,1.507,.04);
		fabric=max(max(cuirass,arms),max(max(bracer,cap),crown));
		iron=max(max(crown,cap),max(max(arms,bracer),cuirass*ramp(.907,1.054,h)));
		iron*=1.-.57*rust;
		hide=max(span(h,.11,.52,.06),span(h,.856,.968,.022))*(1.-iron);
		shade=steel(b,rust);
		shade+=vec3(.113,.102,.085)*ramp(.102,.233,y)*ramp(.08,.33,y-b);
		cloth_accent=ramp(.09,.19,y);
	}else if(profile==6){
		float mail=span(h,1.29,1.571,.065)*(1.-ramp(.223,.357,x));
		float quilt=span(h,.549,1.343,.03)*(1.-ramp(.211,.284,x));
		shade=dye(vec3(.103,.073,.048),vec3(.334,.231,.142),b);
		shade=mix(shade,steel(b,.44)*.67,mail);
		shade=mix(shade,steel(b,rust),cap);
		iron=max(cap,mail*.64);
		fabric=max(max(quilt,mail),cap);
		cloth_accent=cap;
	}else if(profile==7){
		float jerkin=span(h,.736,1.36,.037)*(1.-ramp(.192,.236,x));
		float pad=span(pos.x,.175,.355,.027)*span(h,1.269,1.401,.043);
		float sleeve=span(x,.238,.46,.05)*span(h,1.20,1.412,.023);
		shade=dye(vec3(.067,.02,.013),vec3(.219,.075,.031),b);
		shade=mix(shade,dye(vec3(.13,.102,.079),vec3(.342,.262,.178),b),sleeve*(1.-pad));
		shade=mix(shade,steel(b,rust*.83)*.78,cap);
		shade=mix(shade,steel(b,.61),pad*.67);
		iron=max(cap,pad*.75);
		hide=jerkin*(1.-iron);
		fabric=max(max(jerkin,sleeve),max(pad,cap));
		cloth_accent=cap;
	}else if(profile==8){
		float vest=span(h,.792,1.523,.04)*span(x,.056,.241,.024);
		float sash=span(h,.808,.983,.018)*(1.-ramp(.176,.231,x));
		float legs=span(h,.148,.802,.062)*(1.-ramp(.156,.219,x))*(1.-ramp(.104,.213,b));
		shade=dye(vec3(.06,.048,.038),vec3(.154,.117,.082),b);
		shade=mix(shade,dye(vec3(.041,.025,.02),vec3(.178,.082,.042),b),vest);
		shade=mix(shade,dye(vec3(.111,.07,.029),vec3(.332,.207,.079),b),sash);
		shade=mix(shade,dye(vec3(.064,.051,.039),vec3(.215,.155,.088),b),cap);
		hide=vest;
		fabric=max(max(legs,vest),max(sash,cap));
	}else if(profile==9){
		float helmet=cap*(1.-ramp(.116,.147,x));
		float waist=span(h,.414,.737,.046)*(1.-ramp(.168,.239,x));
		float chest=span(h,.752,1.099,.058)*(1.-ramp(.135,.195,x));
		shade=dye(vec3(.083,.053,.033),vec3(.241,.153,.083),b);
		shade=mix(shade,vec3(.168,.032,.017),waist*ramp(.65,1.21,red));
		shade=mix(shade,dye(vec3(.089,.069,.038),vec3(.218,.187,.097),b),chest);
		shade=mix(shade,steel(b,rust),helmet);
		iron=helmet;
		hide=chest;
		fabric=max(max(waist,chest),helmet);
		cloth_accent=helmet;
	}else if(profile==10){
		float hood=max(cap,ramp(.001,.139,q.y)*(1.-ramp(.101,.139,x)))*(1.-face);
		float rags=span(h,.45,.723,.034)*(1.-ramp(.17,.226,x));
		float cloak=span(h,.959,1.226,.038)*(1.-ramp(.244,.337,x));
		shade=dye(vec3(.094,.069,.042),vec3(.323,.233,.137),b);
		shade=mix(shade,dye(vec3(.084,.071,.048),vec3(.258,.224,.155),b),hood);
		fabric=max(hood,max(rags,cloak));
		cloth_accent=hood;
	}else if(profile==11){
		float pack=(1.-ramp(.012,.107,z))*ramp(.686,.91,h);
		float rag=span(h,.364,.708,.046)*(1.-ramp(.17,.234,x));
		float crimson=pack*ramp(.68,1.27,red)*ramp(.067,.145,b);
		shade=dye(vec3(.089,.063,.034),vec3(.228,.157,.089),b);
		shade=mix(shade,dye(vec3(.052,.022,.012),vec3(.22,.11,.047),b),pack);
		shade=mix(shade,vec3(.246,.031,.029)*(.6+ramp(.061,.232,b)),crimson);
		fabric=max(rag,pack);
		cloth_accent=crimson;
	}else{
		float fur=span(h,1.086,1.414,.074)*(1.-ramp(.318,.462,x));
		float plate=span(h,.648,1.137,.061)*(1.-ramp(.232,.313,x));
		float rim=length(vec2(q.x,(q.z-.095)*1.12));
		float diadem=span(q.y,.157,.32,.028)*span(rim,.083,.138,.022);
		diadem*=1.-ramp(.098,.234,b);
		float flag=span(h,.315,.704,.037)*ramp(.62,1.21,red)*(1.-ramp(.221,.314,x));
		shade=dye(vec3(.044,.039,.033),vec3(.165,.147,.116),b);
		shade=mix(shade,steel(b,.39+.61*rust),plate);
		shade=mix(shade,dye(vec3(.115,.062,.026),vec3(.402,.241,.076),b),diadem);
		shade=mix(shade,vec3(.174,.025,.018)*(.6+ramp(.016,.128,b)),flag);
		nap=fur;
		iron=plate*(1.-fur)*.71;
		fabric=max(max(fur,plate),max(diadem,flag));
		cloth_accent=max(flag,diadem);
	}
	float fold=.81+.26*ramp(.53,1.26,y/max(.012,b));
	paint=mix(paint,mix(shade*fold,mid,.115),fabric*mix(mix_strength,.92,cloth_accent));
	float mark=mix(stroke,max(groove*.83,stroke*.49),fabric);
	float cut=max(.81*stroke,ramp(.24,.69,1.-d/max(.033,b)));
	vec3 skin=dye(vec3(.085,.042,.024),vec3(.369,.237,.153),y);
	if(profile>=9){
		skin=dye(vec3(.071,.048,.029),vec3(.253,.191,.102),y);
		skin=mix(skin,mid,rust*.62);
	}
	vec3 flesh=mix(skin,mix(raw,mid,.38),.58)*complexion;
	if(profile==3 || profile==7 || profile==2){flesh*=vec3(1.07,.93,.88);}
	if(profile==4){flesh*=vec3(1.05,.99,.94);}
	if(profile==11){flesh*=vec3(.89,.89,.84);}
	flesh *= .61+.4*ramp(.008,.065,d);
	paint=mix(paint,flesh,face);
	portrait=face;
	paint*=1.-(engraved>0. ? 0. : ink)*mix(mark,cut,face);
	if(wrist_band){
		paint=mix(paint,COLOR.rgb*(1.-.74*stroke),COLOR.a*ramp(.009,.032,y));
	}
	// Цвет ткани в границах конкретного кроя, маска лица выше приоритетом.
	if(kit>0) {
		float textile=fabric;
		if(profile==5) textile=span(h,.53,.88,.02)*(1.-ramp(.235,.297,x));
		if(profile==6 || profile==7) textile*=1.-ramp(skull.y-.118,skull.y-.048,h);
		if(profile==9 || profile==10){
			// Надколенники и уши — та же кожа во всех трёх раскрасках.
			float rag=span(h,.574,.748,.019)*(1.-ramp(.147,.184,x));
			float hanging=span(h,.457,.593,.018)*(1.-ramp(.026,.068,x));
			float flap=span(h,.472,.671,.028)*(1.-ramp(-.142,-.081,z));
			textile=max(rag,max(hanging,flap));
		}
		if(profile==10) {
			float hood=crown*(1.-ramp(.112,.148,x));
			textile=max(textile,hood);
		}
		if(profile==11) textile=span(h,.53,.714,.028)*(1.-ramp(.14,.20,x));
		if(profile==3){
			textile=span(h,.215,1.08,.046)*(1.-ramp(.265,.345,x))*(1.-cloth_accent);
			float tie=max(span(h,1.118,1.146,.005),span(h,1.079,1.092,.005));
			vec3 curl=kit==3 ? vec3(.24,.124,.044) : (kit==1 ? vec3(.144,.049,.016) : vec3(.057,.025,.014));
			curl*=.42+.93*ramp(.002,.066,y);
			curl=mix(curl,vec3(.39,.21,.065),tie);
			paint=mix(paint,curl,cloth_accent*(1.-face)*.62);
		}
		vec3 hue=kit==1 ? vec3(.284,.047,.021) : (kit==2 ? vec3(.027,.109,.115) : vec3(.257,.155,.052));
		float stripe=span(h,fit.x*.774,fit.x*.805,.007);
		if(profile<5) stripe=span(h,.278,.303,.009);
		float trim=span(h,fit.x*.972,fit.x*1.064,.007);
		vec3 border=kit==3 ? vec3(.107,.025,.014) : vec3(.52,.319,.081);
		vec3 batch=mix(hue,border,max(stripe,trim));
		batch*=.30+.83*ramp(.016,.14,L(paint))+.36*ramp(.12,.34,L(paint));
		paint=mix(paint,batch,.68*textile*(1.-face)*(1.-ramp(.42,.51,x)));
	}
	stock=vec3(iron,hide,nap)*(1.-face);
	strokes=cut_lines(rest_p);
	paint=block_color(paint,stock);
	float edge=1.-ramp(.09,.33,dot(NORMAL,VIEW));
	ALBEDO=min(paint,vec3(.56,.44,.33))*(1.-.71*edge);
	if (engraved>0.) {
		ALBEDO=wear(ALBEDO,rest_p,portrait);
		float line_mask = 1.-texture(pigment,UV,-.12).a;
		ALBEDO *= 1.-engraved*line_mask;
	}
	vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 world_n=mat3(INV_VIEW_MATRIX)*NORMAL;
	float local_contact=palm_occlusion(world_p);
	local_contact=max(local_contact,belt_occlusion(rest_p-vec3(0.,fit.x,fit.z)));
	local_contact=max(local_contact,.71*(1.-smoothstep(.008,.083,rest_p.y)));
	ALBEDO=plate_print(ALBEDO,rest_p,world_p,world_n,stock,portrait,local_contact);
	ROUGHNESS = 1.;
	EMISSION+=accent(ALBEDO,NORMAL,VIEW);
}
void light(){
	SPECULAR_LIGHT+=glint(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION);
	SPECULAR_LIGHT+=grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
	float n=dot(NORMAL,LIGHT);
	float sun=smoothstep(.35,.61,n);
	float value=(.054+.40*smoothstep(-.19,.075,n)+.57*sun)*(plate_level>0. ? 1. : shadow_ink(n,strokes,stock,1.-portrait));
	value=skin_light(value,n,portrait);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*value/PI;
}
