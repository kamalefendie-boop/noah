shader_type spatial;
render_mode specular_disabled;
#include "res://quill/rim.gdshaderinc"
#include "res://burin/surface.gdshaderinc"
#include "res://mezzotint/plate.gdshaderinc"
#include "res://field/wear.gdshaderinc"


uniform float engraved = 0.;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic;
uniform float hatch_strength : hint_range(0.,1.) = .52;

uniform sampler2D zones : filter_linear, repeat_disable;
uniform bool debug_mask = false;
varying float soften;
varying float locks;
uniform sampler2D portrait : source_color, filter_linear_mipmap_anisotropic;
varying float face;
#include "res://shaders/fabric_uniforms.gdshaderinc"
void vertex(){
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}
rest_p=CUSTOM1.xyz;}
void fragment(){
	vec2 z = texture(zones,UV).rg;
	locks = z.x;
	soften = max(z.x,z.y);
	vec3 dye = texture(pigment,UV,.025).rgb;
	float y = dot(dye,vec3(.26,.64,.10));
	// Три плотности краски, с сохранением цвета исходной ткани и чёрных швов.
	float tone = .043 + .142*smoothstep(.032,.082,y) + .21*smoothstep(.145,.245,y);
	vec3 paint = dye * mix(1.,tone/max(.006,y),.68);
	float edge = 1.-smoothstep(.13,.34,dot(NORMAL,VIEW));
	ALBEDO = min(paint,vec3(.42,.345,.26)) * (1.-.72*edge);
	float rim = smoothstep(.50,.78,1.-dot(NORMAL,VIEW)) * smoothstep(.04,.64,NORMAL.y);
	ALBEDO += vec3(.21,.139,.065)*rim*(1.-.9*soften);
	ALBEDO *= 1. + .23*z.y;
	// Ограничиваем самые яркие точки на прядях, оставляя свет на гребнях.
	vec3 hair = vec3(.027,.015,.009)+vec3(.12,.073,.035)*smoothstep(.010,.070,y);
	ALBEDO = mix(ALBEDO,hair*(1.-.40*edge),locks);
	face = texture(zones,UV).b;
	// Возвращаем исходные линии век, ноздрей и рта по локальному контрасту.
	vec3 original = texture(portrait,UV,-.37).rgb;
	float local = dot(texture(portrait,UV,1.18).rgb,vec3(.26,.64,.10));
	float v = dot(original,vec3(.26,.64,.10));
	vec3 flesh = mix(vec3(.029,.012,.008),vec3(.54,.26,.134),smoothstep(.024,.135,v));
	flesh += vec3(.32,.27,.19)*smoothstep(.17,.39,v);
	float ink = smoothstep(.20,.57,1.-v/max(local,.045));
	flesh = mix(flesh,vec3(.031,.014,.009),ink*(engraved>0. ? .63 : .91));
	ALBEDO = mix(ALBEDO,flesh*(1.-.45*edge)*.84,face);
	strokes=cut_lines(rest_p);
	float belt=1.-smoothstep(.034,.091,abs(rest_p.y-fit.x));
	float boots=1.-smoothstep(.18,.37,rest_p.y);
	stock=vec3(0.,max(max(belt,boots),.7*z.y)*(1.-face),locks);
	ALBEDO=block_color(ALBEDO,stock);
	if(debug_mask){ EMISSION = vec3(0.,face,face); }
	if (engraved>0.) {
		ALBEDO=wear(ALBEDO,rest_p,face);
		float line_mask = 1.-texture(pigment,UV,-.12).a;
		ALBEDO *= 1.-engraved*line_mask;
	}
	vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 world_n=mat3(INV_VIEW_MATRIX)*NORMAL;
	float local_contact=palm_occlusion(world_p);
	local_contact=max(local_contact,belt_occlusion(rest_p-vec3(0.,fit.x,fit.z)));
	local_contact=max(local_contact,.71*(1.-smoothstep(.008,.083,rest_p.y)));
	ALBEDO=plate_print(ALBEDO,rest_p,world_p,world_n,stock,face,local_contact);
	ROUGHNESS = 1.;
	EMISSION+=accent(ALBEDO,NORMAL,VIEW);
}
void light(){
	SPECULAR_LIGHT+=glint(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION);
	SPECULAR_LIGHT+=grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
	float n = dot(NORMAL,LIGHT);
	float mid = smoothstep(-.13,.02,n);
	float sun = smoothstep(.46,.55,n);
	sun = mix(sun,smoothstep(.23,.81,n),soften);
	mid = mix(mid,smoothstep(-.32,.31,n),locks);
	float value = (.054+.375*mid+.61*sun)*(plate_level>0. ? 1. : shadow_ink(n,strokes,stock,hatch_strength*1.86*(1.-face)*(1.-.58*soften)));
	value=skin_light(value,n,face);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*value*(1.-.17*locks)*(1.-.42*face)/PI;
}
