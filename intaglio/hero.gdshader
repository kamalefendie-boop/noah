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
uniform bool hand_surface = false;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic;
uniform float hatch_strength : hint_range(0.,1.) = .52;

uniform sampler2D zones : filter_linear, repeat_disable;
uniform bool debug_mask = false;
varying float soften;
varying float locks;
varying vec3 crown_reflection;
varying float face;
#include "res://shaders/fabric_uniforms.gdshaderinc"
#include "res://intaglio/noah_skin.gdshaderinc"
void vertex(){
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}
	VERTEX=rest_on_ground(VERTEX,MODEL_MATRIX);
	rest_p=CUSTOM1.xyz;
}
#include "res://pigment81/swatch.gdshaderinc"
void fragment(){
	vec3 raw,mid,broad;
	colour_scales(UV,raw,mid,broad);
	// Координаты ткани и шва до скиннинга. Шов обеих UV-развёрток — 46,46 см.
	float lateral=abs(rest_p.x);
	float wrist=1.-smoothstep(.003,.020,abs(lateral-.46457));
	wrist*=1.-smoothstep(.030,.036,length(rest_p.yz-vec2(1.110,-.015)));
	float edge=1.-smoothstep(.085,.32,dot(NORMAL,VIEW));
	polish_filter=smoothstep(.08,.55,length(fwidth(NORMAL)));
	if(hand_surface){
		locks=0.; soften=0.; face=0.;
		stock=vec3(0.); accent_response=vec3(0.);
		fibre_weights=vec4(0.); finish_data=vec4(0.);
		crown_reflection=vec3(.45);
		// Полосы на предплечье принадлежат исходной текстуре. Сдерживаем
		// их контраст, не размывая пальцы и основание большого пальца.
		float arm=1.-smoothstep(.525,.57,lateral);
		vec3 skin=mix(raw,texture(pigment,UV,3.).rgb,.64*arm);
		vec3 shade=mix(vec3(.20,.084,.045),vec3(.35,.18,.098),smoothstep(.04,.34,paper_value(skin)));
		skin=mix(skin,shade,.68*arm);
		ALBEDO=skin*(.86-.28*edge);
	} else {
	vec3 zones_here=texture(zones,UV).rgb;
	locks=zones_here.r;
	soften=max(locks,zones_here.g);
	face=zones_here.b;
	float belt=1.-smoothstep(.034,.091,abs(rest_p.y-fit.x));
	float boots=1.-smoothstep(.18,.37,rest_p.y);
	stock=vec3(0.,max(max(belt,boots),.7*zones_here.g)*(1.-face),locks);
	float hair_area=locks;
	float textile=1.-.68*stock.y;
	float pen=seam_ink(UV);
	ALBEDO=mix(raw,mid,.52+.21*polish_filter)*(1.-.43*edge);
	ALBEDO=carve_detail(ALBEDO,rest_p,fit,mid,broad,pen,face,hair_area,textile,NORMAL,VIEW);
	if(debug_mask) EMISSION=vec3(0.,face,face);
	vec3 response;
	ALBEDO=print_accents(ALBEDO,mid,broad,rest_p,pen,edge,stock,hair_area,face,0.,response);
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
	float local_contact=palm_occlusion(world_p);
	local_contact=max(local_contact,belt_occlusion(rest_p-vec3(0.,fit.x,fit.z)));
	local_contact=max(local_contact,.71*(1.-smoothstep(.008,.083,rest_p.y)));
	ALBEDO=plate_print(ALBEDO,world_p,world_n,stock,face,local_contact);
	fibre_weights=vec4(0.);
	finish_data=vec4(0.);
	if(tactile && print_mode==1){
		float hide_mask=max(stock.y,accent_response.y);
		float protected_zone=max(face,hair_area);
		float strength=(1.-protected_zone)*(1.-smoothstep(.42,.55,abs(rest_p.x)));
		fibre_weights=material_zones(vec4(0.,hide_mask,0.,0.));
		strength*=1.-.94*max(pen,accent_response.z);
		finish_data=read_surface(rest_p,fibre_weights,clamp(strength,0.,1.),0.);
		ALBEDO=surface_dye(ALBEDO,fibre_weights,finish_data);
		ALBEDO=ink_proof(ALBEDO,rest_p,world_p,world_n,plate_key,finish_data.x,fibre_weights);
	}
	// Макушка в исходных координатах головы. Маска движется вместе с прядями.
	float crown=smoothstep(.082,.178,rest_p.y-fit.y)*smoothstep(.06,.68,locks);
	float mass=paper_value(broad);
	float strand=smoothstep(.82,1.26,(paper_value(mid)+.003)/(mass+.003));
	// Убираем широкое светлое пятно, не размывая рисунок волос.
	float wash=.12+.30*smoothstep(.014,.046,mass);
	ALBEDO*=1.-crown*wash*(1.-.44*night_fill);
	// На гребнях прядей оставляем живой отблеск, в бороздах он слабее.
	vec3 glint=mix(vec3(.085,.056,.043),vec3(.32,.23,.17),strand);
	glint=mix(glint,vec3(.31,.30,.29)+.18*strand,night_fill);
	// На ткани сохраняем тон краски при контровом свете, оставляя
	// выраженную светлую кромку на волосах и кожаной перевязи.
	float pigment_level=smoothstep(.008,.095,paper_value(ALBEDO));
	crown_reflection=mix(vec3(mix(.17+.33*pigment_level,1.,max(face,stock.y))),glint,crown);
	// В месте соединения жилета и рукава одновременно попадали в тень
	// шов, карта складок и штрих. Сохраняем локальный полутон ткани.
	vec3 seam=(vec3(lateral,rest_p.yz)-vec3(.139,1.014,-.072))/vec3(.080,.137,.103);
	float fold=(1.-smoothstep(.50,1.,length(seam)))*(1.-.55*edge);
	// Отражение от рубахи в складке жилета. Сохраняем исходные бороздки.
	float thread=clamp((paper_value(mid)+.006)/(paper_value(broad)+.006),.32,1.24);
	float underarm=fold*(1.-smoothstep(.02,.10,paper_value(ALBEDO)))*(1.-.5*pen);
	ALBEDO+=underarm*thread*vec3(.061,.041,.019);
	// Мокрое сукно темнее, скользящий блик остаётся только на гребнях волос и коже ремня.
	ALBEDO *= 1.-weather_drape.z*(1.-face)*(.17+.08*locks);
	crown_reflection *= 1.+weather_drape.z*(.32*stock.y+.36*strand*locks);
	}
	ALBEDO=mix(ALBEDO,vec3(.246,.117,.064)*(1.-.29*edge),.96*wrist);
	ROUGHNESS = 1.;
	EMISSION+=accent(ALBEDO,NORMAL,VIEW);
}
void light(){
	if(print_mode!=0){
		DIFFUSE_LIGHT+=surface_fill(NORMAL,LIGHT,fibre_weights,finish_data)*folio_light(NORMAL,LIGHT,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL);
		vec3 before_gloss=folio_shine(NORMAL,VIEW,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION,stock);
		SPECULAR_LIGHT+=surface_light(NORMAL,VIEW,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL,before_gloss,fibre_weights,finish_data);
		SPECULAR_LIGHT+=crown_reflection*grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO)*(print_mode==1 ? .54 : 1.15);
	}else{
		SPECULAR_LIGHT+=(1.-.68*polish_filter)*material_gloss(relief_spec(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL,face,0.),NORMAL,VIEW,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION);
		SPECULAR_LIGHT+=crown_reflection*(1.-.60*polish_filter)*grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
		float n = dot(NORMAL,LIGHT);
		float mid = smoothstep(-.13,.02,n);
		float sun = smoothstep(.46,.55,n);
		sun = mix(sun,smoothstep(.23,.81,n),soften);
		mid = mix(mid,smoothstep(-.32,.31,n),locks);
		float value = (.054+.375*mid+.61*sun);
		value=skin_light(value,n,face);
		value=mix(value,.16+.83*smoothstep(-.45,.78,n),polish_filter*.58*(1.-face));
		value=relief_diffuse(value,n,LIGHT_IS_DIRECTIONAL,face,stock.x);
		if(!LIGHT_IS_DIRECTIONAL) value/=1.+.35*value*face;
		value=face_bounce(value,n,LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*value*(1.-.23*locks)*(1.-.23*face)/PI;
	}
}
