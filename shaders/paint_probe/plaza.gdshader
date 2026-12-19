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
uniform sampler2D scorch : filter_linear_mipmap, repeat_disable;
uniform float ring;
uniform bool spit;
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

// На листе два отпечатка с разными центрами и выбросами золы по ветру.
float soot(vec2 origin, vec2 center, float scale) {
	vec2 d = world.xz-origin;
	vec2 pixel = center+vec2(d.x-d.y,d.x+d.y)*(.70710678*scale);
	float side = step(768.,center.x)*768.;
	pixel.x = clamp(pixel.x,side+5.,side+763.);
	return 1.-texture(scorch,pixel/vec2(1536.,1024.)).r;
}

void fragment() {
	vec4 pigment = texture(paint,coords);
	if (floor_layer) {
		// Выгоревшая почва следует центрам колец. Сама зола на отдельном слое.
		float charred = max(soot(big_fire,vec2(317.,508.),245.),soot(small_fire,vec2(1074.,512.),430.));
		pigment.rgb *= mix(vec3(1.),vec3(.08,.13,.18),charred);
		// Внешний край пробы постепенно переходит в пол NO-397.
		vec2 margin = min(coords,1.-coords)*extent_px;
		float rank = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if (min(margin.x,margin.y) <= rank*135.) { discard; }
	} else {
		if (cutout && pigment.a<.48) { discard; }
		if (ring>0.) {
			float inset = distance(world.xz,anchor.xz)-ring;
			float high = smoothstep(.015,.2,world.y-anchor.y);
			float clean = smoothstep(-.14,.08,inset+.18*(pigment.r-.12));
			pigment.rgb *= .12+.55*clean*high+.085*high;
		}
		if (spit) {
			float wear = smoothstep(.016,.23,pigment.r);
			vec3 oxide = mix(vec3(.27,.15,.09),vec3(.56,.36,.22),wear);
			pigment.rgb *= oxide;
		}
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
