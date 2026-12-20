shader_type spatial;
render_mode specular_disabled;
#include "res://quill/rim.gdshaderinc"
#include "res://burin/surface.gdshaderinc"
#include "res://mezzotint/plate.gdshaderinc"
#include "res://field/wear.gdshaderinc"
uniform float engraved = 0.;
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic;
uniform vec3 head;
varying vec4 zone;
varying float portrait;

float lum(vec3 c){return dot(c,vec3(.26,.64,.10));}
#include "res://shaders/fabric_uniforms.gdshaderinc"
void vertex(){
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}
rest_p=CUSTOM1.xyz;
	zone = CUSTOM0;
}
void fragment(){
	vec3 raw = texture(pigment,UV,.03).rgb;
	vec3 mid = texture(pigment,UV,.58).rgb;
	vec3 big = texture(pigment,UV,1.94).rgb;
	float d = lum(raw);
	float y = lum(mid);
	float b = lum(big);
	float ink = smoothstep(.16,.56,1.-d/max(.008,y));
	float v = y*1.12;
	float tone = .032+.104*smoothstep(.032,.087,v)+.205*smoothstep(.145,.28,v);
	vec3 paint = mix(mid,raw,.3264)*mix(1.12,tone/max(.011,y),.64);
	paint = mix(paint,COLOR.rgb,COLOR.a*smoothstep(.009,.032,y));
	float seam = smoothstep(.15,.51,1.-y/max(.009,b));
	float warm = (big.r-big.b)/max(b,.015);
	float panel = zone.a;
	float textile = zone.b*max(panel,1.-smoothstep(.42,.89,warm));
	float ochre = smoothstep(.39,.91,warm);
	float fold = .32+.73*smoothstep(.018,.112,b)+.46*smoothstep(.115,.26,b);
	fold *= mix(.76,1.11,smoothstep(.42,1.19,y/max(.012,b)));
	vec3 indigo = vec3(.075,.089,.128);
	vec3 gold = vec3(.243,.126,.045);
	vec3 cloth = mix(indigo,gold,ochre)*fold;
	paint = mix(paint,mix(cloth,mid,.24),textile*mix(.54,.94,panel));
	float hair = zone.r;
	float face = zone.g;
	portrait = face;
	vec3 copper = mix(vec3(.059,.021,.012),vec3(.18,.079,.035),smoothstep(.023,.105,b));
	copper += vec3(.132,.072,.029)*smoothstep(.143,.264,b);
	paint = mix(paint,mix(copper,mid,.29),hair);
	vec3 skin = vec3(.107,.047,.025)+vec3(.297,.193,.121)*smoothstep(.035,.145,y);
	skin += vec3(.112,.081,.047)*smoothstep(.16,.28,y);
	float features = smoothstep(.23,.69,1.-d/max(.045,b));
	vec3 portrait_dye = mix(skin,raw,.44)*1.10*(1.-.46*features);
	portrait_dye = mix(portrait_dye,mix(mid,raw,.52)*1.24,panel*.95);
	paint = mix(paint,portrait_dye,face);
	float line = mix(ink,max(.88*seam,.54*ink),max(hair,textile*panel));
	paint *= 1.-(engraved>0. ? 0. : .74)*line;
	stock=vec3(0.,(1.-smoothstep(.025,.081,abs(rest_p.y-fit.x)))*(1.-face),hair);
	strokes=cut_lines(rest_p);
	paint=mix(paint,paint*vec3(.69,.93,1.33),textile*(1.-ochre)*(1.-face));
	paint=mix(paint,paint*vec3(1.04,.91,.72),textile*ochre);
	paint=block_color(paint,stock);
	float edge = 1.-smoothstep(.09,.33,dot(NORMAL,VIEW));
	ALBEDO = min(paint,vec3(.58,.46,.36))*(1.-.71*edge);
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
	float n = dot(NORMAL,LIGHT);
	float sun = smoothstep(.35,.61,n);
	float value = (.059+.42*smoothstep(-.16,.1,n)+.52*sun)*(plate_level>0. ? 1. : shadow_ink(n,strokes,stock,1.-portrait));
	value=skin_light(value,n,portrait);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*value/PI;
}
