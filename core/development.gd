extends Node
## Развитие Ноя (раздел 16): навыки за новые смерти, стадии стресса, порча памяти,
## срыв «Ной сидит» на первом пределе (второй кончает арку — LoopManager, #119).

## Срыв посчитан: моменты для показа [{at, text, snapshot}] и смерть.
signal breakdown_ready(moments: Array)
const MAX_RANK: int = Growth.MAX_RANK
## Три карты после смерти: сколько карт и сколько из них — связанные с причиной смерти.
const CARDS: int = 3
const RELATED_CARDS: int = 2

var skills: Dictionary:
	get:
		return Growth.skills
	set(value):
		Growth.skills = value
var stages: Array:
	get:
		return Growth.stages
	set(value):
		Growth.stages = value
var limit: int:
	get:
		return Growth.limit
	set(value):
		Growth.limit = value
var after_breakdown: int = 20
var corrupt_from: String = ""
## Сколько шагов мира Ной стоит застывший после возврата (stress.json → death.frozen_minutes).
var frozen_steps: int = 0
## Сколько стресса снимает облегчение по видам (stress.json → relief; StateSchema.RELIEF_KINDS).
var relief: Dictionary:
	get:
		return Growth.relief
	set(value):
		Growth.relief = value
const RELIEF_KINDS: Array[String] = Growth.RELIEF_KINDS
## Срыв ждёт показа (посчитан при смерти, показывает сцена).
var pending_moments: Array = []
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
		# offered_on (#120): death:<причина> (старые данные), way:<способ смерти>, survived:<способ> —
		# пережил такую угрозу в этой жизни.
		for o: Variant in sd.get("offered_on", []):
			var kind: String = str(o).get_slice(":", 0)
			var arg: String = str(o).get_slice(":", 1)
			if kind == "death" and not ArcData.has_death_cause(arg):
				errors.append("skills.json: %s — offered_on: нет причины смерти «%s»" % [id, arg])
			elif (kind == "way" or kind == "survived") and not ArcData.death_ways().has(arg):
				errors.append("skills.json: %s — offered_on: нет способа смерти «%s» (deaths.json → ways)" % [id, arg])
			elif not ["death", "way", "survived"].has(kind):
				errors.append("skills.json: %s — offered_on бывает death:, way: или survived:" % id)
		# Учитель (#120) — человек с умением (npcs.json → character, «teaches:<навык>»), не сюжетный факт.
		var teacher: String = str(sd.get("teacher", ""))
		if teacher != "" and not ((ArcData.npcs().get(teacher, {}) as Dictionary).get("character", {}) as Dictionary) \
				.has("%s:%s" % [StateSchema.TEACHES, id]):
			errors.append("skills.json: %s — teacher «%s»: у него нет умения teaches:%s в npcs.json" % [id, teacher, id])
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
	for w: Variant in ArcData.death_ways():
		var how: String = str((ArcData.death_ways()[w] as Dictionary).get("survive", "combat"))
		if not ["combat", "catch", "poison", "none"].has(how):
			errors.append("deaths.json: ways.%s — survive бывает combat, catch, poison или none" % w)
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

static func death_cost(heavy: bool, stale: bool) -> int:
	return Growth.death_cost(heavy, stale)


func on_edge() -> bool:
	return Growth.on_edge()


func edge_thought() -> String:
	return Growth.edge_thought()

func stage() -> Dictionary:
	return Growth.stage()


func stage_index() -> int:
	return Growth.stage_index()


func _stress_stage() -> int:
	return Growth._stress_stage()


func note_stage() -> void:
	Growth.note_stage()


func _stage_index_of(id: String) -> int:
	return Growth._stage_index_of(id)


