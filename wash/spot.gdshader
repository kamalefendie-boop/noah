shader_type canvas_item;
render_mode unshaded;
uniform vec2 pivot;
uniform float width_m;
uniform float power;
uniform float phase;
uniform vec4 color : source_color;
uniform float urgency;
void fragment(){
	vec2 p = (SCREEN_UV-pivot)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.)*width_m;
	float r = length(p*vec2(.86,1.));
	float grain = sin(p.x*21.+p.y*5.+sin(p.y*12.))*.62+.38*sin(40.*p.x+13.*p.y);
	float cut = r+.036*grain+.045*sin(p.y*4.+p.x*6.);
	float vignette = smoothstep(.79+phase*.42,3.6,cut);
	float crescent = smoothstep(.74,.99,cut)*(1.-smoothstep(1.,1.63,cut));
	float sweep = smoothstep(-.43,.48,-p.y+.26*p.x);
	float ray=atan(p.y,p.x+.00001);
	float hatch=sin(57.*ray+3.2*sin(14.*ray)+r*1.1);
	float drag=smoothstep(.74,.92,hatch)*smoothstep(.76,1.7,r)*(1.-smoothstep(1.76,3.4,r));
	float accent = crescent*sweep*(.64+grain*.35)*(.55+.45*urgency);
	vignette=clamp(vignette+drag*.33,0.,1.);
	vec3 shadow=mix(vec3(.023,.016,.012),color.rgb*.068,.28);
	COLOR=vec4(mix(shadow,color.rgb,accent),power*max(.78*vignette,.54*accent));
}
