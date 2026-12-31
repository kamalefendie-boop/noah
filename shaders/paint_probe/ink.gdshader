shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D room : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform vec2 sheet_size;
uniform float lift;
uniform bool timber;
uniform bool stumps;
uniform bool ward;
uniform bool sivy;
uniform bool portal;
uniform bool door_mat;
uniform bool olive;
uniform bool squad;
uniform bool straighten;
uniform bool terrain;
uniform bool wagon;
uniform float dusk;
uniform vec4 porch_light;
uniform bool tent;
uniform bool near_side;
uniform bool door_post;
uniform bool furnishings;
uniform float peak;
uniform float opening;
uniform float post_cut;
uniform vec3 actor;
uniform float outside;
varying vec3 world;
varying vec2 sheet_uv;
varying vec2 mat_pos;

void vertex() {
	// На скате, видимом с ребра, провис между оттяжками даёт зубцы.
	// Убираем поперечные складки на кромке и оставляем один лёгкий провис.
	if (straighten) {
		float t = (VERTEX.x+2.25)/4.5;
		float pull = sin(t*PI*3.);
		float crease = .025*sin(t*PI*18.)+.012*sin(t*PI*30.);
		float drape = (crease-.042*pull*pull+.023+.005*sin(PI*t))*smoothstep(0.,.5,VERTEX.y)*smoothstep(1.1,1.58,abs(VERTEX.z));
		VERTEX.z -= sign(VERTEX.z)*drape;
		VERTEX.y -= .56*drape;
	}
	mat_pos = VERTEX.xz-vec2(2.85,0.);
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 p = world - anchor;
	// Экранные оси камеры (−50°, 45°, 0°), Y изображения направлен вниз.
	vec2 screen = vec2(.707106781*(p.x-p.z), .54167522*(p.x+p.z)-.64278761*p.y+lift);
	sheet_uv = .5 + 160.*screen/sheet_size;
}

