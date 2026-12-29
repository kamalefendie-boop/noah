shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform vec4 flow;
uniform vec2 water;
varying float seed;

void vertex() {
	// Сразу у свеса вода держится вместе. Ниже её сносит ветер.
	seed = COLOR.r;
	float y = UV.y;
	VERTEX += INV_VIEW_MATRIX[0].xyz*(UV.x-.5)*.048;
	VERTEX.xz += y*y*(flow.xy*.125 + vec2(.028,-.018)*sin(seed*57.+flow.w*3.-y*4.));
}

void fragment() {
	float h = UV.y;
	float t = flow.w;
	float rate = 1.91+.82*seed;
	float pulse = .5+.5*sin(t*2.8+seed*141.);
	float surge = smoothstep(-.8,.54,sin(t*(1.74+seed)+19.*seed)+.38*sin(t*5.4+seed*75.));
	float a = fract(sqrt(h+.001)*2.7-t*rate+seed*55.);
	float head = smoothstep(.65,.94,a)*(1.-smoothstep(.95,1.,a));
	float thread = (1.-smoothstep(.012,.13+.22*pulse,h))*(.18+.51*pulse);
	float width = .041+.088*head+.021*pulse;
	float edge = abs(UV.x-.5);
	float mark = (1.-smoothstep(width*.22,width+.13,edge));
	float wet = smoothstep(.07,.68,water.x*(.63+.56*pulse));
	ALBEDO = mix(vec3(.47,.54,.56),vec3(.19,.28,.42),water.y);
	ALPHA = wet*mark*(thread+.85*head)*(1.-smoothstep(.88,1.,h))*(.065+.46*surge);
}
