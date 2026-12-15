extends Node
## Развитие Ноя (раздел 16): навыки за новые смерти, стадии стресса, порча памяти,
## срыв «Ной сидит» на первом пределе и конец игры на втором.

## Срыв посчитан: моменты для показа [{at, text, snapshot}] и смерть.
signal breakdown_ready(moments: Array)
## Второй предел: конец игры, сохранение удалено.
signal game_over
## Облегчение сняло стресс (kind — важный факт, спасение, близость, пакость, месть; amount — сколько).
## Для интерфейса: короткая реакция Ноя (ревью наград R2).
signal relieved_now(kind: String, amount: int)

const MAX_RANK: int = 3
## Три карты после смерти: сколько карт и сколько из них — связанные с причиной смерти.
const CARDS: int = 3
const RELATED_CARDS: int = 2

var skills: Dictionary = {}
var stages: Array = []
var limit: int = 30
var after_breakdown: int = 20
var corrupt_from: String = ""
## Сколько шагов мира Ной стоит застывший после возврата (stress.json → death.frozen_minutes).
var frozen_steps: int = 0
## Сколько стресса снимает продвижение (stress.json → relief): important_fact, rescue.
var relief: Dictionary = {}
const RELIEF_KINDS: Array[String] = ["important_fact", "rescue", "closeness", "spite", "revenge"]
## Срыв ждёт показа (посчитан при смерти, показывает сцена).
var pending_moments: Array = []
## Идёт расчёт срыва: смерти внутри него не запускают ни срыв, ни сохранение.
var simulating: bool = false
## Требования учителей: навык -> разобранные условия.
var _requires: Dictionary = {}
## Навыки и шрамы, ступени которых читает код (Head.skill_rank, has_scar): при загрузке они должны быть
## в skills.json и в шрамах стадий stress.json (аудит 11.12, О1). Новый код навыка в коде — сюда же
## (тест test_audit_fable_12_11 сверяет список с кодом).
const CODE_SKILLS: Array[String] = ["cooking", "herbs_wounds", "knife_close", "sleight", "stealth", "throwing"]
const CODE_SCARS: Array[String] = ["cold_hands", "jumpy", "numb"]
## Числа навыков, которые читает код (skills.json → numbers): навык → ключи. Нет числа — ошибка данных.
const CODE_NUMBERS: Dictionary = {
	"throwing": ["far_cells"],
	"stealth": ["view_cells"],
	"cooking": ["needle_slow"],
	"herbs_wounds": ["poison_factor"],
}


