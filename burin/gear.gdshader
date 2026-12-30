shader_type spatial;
render_mode specular_disabled;
#include "res://burin/surface.gdshaderinc"
#include "res://foundry/surfaces.gdshaderinc"
#include "res://mezzotint/plate.gdshaderinc"
uniform sampler2D gear_plate : source_color,filter_linear_mipmap_anisotropic,hint_default_white;
uniform vec4 gear_tint : source_color=vec4(1.);
uniform bool hand_cut=false;
uniform bool gear_vertex_color=false;
uniform bool gear_vertex_srgb=false;
uniform bool gear_iron=false;
uniform bool gear_hide=false;
uniform bool gear_shaft=false;
uniform bool gear_board=false;
uniform float metal_start=3.;
varying float cutlass_edge;
instance uniform float blade_limit : instance_index(7) = 0.;
varying vec3 q;
void vertex(){
	if(blade_limit>0.) VERTEX.y=min(VERTEX.y,blade_limit);
	q=VERTEX;
	cutlass_edge=0.;
	// Начало стали у тесака по burin/gear.gd. Фаска по наклону нормали к щеке клинка.
	if(abs(metal_start-.118)<.0001 && VERTEX.y>.118){
		cutlass_edge=smoothstep(.04,.46,abs(NORMAL.z));
	}
}
// Пятна привязаны к предмету. Зерно не плавает при повороте камеры.
float grit(vec2 p){
	vec2 i=floor(p);
	vec2 d=fract(p);
	d=d*d*(3.-2.*d);
	vec4 b=dot(i,vec2(13.13,71.67))+vec4(0.,13.13,71.67,84.8);
	vec4 v=fract(sin(b)*1795.7);
	return mix(mix(v.x,v.y,d.x),mix(v.z,v.w,d.x),d.y);
}
void fragment(){
	vec3 base=texture(gear_plate,UV,gear_board ? .83 : .23).rgb*gear_tint.rgb;
	if(gear_vertex_color && !hand_cut){
		base*=gear_vertex_srgb ? mix(COLOR.rgb/12.92,pow((COLOR.rgb+.055)/1.055,vec3(2.4)),step(vec3(.04045),COLOR.rgb)) : COLOR.rgb;
	}
	float steel=gear_iron ? 1. : smoothstep(metal_start-.008,metal_start+.009,q.y);
	if(hand_cut){
		vec2 uv=vec2(q.x+q.z*.83,q.y-.19*q.x);
		float scuff=grit(uv*vec2(40.,22.))*.65+grit(uv*95.)*.35;
		float scratch=incise(dot(uv,vec2(21.,-38.))+.5*scuff,.082);
		float wash=.22+.4*smoothstep(.26,.65,scuff);
		base=pow(COLOR.rgb,vec3(2.2))*wash*(1.-.49*scratch);
		steel=step(.75,COLOR.a)*(.46+.39*scuff);
		if(gear_board && COLOR.a<.1){
			float chip=1.-smoothstep(.26,.43,scuff);
			base=mix(base,vec3(.023,.011,.007),chip*.78);
		}
	}
	float hide_area=gear_hide ? 1. : 0.;
	if(hand_cut) hide_area=step(.1,COLOR.a)*(1.-step(.75,COLOR.a));
	float warp=sin(q.y*13.+q.x*18.)+.31*sin(34.*q.y+q.x*27.);
	float fibre=incise(26.*q.x+12.*q.z+.23*warp,.106);
	if(gear_board){
		// Вогнутая полоса между досками и отражённый свет вдоль зарубки.
		float rim=smoothstep(.0012,.0041,q.z-.148+.051*q.x*q.x/(.339*.339));
		float plank=q.x*7.9+.48;
		float seam=incise(plank,.029);
		float edge=incise(plank-.053,.018);
		float cut=incise(q.x*51.+.48*warp+q.y*2.,.09);
		float growth=.66+.24*smoothstep(-.8,.85,sin(3.1415926*plank))+.10*warp;
		float relief=(.68+.37*growth)*(1.-.19*fibre-.09*cut-.58*seam+.10*edge);
		base*=mix(relief,1.,rim);
		if(!hand_cut) steel=rim;
	}
	if(gear_shaft) base*=mix(1.-.19*fibre,1.,steel);
	stock=vec3(steel,hide_area,0.);
	ALBEDO=base*(.57+.43*smoothstep(.05,.29,dot(NORMAL,VIEW)));
	vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 world_n=mat3(INV_VIEW_MATRIX)*NORMAL;
	float local_contact=palm_occlusion(world_p);
	ALBEDO=plate_print(ALBEDO,world_p,world_n,stock,gear_board ? .84 : .37,local_contact);
	fibre_weights=vec4(0.);
	finish_data=vec4(0.);
	if(tactile){
		float steel_mask=hand_cut ? step(.75,COLOR.a) : steel;
		float wood_mask=(gear_board || gear_shaft) ? 1. : 0.;
		fibre_weights=material_zones(vec4(steel_mask,hide_area,wood_mask,0.));
		finish_data=read_surface(q,fibre_weights,1.,0.);
		ALBEDO=surface_dye(ALBEDO,fibre_weights,finish_data);
		ALBEDO=ink_proof(ALBEDO,q,world_p,world_n,plate_key,finish_data.x,fibre_weights);
	}
	if(abs(metal_start-.118)<.0001 && steel>.0){
		float scuff = grit(vec2(q.z*64.+q.y*9., q.y*18.));
		float nick = incise(dot(q.yz,vec2(31.,-15.))+scuff*.56,.06);
		float finish = mix(.48+.15*scuff-.12*nick,.96,cutlass_edge);
		ALBEDO*=mix(1.,finish,steel);
	}
	// Выделяем сталь на тонком лезвии и кромке щита, сохраняем цвет древка.
	float wide=1.-smoothstep(68.,125.,abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5);
	float bevel=.44+.56*(1.-smoothstep(.12,.67,abs(dot(NORMAL,VIEW))));
	ALBEDO*=1.+wide*(.12+steel*bevel*.42);
	EMISSION=vec3(.084,.066,.043)*wide*steel*bevel;
	ROUGHNESS=.88;
}
void light(){
	float n=dot(NORMAL,LIGHT);
	float value=.085+.46*smoothstep(-.2,.09,n)+.55*smoothstep(.32,.54,n);
	value=relief_diffuse(value,n,LIGHT_IS_DIRECTIONAL,0.,stock.x);
	value*=surface_fill(NORMAL,LIGHT,fibre_weights,finish_data);
	DIFFUSE_LIGHT+=value*LIGHT_COLOR*ATTENUATION/PI;
	vec3 before_gloss=relief_spec(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL,0.,0.)*(hand_cut ? .59 : 1.24);
	float gloss=abs(metal_start-.118)<.0001 ? mix(.38,.88,cutlass_edge) : 1.;
	SPECULAR_LIGHT+=gloss*surface_light(NORMAL,VIEW,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION,LIGHT_IS_DIRECTIONAL,before_gloss,fibre_weights,finish_data);
}
