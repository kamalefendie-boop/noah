extends Node
## Развитие Ноя (раздел 16): навыки за новые смерти, стадии стресса, порча памяти,
## срыв «Ной сидит» на первом пределе и конец игры на втором.

## Срыв посчитан: моменты для показа [{at, text, snapshot}] и смерть.
signal breakdown_ready(moments: Array)
## Второй предел: конец игры, сохранение удалено.
signal game_over

const MAX_RANK: int = 3
## Три карты после смерти: сколько карт и сколько из них — связанные с причиной смерти.
const CARDS: int = 3
const RELATED_CARDS: int = 2

var skills: Dictionary = {}
var stages: Array = []
var limit: int = 30
var after_breakdown: int = 20
var corrupt_from: String = ""
## Сколько стресса снимает продвижение (stress.json → relief): important_fact, rescue.
var relief: Dictionary = {}
## Срыв ждёт показа (посчитан при смерти, показывает сцена).
var pending_moments: Array = []
## Идёт расчёт срыва: смерти внутри него не запускают ни срыв, ни сохранение.
var simulating: bool = false
## Требования учителей: навык -> разобранные условия.
var _requires: Dictionary = {}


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
	limit = int(st.get("limit", 30))
	after_breakdown = int(st.get("after_breakdown", 20))
	corrupt_from = str(st.get("corrupt_from", ""))
	relief = {}
	var rd: Dictionary = st.get("relief", {})
	for k: Variant in rd:
		if not ["important_fact", "rescue"].has(str(k)):
			errors.append("stress.json: relief — неизвестный вид «%s» (important_fact, rescue)" % k)
		relief[str(k)] = int(rd[k])
	for m: Variant in ArcData.breakdown_data().get("moments", []):
		if Clock.try_parse_time(str((m as Dictionary).get("at", ""))) < 0:
			errors.append("breakdown.json: не разобрать время момента")


# --- стресс ---------------------------------------------------------------

func stage() -> Dictionary:
	var cur: Dictionary = {"id": "normal", "label": "норма"}
	for s: Variant in stages:
		if Head.stress >= int((s as Dictionary)["from"]):
			cur = s
	return cur


func stage_index() -> int:
	var idx: int = 0
	for i: int in range(stages.size()):
		if Head.stress >= int((stages[i] as Dictionary)["from"]):
			idx = i
	return idx


func _stage_index_of(id: String) -> int:
	for i: int in range(stages.size()):
		if (stages[i] as Dictionary)["id"] == id:
			return i
	return 999


## Вызывается из LoopManager.resolve_death после записи смерти.
## gave_point — смерть дала очко (новая причина и новое знание): карты по причине смерти.
func on_death(cause: String, gave_point: bool) -> void:
	if simulating:
		return
	_grant_scars()
	if Head.skill_deal.is_empty():
		deal(cause if gave_point else "")
	# Порча памяти: на высоких стадиях одна запись журнала становится неуверенной.
	if stage_index() >= _stage_index_of(corrupt_from) and not Head.facts.is_empty():
		var f: String = Head.facts[Rng.head.randi_range(0, Head.facts.size() - 1)]
		Head.corrupted[f] = true
	if Head.stress >= limit:
		if Head.cracked:
			_game_over()
		else:
			_breakdown()


# --- продвижение немного лечит -------------------------------------------

## Важный факт или спасение снимают стресс, каждое один раз за арку (раздел 5, «Смерть»).
## key — «fact:код» или «event:код», kind — important_fact или rescue.
## Пассивный прогон снимков и расчёт срыва голову не трогают.
func relieve(key: String, kind: String) -> void:
	if simulating or SnapshotBuilder.building or Head.relieved.has(key):
		return
	Head.relieved.append(key)
	Head.stress = maxi(0, Head.stress - int(relief.get(kind, 0)))
	Head.dirty = true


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
	Head.dirty = true