func load_arc(errors: Array[String]) -> void:
	skills = ArcData.skills()
	_requires = {}
	for id: Variant in skills:
		var sd: Dictionary = skills[id]
		_requires[str(id)] = Rules.compile_conditions(sd.get("requires", []), "skills.json: %s" % id, errors)
		for o: Variant in sd.get("offered_on", []):
			var cause: String = str(o).trim_prefix("death:")
			if not ArcData.has_death_cause(cause):
				errors.append("skills.json: %s — offered_on: нет причины смерти «%s»" % [id, cause])
	var st: Dictionary = ArcData.stress_data()
	stages = st.get("stages", [])
	# Стадии по возрастанию порога, у каждой — числа тела; глаголы по жизням — из списка (аудит, К23).
	var prev: int = -1
	for stg: Variant in stages:
		var sd: Dictionary = stg
		if int(sd.get("from", -1)) <= prev:
			errors.append("stress.json: стадии должны идти по возрастанию from")
		prev = int(sd.get("from", -1))
		for key: String in ["id", "from", "sleepy_hours", "collapse_hours"]:
			if not sd.has(key):
				errors.append("stress.json: у стадии «%s» нет поля %s" % [sd.get("id", "?"), key])
		if sd.has("hunger_hours"):
			errors.append("stress.json: у стадии «%s» hunger_hours — голод одинаков на всех стадиях: body.hunger_hours" % sd.get("id", "?"))
		# Ложные значки (правило трёх раз): [1 из N при «видел раз», 1 из M при «видел дважды»].
		if sd.has("false_icons"):
			var fi: Array = sd["false_icons"] if sd["false_icons"] is Array else []
			if fi.size() != 2 or int(fi[0]) < 1 or int(fi[1]) < 1:
				errors.append("stress.json: у стадии «%s» false_icons — два числа «один из N» (видел раз, дважды)" % sd.get("id", "?"))
		if sd.has("scar"):
			for key: String in ["id", "name", "plus", "minus"]:
				if not (sd["scar"] as Dictionary).has(key):
					errors.append("stress.json: у шрама стадии «%s» нет поля %s" % [sd.get("id", "?"), key])
	if int((st.get("body", {}) as Dictionary).get("hunger_hours", 0)) <= 0:
		errors.append("stress.json: нет body.hunger_hours — через сколько часов после еды Ной голоден")
	limit = int(st.get("limit", 30))
	after_breakdown = int(st.get("after_breakdown", 20))
	corrupt_from = str(st.get("corrupt_from", ""))
	# Застывание после возврата — в игровых минутах, дробь округляется до шага (раздел 5).
	var dd: Variant = st.get("death", {})
	var fm: Variant = (dd as Dictionary).get("frozen_minutes") if dd is Dictionary else null
	frozen_steps = 0
	if not (fm is float or fm is int) or float(fm) < 0.0:
		errors.append("stress.json: нет death.frozen_minutes — сколько игровых минут Ной стоит застывший после возврата (0 — не стоит)")
	else:
		frozen_steps = roundi(float(fm) * float(Clock.STEPS_PER_MINUTE))
	for c: Variant in ArcData.death_causes():
		var killer: String = ArcData.death_killer(str(c))
		if killer != "" and not ArcData.npcs().has(killer):
			errors.append("deaths.json: %s — killer: нет человека «%s»" % [c, killer])
		var cd: Dictionary = ArcData.death_causes()[c]
		if cd.has("way") and not ArcData.death_ways().has(str(cd["way"])):
			errors.append("deaths.json: %s — way: нет способа «%s» в ways" % [c, cd["way"]])
	relief = {}
	var rd: Dictionary = st.get("relief", {})
	for k: Variant in rd:
		if not RELIEF_KINDS.has(str(k)):
			errors.append("stress.json: relief — неизвестный вид «%s» (%s)" % [k, ", ".join(RELIEF_KINDS)])
		relief[str(k)] = int(rd[k])
	for m: Variant in ArcData.breakdown_data().get("moments", []):
		if Clock.try_parse_time(str((m as Dictionary).get("at", ""))) < 0:
			errors.append("breakdown.json: не разобрать время момента")
	if not ArcData.has_death_cause(Head.BREAKDOWN):
		errors.append("deaths.json: нет причины «%s» — запись срыва в списке смертей" % Head.BREAKDOWN)
	for sid: String in CODE_SKILLS:
		if not skills.has(sid):
			errors.append("skills.json: нет навыка «%s» — его ступени читает код (Development.CODE_SKILLS)" % sid)
	for sid: Variant in CODE_NUMBERS:
		var nums: Variant = (skills.get(sid, {}) as Dictionary).get("numbers", {})
		for key: Variant in CODE_NUMBERS[sid]:
			if not (nums is Dictionary and (nums as Dictionary).has(key)):
				errors.append("skills.json: у навыка «%s» нет numbers.%s — число читает код (Development.CODE_NUMBERS)" % [sid, key])
	var scars: Array[String] = []
	for stg: Variant in stages:
		var scar: Variant = (stg as Dictionary).get("scar", {})
		if scar is Dictionary and (scar as Dictionary).has("id"):
			scars.append(str((scar as Dictionary)["id"]))
	for sc: String in CODE_SCARS:
		if not scars.has(sc):
			errors.append("stress.json: нет шрама «%s» ни у одной стадии — его механику знает код (Development.CODE_SCARS)" % sc)


