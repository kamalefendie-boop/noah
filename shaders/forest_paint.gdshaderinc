#include "plant_contact.gdshaderinc"
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.);
uniform bool has_sight = false;
uniform sampler2D sight : filter_linear, repeat_disable;
uniform vec2 sight_corner;
varying float elevation;
varying float axis_offset;
uniform bool birch = false;
uniform vec4 squall;
uniform float wind_time = -1.;
uniform vec2 figures[16];
uniform int figure_count = 0;
uniform float shadow_lift = 0.;
varying vec2 landing;
varying flat float fade;
varying flat float tone;
varying float crown;
varying flat float shrub;

void vertex() {
	bool frond = false;
#ifdef BUSH_FALL
	frond = fern;
#endif
	float t = wind_time < 0. ? TIME : wind_time;
	float wave = t*1.41+INSTANCE_CUSTOM.x;
	float gust = sin(wave+VERTEX.y*.36)+.32*sin(wave*2.15+VERTEX.x);
#ifdef BUSH_FALL
	if (!frond && INSTANCE_CUSTOM.z>0.) {
		// Разводим боковые ветви в плоскости росписи.
		// Высоту от корня берём из атласа.
		float rise = max(0.,(.91-UV.y)*7.2);
		float u = (VERTEX.x-VERTEX.z)*.707107;
		float x = u-2.*(INSTANCE_CUSTOM.w-1.);
		float tip = smoothstep(.08,1.58,rise);
		float touch = smoothstep(0.,1.,INSTANCE_CUSTOM.z);
		float reach = exp(-1.32*x*x);
		float local = touch*reach*smoothstep(.02,.69,rise);
		// Листья уходят в глубину вдоль оси камеры.
		// Конец двигается чуть больше, чем середина. Корни закреплены.
		float spread = local*(.23+.15*tip)*x;
		float away = local*(.42+.30*tip+.032*gust);
		float down = min(max(0.,VERTEX.y-.025),local*(rise*(.46+.085*tip)+.14*tip));
		VERTEX.y -= down;
		VERTEX.xz += vec2(.707107,-.707107)*spread - vec2(.45452)*away;
		// В правой половине листа высокий куст. Средние ветки
		// у плеч уходят глубже вдоль луча без растяжения рисунка.
		if (UV.x>.5) {
			float yield_height = min(max(0.,VERTEX.y-.025),.53*local*smoothstep(.15,.83,rise));
			VERTEX -= vec3(.59333,1.,.59333)*yield_height;
		}
	}
#endif
	float flex = UV2.x*.025;
#ifdef BUSH_FALL
	if (fall_pressure > 0. || body_count > 0 || bush_view > 0. || (frond && INSTANCE_CUSTOM.z > 0.)) {
		vec3 point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		vec2 pos = point.xz;
		float press = fallen_bend(pos,vec2(.59,1.42)).z;
		// Взгляд из укрытия открывает видимые клетки даже на пустой тропе.
		// Исключаем центр куста под Ноем и сохраняем листву за спиной.
		if (bush_view > 0. && has_sight && figure_count > 0) {
			vec3 ray_to_eye = MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
			vec2 ground = pos - point.y*ray_to_eye.xz/max(.01,ray_to_eye.y);
			vec2 mask_uv = (ground-sight_corner)/vec2(textureSize(sight,0));
			float visible_path = textureLod(sight,mask_uv,0.).r;
			float forward = dot(ground-figures[0],look_dir);
			// У самого героя ветки уже раздвинуты касанием. Просвет
			// дальше по лучу ограничиваем шириной тропы.
			float side = abs(dot(ground-figures[0],vec2(-look_dir.y,look_dir.x)));
			float lane = (1.-smoothstep(.32,1.12,side))*smoothstep(.22,1.3,forward);
			float part = .48*(1.-smoothstep(0.,.75,INSTANCE_CUSTOM.z));
			if (frond) {
				lane = smoothstep(.12,1.05,forward);
				part = .76;
			}
			press = max(press,part*bush_view*lane*smoothstep(.08,.98,visible_path));
		}
		if (frond) {
			// К месту шага опускается середина листа, а концы расходятся от стопы.
			vec2 delta = pos - MODEL_MATRIX[3].xz - INSTANCE_CUSTOM.yw;
			float step_load = smoothstep(0.,1.,INSTANCE_CUSTOM.z)*(1.-smoothstep(.24,1.08,length(delta)));
			press = max(press,.93*step_load);
			VERTEX.xz += .24*step_load*(transpose(mat3(MODEL_MATRIX))*vec3(delta.x,0.,delta.y)).xz;
		}
		VERTEX.y = mix(VERTEX.y,frond ? .028+.025*VERTEX.y : .022+.055*VERTEX.y,press);
		flex *= 1.-press;
	}
	if (impact_count>0 && flex>0.) {
		vec2 impulse = impact_bend((MODEL_MATRIX*vec4(VERTEX,1.)).xz);
		float give = clamp(flex*72.,0.,1.);
		VERTEX.xz += (transpose(mat3(MODEL_MATRIX))*vec3(impulse.x,0.,impulse.y)).xz*give*.32;
		VERTEX.y *= 1.-.27*give*length(impulse);
	}
#else
	// UV2.y исключает валежник и голый ствол, вес на оси ствола нулевой.
	if (UV2.y>0.) {
		vec3 point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		float branch = UV2.y*smoothstep(.12,.78,length(VERTEX.xz))*(1.-smoothstep(1.58,2.36,point.y));
		if (branch>0.) {
			vec2 push = vec2(0.);
			float touch = 0.;
			for (int i=0; i<figure_count; i++) {
				vec2 d = point.xz-figures[i];
				float strength = 1.-smoothstep(.10,.82,length(d));
				if (strength>touch) {
					push = d/max(.22,length(d))*strength;
					touch = strength;
				}
			}
			float load = fallen_bend(point.xz,vec2(.25,.86)).z*(1.-smoothstep(.3,1.05,point.y));
			vec2 force = push*.30+impact_bend(point.xz)*.38;
			VERTEX.xz += branch*(transpose(mat3(MODEL_MATRIX))*vec3(force.x,0.,force.y)).xz;
			VERTEX.y -= branch*min(max(0.,VERTEX.y-.035),.13*touch+.36*load+.23*length(force));
		}
	}
#endif
	vec3 sway = vec3(squall.x,0.,squall.y) * flex * (4.6 + 1.2*gust);
	VERTEX += transpose(mat3(MODEL_MATRIX))*sway;
	VERTEX.x += flex*gust;
	VERTEX.z += flex*.54*sin(wave*1.14+VERTEX.z);
	fade = dot(INV_VIEW_MATRIX[2].xyz,MAIN_CAM_INV_VIEW_MATRIX[2].xyz)>.999 ? INSTANCE_CUSTOM.z : -1.;
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	elevation = world.y;
	// Поперечная координата в ракурсе росписи, до поворота дерева.
	axis_offset = (VERTEX.x-VERTEX.z)*.707107;
	vec3 ray = INV_VIEW_MATRIX[2].xyz;
	float plane_y = fade<0. ? 0. : .88;
	landing = world.xz-(world.y-plane_y)*ray.xz/max(.01,ray.y);
	float tint_weight = frond ? .95+.16*sin(INSTANCE_CUSTOM.x*3.5) : INSTANCE_CUSTOM.y;
	tone = tint_weight*mix(.30,1.,smoothstep(.0,.54,VERTEX.y));
	crown = INSTANCE_CUSTOM.w>.5 ? 0. : UV2.y;
	shrub = frond ? 1. : INSTANCE_CUSTOM.w;
}

