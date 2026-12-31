// R — вытоптанная земля, G — серая зола, B — углубления, A — потёртости.
// Карта хранит только форму. Зерно и оттенок берём из росписи под ногами.
uniform sampler2D wear_map : filter_linear, repeat_disable;
uniform vec4 wear_rect;
varying float fire_grain;

vec4 worked_earth(vec3 paper, vec2 p, float rough, float soot_mask) {
	vec2 uv = (p-wear_rect.xy)/wear_rect.zw;
	if (min(min(uv.x,uv.y),min(1.-uv.x,1.-uv.y))<=0.) {
		return vec4(paper,1.);
	}
	float value = dot(paper,vec3(.29,.62,.09));
	float chips = variation(p*13.7+rough);
	float silk = smoothstep(.007,.066,value);
	float relief = clamp(.43+.46*silk+.42*(chips-.5),.19,1.);
	// Рассыпаем края отдельных отпечатков по волокнам бумаги.
	vec2 jitter = vec2(chips-.5,rough)*.055;
	vec2 where = uv+jitter/wear_rect.zw;
	vec4 marks = texture(wear_map,where);
	float raised = texture(wear_map,where+vec2(.031,.038)/wear_rect.zw).b;
	float lip = max(0.,raised-marks.b);
	vec3 warm = vec3(1.28,1.03,.66);
	vec3 clay = paper*(1.+marks.r*(.41*relief-.16));
	clay += warm*(.017*marks.r+.039*marks.a)*relief;
	clay *= 1.-.76*marks.b;
	clay += vec3(.092,.060,.031)*lip*relief;
	float ash = marks.g*smoothstep(.14,.75,chips+.23*silk-.19*rough);
	float specks = smoothstep(.68,.89,variation(p*33.))*ash;
	vec3 dust = vec3(.094,.082,.066)*(.46+.68*silk);
	clay = mix(clay,dust,.67*ash*(1.-.8*soot_mask));
	clay += vec3(.155,.132,.097)*specks;
	// Рисунок света прерывается на ямках и у опор, без круглой маски.
	float light = clamp(.91+.35*rough+.18*(silk-.5)-.60*marks.b,.27,1.14);
	return vec4(clay,light);
}