# --- стресс ---------------------------------------------------------------

## Цена смерти в стрессе (раздел 5, «Смерть», п. 5): +1; тяжёлая или повторная без нового — +2.
## Тяжёлая и повторная не перемножаются, берётся большее (решено 10 декабря 2026, ревью наград R1).
static func death_cost(heavy: bool, stale: bool) -> int:
	return 2 if heavy or stale else 1


## Последнее предупреждение (раздел 16): самая дорогая смерть (+2) доведёт до предела
## (до срыва, а после срыва — до конца). Читает только Head.
func on_edge() -> bool:
	return Head.stress < limit and Head.stress + death_cost(true, true) >= limit


## Мысль Ноя на краю (stress.json → last_warning: breakdown — до срыва, end — до конца).
func edge_thought() -> String:
	var w: Dictionary = ArcData.stress_data().get("last_warning", {})
	return str(w.get("end" if Head.cracked else "breakdown", ""))

## Стадия стресса — высшая достигнутая (ревью избыточности B6): начались кошмары — уже не уйдут,
## даже если облегчение опустило стресс ниже их начала. Срыв и предел — по числу стресса.
func stage() -> Dictionary:
	if stages.is_empty():
		return {"id": "normal", "label": "норма"}
	return stages[stage_index()]


func stage_index() -> int:
	return maxi(_stress_stage(), Head.top_stage)


## Стадия по одному числу стресса (без памяти о высшей).
func _stress_stage() -> int:
	var idx: int = 0
	for i: int in range(stages.size()):
		if Head.stress >= int((stages[i] as Dictionary)["from"]):
			idx = i
	return idx


## Запомнить достигнутую стадию (после смерти, когда стресс вырос).
func note_stage() -> void:
	if not simulating and not SnapshotBuilder.building:
		Head.top_stage = stage_index()


func _stage_index_of(id: String) -> int:
	for i: int in range(stages.size()):
		if (stages[i] as Dictionary)["id"] == id:
			return i
	return 999


## Вызывается из LoopManager.resolve_death после записи смерти.
## gave_point — смерть дала очко (новая причина и новое знание): карты по причине смерти.
func on_death(cause: String, gave_point: bool, by: String = "") -> void:
	if simulating:
		return
	note_stage()
	# Смертельная обида — на исполнителя, если это человек (каркас, раздел 2; #116).
	if ArcData.npcs().has(by):
		add_grudge(by, "mortal")
	_grant_scars()
	if Head.skill_deal.is_empty():
		deal(cause if gave_point else "")
	# Порча памяти: на высоких стадиях одна запись журнала становится неуверенной. Запись, которую
	# Ной узнал в трёх разных жизнях, не портится (правило трёх раз, раздел 8).
	if stage_index() >= _stage_index_of(corrupt_from):
		var weak: Array[String] = []
		for f: String in Head.facts:
			if Head.fact_life_count(f) < 3:
				weak.append(f)
		if not weak.is_empty():
			Head.corrupted[weak[Rng.head.randi_range(0, weak.size() - 1)]] = true
	if Head.stress >= limit:
		if not Head.cracked:
			_breakdown()
		elif not Settings.test_build_on():
			_game_over()
		elif not Head.beyond_limit():
			# Один раз за прохождение. Стресс, шрамы и обычный возврат не меняются.
			Head.last_death()["second_limit"] = true


# --- продвижение немного лечит -------------------------------------------

