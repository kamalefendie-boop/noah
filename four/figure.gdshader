shader_type spatial;
render_mode specular_disabled;
#include "res://quill/rim.gdshaderinc"
#include "res://burin/surface.gdshaderinc"
#include "res://mezzotint/plate.gdshaderinc"
#include "res://field/wear.gdshaderinc"
uniform float engraved = 0.;
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D regions : filter_linear_mipmap,repeat_disable;
uniform int profile;
uniform bool hands;
uniform float skin;
uniform float cloth;
uniform float ink;
uniform vec3 head;
varying float face;

float lum(vec3 c){ return dot(c,vec3(.26,.64,.1)); }
#include "res://shaders/fabric_uniforms.gdshaderinc"
void vertex(){
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}
rest_p=CUSTOM1.xyz;}
void fragment(){
	vec3 z = texture(regions,UV).rgb;
	face = z.g;
	vec3 raw = texture(pigment,UV,.03).rgb;
	vec3 broad = texture(pigment,UV,.62).rgb;
	vec3 wide = texture(pigment,UV,1.63).rgb;
	float y = lum(broad);
	strokes=cut_lines(rest_p);
	stock=vec3(0.);
	float d = lum(raw);
	float stroke = smoothstep(.18,.60,1.-d/max(.011,y));
	float seam = smoothstep(.16,.55,1.-y/max(.014,lum(wide)));
	float red = (broad.r-broad.g)/max(.01,y);
	float gold = (broad.g-broad.b)/max(.01,y);
	float band = .027+.11*smoothstep(.044,.088,y)+.185*smoothstep(.165,.29,y);
	vec3 hue = mix(broad,raw,.29)/max(.01,y);
	vec3 dye = hue*mix(y,band,.68)*cloth;
	float detail = max(.85*stroke,.72*seam);
	vec3 flesh = vec3(.09,.043,.022)+vec3(.195,.112,.062)*smoothstep(.025,.119,y)+vec3(.128,.087,.05)*smoothstep(.16,.35,y);
	flesh = mix(flesh,mix(raw,broad,.31),.39);
	if(hands){
		dye = mix(flesh*skin,dye,.36);
		if(profile==1){ dye = mix(dye,broad,.32)*vec3(1.43,1.40,1.36); }
		if(profile==2 || profile==3){
			if(profile==3){ dye = mix(dye,vec3(.185,.106,.066)*(.55+smoothstep(.012,.065,y)),.88); }
			float leather = smoothstep(.18,.86,z.b);
			dye = mix(dye,vec3(.063,.041,.029)*(.45+1.1*smoothstep(.048,.36,y)),leather);
			dye *= 1.-.65*leather*(1.-leather)*3.;
		}
	} else {
		if(profile==0){
			// Кольчуга остаётся тёмной, с короткими бликами колец.
			float mail = z.b*(1.-z.r)*(1.-smoothstep(.36,.80,red));
			float vest=(1.-smoothstep(.24,.36,abs(rest_p.x)))*smoothstep(fit.x-.12,fit.x+.06,rest_p.y);
			stock.x=mail*.35;
			stock.z=vest*(1.-z.r)*(1.-smoothstep(.065,.17,lum(wide)))*(1.-face);
			stock.y=max(1.-smoothstep(.28,.65,rest_p.y),1.-smoothstep(.021,.116,abs(rest_p.y-fit.x)))*(1.-z.r);
			dye=mix(dye,vec3(.065,.037,.019)*(.39+smoothstep(.011,.091,lum(wide))),.61*stock.z);
			dye = mix(dye,vec3(.073,.058,.046)*(.5+1.6*smoothstep(.022,.19,y)),mail*.68);
			dye = mix(dye,flesh*.81,smoothstep(.66,1.12,red)*smoothstep(.09,.19,y)*.7);
			dye = mix(dye,flesh*.72,z.r*.88);
		}
		if(profile==1){
			// Небелёный холст, тёмная кожа жилета и седые бакенбарды.
			vec3 linen = vec3(.39,.28,.172)*(.36+.87*smoothstep(.065,.36,y));
			dye = mix(dye,linen,z.b*(1.-z.r)*smoothstep(.038,.13,y)*.67);
			vec3 grey = vec3(.29,.235,.174)*(.35+1.03*smoothstep(.023,.23,y));
			dye = mix(dye,grey,z.r*(1.-face)*.78);
			dye = mix(dye,flesh*.78,z.r*smoothstep(.14,.26,y));
		}
		if(profile==2){
			float plume = smoothstep(.51,1.,red);
			vec3 felt = mix(vec3(.045,.035,.026),vec3(.124,.022,.017),plume);
			dye = mix(dye,felt*(.46+1.04*smoothstep(.035,.22,y)),smoothstep(.46,.96,z.b));
			dye *= mix(vec3(1.),vec3(1.05,.78,.72),plume*(1.-z.r));
		}
		if(profile==3){
			float trousers = smoothstep(.02,.09,z.r)*(1.-smoothstep(.12,.20,z.r))*(1.-z.b);
			dye = mix(dye,vec3(.114,.093,.074)*(.49+.92*smoothstep(.012,.115,y)),trousers*.76);
			float scarf = z.b*(1.-z.r)*smoothstep(.38,.69,gold);
			dye = mix(dye,vec3(.445,.209,.042)*(.34+smoothstep(.028,.26,y)),scarf);
			dye = mix(dye,vec3(.046,.031,.021)*(.35+1.64*smoothstep(.008,.107,y)),smoothstep(.12,.95,z.r)*(1.-face));
		}
		vec3 natural = flesh*skin;
		natural = mix(natural,raw*skin,.19);
		if(profile>=2){ natural += vec3(.061,.041,.025)*smoothstep(.019,.1,d); }
		dye = mix(dye,natural,face);
		float beard = z.r * z.b;
		vec3 hair = vec3(.14,.10,.073);
		if(profile==0){
			hair = vec3(.105,.078,.060);
			beard *= .68;
		}
		if(profile==1){
			hair = vec3(.395,.32,.247);
			dye *= mix(vec3(1.),vec3(1.42,.82,.72),smoothstep(.58,1.,red)*(1.-z.r));
		}
		if(profile==2){
			beard *= 2.19*(1.-smoothstep(.46,.56,z.b));
			hair = vec3(.177,.137,.103);
		}
		if(profile==3){ beard *= .44*face; }
		dye = mix(dye,hair*(.33+1.28*smoothstep(.018,.22,d)),min(1.,beard)*.89);
	}
	if(profile==1 && COLOR.a<.99){
		dye = mix(dye,COLOR.rgb,COLOR.a);
	}
	if(!hands && profile!=0) stock.y=(1.-smoothstep(.02,.112,abs(rest_p.y-fit.x)))*(1.-face);
	dye=block_color(dye,stock);
	float cut = max(detail,face*smoothstep(.19,.63,1.-d/max(.04,lum(wide))));
	dye *= 1.-(engraved>0. ? 0. : cut)*mix(ink,.55,face);
	float edge = 1.-smoothstep(.085,.31,dot(NORMAL,VIEW));
	ALBEDO = clamp(dye,vec3(.008),vec3(.54,.41,.28))*(1.-.68*edge);
	if (engraved>0.) {
		ALBEDO=wear(ALBEDO,rest_p,face);
		float line_mask = 1.-texture(pigment,UV,-.12).a;
		ALBEDO *= 1.-engraved*line_mask;
	}
	vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 world_n=mat3(INV_VIEW_MATRIX)*NORMAL;
	// У кистей отдельная поверхность без CUSTOM1. Только локальная тень у рукояти.
	if(hands){
		float grip=1.-smoothstep(.017,.056,length(world_p-plate_palm.xyz));
		ALBEDO*=1.-.19*plate_contact*plate_palm.w*grip;
	} else {
		float local_contact=palm_occlusion(world_p);
		local_contact=max(local_contact,belt_occlusion(rest_p-vec3(0.,fit.x,fit.z)));
		local_contact=max(local_contact,.71*(1.-smoothstep(.008,.083,rest_p.y)));
		ALBEDO=plate_print(ALBEDO,rest_p,world_p,world_n,stock,face,local_contact);
	}
	ROUGHNESS = 1.;
	EMISSION+=accent(ALBEDO,NORMAL,VIEW);
}
void light(){
	SPECULAR_LIGHT+=glint(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION);
	SPECULAR_LIGHT+=grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
	float n = dot(NORMAL,LIGHT);
	float sun = smoothstep(.33,.62,n);
	float value = (.061+.37*smoothstep(-.16,.09,n)+.54*sun)*(plate_level>0. && !hands ? 1. : shadow_ink(n,strokes,stock,1.-face));
	value=skin_light(value,n,face);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*value*(1.-face*.09)/PI;
}
