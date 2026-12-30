shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
instance uniform float crowd : instance_index(10) = 0.;
instance uniform vec4 plate_key : instance_index(13) = vec4(0.,1.,0.,0.);
uniform int print_mode = 0;
uniform float width_px = 1.15;
uniform bool wrist_band = false;

#include "res://shaders/fabric_uniforms.gdshaderinc"
#include "res://intaglio/noah_skin.gdshaderinc"
void vertex() {
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}

	VERTEX=rest_on_ground(VERTEX,MODEL_MATRIX);
	vec4 p=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 d=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float wrist=wrist_band ? 1.-smoothstep(.33,.80,COLOR.a) : 1.;
	// Внешняя кромка зависит от ключевого света модели. Сохраняем
	// немного веса снизу, чтобы силуэт оставался цельным при повороте.
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 key=plate_key.xyz-world*plate_key.w;
	vec3 light_dir=key*inversesqrt(max(.00001,dot(key,key)));
	vec3 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	float relief=smoothstep(-.58,.68,.85*dot(wn,light_dir)+.15*d.y);
	float pixels=abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5/max(.01,p.w);
	float size=mix(.81,1.31,smoothstep(82.,376.,pixels));
	// На общем плане тонкая освещённая кромка не должна пропадать между пикселями.
	float far_view=1.-smoothstep(68.,125.,pixels);
	float pressure=mix(2.26,.48,relief)*size*(1.+.32*crowd);
	if(print_mode==1) pressure=mix(3.35,.67,relief)*size;
	if(print_mode==2) pressure=mix(3.0,1.66,relief)*size;
	pressure=mix(pressure,max(pressure*1.11,1.06),far_view);
	p.xy+=2.*width_px*pressure*wrist*d.xy/VIEWPORT_SIZE*p.w;
	// Дополнительное смещение держит тушь за мелкими складками.
	p.z-=(print_mode==0 ? .00012 : .00048)*p.w;
	POSITION=p;
}
void fragment() {
	ALBEDO=vec3(.006,.0035,.002);
}
