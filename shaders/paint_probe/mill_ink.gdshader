shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D room : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform vec2 center_px;
uniform vec2 extent_px;
uniform bool moving;
uniform sampler2D depth_map : filter_nearest, repeat_disable;
varying vec2 view_at_rest;
uniform bool river_wheel;
uniform bool mill;
uniform bool canopy;
uniform float wheel_radius;
varying vec2 wheel_xy;
uniform bool sunlit;

uniform vec3 actor;
uniform float inside;
uniform float outside;
uniform bool near_wall;
uniform float radius;
uniform float rim;

uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 mask_rect;
uniform float threshold;
uniform bool face_camera;
varying vec3 world;
varying vec2 coords;
varying vec2 plan;

void vertex() {
	if (face_camera) {
		// Те же стоящие карточки, что у Kit.picture, с учётом сдвига центра QuadMesh.
		VERTEX = transpose(mat3(MODEL_MATRIX)) * mat3(INV_VIEW_MATRIX) * VERTEX;
	}
	wheel_xy = VERTEX.xy;
	plan = VERTEX.xz;
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	// Подвижный меш задан в координатах своей оси при фазе 0.
	// Вращение меняет положение в мире, но не точку на листе.
	vec3 d = moving ? VERTEX : world-anchor;
	vec2 screen = vec2(.707106781*(d.x-d.z),.54167522*(d.x+d.z)-.64278761*d.y);
	const vec3 axis = vec3(.45451948,.76604444,.45451948);
	view_at_rest = vec2(dot(axis,VERTEX),abs(dot(axis,NORMAL)));
	coords = (center_px + screen*160.)/extent_px;
}

// Только настил (признак paving из Kit), без сдвига проекции у стен и утвари.
// Приглушаем регулярный средний масштаб, возвращаем тонкую тушь с того же листа.
vec3 worn_floor(vec3 ink) {
	vec3 near_tone = textureLod(room, coords, 2.6).rgb;
	vec3 earth = textureLod(room, coords, 5.4).rgb;
	float grit = clamp(dot(ink - near_tone, vec3(.26,.62,.12)), -.027, .027);
	float drift = sin(1.7*plan.x+.76*plan.y) + .52*sin(2.5*plan.y-.9*plan.x);
	// Линия от порога до жерновов, со светлой мукой у приёмного ларя.
	vec2 walk = plan - vec2(0., -4.3);
	vec2 path = vec2(2.9, 5.3);
	float along = clamp(dot(walk,path) / dot(path,path), 0., 1.);
	float lane = 1. - smoothstep(.10,1.42,length(walk-path*along)+.22*drift);
	float flour = 1. - smoothstep(.32,2.,length(plan-vec2(2.8,1.1))+.27*drift);
	vec3 soil = mix(ink,earth,.68+.21*lane) + .57*grit;
	soil *= .98 + .087*drift - .23*lane;
	return max(soil, vec3(.002)) + vec3(.044,.030,.014)*flour*(.58+grit*12.);
}

// Край настила и второе стропило за щепой. Выбираем дерево на том же
// листе. Нижняя плоскость балки почти не ловит свет из пролома.
vec3 rafters(vec3 pigment) {
	vec2 p = coords*extent_px-vec2(1822.,1506.);
	float aperture = 1.-smoothstep(.75,1.08,length(p/vec2(346.,287.)));
	if (aperture>0. && pigment.r<.012) {
		float crossbar = p.y+.29*p.x-26.;
		float back = p.x+.63*p.y-126.;
		float grain = textureLod(paint,(vec2(1310.,1201.)+vec2(p.x*.26,crossbar*.62))/extent_px,0.).r;
		float timber = 1.-smoothstep(23.,26.,abs(crossbar));
		float strut = 1.-smoothstep(26.,31.,abs(back));
		float face = 1.-smoothstep(3.,8.,crossbar);
		float beam = timber*(.23+.77*face)+.38*strut*(1.-timber);
		float depth = .0018 + beam*(.009+.26*grain);
		pigment += vec3(1.,.68,.39)*depth*aperture*(1.-smoothstep(.001,.011,pigment.r));
	}
	return pigment;
}

