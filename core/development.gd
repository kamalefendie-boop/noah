extends Node
## Развитие Ноя (раздел 16): навыки за новые смерти, стадии стресса, порча памяти,
## срыв «Ной сидит» на первом пределе и конец игры на втором.

## Срыв посчитан: моменты для показа [{at, text, snapshot}] и смерть.
signal breakdown_ready(moments: Array)
## Второй предел: конец игры, сохранение удалено.
signal game_over

const MAX_RANK: int = 3
const OFFER_SIZE: int = 2

var skills: Dictionary = {}
var stages: Array = []
var limit: int = 30
var after_breakdown: int = 20
var corrupt_from: String = ""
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
func on_death(cause: String, is_new: bool) -> void:
	if simulating:
		return
	if is_new:
		Head.skill_offer.clear()
		for s: String in offer_for(cause):
			Head.skill_offer.append(s)
	# Порча памяти: на высоких стадиях одна запись журнала становится неуверенной.
	if stage_index() >= _stage_index_of(corrupt_from) and not Head.facts.is_empty():
		var f: String = Head.facts[Rng.head.randi_range(0, Head.facts.size() - 1)]
		Head.corrupted[f] = true
	if Head.stress >= limit:
		if Head.cracked:
			_game_over()
		else:
			_breakdown()


## Навыки, связанные с причиной смерти (учитель известен, ступень не последняя).
## Если связанных нет — самые младшие из доступных.
func offer_for(cause: String) -> Array[String]:
	var related: Array[String] = []
	var others: Array[String] = []
	var ids: Array = skills.keys()
	ids.sort()
	for id: Variant in ids:
		var sid: String = str(id)
		if Head.skill_rank(sid) >= MAX_RANK or not Rules.check(_requires[sid]):
			continue
		if ((skills[sid] as Dictionary).get("offered_on", []) as Array).has("death:" + cause):
			related.append(sid)
		else:
			others.append(sid)
	others.sort_custom(func(a: String, b: String) -> bool:
		return Head.skill_rank(a) < Head.skill_rank(b) or (Head.skill_rank(a) == Head.skill_rank(b) and a < b))
	var out: Array[String] = related.slice(0, OFFER_SIZE)
	for s: String in others:
		if out.size() >= OFFER_SIZE or not related.is_empty():
			break
		out.append(s)
	return out


## Команда skill:<код> — взять ступень за очко.
func choose_skill(id: String) -> void:
	if Head.skill_points <= 0 or not Head.skill_offer.has(id) or Head.skill_rank(id) >= MAX_RANK:
		return
	Head.skill_points -= 1
	Head.skills[id] = Head.skill_rank(id) + 1
	Head.skill_offer.clear()
	Head.dirty = true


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
		"from": ArcData.first_point_id(), "to": Head.current_point, "new": false,
	})
	Head.life += 1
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