## Облегчение (раздел 5): важный факт, спасение, близость, пакость, большая месть — каждое один раз
## за арку (key — «fact:код», «event:код», «closeness:кто»…). Снимает целиком (не ниже нуля); стадия
## при этом не откатывается — она высшая достигнутая. Если стресс не уменьшился, отметка остаётся
## свободной и мысли об облегчении нет. Вернёт, сколько сняло. Пассивный прогон снимков и расчёт
## срыва голову не трогают.
func relieve(key: String, kind: String, divisor: int = 1) -> int:
	# В шаге смерти (после отметки die) облегчения нет: мир откатится (аудит 11.12, К5).
	if not _counts() or Head.relieved.has(key):
		return 0
	var got: int = mini(Head.stress, int(relief.get(kind, 0)) / maxi(1, divisor))
	if got <= 0:
		return 0
	Head.relieved.append(key)
	Head.stress -= got
	Head.dirty = true
	relieved_now.emit(kind, got)
	return got


## Где в этой арке впервые было облегчение этого вида (порядок Head.relieved), -1 — не было.
## Для эпилога: relief:closeness,revenge — «грелся у людей — и зарезал».
func relief_index(kind: String) -> int:
	var prefix: String = {"important_fact": "fact:", "rescue": "event:", "closeness": "closeness:",
			"spite": "spite:", "revenge": "revenge"}.get(kind, "")
	for i: int in range(Head.relieved.size()):
		if prefix != "" and Head.relieved[i].begins_with(prefix):
			return i
	return -1


## Мысль Ноя на кнопке облегчения (ревью наград R2, R6; ревью избыточности B6; только показ):
## близость и пакость — «Мне это нужно» (need); с этим человеком уже было или после большой мести —
## «Уже не греет» (spent); близость со шрамом «Онемевший» — «Уже не так греет» (numb); большая
## месть — всегда «После этого теплее уже не будет» (revenge). Тексты — stress.json → relief_thoughts.
## Нет облегчения — "".
func relief_thought(kind: String, who: String) -> String:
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


# --- обиды, месть, пакости, близость (раздел 5, «Обиды и месть») ---------

## Пишет ли поступок в голову: не пассивный прогон, не расчёт срыва и не шаг смерти после отметки
## die() (мир откатится — этого не было; аудит 11.12, К5). Обида на убийцу пишется уже после отметки.
func _counts() -> bool:
	return not simulating and not SnapshotBuilder.building and not LoopManager.has_pending_death()


## Обида Ноя на человека: mortal — убивал Ноя (killer у причины смерти), petty — ударил, высмеял.
func add_grudge(who: String, kind: String) -> void:
	if not _counts():
		return
	var kinds: Array = Head.grudges.get(who, [])
	if not kinds.has(kind):
		kinds.append(kind)
		Head.grudges[who] = kinds
		Head.dirty = true


func has_grudge(who: String, kind: String = "") -> bool:
	var kinds: Array = Head.grudges.get(who, [])
	return not kinds.is_empty() if kind == "" else kinds.has(kind)


## Ной убил человека. Жестокость растёт всегда. Смертельная обида — большая месть: первая за
## арку снимает стресс, и после неё близость больше не лечит. Без обиды — просто убийство.
func on_kill(who: String) -> void:
	if not _counts():
		return
	Head.cruelty += 1
	Head.dirty = true
	if who != "" and has_grudge(who, "mortal"):
		relieve("revenge", "revenge")
		Head.avenged = true


## Мелкая пакость тому, на кого есть мелкая обида: облегчение раз за арку с каждым, без жестокости.
func spite(who: String) -> void:
	if has_grudge(who, "petty"):
		relieve("spite:" + who, "spite")


## Тихий момент с тем, кто к Ною добр: раз за арку с каждым; после большой мести не лечит.
## Близость (раздел 5): после большой мести не лечит. Шрамы (раздел 16): «Онемевший» — вдвое меньше,
## «Холодные руки» — близости нет вовсе (и действий с ней на месте нет, Actions). Тому, кому Ной сказал
## жестокое (Head.cruel_to), — до конца арки не лечит (раздел 8, «Жестокие реплики»).
func closeness(who: String) -> void:
	if Head.avenged or has_scar("cold_hands") or Head.cruel_to.has(who):
		return
	relieve("closeness:" + who, "closeness", 2 if has_scar("numb") else 1)


