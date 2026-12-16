class_name Meetings
extends RefCounted
## Встреча с погибшим (Отклик, особая реакция met_dead; #123): Ной видит живым того, чью смерть
## или тело он видел в прошлой жизни (Head.deaths_seen). Это показ, не мир: строка — мыслью Ноя
## своего вида met_dead (группа «память»: свой цвет, портрет вздрагивает),
## мир от неё не зависит и ничего не пишет. Раз на человека за жизнь; после загрузки может
## повториться один раз (память показа не сохраняется).

## Видит в пределах обрывков речи — так же далеко, как слышит часть фразы.
const RANGE: int = Perception.HEAR_FRAGMENT

static var _life: int = -1
static var _shown: Dictionary = {}


## Конец шага мира (World._after_step). Без графики, в расчётах и в шаге смерти не показываем.
static func after_step() -> void:
	if RunState.building or RunState.simulating or DeathMark.pending() or Head.deaths_seen.is_empty():
		return
	if Head.life != _life:
		_life = Head.life
		_shown = {}
	var here: Vector2i = WorldState.noah_cell()
	var dead: Dictionary = {}
	for d: Dictionary in Head.deaths_seen:
		dead[str(d["who"])] = true
	var codes: Array = dead.keys()
	codes.sort()
	for who: String in codes:
		if _shown.has(who) or not WorldState.npcs.has(who) or str(WorldState.npcs[who].out) != "":
			continue
		if Rules.dist(WorldState.person_cell(who), here) > RANGE:
			continue
		_shown[who] = true
		var text: String = Responses.met_dead_text(who)
		if text != "":
			Head.noah_thought.emit("met_dead", text)
