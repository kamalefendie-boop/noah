shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Пятна в координатах осей. Фон под кузовом и колеи остаются видны.
uniform vec2 front_axis;
uniform bool repair;
uniform float outside;
varying vec2 plan;

void vertex() {
	plan = VERTEX.xz;
}

float touch(vec2 p, vec2 span) {
	return 1. - smoothstep(.08, 1., length(p / span));
}

void fragment() {
	vec2 fore = plan - vec2(1.22, 0.);
	vec2 rear = plan + vec2(1.22, 0.);
	vec2 wheels = vec2(dot(fore, front_axis.yx * vec2(1., -1.)), abs(dot(fore, front_axis)) - .79);
	float shade = .39 * touch(plan, vec2(2.41, 1.13));
	float weight = touch(wheels, vec2(.41, .18));
	weight = max(weight, touch(rear + vec2(0., .79), vec2(.50, .21)));
	if (repair) {
		weight = max(weight, touch(rear - vec2(-.09, .78), vec2(.25, .16)));
		weight = max(weight, touch(plan + vec2(2.56, .82), vec2(.67, .62)));
	} else {
		weight = max(weight, touch(rear - vec2(0., .79), vec2(.50, .21)));
	}
	ALBEDO = vec3(.002, .001, .0006);
	ALPHA = (shade + .62 * weight) * (1. - outside);
}