## Вызывается из LoopManager.resolve_death после записи смерти.
## Очки копилки (#120) тратятся здесь: по карте на очко, карты — по причине смерти.
func on_death(cause: String, by: String = "") -> void:
	if RunState.simulating:
		return
	note_stage()
	# Смертельная обида — на исполнителя, если это человек (каркас, раздел 2; #116).
	if ArcData.npcs().has(by):
		add_grudge(by, "mortal")
	_grant_scars()
	if Head.skill_deal.is_empty():
		deal(cause)
	# Порча памяти: на высоких стадиях одна запись журнала становится неуверенной. Запись, которую
	# Ной узнал в трёх разных жизнях, не портится (правило трёх раз, раздел 8).
	if stage_index() >= _stage_index_of(corrupt_from):
		var weak: Array[String] = []
		for f: String in Head.facts:
			if Head.fact_life_count(f) < 3:
				weak.append(f)
		if not weak.is_empty():
			Head.corrupted[weak[Rng.head.randi_range(0, weak.size() - 1)]] = true
	# Второй предел при cracked кончает арку (LoopManager.resolve_death, #119); в тестовой сборке —
	# отметка и обычный возврат.
	if Head.stress >= limit:
		if not Head.cracked:
			_offer_breakdown(false)
		elif Settings.test_build_on() and not Head.beyond_limit():
			# Один раз за прохождение. Стресс, шрамы и обычный возврат не меняются.
			Head.last_death()["second_limit"] = true


# --- продвижение немного лечит -------------------------------------------

func relieve(key: String, kind: String, divisor: int = 1) -> int:
	return Growth.relieve(key, kind, divisor)


func relief_index(kind: String) -> int:
	return Growth.relief_index(kind)


func relief_thought(kind: String, who: String) -> String:
	return Growth.relief_thought(kind, who)


# --- обиды, месть, пакости, близость (раздел 5, «Обиды и месть») ---------

func _counts() -> bool:
	return Growth._counts()


func add_grudge(who: String, kind: String) -> void:
	Growth.add_grudge(who, kind)


func has_grudge(who: String, kind: String = "") -> bool:
	return Growth.has_grudge(who, kind)


func on_kill(who: String) -> void:
	Growth.on_kill(who)


func spite(who: String) -> void:
	Growth.spite(who)


func closeness(who: String) -> void:
	Growth.closeness(who)


# --- три карты после смерти ----------------------------------------------

## Колода: навыки арки со свободной ступенью, у которых выполнен requires (учитель известен).
func deck() -> Array[String]:
	var out: Array[String] = []
	var ids: Array = skills.keys()
	ids.sort()
	for id: Variant in ids:
		var sid: String = str(id)
		var teacher: String = str((skills[sid] as Dictionary).get("teacher", ""))
		if Head.skill_rank(sid) < MAX_RANK and Rules.check(_requires[sid]) \
				and (teacher == "" or Faces.knows_teacher(teacher, sid)):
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
	# Связанные карты (#120): по причине и способу смерти и по тому, что Ной пережил в этой жизни.
	var keys: Array[String] = []
	if cause != "":
		keys.append("death:" + cause)
		keys.append("way:" + ArcData.death_way(cause))
	for w: String in Head.survived_life:
		keys.append("survived:" + w)
	var related: Array[String] = []
	for sid: String in pool:
		for k: Variant in (skills[sid] as Dictionary).get("offered_on", []):
			if keys.has(str(k)):
				related.append(sid)
				break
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


## Не брать карты (#120): очко остаётся в копилке до следующей смерти.
func skip_cards() -> void:
	if Head.skill_deal.is_empty():
		return
	SessionLog.event("cards_skipped", {"points": Head.skill_points})
	Head.skill_deal.clear()
	Head.dirty = true
	if LoopManager.booted:
		LoopManager.save()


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


func skill_number(sid: String, key: String) -> float:
	return Growth.skill_number(sid, key)


func per_rank(sid: String, key: String) -> float:
	return Growth.per_rank(sid, key)


func poison_hours(base: int) -> int:
	return Growth.poison_hours(base)


func pour_speed_factor() -> float:
	return Growth.pour_speed_factor()


# --- шрамы смерти ---------------------------------------------------------

func has_scar(id: String) -> bool:
	return Growth.has_scar(id)


func scar_list() -> Array[Dictionary]:
	return Growth.scar_list()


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


# --- срыв с выбором глубины (каркас, раздел 4; #118) ------------------------

## Тесты и инструменты без интерфейса: глубина выбирается сама («near»/«far»); пусто — ждём игрока.
var auto_depth: String = ""


