shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 anchor;
uniform vec3 painted_block = vec3(0.);
uniform int wood_layer = 0;
uniform vec2 center_px;
uniform vec2 extent_px;
uniform bool floor_layer;
uniform float damp = 0.;
uniform vec3 reflected_sky = vec3(.31,.28,.22);
uniform float hearth_light = 0.;
uniform vec2 oak_shade;
uniform vec2 verge_center;
uniform sampler2D verge_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bank : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D hill : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D link : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ridge : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D woodland : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D grove : source_color, filter_linear_mipmap, repeat_disable;
uniform float overlap;
uniform sampler2D north : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D south : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D east : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ford : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D road : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D brush : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D meadow : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D biomes : filter_linear, repeat_disable;
uniform vec2 land_pad;
uniform vec2 land_extent;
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
	d += painted_block;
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

float variation(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	vec4 corners = dot(cell,vec2(127.1,311.7))+vec4(0.,127.1,311.7,438.8);
	vec4 s = fract(sin(corners)*43758.54);
	return mix(mix(s.x,s.y,f.x),mix(s.z,s.w,f.x),f.y);
}

#include "camp_soil.gdshaderinc"

void fragment() {
	fire_grain = 1.;
	vec4 pigment = texture(paint,coords);
	if (floor_layer) {
		// Выгоревшая почва следует центрам колец. Сама зола на отдельном слое.
		float charred = max(soot(big_fire,vec2(317.,508.),245.),soot(small_fire,vec2(1074.,512.),430.));
		pigment.rgb *= mix(vec3(1.),vec3(.08,.13,.18),charred);
		// Слева от площади лежит неповторяющийся участок до реки.
		// Последние пиксели берега уже сведены с площадью при сборке.
		vec2 bank_size = vec2(textureSize(bank,0));
		vec2 px = coords*extent_px;
		float extra = bank_size.x-overlap;
		vec2 bank_uv = (px+vec2(extra,0.))/bank_size;
		vec3 soil = texture(bank,bank_uv).rgb;
		pigment.rgb = mix(soil,pigment.rgb,smoothstep(overlap-16.,overlap,px.x));
		// В трёх новых листах уже лежит край соседа по найденному шву.
		// Нижний край северной полосы заканчивается на строке 256 площади.
		vec2 side = vec2(textureSize(east,0));
		vec2 band = vec2(textureSize(north,0));
		vec2 rel = px+vec2(0.,band.y-256.);
		if (px.x>=0. && rel.y<band.y) {
			pigment.rgb = texture(north,rel/band).rgb;
		} else if (px.x>=0. && rel.y>=side.y-band.y) {
			pigment.rgb = texture(south,(rel-vec2(0.,side.y-band.y))/band).rgb;
		}
		float seam = extent_px.x-384.;
		if (px.x>=seam) {
			pigment.rgb = texture(east,(rel-vec2(seam,0.))/side).rgb;
		}
		vec2 margin = min(px+vec2(extra,0.),extent_px-px);
		vec2 squad = min(rel,vec2(seam+side.x,side.y)-rel);
		float edge = max(min(margin.x,margin.y),min(squad.x,squad.y));
		vec2 hill_size = vec2(textureSize(hill,0));
		vec2 up = px+vec2(extra,1536.);
		vec2 dist = min(up,hill_size-up);
		float limit = min(dist.x,dist.y);
		if (limit>=0.) {
			float weight = smoothstep(0.,36.,hill_size.x-up.x);
			if (edge<0.) { weight = 1.; }
			pigment.rgb = mix(pigment.rgb,texture(hill,up/hill_size).rgb,weight);
		}
		edge = max(edge,limit);
		vec2 trail = up-vec2(3456.,0.);
		vec2 reach = min(trail,vec2(4992.,1024.)-trail);
		float bounds = min(reach.x,reach.y);
		if (bounds>=0.) {
			if (trail.x<1152.) {
				pigment.rgb = texture(link,trail/vec2(1536.,1024.)).rgb;
			} else {
				pigment.rgb = texture(ridge,(trail-vec2(1152.,0.))/vec2(3840.,1024.)).rgb;
			}
		}
		edge = max(edge,bounds);
		vec2 forest = up+vec2(-1152.,768.);
		vec2 border = min(forest,vec2(4992.,1024.)-forest);
		float depth = min(border.x,border.y);
		if (depth>=0.) {
			if (forest.x<3456.) {
				pigment.rgb = texture(woodland,forest/vec2(3840.,1024.)).rgb;
			} else {
				pigment.rgb = texture(grove,(forest-vec2(3456.,0.))/vec2(1536.,1024.)).rgb;
			}
		}
		edge = max(edge,depth);
		// Нижние три ряда. По обе стороны разреза запечено общее перекрытие.
		vec2 foot = px-vec2(0.,3072.);
		vec2 road_size = vec2(textureSize(road,0));
		vec2 rim = min(foot,vec2(6144.,road_size.y)-foot);
		float bottom = min(rim.x,rim.y);
		if (bottom>=0.) {
			if (foot.x<2496.) {
				pigment.rgb = texture(ford,foot/vec2(textureSize(ford,0))).rgb;
			} else {
				pigment.rgb = texture(road,(foot-vec2(2304.,0.))/road_size).rgb;
			}
		}
		edge = max(edge,bottom);
		// Внутренний стык земли отряда и дороги целиком покрыт рисунком.
		// Переход на траву нужен только по внешнему краю объединённых листов.
		float joined = min(min(squad.x,rim.x),min(rel.y,road_size.y-foot.y));
		edge = max(edge,joined);
		// Вдоль восточной кромки, от коновязи до брода.
		vec2 outer = rel-vec2(5760.,0.);
		vec2 clearance = min(outer,vec2(1536.,6400.)-outer);
		float grass = min(clearance.x,clearance.y);
		if (grass>=0.) {
			if (outer.y<3200.) {
				pigment.rgb = texture(brush,outer/vec2(1536.,3328.)).rgb;
			} else {
				pigment.rgb = texture(meadow,(outer-vec2(0.,3072.))/vec2(1536.,3328.)).rgb;
			}
		}
		edge = max(edge,grass);
		// За кольями оставляем истоптанную землю на 3–5 м. Дальше
		// возвращается луг из раскладки, включая основу под живой травой.
		vec2 p = world.xz;
		float ragged = variation(p*.68)+.44*variation(p*3.1)-.72;
		vec4 fields = texture(biomes,(p+land_pad)/land_extent);
		float north_side = dot(vec2(54.,75.95)-p,vec2(.4415,.8973));
		float verge = smoothstep(3.,4.7,north_side+ragged*2.);
		float far_side = smoothstep(72.,77.,p.x);
		float pasture = smoothstep(.21,.89,fields.b+fields.a+ragged*.57);
		// Обоз стоит у границы старой карты луга. Оставляем его колеи
		// и вытоптанный участок у белья и рва вплоть до берега.
		float approach = smoothstep(85.,89.,p.y+ragged);
		float reveal = max(verge*(1.-far_side),pasture*max(verge,far_side)*(1.-approach));
		// На боковых лугах тёмная земля росписи входит в траву языками.
		// Колеи, площадка лагеря и лесная подстилка остаются на своих листах.
		float wing = smoothstep(26.,32.,abs(p.x-71.5)+ragged*3.)*smoothstep(85.,90.,p.y);
		float gravel = smoothstep(97.,101.,p.y+ragged*2.);
		reveal = max(reveal,wing*max(gravel,smoothstep(.44,.92,fields.b+.31*ragged)));
		// На противоположном берегу возвращаем полосу гальки целиком,
		// иначе прямоугольный край листа разрезает её между водой и тропой.
		float south_bank = 1.-smoothstep(1.2,3.,abs(p.y+ragged-111.5));
		reveal = max(reveal,south_bank);
		// Метровая полоса смешивания у обочины на дальнем берегу.
		vec2 delta = p-verge_center;
		vec2 tile = vec2(.70710678*(delta.x-delta.y),.54167522*(delta.x+delta.y));
		// Последний метр колей поворачивает к камням переправы.
		tile.x -= 1.09*smoothstep(.22,1.98,-tile.y);
		vec2 verge_margin = vec2(4.8,3.2)-abs(tile);
		float blend = smoothstep(.08,1.18,min(verge_margin.x,verge_margin.y)+ragged*.35);
		if (blend>0.) {
			vec3 dirt = texture(verge_map,.5+tile/vec2(9.6,6.4)).rgb;
			pigment.rgb = mix(pigment.rgb,dirt,blend);
		}
		vec4 soil_ink = worked_earth(pigment.rgb,p,ragged,charred);
		pigment.rgb = soil_ink.rgb;
		fire_grain = soil_ink.a;
		// Разрывы отражения идут по уже нарисованной фактуре грязи.
		if (damp > .001) {
			vec2 mud = vec2(p.x-p.y,p.x+p.y);
			float hollow = .18*sin(mud.x*1.66+sin(mud.y*2.61))+.17*sin(mud.y*3.6+sin(mud.x*4.9));
			hollow += .09*sin(7.1*p.x+cos(12.*p.y))+.062*sin(mud.y*12.7+sin(mud.x*21.));
			float depth = hollow - dot(pigment.rgb,vec3(.7,1.,.54));
			float water = smoothstep(.21,.31,depth)*damp;
			float glint = smoothstep(.62,.97,sin(mud.y*84.+2.*sin(mud.x*4.+TIME*1.4)));
			pigment.rgb *= 1.-.12*damp;
			pigment.rgb = mix(pigment.rgb,reflected_sky,water*(.145+.085*glint));
		}
		// Край привязан к грунту. Собираем просветы по мазкам, чтобы мостовая
		// не рассыпалась в экранный растр при движении камеры вдоль берега.
		if (edge<305. || reveal>0. || blend>0.) {
			float rank = .65*variation(p*5.8)+.35*variation(p*19.);
			if (rank>=blend && (edge<=0. || edge+ragged*185. <= rank*168. || rank<reveal)) { discard; }
		}
	} else {
		if (cutout && pigment.a<.48) { discard; }
		if (wood_layer != 0) {
			// На plate1 торец нижнего полена касается топорища. Разделяем их
			// по шву рисунка до наложения на брёвна (1) и колоду со щепой (2).
			vec2 px = coords * extent_px;
			float seam = clamp(551. + .70 * (px.x - 1134.), 546., 575.);
			if ((px.y < seam) != (wood_layer == 1)) { discard; }
		}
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
	// На земле сохраняем тень каркаса. Надводная пена и река остаются отдельными.
	float strength = mix(.65,.25,smoothstep(1.7,2.4,distance(world.xz,oak_shade)));
	ALBEDO = floor_layer ? strength*pigment.rgb : .43*pigment.rgb;
	EMISSION = floor_layer ? pigment.rgb-ALBEDO : pigment.rgb;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		if (floor_layer) { DIFFUSE_LIGHT += vec3(ATTENUATION); }
	} else if (hearth_light > .001) {
		// Отблеск сохраняет роспись. Ближняя сторона брёвен теплее тыльной.
		float facing = max(dot(NORMAL, LIGHT), 0.);
		float wrap = floor_layer ? .54 + .46*facing : .08 + .92*facing;
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * hearth_light * wrap * (floor_layer ? 6.2*fire_grain : 1.65) / PI;
	}
}
