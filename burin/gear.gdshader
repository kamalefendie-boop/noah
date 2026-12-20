shader_type spatial;
render_mode specular_disabled;
#include "res://burin/surface.gdshaderinc"
#include "res://mezzotint/plate.gdshaderinc"
uniform sampler2D gear_plate : source_color,filter_linear_mipmap_anisotropic,hint_default_white;
uniform vec4 gear_tint : source_color=vec4(1.);
uniform bool gear_iron=false;
uniform bool gear_hide=false;
uniform bool gear_shaft=false;
uniform bool gear_board=false;
uniform float metal_start=3.;
varying vec3 q;
void vertex(){q=VERTEX;}
void fragment(){
	vec3 base=texture(gear_plate,UV,gear_board ? .83 : .23).rgb*gear_tint.rgb;
	float y=dot(base,vec3(.27,.64,.09));
	float steel=gear_iron ? 1. : smoothstep(metal_start-.008,metal_start+.009,q.y);
	float hide_area=gear_hide ? 1. : 0.;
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
		vec3 oak=mix(vec3(.051,.022,.010),vec3(.28,.136,.054),smoothstep(.012,.205,y));
		oak*=growth*(1.-.33*fibre-.15*cut-.72*seam);
		oak+=vec3(.084,.041,.013)*edge;
		base=mix(mix(oak,base,.27),base,rim);
		steel=rim;
	}
	if(gear_shaft) base*=mix(vec3(1.09,.92,.78)*(1.-.19*fibre),vec3(1.),steel);
	stock=vec3(steel,hide_area,0.);
	strokes=cut_lines(q);
	vec3 dye=block_color(base,stock);
	dye=mix(dye,base*vec3(.74,.87,1.05),.41*steel);
	ALBEDO=dye*(.57+.43*smoothstep(.05,.29,dot(NORMAL,VIEW)));
	vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 world_n=mat3(INV_VIEW_MATRIX)*NORMAL;
	float local_contact=palm_occlusion(world_p);
	ALBEDO=plate_print(ALBEDO,q,world_p,world_n,stock,gear_board ? .84 : .37,local_contact);
	ROUGHNESS=.88;
}
void light(){
	float n=dot(NORMAL,LIGHT);
	float value=.085+.46*smoothstep(-.2,.09,n)+.55*smoothstep(.32,.54,n);
	DIFFUSE_LIGHT+=value*LIGHT_COLOR*ATTENUATION*(plate_level>0. ? 1. : shadow_ink(n,strokes,stock,.89))/PI;
	SPECULAR_LIGHT+=glint(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION)*1.24;
}
