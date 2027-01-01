class_name Growth
extends RefCounted
## Рост и стресс Ноя для систем мира (раздел 16): стадии, облегчение, обиды, навыки и шрамы — чтение
## и простые правки головы по данным арки. Средний слой (раздел 3 «Слои», шаг 2b, #148): системы
## зовут его, а не Development (смерть, карты, срыв — верхний слой). Данные кладёт Development.load_arc.

static var skills: Dictionary = {}
static var stages: Array = []
static var limit: int = 30
## Сколько стресса снимает облегчение по видам (stress.json → relief; StateSchema.RELIEF_KINDS).
static var relief: Dictionary = {}
## Последняя ступень навыка (Development.MAX_RANK).
const MAX_RANK: int = 3
const RELIEF_KINDS: Array[String] = StateSchema.RELIEF_KINDS


## Цена смерти в стрессе (раздел 5, «Смерть», п. 5): +1; тяжёлая или повторная без нового — +2.
## Тяжёлая и повторная не перемножаются, берётся большее (решено 10 декабря 2026, ревью наград R1).
static func death_cost(heavy: bool, stale: bool) -> int:
	return 2 if heavy or stale else 1


## Последнее предупреждение (раздел 16): самая дорогая смерть (+2) доведёт до предела
## (до срыва, а после срыва — до конца). Читает только Head.
static func on_edge() -> bool:
	return Head.stress < limit and Head.stress + death_cost(true, true) >= limit


## Мысль Ноя на краю (stress.json → last_warning: breakdown — до срыва, end — до конца).
static func edge_thought() -> String:
	var w: Dictionary = ArcData.stress_data().get("last_warning", {})
	return str(w.get("end" if Head.cracked else "breakdown", ""))


## Стадия стресса — высшая достигнутая (ревью избыточности B6): начались кошмары — уже не уйдут,
## даже если облегчение опустило стресс ниже их начала. Срыв и предел — по числу стресса.
static func stage() -> Dictionary:
	if stages.is_empty():
		return {"id": "normal", "label": "норма"}
	return stages[stage_index()]


static func stage_index() -> int:
	return maxi(_stress_stage(), Head.top_stage)


## Стадия по одному числу стресса (без памяти о высшей).
static func _stress_stage() -> int:
	var idx: int = 0
	for i: int in range(stages.size()):
		if Head.stress >= int((stages[i] as Dictionary)["from"]):
			idx = i
	return idx


## Запомнить достигнутую стадию (после смерти, когда стресс вырос).
static func note_stage() -> void:
	if not RunState.simulating and not RunState.building:
		Head.top_stage = stage_index()


static func _stage_index_of(id: String) -> int:
	for i: int in range(stages.size()):
		if (stages[i] as Dictionary)["id"] == id:
			return i
	return 999


## Облегчение (раздел 5): важный факт, спасение, близость, пакость, большая месть — каждое один раз
## за арку (key — «fact:код», «rescue:кто:шаг», «closeness:кто»…). Снимает целиком (не ниже нуля); стадия
## при этом не откатывается — она высшая достигнутая. Если стресс не уменьшился, отметка остаётся
## свободной и мысли об облегчении нет. Вернёт, сколько сняло. Пассивный прогон снимков и расчёт
## срыва голову не трогают.
static func relieve(key: String, kind: String, divisor: int = 1) -> int:
	# В шаге смерти (после отметки die) облегчения нет: мир откатится (аудит 11.12, К5).
	if not counts() or Head.relieved.has(key):
		return 0
	var got: int = mini(Head.stress, int(relief.get(kind, 0)) / maxi(1, divisor))
	if got <= 0:
		return 0
	Head.relieved.append(key)
	Head.stress -= got
	Head.dirty = true
	Head.relieved_now.emit(kind, got)
	return got


## Где в этой арке впервые было облегчение этого вида (порядок Head.relieved), -1 — не было.
## Для эпилога: relief:closeness,revenge — «грелся у людей — и зарезал».
static func relief_index(kind: String) -> int:
	var prefix: String = {"important_fact": "fact:", "rescue": "rescue:", "closeness": "closeness:",
			"spite": "spite:", "revenge": "revenge", "overcome": "overcome:",
			"deceit": "deceit:", "threaten": "threaten:", "safety": "safety:"}.get(kind, "")
	for i: int in range(Head.relieved.size()):
		if prefix != "" and Head.relieved[i].begins_with(prefix):
			return i
	return -1


