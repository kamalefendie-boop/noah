shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float age = 0.;
uniform float margin;
uniform float force;
uniform float subtle=1.;
uniform float night;
uniform sampler2D basin : filter_linear, repeat_disable;
uniform vec2 land_size;
varying vec2 place;
void vertex(){
	place = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec2 p = 2.*UV-1.;
	float wet = smoothstep(-.018,.03,texture(basin,place/land_size).r-margin);
	float r = length(p)+.021*sin(p.x*18.+age*8.)+.027*sin(p.y*26.);
	float fine = max(.006,.59*fwidth(r));
	float crest = 0.;
	float line = 0.;
	for (int i=0; i<2; ++i) {
		float a = age-.135*float(i);
		float d = r-.078-.86*a*(1.-.36*a);
		float stroke = sin(16.*p.x+cos(p.y*13.))+cos(11.*p.y-a*9.);
		float alpha = smoothstep(0.,.067,a)*(1.-smoothstep(.16,.85,a));
		crest = max(crest,alpha*smoothstep(-.44,.66,stroke)*(1.-smoothstep(.008,.026+fine,abs(d))));
		line = max(line,alpha*(1.-smoothstep(.011,.024+fine,abs(d-.025))));
	}
	ALBEDO = mix(vec3(.005,.007,.009),mix(vec3(.55,.63,.67),vec3(.191,.260,.334),night),crest);
	ALPHA = subtle*wet*max(.70*line,crest)*min(1.,.3+.83*force);
}
