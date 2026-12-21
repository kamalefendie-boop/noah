shader_type spatial;
render_mode specular_disabled;
#include "res://quill/rim.gdshaderinc"
#include "res://burin/surface.gdshaderinc"
#include "res://foundry/surfaces.gdshaderinc"
#include "res://mezzotint/plate.gdshaderinc"
#include "res://field/wear.gdshaderinc"
#include "res://engraving/detail.gdshaderinc"
#include "res://engraving/accents.gdshaderinc"
#include "res://engraving/editions.gdshaderinc"
varying float polish_filter;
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
varying float ring_zone;
float ramp(float a,float b,float x){return smoothstep(a,b,x);}
float span(float x,float a,float b,float f){return ramp(a-f,a,x)*(1.-ramp(b,b+f,x));}
#include "res://shaders/fabric_uniforms.gdshaderinc"
void vertex(){
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}
rest_p=CUSTOM1.xyz;pos=CUSTOM0.xyz;}
#include "res://pigment81/swatch.gdshaderinc"
#include "res://pigment81/head_light.gdshaderinc"
void fragment(){
	vec3 raw,mid,broad;
	colour_scales(UV,raw,mid,broad);
	float b=paper_value(broad);
	float x=abs(pos.x),h=pos.y;
	vec3 q=pos-skull;
	portrait=span(q.y,bounds.x,bounds.y,.018)*ramp(bounds.z-.033,bounds.z,q.z)*(1.-ramp(bounds.w-.01,bounds.w+.02,x));
	float cap=ramp(bounds.y-.014,bounds.y+.017,q.y)*(1.-ramp(.128,.205,x));
	float crown=ramp(-.014,.036,q.y)*(1.-ramp(.122,.19,x))*(1.-portrait);
	float hair_area=0.;
	if(profile==1 || profile==3 || profile==4) hair_area=crown;
	if(profile==4) hair_area=max(hair_area,span(h,1.276,1.529,.034)*span(x,.068,.196,.048)*ramp(.28,.55,(broad.g-broad.b)/max(.015,b))*(1.-portrait));
	if(profile==8) hair_area=span(q.y,-.086,.034,.023)*(1.-ramp(.071,.111,x))*ramp(.039,.112,q.z)*(1.-ramp(.056,.16,b));
	// Области материала управляют отражением, без замены цвета формы.
	float iron=0.,hide=0.,nap=0.;
	ring_zone=0.;
	if(profile==2){
		float red=(broad.r-broad.g)/max(.015,b);
		hide=span(h,.735,1.34,.046)*(1.-ramp(.211,.266,x))*ramp(.225,.56,red)*(1.-ramp(.114,.242,b));
	}else if(profile==5){
		float cuirass=span(h,.699,1.56,.034)*(1.-ramp(.184,.248,x));
		float arms=span(x,.188,.374,.055)*span(h,1.344,1.552,.045);
		float bracer=span(x,.495,.673,.025)*span(h,1.309,1.507,.04);
		iron=max(max(crown,cap),max(max(arms,bracer),cuirass*ramp(.907,1.054,h)));
		iron*=1.-.57*ramp(.32,.89,(broad.r-broad.g)/max(.015,b));
		hide=max(span(h,.11,.52,.06),span(h,.856,.968,.022))*(1.-iron);
	}else if(profile==6){
		float mail=span(h,1.29,1.571,.065)*(1.-ramp(.223,.357,x));
		iron=max(cap,mail*.64);
		ring_zone=mail*(1.-cap)*(1.-portrait);
	}else if(profile==7){
		iron=max(cap,span(pos.x,.175,.355,.027)*span(h,1.269,1.401,.043)*.75);
		hide=span(h,.736,1.36,.037)*(1.-ramp(.192,.236,x))*(1.-iron);
	}else if(profile==8){
		hide=span(h,.792,1.523,.04)*span(x,.056,.241,.024);
	}else if(profile==9){
		iron=cap*(1.-ramp(.116,.147,x));
		hide=span(h,.752,1.099,.058)*(1.-ramp(.135,.195,x));
	}else if(profile==12){
		nap=span(h,1.086,1.414,.074)*(1.-ramp(.318,.462,x));
		iron=span(h,.648,1.137,.061)*(1.-ramp(.232,.313,x))*(1.-nap)*.71;
	}
	stock=vec3(iron,hide,nap)*(1.-portrait);
	float textile=(1.-stock.x)*(1.-.65*stock.y);
	float edge=1.-smoothstep(.085,.32,dot(NORMAL,VIEW));
	polish_filter=smoothstep(.08,.55,length(fwidth(NORMAL)));
	float pen=seam_ink(UV);
	ALBEDO=mix(raw,mid,.52+.21*polish_filter)*(1.-.43*edge);
	ALBEDO=carve_detail(ALBEDO,rest_p,fit,mid,broad,pen,portrait,hair_area,textile,NORMAL,VIEW);
	vec3 response;
	ALBEDO=print_accents(ALBEDO,mid,broad,rest_p,pen,edge,stock,hair_area,portrait,ring_zone,response);
	accent_response=response;
	if(print_mode!=0){
		vec3 place=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		ALBEDO=folio_color(ALBEDO,mid,broad,NORMAL,VIEW,place,mat3(INV_VIEW_MATRIX)*NORMAL,pen,response.z);
	}
	if (engraved>0.) {
		ALBEDO=wear(ALBEDO,rest_p,portrait);
		float line_mask = pen*(1.-.19*polish_filter);
		ALBEDO *= 1.-engraved*line_mask;
	}
	vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 world_n=mat3(INV_VIEW_MATRIX)*NORMAL;
	float local_contact=palm_occlusion(world_p);
	local_contact=max(local_contact,belt_occlusion(rest_p-vec3(0.,fit.x,fit.z)));
	local_contact=max(local_contact,.71*(1.-smoothstep(.008,.083,rest_p.y)));
	ALBEDO=plate_print(ALBEDO,world_p,world_n,stock,portrait,local_contact);
	fibre_weights=vec4(0.);
	finish_data=vec4(0.);
	if(tactile && print_mode==1){
		float mail=ring_zone;
		float steel_mask=max(stock.x,accent_id==4 ? accent_response.y : 0.);
		float strength=(1.-max(portrait,hair_area));
		float trim=1.-smoothstep(.35,.52,abs(rest_p.x));
		if(profile!=5)strength*=trim;
		if(profile>=9)strength*=max(1.-smoothstep(.16,.27,abs(rest_p.x)),stock.z);
		fibre_weights=material_zones(vec4(steel_mask,stock.y,0.,stock.z));
		strength*=1.-.94*max(pen,accent_response.z);
		finish_data=read_surface(rest_p,fibre_weights,clamp(strength,0.,1.),mail);
		ALBEDO=surface_dye(ALBEDO,fibre_weights,finish_data);
		ALBEDO=ink_proof(ALBEDO,rest_p,world_p,world_n,plate_key,finish_data.x,fibre_weights);
	}
	head_light=vec2(1.);
	if(compact_colour){
		ALBEDO=head_tone(ALBEDO,rest_p,fit.y,mid,broad,hair_area,stock.x,(profile==11 || profile==12 ? 1. : 0.),head_light);
	}
	ROUGHNESS = 1.;
	EMISSION+=accent(ALBEDO,NORMAL,VIEW);
}
void light(){
	if(print_mode!=0){
		DIFFUSE_LIGHT+=surface_fill(NORMAL,LIGHT,fibre_weights,finish_data)*folio_light(NORMAL,LIGHT,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL);
		vec3 before_gloss=folio_shine(NORMAL,VIEW,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION,stock);
		SPECULAR_LIGHT+=head_light.y*surface_light(NORMAL,VIEW,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL,before_gloss,fibre_weights,finish_data);
		SPECULAR_LIGHT+=head_light.x*grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO)*(print_mode==1 ? .54 : 1.15);
	}else{
		SPECULAR_LIGHT+=(1.-.68*polish_filter)*material_gloss(relief_spec(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL,portrait,ring_zone),NORMAL,VIEW,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION);
		SPECULAR_LIGHT+=head_light.x*(1.-.60*polish_filter)*grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
		float n=dot(NORMAL,LIGHT);
		float sun=smoothstep(.35,.61,n);
		float value=(.054+.40*smoothstep(-.19,.075,n)+.57*sun);
		value=skin_light(value,n,portrait);
		value=mix(value,.16+.83*smoothstep(-.45,.78,n),polish_filter*.58*(1.-portrait));
		value=relief_diffuse(value,n,LIGHT_IS_DIRECTIONAL,portrait,stock.x);
		value=face_bounce(value,n,LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*value/PI;
	}
}