## Мысль Ноя на кнопке облегчения (ревью наград R2, R6; ревью избыточности B6; только показ):
## близость и пакость — «Мне это нужно» (need); с этим человеком уже было или после большой мести —
## «Уже не греет» (spent); близость со шрамом «Онемевший» — «Уже не так греет» (numb); большая
## месть — всегда «После этого теплее уже не будет» (revenge). Тексты — stress.json → relief_thoughts.
## Нет облегчения — "".
static func relief_thought(kind: String, who: String) -> String:
	var t: Dictionary = ArcData.stress_data().get("relief_thoughts", {})
	var calm: String = "Сейчас и так ничего"
	match kind:
		"revenge":
			return str(t.get("revenge", "")) if has_grudge(who, "mortal") else ""
		"closeness":
			# Сказал ему жестокое (раздел 8, «Жестокие реплики») — до конца арки не греет, своя мысль.
			if Head.cruel_to.has(who):
				return str((ArcData.stress_data().get("cruel", {}) as Dictionary).get("closeness_thought", ""))
			if Head.avenged or has_scar("cold_hands") or Head.relieved.has("closeness:" + who):
				return str(t.get("spent", ""))
			if Head.stress == 0:
				return calm
			return str(t.get("numb" if has_scar("numb") else "need", ""))
		"spite":
			if not has_grudge(who, "petty"):
				return ""
			if Head.relieved.has("spite:" + who):
				return str(t.get("spent", ""))
			return calm if Head.stress == 0 else str(t.get("need", ""))
	return ""


## Пишет ли поступок в голову: не пассивный прогон, не расчёт срыва и не шаг смерти после отметки
## die() (мир откатится — этого не было; аудит 11.12, К5). Обида на убийцу пишется уже после отметки.
static func counts() -> bool:
	return not RunState.simulating and not RunState.building and not DeathMark.pending()


## Обида Ноя на человека: mortal — убивал Ноя (killer у причины смерти), petty — ударил, высмеял.
static func add_grudge(who: String, kind: String) -> void:
	if not counts():
		return
	var kinds: Array = Head.grudges.get(who, [])
	if not kinds.has(kind):
		kinds.append(kind)
		Head.grudges[who] = kinds
		Head.dirty = true


static func has_grudge(who: String, kind: String = "") -> bool:
	var kinds: Array = Head.grudges.get(who, [])
	return not kinds.is_empty() if kind == "" else kinds.has(kind)


## Ной убил человека. Жестокость растёт всегда. Смертельная обида — большая месть: первая за
## арку снимает стресс, и после неё близость больше не лечит. Без обиды — просто убийство.
static func on_kill(who: String) -> void:
	if not counts():
		return
	Head.cruelty += 1
	Head.life_pages.witnessed_kill(who)
	Head.dirty = true
	if who != "" and has_grudge(who, "mortal"):
		relieve("revenge", "revenge")
		Head.avenged = true


## Мелкая пакость тому, на кого есть мелкая обида: облегчение раз за арку с каждым, без жестокости.
static func spite(who: String) -> void:
	if has_grudge(who, "petty"):
		relieve("spite:" + who, "spite")


## Тихий момент с тем, кто к Ною добр: раз за арку с каждым; после большой мести не лечит.
## Близость (раздел 5): после большой мести не лечит. Шрамы (раздел 16): «Онемевший» — вдвое меньше,
## «Холодные руки» — близости нет вовсе (и действий с ней на месте нет, Actions). Тому, кому Ной сказал
## жестокое (Head.cruel_to), — до конца арки не лечит (раздел 8, «Жестокие реплики»).
static func closeness(who: String) -> void:
	if Head.avenged or has_scar("cold_hands") or Head.cruel_to.has(who):
		return
	Head.life_pages.episode(who, "warm")
	relieve("closeness:" + who, "closeness", 2 if has_scar("numb") else 1)


## Число подгонки навыка из skills.json → numbers (все числа — в данных).
static func skill_number(sid: String, key: String) -> float:
	var nums: Variant = (skills.get(sid, {}) as Dictionary).get("numbers", {})
	return float((nums as Dictionary).get(key, 0.0)) if nums is Dictionary else 0.0