# --- три карты после смерти ----------------------------------------------

## Колода: навыки арки со свободной ступенью, у которых выполнен requires (учитель известен).
func deck() -> Array[String]:
	var out: Array[String] = []
	var ids: Array = skills.keys()
	ids.sort()
	for id: Variant in ids:
		var sid: String = str(id)
		if Head.skill_rank(sid) < MAX_RANK and Rules.check(_requires[sid]):
			out.append(sid)
	return out


## Раздать карты, если есть очко и выбор ещё не ждёт. Две карты — навыки, связанные
## с причиной смерти, третья — любой другой из колоды; связанных меньше — добор из колоды.
## Стадия стресса закрывает карты (stress.json, closed_cards), после срыва одна под кляксой.
## Всё решает поток головы; мир раздача не трогает. Колода пуста — очко копится.
func deal(cause: String) -> void:
	if Head.skill_points <= 0 or not Head.skill_deal.is_empty():
		return
	var pool: Array[String] = deck()
	if pool.is_empty():
		return
	var related: Array[String] = []
	for sid: String in pool:
		if cause != "" and ((skills[sid] as Dictionary).get("offered_on", []) as Array).has("death:" + cause):
			related.append(sid)
	var picks: Array[String] = []
	while picks.size() < RELATED_CARDS and not related.is_empty():
		picks.append(related.pop_at(Rng.head.randi_range(0, related.size() - 1)))
	var rest: Array[String] = []
	for sid: String in pool:
		if not picks.has(sid):
			rest.append(sid)
	while picks.size() < CARDS and not rest.is_empty():
		picks.append(rest.pop_at(Rng.head.randi_range(0, rest.size() - 1)))
	var open: Array[int] = []
	for i: int in range(picks.size()):
		open.append(i)
	var blot: int = -1
	if Head.cracked and picks.size() >= 2:
		blot = open.pop_at(Rng.head.randi_range(0, open.size() - 1))
	var closed: Array[int] = []
	var n_closed: int = mini(int(stage().get("closed_cards", 0)), open.size())
	while closed.size() < n_closed:
		closed.append(open.pop_at(Rng.head.randi_range(0, open.size() - 1)))
	for i: int in range(picks.size()):
		Head.skill_deal.append({"skill": picks[i], "closed": closed.has(i), "blot": i == blot})
		if not closed.has(i):
			Head.note_skill(picks[i])
	Head.dirty = true
	SessionLog.cards_dealt(cause, Head.skill_deal)


## Взять карту номер i (закрытую — вслепую). Под кляксой не берётся. Возвращает код навыка или "".
## Осталось очко — сразу новая раздача.
func choose_card(i: int) -> String:
	if i < 0 or i >= Head.skill_deal.size() or Head.skill_points <= 0:
		return ""
	var card: Dictionary = Head.skill_deal[i]
	if bool(card["blot"]):
		return ""
	var sid: String = str(card["skill"])
	SessionLog.card_taken(sid, bool(card["closed"]))
	Head.skill_points -= 1
	Head.skills[sid] = mini(MAX_RANK, Head.skill_rank(sid) + 1)
	Head.note_skill(sid)
	Head.skill_deal.clear()
	deal("")
	Head.dirty = true
	if LoopManager.booted:
		LoopManager.save()
	return sid


## Число подгонки навыка из skills.json → numbers (все числа — в данных).
func skill_number(sid: String, key: String) -> float:
	var nums: Variant = (skills.get(sid, {}) as Dictionary).get("numbers", {})
	return float((nums as Dictionary).get(key, 0.0)) if nums is Dictionary else 0.0


## Что даёт «каждая ступень» навыка: число из данных × ступень Ноя (0 без навыка).
func per_rank(sid: String, key: String) -> float:
	return skill_number(sid, key) * float(Head.skill_rank(sid))


