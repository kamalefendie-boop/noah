shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform sampler2D ink : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 rest;
uniform vec2 center_px;
uniform bool stencil;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 cell;
uniform bool tree;
uniform bool suspended;
uniform bool figure;
uniform bool twig;
uniform bool leaf;
varying float tint;
uniform vec3 actor;
uniform float cut;
varying vec3 world;
varying vec2 coord;

void vertex() {
	tint = UV2.x;
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// При колебаниях белья и верёвки краска следует за исходным мешем.
	vec3 p = (rest*vec4(VERTEX,1.)).xyz;
	vec2 q = vec2(.707106781*(p.x-p.z),.54167522*(p.x+p.z)-.64278761*p.y);
	coord = (center_px+q*160.)/vec2(textureSize(ink,0));
}

void fragment() {
	if (stencil) {
		vec3 stamp = texture(sheet,(cell+mix(vec2(.006),vec2(.994),UV))*.25).rgb;
		if (min(stamp.r,min(stamp.g,stamp.b))>.64) { discard; }
	}
	if (tree && cut>0. && world.y>.22) {
		vec3 d = mat3(VIEW_MATRIX)*(world-actor);
		float k = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		float radius = length(vec2(d.x,d.y*.60));
		if (d.z>-.25 && k<cut*(1.-smoothstep(.39,.92,radius))) { discard; }
	}
	ALBEDO = texture(ink,figure ? UV : coord).rgb;
	if (figure) {
		// Сохраняем рисунок одежды модели. Приглушённый верхний свет и тёмный контур.
		float light = max(0.,dot(NORMAL,normalize(vec3(-.48,.63,.61))));
		float edge = smoothstep(.02,.31,abs(dot(NORMAL,VIEW)));
		ALBEDO *= vec3(.84,.77,.65)*(.14+.59*light)*(.21+.79*edge);
	} else if (tree) {
		ALBEDO *= suspended ? vec3(.51,.52,.49) : mix(vec3(.075,.061,.041),vec3(.66,.62,.56),smoothstep(.01,.27,world.y));
		// Сухие сучки тоньше штриха росписи. У листа свой край и жилка.
		if (twig) {
			float side = abs(dot(NORMAL,VIEW));
			ALBEDO = vec3(.116,.074,.036)*(.022+pow(side,5.)*tint*2.15);
			if (leaf) {
				vec2 p = UV/vec2(.115,.115);
				float midrib = 1.-smoothstep(.0,.09,abs(p.x-p.y));
				float rim = smoothstep(.005,.09,min(p.x,p.y));
				vec3 ochre = mix(vec3(.067,.064,.021),vec3(.23,.135,.041),smoothstep(.75,1.,tint));
				ALBEDO += ochre*tint*rim*(.45+.53*side+.31*midrib);
			}
		}
	}
	// На рисунке одежды уже есть собственное освещение.
	vec3 pigment = ALBEDO;
	ALBEDO *= figure ? 0. : (tree ? .19 : .24);
	EMISSION = pigment - ALBEDO;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(ATTENUATION);
	} else {
		float wrap = .22 + .78 * max(dot(NORMAL, LIGHT), 0.);
		DIFFUSE_LIGHT += min(LIGHT_COLOR * ATTENUATION / PI, vec3(1.6)) * wrap;
	}
}
