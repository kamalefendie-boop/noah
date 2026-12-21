shader_type spatial;
render_mode cull_disabled,specular_disabled;
#include "res://quill/rim.gdshaderinc"
#include "res://burin/surface.gdshaderinc"
varying vec3 q;
void vertex(){q=VERTEX;}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 c=COLOR.rgb;
	vec3 pigment=mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),step(vec3(.04045),c));
	float edge=smoothstep(.04,.31,abs(dot(NORMAL,VIEW)));
	float cut=incise(dot(q,vec3(19.,-23.,11.)),.116);
	float wrinkle=sin(99.*q.x-36.*q.y+17.*q.z+sin(28.*q.y-48.*q.z)*2.);
	float crack=sin(49.*q.x+21.*q.z-97.*q.y+wrinkle*1.83);
	float polished=smoothstep(.71,.93,crack)*smoothstep(-.4,.31,wrinkle);
	float hide=step(.051,c.r-c.g)*smoothstep(.15,.32,c.r);
	pigment=mix(pigment,vec3(.43,.198,.061),hide*polished*.38);
	pigment*=1.-.31*hide*cut*smoothstep(-.1,.2,-wrinkle);
	ALBEDO=pigment*(.31+.69*edge)*(1.-.21*cut);
	stock=vec3((1.-smoothstep(.018,.08,c.r-c.b))*smoothstep(.26,.39,c.r),hide,0.);
	strokes=cut_lines(q);
	ALBEDO=block_color(ALBEDO,stock);
	ROUGHNESS=.96;
	EMISSION+=accent(ALBEDO,NORMAL,VIEW);
}
void light(){
	SPECULAR_LIGHT+=glint(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION);
	SPECULAR_LIGHT+=grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
	float n=dot(NORMAL,LIGHT);
	float value=.19+.37*smoothstep(-.17,.08,n)+.58*smoothstep(.31,.53,n);
	DIFFUSE_LIGHT+=value*shadow_ink(n,strokes,stock,.8)*LIGHT_COLOR*ATTENUATION/PI;
}