## «Травы и раны» 3: срок яда в ране дольше в poison_factor раз (пока Ной не вылечил).
func poison_hours(base: int) -> int:
	if Head.skill_rank("herbs_wounds") < MAX_RANK:
		return base
	return roundi(float(base) * maxf(1.0, skill_number("herbs_wounds", "poison_factor")))


## «Кухня»: скорость стрелки дозы — доля обычной; за каждую ступень теряет needle_slow (не меньше четверти).
func pour_speed_factor() -> float:
	return maxf(0.25, 1.0 - per_rank("cooking", "needle_slow"))


# --- шрамы смерти ---------------------------------------------------------

## Шрамы стадий, до которых Ной уже дошёл: {id, name, plus, minus} по порядку получения.
## Шрам смерти уже получен (механика шрамов читает это; «Пуганый» — jumpy).
func has_scar(id: String) -> bool:
	return Head.scars.has(id)


func scar_list() -> Array[Dictionary]:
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


func _grant_scars() -> void:
	var idx: int = stage_index()
	for i: int in range(mini(idx + 1, stages.size())):
		var scar: Dictionary = (stages[i] as Dictionary).get("scar", {})
		if not scar.is_empty() and not Head.scars.has(str(scar["id"])):
			Head.scars.append(str(scar["id"]))


# --- срыв и конец игры ----------------------------------------------------

## Считать срыв порциями по кадрам (включает camp.gd; аудит Fable 11 декабря 2026, П1): расчёт —
## тысячи шагов мира, одним куском окно висело секунды. Смерть записывается и сохраняется сразу,
## с отметкой Head.breakdown_pending; срыв досчитывается в следующих кадрах (breakdown_tick) под
## затемнением и применяется к голове тем же кодом, что и сразу. В тестах и без графики — сразу.
var async_breakdown: bool = false
var _job: Dictionary = {}


## Срыв наступил и ещё считается: мир на это время не шагает, ввод не принимается.
func breakdown_running() -> bool:
	return Head.breakdown_pending


## Первый предел: «Ной сидит». Мир от первой точки считается без показа до смерти;
## игрок видит моменты из breakdown.json. Смерть не даёт ни очка, ни стресса.
## Запись в списке смертей — со всеми полями; причина — Head.BREAKDOWN (словами Ноя из deaths.json),
## от чего погиб сидящий Ной — real_cause: новизну этой причины срыв не тратит (аудит 11.12, М3, К3).
func _breakdown() -> void:
	if async_breakdown:
		Head.breakdown_pending = true
		Head.dirty = true
		return
	_apply_breakdown(simulate_breakdown())


## Досчитать отложенный срыв, тратя не больше budget_ms за вызов. Кончил — применяет к голове,
## шлёт breakdown_ready и вернёт true. Пока считается, глобальный мир — мир расчёта: никто, кроме
## этого вызова, не должен его трогать (camp.gd ничего не делает, пока breakdown_running()).
func breakdown_tick(budget_ms: int) -> bool:
	if not Head.breakdown_pending:
		return true
	if _job.is_empty():
		_job = _sim_begin()
	if not _sim_advance(_job, budget_ms):
		return false
	var result: Dictionary = _sim_end(_job)
	_job = {}
	_apply_breakdown(result)
	return true


func _apply_breakdown(result: Dictionary) -> void:
	Head.breakdown_pending = false
	pending_moments = result["moments"]
	Head.cracked = true
	Head.stress = mini(Head.stress, after_breakdown)
	Head.deaths.append({
		"cause": Head.BREAKDOWN, "real_cause": str(result["cause"]), "way": Head.BREAKDOWN, "by": LoopManager.UNKNOWN,
		"step": int(result["step"]), "x": int(result["x"]), "y": int(result["y"]),
		"from": ArcData.first_point_id(), "to": Head.current_point, "new": false, "point": false, "arc": Head.arc,
		"heavy": false, "fresh": false, "stale": false, "further": false, "rec": -1,
	})
	Head.life += 1
	Head.total_lives += 1
	Head.dirty = true
	breakdown_ready.emit(pending_moments)