void fragment() {
	float rank = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	vec2 ink_uv = sheet_uv;
	if (tent && !door_post && !furnishings && !door_mat) {
		float y = world.y-anchor.y;
		float loose = smoothstep(.12,.68,y)*(1.-smoothstep(1.45,2.25,y))*(1.-opening);
		float gust = sin(dot(world.xz,vec2(2.6,1.4))-TIME*1.85+y);
		ink_uv += loose*vec2(1.6,.55)*gust/sheet_size;
	}
	vec4 sample_ink = texture(artwork,ink_uv);
	if (timber) {
		// В свежих срезах светлая охра, в трещинах старая тушь.
		sample_ink.rgb *= mix(vec3(1.),vec3(.87,.64,.41),smoothstep(.09,.39,sample_ink.g));
		if (stumps) {
			vec2 pixel = sheet_uv*sheet_size;
			vec2 centre = pixel.y<510. ? (pixel.x<200.?vec2(104.,445.):vec2(304.,462.)) :
				(pixel.y<610.?vec2(376.,559.):(pixel.x<510.?vec2(421.,667.):vec2(629.,663.)));
			vec2 v = (pixel-centre)*vec2(1.,1.4);
			float r = length(v);
			float a = atan(v.y,v.x+.001);
			float band = sin(r*1.04+.75*sin(a*3.));
			float crack = abs(sin(a*1.5+centre.x+.08*sin(r*.45)))*r;
			float line = max(smoothstep(.72,1.,band)*.39,(1.-smoothstep(.5,2.,crack))*.85);
			sample_ink.rgb *= 1.-line*smoothstep(3.,10.,r)*(1.-smoothstep(25.,29.,r));
		}
	}
	if (terrain) {
		vec2 margin = min(sheet_uv,1.-sheet_uv)*sheet_size/160.;
		vec2 border = vec2(11.,15.)-abs(world.xz-vec2(94.,91.));
		if (min(min(margin.x,margin.y),min(border.x,border.y)) < rank*.9) { discard; }
	} else if (wagon) {
		// Все части повозки берут один и тот же ранг в пикселе экрана.
		// Сквозь колесо и груз одновременно открывается роспись земли.
		if (rank < outside) { discard; }
	} else if (tent) {
		if (door_post && rank<post_cut && world.y<peak-.1) { discard; }
		if (near_side && rank<opening && world.y>.4) { discard; }
		if (furnishings && rank>=opening) { discard; }
		if (rank>=opening && (squad || olive)) {
			vec3 cloth = sample_ink.rgb;
			float tone = dot(cloth,vec3(.30,.58,.12));
			float hem = 1.-smoothstep(.04,.58,world.y-anchor.y);
			if (squad) {
				float moss = smoothstep(.64,.94,cloth.g/max(.006,cloth.r));
				// На выцветшей ткани убираем только зеленоватые пятна.
				sample_ink.rgb = mix(cloth,tone*vec3(1.22,.81,.47),moss*(1.-smoothstep(.64,1.34,world.y-anchor.y)));
			} else {
				float stripe = smoothstep(.045,.17,tone);
				float worn = smoothstep(.01,.12,tone);
				sample_ink.rgb = cloth*(1.-.25*stripe)*mix(vec3(1.),vec3(.66,.49,.39),hem*(1.-.47*worn));
			}
		}
		if (door_mat) {
			// Два неполных отпечатка и мокрая солома у внешней кромки.
			vec2 p = mat_pos;
			float stain = .5+.5*sin(p.x*129.+sin(p.y*83.)*2.)*cos(59.*p.y+sin(p.x*41.));
			float dirt = smoothstep(.15,.43,p.x+.11*stain);
			vec2 foot = vec2(p.x+.12*p.y,p.y-.16*p.x);
			float toe = length((foot-vec2(.13,.11))/vec2(.084,.048));
			float heel = length((foot-vec2(.274,.11))/vec2(.044,.037));
			float step2 = length((p-vec2(.316,-.165))/vec2(.096,.051));
			float mark = 1.-smoothstep(.59,1.12,min(min(toe,heel),step2)+.32*stain);
			sample_ink.rgb *= vec3(1.17,1.77,3.04)*(1.-.40*dirt-.36*mark);
		}
		if (sivy && rank>=opening && !door_mat) {
			float umber = dot(sample_ink.rgb,vec3(.27,.62,.11));
			sample_ink.rgb = mix(sample_ink.rgb,umber*vec3(1.36,.98,.69),.76);
		}
		if (portal && rank<opening) { discard; }
		if (rank<opening && !door_mat) {
			sample_ink = texture(room,sheet_uv);
			if (ward) {
				// Выцветшие доски и тёмная грязь на нижней кромке сундука.
				vec2 d = sheet_uv*sheet_size-vec2(310.,477.);
				float mask = 1.-smoothstep(.79,1.08,length(vec2(d.x+d.y,d.x-d.y)/vec2(118.,80.)));
				float grey = dot(sample_ink.rgb,vec3(.23,.66,.11));
				vec3 wood = vec3(1.04,.94,.76)*grey*(.86-.48*smoothstep(0.,54.,d.y));
				sample_ink.rgb = mix(sample_ink.rgb,wood,mask);
			}
		}
	}
	// На субпиксельных верёвках и спицах край туши остаётся тёмным.
	vec3 pigment = mix(vec3(.010,.006,.003),sample_ink.rgb,smoothstep(.05,.79,sample_ink.a));
	// Тени на земле пробы уже нарисованы. У ткани и дерева оставляем
	// часть тона для настоящей тени и света фонаря, сохраняя чёрную тушь.
	float response = terrain ? 0. : (tent ? .24 : .29);
	if (wagon && dusk>0.) {
		// Только верхние плоскости, с сохранением туши по швам и под кузовом.
		float high = smoothstep(1.08,2.07,world.y-anchor.y);
		float sky = smoothstep(.18,.82,(mat3(INV_VIEW_MATRIX)*NORMAL).y);
		pigment *= 1.+vec3(.20,.36,.53)*high*sky*dusk;
	}
	if (tent && porch_light.w>0. && !furnishings && opening<.99) {
		float glow = 1.-smoothstep(.22,1.67,distance(world,porch_light.xyz));
		glow *= 1.-smoothstep(.0,.33,world.y-porch_light.y);
		pigment *= 1.+vec3(1.32,.69,.14)*glow*glow*(1.-opening);
	}
	ALBEDO = pigment * response;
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
