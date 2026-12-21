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
uniform vec3 head;
varying vec4 zone;
varying float portrait;

#include "res://shaders/fabric_uniforms.gdshaderinc"
void vertex(){
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}
rest_p=CUSTOM1.xyz;
	zone = CUSTOM0;
}
#include "res://pigment81/swatch.gdshaderinc"
#include "res://pigment81/head_light.gdshaderinc"
void fragment(){
	vec3 raw,mid,broad;
	colour_scales(UV,raw,mid,broad);
	// COLOR отсутствует в GLB Агнес. Оставляем родные лиф и полосы рукавов.
	portrait=zone.g;
	float hair_area=zone.r;
	float textile=zone.b;
	stock=vec3(0.,(1.-smoothstep(.025,.081,abs(rest_p.y-fit.x)))*(1.-portrait),hair_area);
	float edge=1.-smoothstep(.085,.32,dot(NORMAL,VIEW));
	polish_filter=smoothstep(.08,.55,length(fwidth(NORMAL)));
	float pen=seam_ink(UV);
	ALBEDO=mix(raw,mid,.52+.21*polish_filter)*(1.-.43*edge);
	ALBEDO=carve_detail(ALBEDO,rest_p,fit,mid,broad,pen,portrait,hair_area,textile,NORMAL,VIEW);
	vec3 response;
	ALBEDO=print_accents(ALBEDO,mid,broad,rest_p,pen,edge,stock,hair_area,portrait,0.,response);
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
		float strength=(1.-max(portrait,hair_area))*max(textile,stock.y);
		fibre_weights=material_zones(vec4(0.,stock.y,0.,0.));
		strength*=1.-.94*max(pen,accent_response.z);
		finish_data=read_surface(rest_p,fibre_weights,clamp(strength,0.,1.),0.);
		ALBEDO=surface_dye(ALBEDO,fibre_weights,finish_data);
		ALBEDO=ink_proof(ALBEDO,rest_p,world_p,world_n,plate_key,finish_data.x,fibre_weights);
	}
	head_light=vec2(1.);
	if(compact_colour){
		ALBEDO=head_tone(ALBEDO,rest_p,fit.y,mid,broad,hair_area,0.,0.,head_light);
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
		SPECULAR_LIGHT+=(1.-.68*polish_filter)*material_gloss(relief_spec(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL,portrait,0.),NORMAL,VIEW,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION);
		SPECULAR_LIGHT+=head_light.x*(1.-.60*polish_filter)*grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
		float n = dot(NORMAL,LIGHT);
		float sun = smoothstep(.35,.61,n);
		float value = (.059+.42*smoothstep(-.16,.1,n)+.52*sun);
		value=skin_light(value,n,portrait);
		value=mix(value,.16+.83*smoothstep(-.45,.78,n),polish_filter*.58*(1.-portrait));
		value=relief_diffuse(value,n,LIGHT_IS_DIRECTIONAL,portrait,stock.x);
		// Сохраняем рисунок на светлом лифе и лице вблизи пламени.
		if(!LIGHT_IS_DIRECTIONAL) value/=1.+.52*value*smoothstep(.11,.38,paper_value(ALBEDO));
		value=face_bounce(value,n,LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*value/PI;
	}
}