## Что даёт «каждая ступень» навыка: число из данных × ступень Ноя (0 без навыка).
static func per_rank(sid: String, key: String) -> float:
	return skill_number(sid, key) * float(Head.skill_rank(sid))


## «Травы и раны» 3: срок яда в ране дольше в poison_factor раз (пока Ной не вылечил).
static func poison_hours(base: int) -> int:
	if Head.skill_rank("herbs_wounds") < MAX_RANK:
		return base
	return roundi(float(base) * maxf(1.0, skill_number("herbs_wounds", "poison_factor")))


## «Кухня»: скорость стрелки дозы — доля обычной; за каждую ступень теряет needle_slow (не меньше четверти).
static func pour_speed_factor() -> float:
	return maxf(0.25, 1.0 - per_rank("cooking", "needle_slow"))


## Шрамы стадий, до которых Ной уже дошёл: {id, name, plus, minus} по порядку получения.
## Шрам смерти уже получен (механика шрамов читает это; «Пуганый» — jumpy).
static func has_scar(id: String) -> bool:
	return Head.scars.has(id)


static func scar_list() -> Array[Dictionary]:
	var by_id: Dictionary = {}
	for s: Variant in stages:
		var scar: Dictionary = (s as Dictionary).get("scar", {})
		if not scar.is_empty():
			by_id[str(scar["id"])] = scar
	var out: Array[Dictionary] = []
	for id: String in Head.scars:
		if by_id.has(id):
			out.append(by_id[id])
	return out


# --- копилка (каркас, раздел 7; #120; решение автора 17.12, #284) ----------

## Очки дают не знания, а выдержанное: новый противник (подрался или разошлись без крови) и угроза, которая
## уже убивала (пережил или обошёл; #562). Если в данных арки нет
## stress.json → points_per_arc — потолок очков за арку.
const DEFAULT_POINTS_PER_ARC: int = 15


## Потолок очков за арку (stress.json → points_per_arc).
static func points_cap() -> int:
	return maxi(0, int(ArcData.stress_data().get("points_per_arc", DEFAULT_POINTS_PER_ARC)))


## Пометки в Head.fought (решение автора 26.12.2026, #694): FLED + код — от этого противника Ной сбежал и
## взял половину очка; HALF — половина лежит в копилке и ждёт второй.
const FLED: String = "~"
const HALF: String = "~½"


## Бой кончился, Ной жив (#284): если среди противников есть тот, из боя с кем он ещё не выходил живым
## в этой арке, — очко, одно на бой, сколько бы новых ни было. foes — код именного или «kind:вид».
## fled — просто сбежал: ни раны врагу, ни уворота, — половина очка (#694). Вернулся и победил того, от
## кого сбежал, — вторая половина. ways — чем противник грозил: код -> способ смерти (#695).
static func fought(foes: Array[String], fled: bool = false, ways: Dictionary = {}) -> void:
	if not counts():
		return
	match _credit(foes, fled, ways):
		1:
			_gain_half("fled" if fled else "fight")
		2:
			_gain_point("fight")


## Засчитать противников. Сколько половин очка за это: 2 — есть совсем новый, 1 — сбежал от нового или
## добрал своё с тем, от кого сбегал, 0 — все уже засчитаны. Чем грозили новые — в Head.faced_life.
static func _credit(foes: Array[String], fled: bool, ways: Dictionary = {}) -> int:
	var best: int = 0
	for f: String in foes:
		if f == "" or Head.fought.has(f) or (fled and Head.fought.has(FLED + f)):
			continue
		best = maxi(best, 1 if fled or Head.fought.has(FLED + f) else 2)
		Head.fought.erase(FLED + f)
		Head.fought.append(FLED + f if fled else f)
		var way: String = str(ways.get(f, ""))
		if way != "" and not Head.faced_life.has(way):
			Head.faced_life.append(way)
		Head.dirty = true
	return best


static func has_half() -> bool:
	return Head.fought.has(HALF)


## Половина очка: первая ждёт в копилке, со второй — целое очко.
static func _gain_half(source: String) -> void:
	if Head.arc_points >= points_cap():
		return
	if has_half():
		Head.fought.erase(HALF)
		_gain_point(source)
		return
	Head.fought.append(HALF)
	Trace.write("half_point_gained", [source])
	_think("flee_thought" if source == "fled" else "point_thought")


