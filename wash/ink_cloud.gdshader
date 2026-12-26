shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float frames = 8.0;
uniform float frame = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float size = 1.0;
uniform bool mirror = false;
uniform bool wisp = false;
uniform bool battle = false;
uniform vec3 swirl = vec3(1.,0.,0.);
uniform vec2 gather = vec2(0.);
uniform float cell_size = .75;
uniform float appear = 1.0;
uniform float break_up = 0.0;
uniform float opacity = 1.0;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.,0.,0.,1.)).xyz;
	vec2 xy = VERTEX.xy * size;
	if (wisp) {
		xy.x *= .67;
		xy.y += .39 * size;
	}
	if (battle) {
		float lift = swirl.z;
		float roll = sin(TIME * 1.68 + swirl.y);
		float breeze = sin(TIME * .97) * .085 + sin(TIME * 1.36 + swirl.y) * .052;
		float spread = (.46 + .54 * appear) * swirl.x * (1. + .06 * roll + .22 * break_up);
		xy *= vec2(.79,.53 + .17 * lift) * (cell_size / .75) * spread;
		vec2 start = gather * cell_size * (1. - appear);
		center += (VIEW_MATRIX * vec4(start.x, 0., start.y, 0.)).xyz;
		// Воздух у земли неподвижнее. Ветер сносит верхушки сильнее основания.
		xy.x += cell_size * lift * ((.19 + breeze) * (.45 + VERTEX.y) + .31 * break_up);
		xy.y += cell_size * lift * (.14 * roll + .26 * (appear - 1.));
	}
	xy.y += break_up * size * .13;
	VERTEX = center + vec3(xy, battle ? .33 : (wisp ? .12 : 1.6));
	NORMAL = vec3(0.,0.,1.);
}

void fragment() {
	vec2 p = vec2(mirror ? 1. - UV.x : UV.x, UV.y);
	float index = floor(frame);
	vec4 a = texture(atlas, vec2((p.x+index)/frames,p.y));
	vec4 b = texture(atlas, vec2((p.x+mod(index+1.,frames))/frames,p.y));
	vec4 paint = mix(a,b,smoothstep(.06,.94,fract(frame)));
	float cut = paint.r;
	float split = fract(sin(dot(floor(UV * 98.),vec2(12.9898,78.233))) * 4334.213);
	float holes = smoothstep(.02,.32,cut + .31 + .28 * split - break_up * 1.35);
	ALBEDO = tint.rgb * (.18 + cut * .75);
	float alpha = tint.a * paint.a * opacity * appear * holes * (1. - break_up);
	if (wisp) { alpha *= smoothstep(.08,.43,UV.y); }
	else {
		// Рваные сухие края и след бумаги в толще туши.
		alpha *= (.84 + .16 * split);
	}
	ALPHA = alpha;
}
