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
uniform sampler2D regions : filter_linear_mipmap,repeat_disable;
uniform int profile;
uniform bool hands;
uniform float skin;
uniform float cloth;
uniform float ink;
uniform vec3 head;
varying float face;
varying float skin_zone;
varying float ring_zone;

#include "res://shaders/fabric_uniforms.gdshaderinc"
void vertex(){
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}
rest_p=CUSTOM1.xyz;}
#include "res://pigment81/swatch.gdshaderinc"
#include "res://pigment81/head_light.gdshaderinc"
void fragment(){
	vec3 raw,mid,broad;
	colour_scales(UV,raw,mid,broad);
	vec3 z=texture(regions,UV).rgb;
	face=hands ? 0. : z.g;
	skin_zone=hands ? (profile<2 ? 1. : 0.) : (profile==0 ? max(face,z.r) : face);
	ring_zone=0.;
	stock=vec3(0.);
	float hair_area=0.;
	if(!hands){
		stock.y=(1.-smoothstep(.02,.112,abs(rest_p.y-fit.x)))*(1.-face);
		float beard=z.r*z.b;
		if(profile==0){
			float red=(mid.r-mid.g)/max(.01,paper_value(mid));
			float mail=z.b*(1.-z.r)*(1.-smoothstep(.36,.80,red));
			float vest=(1.-smoothstep(.24,.36,abs(rest_p.x)))*smoothstep(fit.x-.12,fit.x+.06,rest_p.y);
			stock.x=mail*.35;
			ring_zone=mail*(1.-face);
			stock.z=vest*(1.-z.r)*(1.-smoothstep(.065,.17,paper_value(broad)))*(1.-face);
			stock.y=max(1.-smoothstep(.28,.65,rest_p.y),stock.y)*(1.-z.r);
			beard*=.68;
		}
		if(profile==2) beard*=2.19*(1.-smoothstep(.46,.56,z.b));
		if(profile==3) beard*=.44*face;
		hair_area=clamp(beard,0.,1.);
		if(profile==1 || profile==3) hair_area=max(hair_area,z.r*(1.-face)*smoothstep(fit.y-.14,fit.y,rest_p.y));
	}
	float textile=(1.-skin_zone)*(1.-.7*stock.y)*(1.-ring_zone);
	float edge=1.-smoothstep(.085,.32,dot(NORMAL,VIEW));
	polish_filter=smoothstep(.08,.55,length(fwidth(NORMAL)));
	float pen=seam_ink(UV);
	ALBEDO=mix(raw,mid,.52+.21*polish_filter)*(1.-.43*edge);
	if(!hands) ALBEDO=carve_detail(ALBEDO,rest_p,fit,mid,broad,pen,face,hair_area,textile,NORMAL,VIEW);
	vec3 response;
	ALBEDO=print_accents(ALBEDO,mid,broad,rest_p,pen,edge,stock,hair_area,skin_zone,ring_zone,response);
	accent_response=response;
	if(print_mode!=0){
		vec3 place=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		ALBEDO=folio_color(ALBEDO,mid,broad,NORMAL,VIEW,place,mat3(INV_VIEW_MATRIX)*NORMAL,pen,response.z);
	}
	if (engraved>0.) {
		ALBEDO=wear(ALBEDO,rest_p,face);
		float line_mask = pen*(1.-.19*polish_filter);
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
		ALBEDO=plate_print(ALBEDO,world_p,world_n,stock,face,local_contact);
	}
	fibre_weights=vec4(0.);
	finish_data=vec4(0.);
	if(tactile && print_mode==1){
		float mail=max(ring_zone,accent_id==3 ? accent_response.y : 0.);
		float strength=hands ? 0. : (1.-max(skin_zone,hair_area));
		strength*=1.-smoothstep(.51,.68,abs(rest_p.x));
		fibre_weights=material_zones(vec4(max(stock.x,mail),stock.y,0.,stock.z*(1.-mail)));
		strength*=1.-.94*max(pen,accent_response.z);
		finish_data=read_surface(rest_p,fibre_weights,clamp(strength,0.,1.),mail);
		ALBEDO=surface_dye(ALBEDO,fibre_weights,finish_data);
		ALBEDO=ink_proof(ALBEDO,rest_p,world_p,world_n,plate_key,finish_data.x,fibre_weights);
	}
	head_light=vec2(1.);
	if(compact_colour && !hands){
		ALBEDO=head_tone(ALBEDO,rest_p,fit.y,mid,broad,(profile==3 ? 1. : hair_area),0.,(profile<2 ? 1. : 0.),head_light);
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
		SPECULAR_LIGHT+=(1.-.68*polish_filter)*material_gloss(relief_spec(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL,skin_zone,ring_zone),NORMAL,VIEW,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION);
		SPECULAR_LIGHT+=head_light.x*(1.-.60*polish_filter)*grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
		float n = dot(NORMAL,LIGHT);
		float sun = smoothstep(.33,.62,n);
		float value = (.061+.37*smoothstep(-.16,.09,n)+.54*sun);
		value=skin_light(value,n,face);
		value=mix(value,.16+.83*smoothstep(-.45,.78,n),polish_filter*.58*(1.-face));
		value=relief_diffuse(value,n,LIGHT_IS_DIRECTIONAL,skin_zone,stock.x);
		value=face_bounce(value,n,LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*value*(1.-face*.09)/PI;
	}
}
