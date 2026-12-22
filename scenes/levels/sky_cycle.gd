extends RefCounted
## Единое время росписи, теней и очагов. Ничего не меняет в Senses.
const HOURS := [0., 4.5, 5.5, 6., 7., 9., 12., 15., 17., 18.5, 19., 20., 21., 22., 24.]
# Пигмент, прямой свет, небо и их интенсивность, по одному ключу на час из HOURS.
const PAPER := ["889cca","8497c2","aa99b7","dda28c","ffefd3","fff9ec","ffffff","fffcf2","ffebca","ffdbb3","ffc49b","d09b9a","9587b0","889cca","889cca"]
const BEAM := ["b5cfff","b5cfff","edbac2","ff985a","ffc37e","ffe4bd","fffaf3","fff4d9","ffd998","ffad63","ff9954","fe9671","a2adf8","b5cfff","b5cfff"]
const SKY := ["9aaadb","9aaadb","c4bcdc","e7c5c6","ffebd4","fff2e4","fff0db","ffefdc","ffe5d4","f3c4bd","e2d4eb","c297bc","adb1dd","9aaadb","9aaadb"]
const POWER := [.72,.54,.42,1.36,2.52,2.26,2.10,2.12,2.27,2.35,2.10,.86,.54,.66,.72]
const FILL := [.39,.39,.45,.54,.64,.60,.59,.59,.59,.61,.68,.57,.42,.39,.39]
const SHADE := [.56,.38,.20,.53,.88,.90,.87,.88,.9,.88,.84,.38,.21,.45,.56]


static func hour_at(step: int) -> float:
	return float(posmod(step,Clock.STEPS_PER_DAY)) / Clock.STEPS_PER_HOUR


static func dusk(step: int) -> float:
	var hour := hour_at(step)
	return 1. - smoothstep(4.75,7.25,hour) + smoothstep(17.6,21.0,hour)


static func direction(hour: float) -> Vector3:
	# Один источник света проходит дневную и лунную дуги. В сумерках его
	# высота минимальна, тень бледнеет. К полуночи направление непрерывно.
	var day := hour >= 5.5 and hour < 20.5
	var phase := (hour - 5.5) / 15. if day else fposmod(hour - 20.5,24.) / 9.
	var azimuth := deg_to_rad((132. if day else 312.) + 180. * phase)
	var arc := sin(PI * phase)
	var height := deg_to_rad(13. + (50. if day else 32.) * arc * arc)
	return Vector3(cos(azimuth)*cos(height),sin(height),sin(azimuth)*cos(height))


static func ramp(colors: Array) -> Gradient:
	var result := Gradient.new()
	var keys := PackedFloat32Array()
	var values := PackedColorArray()
	for i: int in HOURS.size():
		keys.append(float(HOURS[i])/24.)
		values.append(Color(colors[i]))
	result.offsets = keys
	result.colors = values
	return result


static func between(values: Array, hour: float) -> float:
	for i: int in range(1,HOURS.size()):
		if hour <= float(HOURS[i]):
			return lerpf(values[i-1],values[i],smoothstep(HOURS[i-1],HOURS[i],hour))
	return float(values[0])