float nearest_squared() {
	float closest = 16.;
	for (int i=0;i<figure_count;i++) {
		vec2 d = figures[i]-landing;
		closest = min(closest,dot(d,d));
	}
	return closest;
}

// Общий порог для перекрывающихся ветвей, без периодической решётки.
float paper_tooth(vec2 pixel) {
	vec3 q = fract(pixel.xyx*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

void fragment() {
	vec2 sample_uv = UV;
	float foot = 0.;
	float trunk = 0.;
	if (birch) {
		// Оси двух берёз и уровень земли из проекции листа (forest/bake).
		float axis = UV.x<.5 ? .25 : .746;
		float x = UV.x-axis;
		foot = smoothstep(.849,.889,UV.y);
		// Небольшой раструб у земли. Уводим ровный обрез и белую
		// бумагу ниже него за закруглённый, слегка рваный край коры.
		if (foot>0.) {
			float span = x/.012;
			float end = .896-.009*span*span+.0015*sin(13.*span)+.001*sin(span*21.);
			if (UV.y>end) { discard; }
			sample_uv.x = axis+x/(1.+.33*foot*foot);
			sample_uv.y = min(.884,UV.y-.011*foot*foot);
		}
		trunk = smoothstep(.49,.71,UV.y)*(1.-smoothstep(.007,.012,abs(sample_uv.x-axis)));
	}
	vec3 paint = texture(sheet,sample_uv).rgb;
	// Бумага уходит в просветах, полутон у тонких веток переходит в тушь.
	// Светлая береста на оси ствола не относится к белой бумаге.
	if (paint.b>mix(.51,.91,trunk*(1.-foot))) { discard; }
	// Просвет со слегка неровным краем, закреплённым на земле.
	float opening = 0.;
	float subject = 0.;
	if (has_sight && fade>=0. && elevation>1.3 && shrub<.5) {
		vec2 noise = vec2(sin(dot(landing,vec2(4.7,2.1))),sin(dot(landing,vec2(-2.8,5.3))));
		vec2 uv = (landing+.085*noise-sight_corner)/vec2(textureSize(sight,0));
		opening = smoothstep(.02,.98,texture(sight,uv).r)*smoothstep(1.3,3.2,elevation);
	}
	if (shrub<.5 && has_sight && fade>=0.) {
		for (int i=0;i<figure_count;i++) {
			vec3 chest = (VIEW_MATRIX*vec4(figures[i].x,.78,figures[i].y,1.)).xyz;
			vec3 d = VERTEX-chest;
			vec2 q = d.xy/vec2(.60,.95);
			if (d.z>d.y*INV_VIEW_MATRIX[2].y/max(.01,INV_VIEW_MATRIX[1].y)) {
				subject = max(subject,1.-smoothstep(.48,2.1,dot(q,q)));
			}
		}
	}
	// Одинаковая маска по лучу солнца даже при перекрытии нескольких ярусов.
	if (fade<0. && shadow_lift>0.) {
		float closest = nearest_squared();
		float amount = shadow_lift*(1.-smoothstep(2.25,10.,closest));
		if (paper_tooth(floor(FRAGCOORD.xy))<amount) { discard; }
	}
	float edge = smoothstep(.032,.19,paint.b)*(1.-smoothstep(.07,.38,paint.r-paint.b));
	if (birch) {
		edge *= 1.-max(trunk,smoothstep(.04,.18,paint.r-paint.b)*.74);
		edge = max(edge,foot*smoothstep(.035,.24,paint.b));
	}
	vec3 colour = mix(paint*tint*tone,vec3(.008,.005,.003),edge);
	float canopy = max(fade,0.)*crown;
	if (canopy>0. || opening>0. || subject>0.) {
		vec2 px = 1.4/vec2(textureSize(sheet,0));
		float outline = max(max(texture(sheet,UV+vec2(px.x,0.)).b,texture(sheet,UV-vec2(px.x,0.)).b),
			max(texture(sheet,UV+vec2(0.,px.y)).b,texture(sheet,UV-vec2(0.,px.y)).b));
		float rim = smoothstep(.44,.9,outline);
		float rank = paper_tooth(floor(FRAGCOORD.xy));
		// Один порог для всех ярусов: ветки сохраняют контур, не наслаивая сетки.
		float wash = max(opening,canopy);
		float stroke = smoothstep(.025,.14,paint.r-paint.b);
		// Плавно продолжаем комель вверх вдоль оси, сохраняя рисунок коры.
		float spine = 1.-smoothstep(.06,birch ? .22 : .54,abs(axis_offset));
		float mass = spine*(1.-smoothstep(2.,7.,elevation));
		float veil = wash*(.84-.28*rim-.11*stroke)*(1.-.58*mass);
		// В центре оставляем только тонкий штрих коры, по краям возвращаем силуэт.
		float clear_body = .995-mass*(.065+.18*stroke);
		if (rank<mix(veil,clear_body,subject*subject)) { discard; }
		colour = mix(colour,vec3(.008,.004,.001),wash*max(rim,stroke*.55)*(1.-.4*mass));
	}
	ALBEDO = colour;
}
