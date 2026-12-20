shader_type spatial;
render_mode specular_disabled;
#include "res://quill/rim.gdshaderinc"
#include "res://burin/surface.gdshaderinc"
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic;
uniform float head_gain;
uniform bool wrist_band = false;
uniform vec3 hand_tint = vec3(1.);
uniform float gain = 1.;
uniform float detail = .68;
uniform vec3 head;
uniform float radius;
varying float portrait;
varying vec3 point;
void vertex(){
	point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	stock=vec3(0.);
	strokes=cut_lines(vec3(UV*1.35,0.));
	vec3 raw = texture(pigment,UV,.03).rgb;
	vec3 plane = texture(pigment,UV,.58).rgb;
	vec3 w = vec3(.26,.64,.10);
	plane *= hand_tint;
	raw *= hand_tint;
	float y = dot(plane,w);
	float d = dot(raw,w);
	float ink = smoothstep(.16,.56,1.-d/max(.008,y));
	portrait = 1.-smoothstep(.66,1.22,length((point-head)*vec3(1.,.88,1.))/radius);
	float v = y * gain;
	float tone = .032+.104*smoothstep(.032,.087,v)+.205*smoothstep(.145,.28,v);
	vec3 dye = mix(plane,raw,detail*.48+.31*portrait);
	vec3 paint = dye * mix(gain,tone/max(.011,y),.64);
	if(wrist_band){
		paint = mix(paint,COLOR.rgb,COLOR.a*smoothstep(.009,.032,y));
	}
	paint *= 1.-.74*ink;
	paint *= 1.+head_gain*portrait;
	float edge = 1.-smoothstep(.09,.33,dot(NORMAL,VIEW));
	ALBEDO = min(paint,vec3(.58,.46,.36))*(1.-.71*edge);
	ROUGHNESS = 1.;
	EMISSION+=accent(ALBEDO,NORMAL,VIEW);
}
void light(){
	SPECULAR_LIGHT+=glint(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION);
	SPECULAR_LIGHT+=grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
	float n = dot(NORMAL,LIGHT);
	float sun = smoothstep(.35,.61,n);
	float value = (.065+.42*smoothstep(-.15,.06,n)+.60*sun)*shadow_ink(n,strokes,stock,.56*(1.-portrait));
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*value/PI;
}
