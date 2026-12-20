shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
instance uniform float crowd : instance_index(10) = 0.;
uniform float width_px = 1.15;
uniform bool wrist_band = false;

#include "res://shaders/fabric_uniforms.gdshaderinc"
void vertex() {
{
#include "res://shaders/fabric_vertex.gdshaderinc"
}

	vec4 p=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec3 d=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
	float wrist=wrist_band ? 1.-smoothstep(.33,.80,COLOR.a) : 1.;
	// Темнее снизу, тоньше сверху. Близкий план набирает вес без утолщения мелких фигур вдали.
	float relief=smoothstep(-.58,.74,d.y-.32*d.x);
	float pixels=abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5/max(.01,p.w);
	float size=mix(.81,1.31,smoothstep(82.,376.,pixels));
	float pressure=mix(1.93,.77,relief)*size*(1.+.32*crowd);
	p.xy+=2.*width_px*pressure*wrist*d.xy/VIEWPORT_SIZE*p.w;
	p.z-=.00012*p.w;
	POSITION=p;
}
void fragment() {
	ALBEDO=vec3(.006,.0035,.002);
}