void fragment() {
	if (threshold>0. && texture(mask,mask_rect.xy+UV*mask_rect.zw).a<threshold) {
		discard;
	}
	vec3 pigment = texture(paint,coords).rgb;
	if (moving) {
		// В нулевой фазе часть лопаток скрыта. На обороте используем рисунок
		// со старых стропил в местных UV, не проецируем туда соседнюю спицу.
		float depth = (texture(depth_map,coords).r-.5)*6.;
		float known = 1.-smoothstep(.032,.077,abs(depth-view_at_rest.x));
		known *= smoothstep(.10,.36,view_at_rest.y);
		vec2 local = (abs(fract(UV*.46)*2.-1.)-.5)*.49;
		vec2 wood_uv = vec2(.465,.48)+vec2(local.x-local.y,local.x+local.y)*.27;
		vec3 back = texture(room,wood_uv).rgb*vec3(.69,.63,.54)*UV2.x;
		back *= .50+.50*abs(dot(NORMAL,VIEW));
		pigment = mix(back,pigment,known);
	}
	// Выветренные балки над старой кладкой. Пол и мешки открываются ниже.
	if (mill) {
		if (!moving) { pigment = rafters(pigment); }
		float grey = dot(pigment,vec3(.24,.65,.11));
		float age = moving ? .53 : .84*smoothstep(3.1,3.33,world.y);
		pigment = mix(pigment,grey*(moving ? vec3(.97,.94,.87) : vec3(1.34,.93,.61)),age);
	}
	if (canopy) {
		// Грязная вода стекает вдоль тёса, на торцах и под стойками сыро.
		vec2 p = world.xz-vec2(63.4,98.4);
		float g = dot(pigment,vec3(.27,.62,.11));
		pigment = mix(pigment,vec3(g),.34)*vec3(.58,.58,.48);
		float seam = 1.-smoothstep(.019,.084,g);
		float drip = sin(21.*p.y+.3*sin(7.*p.x))+sin(65.*p.y+.87*sin(9.*p.y));
		float wet = smoothstep(1.02,1.71,abs(p.x)+.16*drip);
		float corner = 1.-smoothstep(.12,.79,length(abs(p)-vec2(1.47,2.68)));
		float end = smoothstep(2.7,2.94,abs(p.y));
		pigment *= (1.-.52*seam)*(1.-.42*wet)*(1.-.42*corner)*(1.-.36*end);
		pigment *= .37+.63*smoothstep(.04,1.36,world.y);
	}
	if (inside>0. || outside>0.) {
		// Та же отсечка, что в mill/cut.gdshader. Под убранной крышей
		// на тех же пикселях открываем рисунок интерьера, включая бортик.
		vec3 delta = mat3(VIEW_MATRIX)*(world-actor);
		float circle = 1.-smoothstep(radius-.22,radius+.08,length(delta.xy));
		if (mill && !moving) {
			// Раскрываем только силуэт за кровлей. Направление кромки
			// на скатах берём из проекции ряда дранки.
			vec2 px = coords*extent_px;
			float course = dot(px,vec2(-.61,.79))/48.;
			float step_edge = .045*sin(6.283*course);
			// Просвет доходит до дальнего свеса, а не висит овалом
			// посреди крыши. Нижний край разбит вдоль рядов гонта.
			float end = -.84-delta.y+.14*delta.x;
			float width = abs(delta.x+.08*delta.y)-.61;
			float gap = max(width,end) + .17*min(max(width,end)+.4,0.) + step_edge;
			circle = 1.-smoothstep(-.08,.16,gap);
		}
		float window = outside*circle;
		float cut = (near_wall ? inside : 0.) + window*step(-.65,delta.z);
		float rank = fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if (world.y>rim && rank<cut) { discard; }
		if (mill && !moving && rank<window && delta.z>-.98) { discard; }
		if (!moving && rank<inside+(mill ? 0. : window)) {
			pigment = texture(room,coords).rgb;
			if (mill && UV2.y > .5 && !face_camera) {
				pigment = worn_floor(pigment);
			}
		}
	}
	if (river_wheel) {
		float edge = wheel_radius-length(wheel_xy);
		float outline = 1.-smoothstep(.105,.142,edge);
		pigment = mix(pigment,vec3(.004,.002,.001),outline*.81);
		pigment *= mix(.37,1.,smoothstep(.025,.66,world.y));
	}
	// Свет помещения уже в рисунке. Снаружи оставляем мягкую тень движка.
	ALBEDO = pigment * (sunlit ? .22 : .10);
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
