shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D stamp : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 pigment : source_color;
uniform float wet;
uniform float night;
uniform float flame_heat=0.;
uniform float opacity = 1.;
#include "res://wash/spill.gdshaderinc"
uniform float scale_paint = 1.;
varying vec2 origin;
varying vec2 place;
uniform vec4 wake_left;
uniform vec4 wake_right;
float curl(vec4 wake) {
	if (wake.w <= 0.) return 0.;
	vec2 d=place-wake.xy;
	float age=wake.z;
	float r=length(d)+.009*sin(28.*d.x+age*2.)+.014*sin(d.y*19.-d.x*11.);
	float radius=.068+.36*age*(1.49-.49*age);
	float ink=smoothstep(.01,.12,age)*(1.-smoothstep(.27,1.,age));
	float broken=smoothstep(-.7,.36,cos(22.*d.x)+sin(26.*d.y+2.*age));
	float width=.014+.54*fwidth(r);
	float edge=1.-smoothstep(.001,width,abs(r-radius));
	float trough=1.-smoothstep(.01,width+.028,abs(r-radius+.026));
	return wake.w*ink*(edge*(.31+.80*broken)-.43*trough);
}
void vertex() {
	origin = MODEL_MATRIX[3].xz;
	VERTEX.xz *= scale_paint;
	place = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment() {
	float a = texture(stamp, UV).a;
	// Сухая кромка оттиска и отблеск с одной стороны лужи. Плоскость лежит на земле.
	vec2 side = normalize(vec2(.75,.49)+VIEW.xy*.35);
	float bead = max(0.,a-texture(stamp,UV+side*.009).a);
	float rim = max(0.,a-texture(stamp,UV-side*.004).a);
	vec3 shine = vec3(.18,.12,.066)*bead+vec3(.048,.026,.014)*rim;
	ALBEDO = pigment.rgb + wet*shine*(.5+.5*abs(dot(VIEW,NORMAL)));
	if (wet < .01) {
		// Влажный след с тонким валиком вытесненной земли по краю.
		float edge = max(0.,texture(stamp,UV+vec2(.024,.012)).a - a);
		ALBEDO = mix(pigment.rgb,vec3(.37,.19,.08),edge*.91);
		a = max(a,edge*.94);
	} else {
		ALBEDO += vec3(.24,.17,.092)*bead*wet;
	}
	if(spacing>0.) {
		// Одна неровная поверхность с разорванной бликующей кромкой на весь пролив.
		vec2 shape=oil_shape(place,(place-origin)/spacing);
		float wave=curl(wake_left)+curl(wake_right);
		float row=dot(place,vec2(21.7,22.8))+1.9*wave;
		float band=sin(row+1.56*sin(place.x*5.)+.61*sin(16.*place.x+4.3*place.y)+.31*sin(TIME*.63));
		float sheen=smoothstep(.57,1.,band)*smoothstep(-.12,.83,cos(row*.33-place.y*4.6)+.58*sin(31.*place.x-22.*place.y));
		float edge=1.-smoothstep(.007,.035+fwidth(shape.x)*.5,abs(shape.x-.046));
		vec3 sky=mix(vec3(.060,.053,.040),vec3(.019,.027,.047),night);
		vec3 strip=mix(vec3(.24,.193,.093),vec3(.105,.126,.20),night);
		float film=.48+.04*a+.18*sin(3.7*place.x-4.2*place.y)+.08*band;
		ALBEDO = sky*film+strip*(.48*sheen+edge*smoothstep(-.23,.85,band));
		ALBEDO=max(ALBEDO+strip*.82*wave,vec3(.002));
		float warm=1.-smoothstep(.0,.57,distance(place,origin));
		ALBEDO += flame_heat*vec3(.49,.084,.008)*warm*(.76+.21*band);
		a=.87*shape.y*smoothstep(-.014,.03,shape.x);
	}
	ALPHA = a*opacity*pigment.a;
}
