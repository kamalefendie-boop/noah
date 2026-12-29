shader_type spatial;
render_mode specular_disabled;
#include "res://quill/rim.gdshaderinc"
#include "res://burin/surface.gdshaderinc"
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic;
uniform float head_gain;
uniform bool wrist_band = false;
uniform float gain = 1.;
uniform float detail = .68;
uniform vec2 palm_print = vec2(1.,0.);
uniform vec3 head;
uniform float radius;
varying float portrait;
varying vec3 point;
void vertex(){
	point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	stock=vec3(0.);
	vec3 raw = texture(pigment,UV,.03).rgb;
	vec3 plane = texture(pigment,UV,.58).rgb;
	vec3 w = vec3(.26,.64,.10);
	float y = dot(plane,w);
	float d = dot(raw,w);
	float ink = smoothstep(.16,.56,1.-d/max(.008,y));
	portrait = 1.-smoothstep(.66,1.22,length((point-head)*vec3(1.,.88,1.))/radius);
	float v = y * gain;
	float tone = .032+.104*smoothstep(.032,.087,v)+.205*smoothstep(.145,.28,v);
	vec3 dye = mix(plane,raw,detail*.48+.31*portrait);
	vec3 paint = dye * mix(1.,tone/max(.011,y),.22);
	if(wrist_band && COLOR.a<.999){
		paint = mix(paint,COLOR.rgb,COLOR.a*smoothstep(.009,.032,y));
	}
	paint *= 1.-.74*ink;
	paint *= 1.+head_gain*portrait;
	float edge = 1.-smoothstep(.09,.33,dot(NORMAL,VIEW));
	ALBEDO = paint*(1.-.52*edge);
	if(palm_print.y>0.){
		float wide=dot(texture(pigment,UV,2.7).rgb,w);
		float crease=1.-smoothstep(.60,1.02,(d+.012)/(wide+.012));
		float shade=clamp(.62*crease+.48*edge,0.,.84);
		ALBEDO*=palm_print.x*(1.-palm_print.y*shade);
	}
	ROUGHNESS = 1.;
	EMISSION+=accent(ALBEDO,NORMAL,VIEW);
}
void light(){
	SPECULAR_LIGHT+=glint(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION);
	SPECULAR_LIGHT+=grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
	float n = dot(NORMAL,LIGHT);
	float sun = smoothstep(.35,.61,n);
	float value = (.065+.42*smoothstep(-.15,.06,n)+.60*sun);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*value/PI;
}