## Куда может увести срыв: ближняя — точка до текущей (пробуждение раньше неё), дальняя — самая ранняя
## из хранимых за неделю, иначе точка ноль. Глубже некуда — обе совпадают с ближайшей ранней.
func breakdown_depths() -> Dictionary:
	var here: int = Snapshots.point_step(Head.current_point)
	var earlier: Array[String] = []
	for w: Variant in Head.wakes:
		var wd: Dictionary = w
		if int(wd["step"]) < here:
			earlier.append(str(wd["id"]))
	var zero: String = ArcData.first_point_id()
	var oldest_kept: int = WorldState.step - ArcData.return_setting("keep_wake_days") * Clock.STEPS_PER_DAY
	var near: String = earlier[earlier.size() - 1] if not earlier.is_empty() else zero
	var far: String = earlier[0] if not earlier.is_empty() else zero
	if Snapshots.point_step(zero) >= oldest_kept and Snapshots.point_step(zero) < here:
		far = zero  # начало арки ещё в пределах недели — туда и ведёт глубокий срыв
	if Snapshots.is_wake(Head.current_point) and earlier.is_empty():
		near = zero
	return {"near": near, "far": far}


## Добровольный срыв (#118): не сорвался ещё ни разу, и последние N смертей подряд вернули Ноя в одну
## и ту же точку (return_points.json → voluntary_breakdown_after).
func can_break_voluntarily() -> bool:
	if Head.cracked or not Head.breakdown_choice.is_empty() or Head.breakdown_pending or Head.current_point == "":
		return false
	var need: int = ArcData.return_setting("voluntary_breakdown_after")
	var streak: int = 0
	for i: int in range(Head.deaths.size() - 1, -1, -1):
		var d: Dictionary = Head.deaths[i]
		if Head.is_breakdown(d) or str(d.get("to", "")) != Head.current_point:
			break
		streak += 1
	return streak >= need


func break_voluntarily() -> void:
	if can_break_voluntarily():
		_offer_breakdown(true)


func _offer_breakdown(voluntary: bool) -> void:
	var depths: Dictionary = breakdown_depths()
	depths["voluntary"] = voluntary
	Head.breakdown_choice = depths
	Head.dirty = true
	if auto_depth != "":
		choose_breakdown(auto_depth)


## Игрок выбрал глубину: «Ной сидит» от этой точки, потом откат туда — мир и память.
func choose_breakdown(depth: String) -> void:
	if Head.breakdown_choice.is_empty() or not ["near", "far"].has(depth):
		return
	Head.breakdown_point = str(Head.breakdown_choice[depth])
	Head.breakdown_choice = {}
	Head.dirty = true
	_breakdown()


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
	var point: String = Head.breakdown_point if Head.breakdown_point != "" else ArcData.first_point_id()
	var from_point: String = Head.current_point
	Head.deaths.append({
		"cause": Head.BREAKDOWN, "real_cause": str(result["cause"]), "way": Head.BREAKDOWN, "by": StateSchema.UNKNOWN_EXECUTOR,
		"step": int(result["step"]), "x": int(result["x"]), "y": int(result["y"]),
		"from": from_point, "to": point, "new": false, "point": false, "arc": Head.arc,
		"heavy": false, "fresh": false, "stale": false, "further": false, "rec": -1,
	})
	Head.life += 1
	Head.total_lives += 1
	# Голова сдвигается, тело остаётся (каркас, раздел 4): мир и память — как в той точке; навыки,
	# стресс, шрамы, трещина, смерти — нет. Всё после точки теряется и проживается заново.
	var memory: Dictionary = Head.zero_head if not Snapshots.is_wake(point) \
			else (Head.wake_record(point).get("head", {}) as Dictionary)
	Head.restore_memory(memory)
	_drop_later_recordings(point)
	Head.current_point = point
	Head.breakdown_point = ""
	WorldState.restore(Snapshots.for_point(point))
	LoopManager.trim_wakes(point)
	WorldState.noah_frozen_until = WorldState.step + frozen_steps
	World.clear_queue()
	Recorder.start_life()
	Knowledge.update_leads()
	Head.dirty = true
	breakdown_ready.emit(pending_moments)


## Записи жизней с точек позже точки срыва — из потерянного: выбросить.
func _drop_later_recordings(point: String) -> void:
	var at: int = Snapshots.point_step(point)
	for key: Variant in Head.recordings.keys():
		if Snapshots.point_step(str(key)) > at or Snapshots.point_step(str(key)) < 0:
			Head.recordings.erase(key)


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
	RunState.simulating = true
	World.clear_queue()
	var first: String = Head.breakdown_point if Head.breakdown_point != "" else ArcData.first_point_id()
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
	RunState.simulating = false
	var death: Dictionary = job["death"]
	death["moments"] = job["moments"]
	return death

