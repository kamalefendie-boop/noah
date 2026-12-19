shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform vec2 center_px;
uniform vec2 extent_px;
uniform bool floor_layer;
uniform bool cutout;
uniform bool rack;
uniform bool metal;
uniform vec2 big_fire;
uniform vec2 small_fire;
varying vec2 coords;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 d = world - anchor;
	vec2 screen = vec2(.707106781*(d.x-d.z),.54167522*(d.x+d.z)-.64278761*d.y);
	coords = (center_px + screen*160.)/extent_px;
}

void fragment() {
	vec4 pigment = texture(paint,coords);
	if (floor_layer) {
		// Выгоревшая почва следует центрам колец. Сама зола на отдельном слое.
		float radius = min(distance(world.xz,big_fire)/.98,distance(world.xz,small_fire)/.54);
		vec2 cell = floor(coords*extent_px/4.);
		float grit = fract(52.982*fract(dot(cell,vec2(.06711056,.00583715))));
		float charred = 1.-smoothstep(.47,.98,radius+pigment.r*.69+(grit-.5)*.14);
		pigment.rgb *= vec3(.71,.86,.94);
		pigment.rgb *= mix(vec3(1.),vec3(.15,.28,.44),charred);
		// Внешний край пробы постепенно переходит в пол NO-397.
		vec2 margin = min(coords,1.-coords)*extent_px;
		float rank = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if (min(margin.x,margin.y) <= rank*135.) { discard; }
	} else {
		if (cutout && pigment.a<.48) { discard; }
		if (rack) {
			float lightness = dot(pigment.rgb,vec3(.26,.62,.12));
			vec3 dust = vec3(1.09,.88,.68)*lightness;
			pigment.rgb = mix(pigment.rgb,dust,.52)*.77;
			if (metal && world.y-anchor.y>1.60) {
				// Тонкие рёбра наконечников, потемневшая сталь и окись у втулки.
				float edge = abs(dot(NORMAL,VIEW));
				float gleam = smoothstep(.6,.93,edge);
				float rust = 1.-smoothstep(.04,.27,lightness);
				vec3 steel = mix(vec3(.21,.18,.14),vec3(.12,.049,.018),rust);
				pigment.rgb += steel*gleam*min(.62,lightness*2.5);
			}
		}
		pigment.rgb = mix(vec3(.011,.006,.003),pigment.rgb,smoothstep(.03,.74,pigment.a));
	}
	ALBEDO = pigment.rgb;
}
