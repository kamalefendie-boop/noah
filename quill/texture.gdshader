shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://quill/rim.gdshaderinc"
#include "res://burin/surface.gdshaderinc"
uniform bool alloy=false;
uniform bool fleece=false;
uniform bool leather=false;
varying vec3 q;
void vertex(){q=VERTEX;}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 c=COLOR.rgb;
	vec3 base=mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),step(vec3(.04045),c));
	float edge=smoothstep(.04,.31,abs(dot(NORMAL,VIEW)));
	float warp=sin(dot(q,vec3(32.,-12.,18.)))+.7*sin(dot(q,vec3(59.,23.,13.)));
	float hatch=incise(dot(q,vec3(16.,-21.,11.))+warp*.19,.14);
	float irregular=sin(dot(q,vec3(127.,15.,-66.))+2.6*warp);
	float gouge=smoothstep(.29,.85,hatch)*smoothstep(-.72,.44,warp);
	float score=incise(dot(q,vec3(31.,14.,21.))+.12*warp,.16);
	float cut=smoothstep(.73,.97,score)*smoothstep(-.12,.87,-warp);
	float bend=sin(q.x*51.+q.z*36.+warp*2.7+q.y*11.);
	float rubbed=smoothstep(.71,.95,bend)*smoothstep(.42,.93,score);
	vec3 dye=mix(base,vec3(.39,.243,.118),rubbed*.22);
	ALBEDO=dye*(.13+.87*edge)*(.61+.29*smoothstep(-.4,.4,warp))*(1.-.35*gouge-.27*cut-.26*smoothstep(.57,.98,irregular));
	float plate=alloy ? 1.-smoothstep(.07,.18,c.r-c.b) : 0.;
	stock=vec3(plate,leather ? 1. : 0.,fleece ? 1. : 0.);
	strokes=cut_lines(q);
	ALBEDO=block_color(ALBEDO,stock);
	EMISSION+=accent(ALBEDO,NORMAL,VIEW);
	ROUGHNESS=.96;
}
void light(){
	SPECULAR_LIGHT+=glint(NORMAL,VIEW,LIGHT,ALBEDO,stock,LIGHT_COLOR,ATTENUATION);
	float n=dot(NORMAL,LIGHT);
	float value=.17+.37*smoothstep(-.17,.08,n)+.55*smoothstep(.31,.53,n);
	DIFFUSE_LIGHT+=mix(ALBEDO,vec3(1.),.38+stock.x*.52)*value*shadow_ink(n,strokes,stock,.9)*LIGHT_COLOR*ATTENUATION/PI;
	SPECULAR_LIGHT+=grazing(NORMAL,VIEW,LIGHT,LIGHT_COLOR,ATTENUATION,ALBEDO);
}