## Разошлись без крови (решение автора 24.12.2026, #562): человек уже готов был напасть, а Ной остановил его
## словом, откупом или обманом. Очко как за бой с новым противником — и из того же списка: одно на
## человека за арку, подрался с ним или договорился. Он же когда-то убил Ноя — значит, угрозу обошёл;
## averted — чем бы кончилось иначе («способ|исполнитель», CloseCalls.strikes): и от этого ушёл тоже.
static func parted(by: String, averted: Array = []) -> void:
	if not counts() or by == "":
		return
	var cause: String = str((ArcData.npcs().get(by, {}) as Dictionary).get("cause", ""))
	match _credit([by] as Array[String], false, {by: ArcData.death_way(cause)}):
		1:
			_gain_half("parted")
		2:
			_gain_point("parted", "peace_thought")
	for pair: Array in open_threats():
		if averted.has("%s|%s" % pair) or pair[1] == by and not dodge_ways(str(pair[0])).is_empty():
			dodged_pair(str(pair[0]), str(pair[1]))


## «Выжить»: та же угроза снова сработала против Ноя, а он жив. how — как она сработала: combat (бой
## с этим исполнителем кончился), catch (поймал и решал он), poison (его яд попал и Ной выжил);
## у способа смерти — deaths.json → ways.<способ>.survive (по умолчанию combat). Каждая пара — очко
## один раз за арку, преодоление снимает стресс (relief → overcome).
static func survived(by: String, how: String) -> void:
	if not counts():
		return
	for pair: Array in open_threats():
		var way: String = str(pair[0])
		if pair[1] != by or _survive(way) != how:
			continue
		if not Head.survived_life.has(way):
			Head.survived_life.append(way)
		Relations.name_nameless(by, "survived")  # прозвище безымянному (#125)
		_overcome(way, by, "survive", "point_thought")


## Обошёл: та же угроза снова была рядом, а Ной спрятался, ушёл или отговорился (CloseCalls; решение автора
## 24.12.2026, #562). Пара та же, что у «выжить»: пережил или обошёл — очко одно.
static func dodged_pair(way: String, by: String) -> void:
	if counts() and open_threats().has([way, by]):
		_overcome(way, by, "dodge", "dodge_thought")


## От чего Ной умирал в этой арке и с чем ещё не справился: [[способ, исполнитель]] по порядку смертей.
## Неизвестный исполнитель не считается: Ной не узнает его во второй раз.
static func open_threats() -> Array[Array]:
	var out: Array[Array] = []
	for d: Dictionary in Head.deaths:
		if Head.is_breakdown(d) or str(d.get("arc", "")) != Head.arc:
			continue
		var pair: Array = [Head.death_way_of(d), Head.death_by_of(d)]
		if pair[1] != "" and pair[1] != StateSchema.UNKNOWN_EXECUTOR and not out.has(pair) \
				and not Head.survived.has("%s|%s" % pair):
			out.append(pair)
	return out


static func _survive(way: String) -> String:
	return str((ArcData.death_ways().get(way, {}) as Dictionary).get("survive", "combat"))


## Чем грозит этот способ, кроме опасных мест: catch — ловец рядом, combat — враг в засаде (deaths.json →
## ways.<способ>.dodge; нет поля — как срабатывает снова, survive).
static func dodge_ways(way: String) -> Array:
	var how: String = _survive(way)
	return (ArcData.death_ways().get(way, {}) as Dictionary).get("dodge", [how] if how in DODGES else [])


const DODGES: Array[String] = ["combat", "catch"]


static func _overcome(way: String, by: String, source: String, thought: String) -> void:
	var key: String = "%s|%s" % [way, by]
	Head.survived.append(key)
	Head.dirty = true
	_gain_point(source, thought)
	relieve("overcome:" + key, "overcome")


## thought — ключ мысли в stress.json; нет такой — общая point_thought.
static func _gain_point(source: String, thought: String = "point_thought") -> void:
	if Head.arc_points >= points_cap():
		return  # потолок арки (#284)
	Head.arc_points += 1
	Head.skill_points += 1
	Head.dirty = true
	Trace.write("point_gained", [source])
	_think(thought)


static func _think(key: String) -> void:
	var words: Dictionary = ArcData.stress_data()
	var text: String = str(words.get(key, words.get("point_thought", "")))
	if text != "":
		Head.noah_thought.emit("point", text)