## Посчитать «Ной сидит» и вернуть всё как было. Детерминировано: зависит только от данных
## и снимка первой точки. Сразу целиком; по кадрам — те же _sim_begin / _sim_advance / _sim_end.
func simulate_breakdown() -> Dictionary:
	var job: Dictionary = _sim_begin()
	_sim_advance(job, -1)
	return _sim_end(job)


func _sim_begin() -> Dictionary:
	var job: Dictionary = {
		"world": WorldState.snapshot(), "head": Head.to_dict(), "rec": Recorder.to_dict(),
		"booted": LoopManager.booted, "queue": World.queue.duplicate(),
	}
	LoopManager.booted = false
	simulating = true
	World.clear_queue()
	var first: String = ArcData.first_point_id()
	WorldState.restore(Snapshots.for_point(first))
	WorldState.errand = {"id": "", "status": "abandoned", "away": 0, "stay": 0}  # поручения отключены
	var marks: Array = []
	for m: Variant in ArcData.breakdown_data().get("moments", []):
		marks.append([Clock.parse_time(str((m as Dictionary)["at"])), str((m as Dictionary).get("text", ""))])
	job["marks"] = marks
	job["moments"] = []
	job["life"] = Head.life
	job["limit"] = WorldState.step + 4 * Clock.STEPS_PER_DAY
	job["death"] = {"cause": Head.BREAKDOWN, "step": WorldState.step, "x": WorldState.noah_x, "y": WorldState.noah_y}
	job["stuck"] = 0
	job["done"] = false
	return job


## Шагать мир расчёта, пока не кончится (смерть, конец арки, четыре дня) или не выйдет budget_ms
## (-1 — без предела). Порядок шагов не зависит от того, на сколько вызовов он разбит.
func _sim_advance(job: Dictionary, budget_ms: int) -> bool:
	var t0: int = Time.get_ticks_msec()
	var life: int = int(job["life"])
	while not bool(job["done"]):
		if WorldState.step >= int(job["limit"]) or WorldState.arc_outcome != "":
			job["done"] = true
			break
		for mk: Variant in job["marks"]:
			if int((mk as Array)[0]) == WorldState.step:
				(job["moments"] as Array).append({"at": int((mk as Array)[0]), "text": str((mk as Array)[1]),
						"snapshot": WorldState.snapshot()})
		WorldState.errand = {"id": str(Errands.at_step(WorldState.step).get("id", "")), "status": "abandoned", "away": 0, "stay": 0}
		var before: int = WorldState.step
		World.step()
		if WorldState.step == before and not Combat.waits_for_noah() and Head.life == life:
			job["stuck"] = int(job["stuck"]) + 1
			if int(job["stuck"]) > 1000:
				push_error("Срыв: время встало на шаге %d — расчёт прерван" % WorldState.step)
				job["done"] = true
				break
		if Head.life != life:
			var last: Dictionary = Head.deaths[Head.deaths.size() - 1]
			job["death"] = {"cause": str(last["cause"]), "step": int(last["step"]), "x": int(last["x"]), "y": int(last["y"])}
			job["done"] = true
			break
		if budget_ms >= 0 and Time.get_ticks_msec() - t0 >= budget_ms:
			break
	return bool(job["done"])


func _sim_end(job: Dictionary) -> Dictionary:
	WorldState.restore(job["world"])
	Head.from_dict(job["head"])
	Recorder.from_dict(job["rec"])
	World.queue = job["queue"]
	LoopManager.booted = bool(job["booted"])
	simulating = false
	var death: Dictionary = job["death"]
	death["moments"] = job["moments"]
	return death


## Второй предел при cracked: финал, автосохранение удаляется, арка начинается заново.
func _game_over() -> void:
	LoopManager.game_over = true
	SaveFile.remove_all(LoopManager.save_path)
	game_over.emit()