## Взять карту номер i (закрытую — вслепую). Под кляксой не берётся. Возвращает код навыка или "".
## Осталось очко — сразу новая раздача.
func choose_card(i: int) -> String:
	if i < 0 or i >= Head.skill_deal.size() or Head.skill_points <= 0:
		return ""
	var card: Dictionary = Head.skill_deal[i]
	if bool(card["blot"]):
		return ""
	var sid: String = str(card["skill"])
	Head.skill_points -= 1
	Head.skills[sid] = mini(MAX_RANK, Head.skill_rank(sid) + 1)
	Head.skill_deal.clear()
	deal("")
	Head.dirty = true
	if LoopManager.booted:
		LoopManager.save()
	return sid


## Приём, который открывает следующая ступень навыка ("" — навык взят до конца).
func next_technique(sid: String) -> String:
	var ranks: Array = (skills.get(sid, {}) as Dictionary).get("ranks", [])
	var r: int = Head.skill_rank(sid)
	return str(ranks[r]) if r < ranks.size() else ""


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

## Первый предел: «Ной сидит». Мир от первой точки считается без показа до смерти;
## игрок видит моменты из breakdown.json. Смерть не даёт ни очка, ни стресса.
func _breakdown() -> void:
	var result: Dictionary = simulate_breakdown()
	pending_moments = result["moments"]
	Head.cracked = true
	Head.stress = mini(Head.stress, after_breakdown)
	Head.deaths.append({
		"cause": str(result["cause"]), "step": int(result["step"]), "x": int(result["x"]), "y": int(result["y"]),
		"from": ArcData.first_point_id(), "to": Head.current_point, "new": false, "arc": Head.arc,
	})
	Head.life += 1
	Head.total_lives += 1
	Head.dirty = true
	breakdown_ready.emit(pending_moments)


## Посчитать «Ной сидит» и вернуть всё как было. Детерминировано: зависит только от данных
## и снимка первой точки.
func simulate_breakdown() -> Dictionary:
	var saved_world: Dictionary = WorldState.snapshot()
	var saved_head: Dictionary = Head.to_dict()
	var saved_rec: Dictionary = Recorder.to_dict()
	var saved_booted: bool = LoopManager.booted
	var saved_queue: Array[String] = World.queue.duplicate()
	LoopManager.booted = false
	simulating = true
	World.clear_queue()
	var first: String = ArcData.first_point_id()
	WorldState.restore(Snapshots.for_point(first))
	WorldState.errand = {"id": "", "status": "abandoned", "away": 0, "stay": 0}  # поручения отключены
	var moments: Array = []
	var marks: Array = []
	for m: Variant in ArcData.breakdown_data().get("moments", []):
		marks.append([Clock.parse_time(str((m as Dictionary)["at"])), str((m as Dictionary).get("text", ""))])
	var life: int = Head.life
	var limit_step: int = WorldState.step + 4 * Clock.STEPS_PER_DAY
	var death: Dictionary = {"cause": "breakdown", "step": WorldState.step, "x": WorldState.noah_x, "y": WorldState.noah_y}
	while WorldState.step < limit_step and WorldState.arc_outcome == "":
		for mk: Variant in marks:
			if int((mk as Array)[0]) == WorldState.step:
				moments.append({"at": int((mk as Array)[0]), "text": str((mk as Array)[1]), "snapshot": WorldState.snapshot()})
		WorldState.errand = {"id": str(Errands.at_step(WorldState.step).get("id", "")), "status": "abandoned", "away": 0, "stay": 0}
		World.step()
		if Head.life != life:
			var last: Dictionary = Head.deaths[Head.deaths.size() - 1]
			death = {"cause": str(last["cause"]), "step": int(last["step"]), "x": int(last["x"]), "y": int(last["y"])}
			break
	WorldState.restore(saved_world)
	Head.from_dict(saved_head)
	Recorder.from_dict(saved_rec)
	World.queue = saved_queue
	LoopManager.booted = saved_booted
	simulating = false
	death["moments"] = moments
	return death


## Второй предел при cracked: финал, автосохранение удаляется, арка начинается заново.
func _game_over() -> void:
	SaveFile.remove_all(LoopManager.save_path)
	game_over.emit()
