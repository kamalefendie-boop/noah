extends Node
## События по расписанию и отложенные события (разделы 7 и 12).
## Событие с «at» срабатывает ровно на своём шаге; без «at» — только через event: и event_in:.
## Реактивные события (по состоянию мира) появятся на шаге 5.

## Для интерфейса (журнал событий в углу). Логика на него не подписывается.
signal fired(id: String, label: String)

## Защита от бесконечной цепочки event:a -> event:b -> event:a.
const MAX_CHAIN: int = 32
## fire(): звено-причина — то, чьи последствия сейчас применяются (Rules.cause_link).
const CURRENT_CAUSE: String = "<cause>"

## Код -> {id, label, at, when, if, then, else_if [{if, then}], else, lines}
var events: Dictionary = {}
## Код реплики -> текст с границами обрывков для раздела «Недослышанное».
var line_text: Dictionary = {}
## Шаг -> коды событий с этим «at», по коду.
var by_step: Dictionary = {}
## Реактивные события (when), по коду.
var reactive: Array[String] = []
var _depth: int = 0


## Поля события. Неизвестное поле — ошибка загрузки: «thn» вместо «then» иначе молча ничего не делает.
## crisis — устаревшая пометка: «кризиса арки» в системах нет (каркас, раздел 17; #135), конец арки —
## условием на мир (outcomes.json → end); поле принимается и ничего не делает до перевода серой арки (#129).
## rescue — устаревшая пометка: спасение теперь по миру (Rescues, #141); поле принимается и ничего не
## делает, пока данные серой арки не переведены на каркас (#129).
const EVENT_KEYS: Array[String] = ["id", "label", "at", "when", "if", "then", "else_if", "else", "lines",
		"rescue", "place", "once_per_loop", "chain_text", "crisis", "deed", "thought", "piece", "task"]


func load_arc(errors: Array[String]) -> void:
	events = {}
	line_text = {}
	by_step = {}
	reactive = []
	for raw: Variant in ArcData.events():
		if not raw is Dictionary:
			errors.append("events.json: событие должно быть объектом")
			continue
		var e: Dictionary = raw
		var id: String = str(e.get("id", ""))
		var where: String = "events.json: %s" % id
		for key: Variant in e:
			if not EVENT_KEYS.has(str(key)):
				errors.append("%s — неизвестное поле «%s» (опечатка?)" % [where, key])
		if id.is_empty():
			errors.append("events.json: событие без id")
			continue
		if str(e.get("deed", "")) != "" and not ArcData.deeds().has(str(e["deed"])):
			errors.append("%s — deed: нет вида поступка «%s» (deeds.json)" % [where, e["deed"]])
		if events.has(id):
			errors.append("%s — id повторяется" % where)
			continue
		var at: int = -1
		if e.has("at"):
			at = Clock.try_parse_time(str(e["at"]))
			if at < 0:
				errors.append("%s — не разобрать время «%s»" % [where, e["at"]])
		var else_if: Array = []
		for b: Variant in e.get("else_if", []):
			var branch: Dictionary = b
			else_if.append({
				"if": Rules.compile_world_conditions(branch.get("if"), where + " else_if", errors),
				"then": Rules.compile_effects(branch.get("then"), where + " else_if", errors),
			})
		var lines: Array = []
		for l: Variant in e.get("lines", []):
			var ld: Dictionary = l
			if not ArcData.npcs().has(str(ld.get("who", ""))):
				errors.append("%s — реплика: нет человека «%s»" % [where, ld.get("who", "")])
				continue
			if str(ld.get("fact", "")) != "" and not (Rules.ctx()["facts"] as Dictionary).has(str(ld["fact"])):
				errors.append("%s — реплика: нет факта «%s»" % [where, ld["fact"]])
				continue
			# trait — слух о черте «кто.черта» (#124): услышал реплику целиком — половина грани.
			var about: String = str(ld.get("trait", ""))
			if about != "" and Rules.trait_ref(about, where + " — реплика", errors, false).is_empty():
				continue
			var line_id: String = str(ld.get("id", id + "_" + str(lines.size())))
			line_text[line_id] = str(ld.get("text", ""))
			lines.append({"id": line_id, "who": str(ld["who"]), "text": line_text[line_id], "fact": str(ld.get("fact", "")),
					"trait": about, "loud": bool(ld.get("loud", false))})
		var task: Dictionary = Orders.compile(e["task"], where, errors) if e.has("task") else {}
		var when: Array[Dictionary] = []
		if e.has("when"):
			when = Rules.compile_world_conditions(e.get("when"), where + " when", errors)
			if when.is_empty():
				errors.append("%s — when не может быть пустым" % where)
			else:
				reactive.append(id)
		var place: String = str(e.get("place", ""))
		if place != "" and not ArcData.zones().has(place):
			errors.append("%s — place: нет зоны «%s»" % [where, place])
			place = ""
		var cond_if: Array[Dictionary] = Rules.compile_world_conditions(e.get("if"), where, errors)
		var then: Array[Dictionary] = Rules.compile_effects(e.get("then"), where, errors)
		var otherwise: Array[Dictionary] = Rules.compile_effects(e.get("else"), where + " else", errors)
		# Участники — для «видел ли Ной» (цепочки журнала): кого касаются условия и последствия, кто говорит.
		var people: Array[String] = Rules.effect_people(when)
		Rules.effect_people(cond_if, people)
		Rules.effect_people(then, people)
		Rules.effect_people(otherwise, people)
		for b: Variant in else_if:
			Rules.effect_people((b as Dictionary)["if"], people)
			Rules.effect_people((b as Dictionary)["then"], people)
		for l: Variant in lines:
			var speaker: String = str((l as Dictionary)["who"])
			if speaker != "noah" and not people.has(speaker):
				people.append(speaker)
		people.sort()
		events[id] = {
			"id": id,
			"label": str(e.get("label", id)),
			"at": at,
			"when": when,
			"lines": lines,
			"if": cond_if,
			"then": then,
			"else_if": else_if,
			"else": otherwise,
			"place": place,
			"people": people,
			# Текст звена цепочки в журнале (раздел 11); пусто — событие в цепочку не пишется.
			"chain_text": str(e.get("chain_text", "")),
			# Вид поступка Ноя (deeds.json), если главная ветка случилась (раздел 5, «Поступки»).
			"deed": str(e.get("deed", "")),
			# Мысль Ноя, когда главная ветка случилась (канал мыслей, вид «event»; пусто — без мысли).
			"thought": str(e.get("thought", "")),
			# Приказ, который даёт событие (#561): виден на экране, пока не сделан и не вышел срок (Orders).
			"task": task,
			# Реактивное событие раз за жизнь (по умолчанию) или каждый раз, когда условие снова
			# стало верным (once_per_loop: false).
			"once": bool(e.get("once_per_loop", true)),
			# Кусок истории для Драматурга (#128): сила, время дня, окно, «про Ноя». Сам не срабатывает —
			# время ставит план цикла (Drama); поле проверяет Drama.load_arc.
			"piece": (e.get("piece", {}) as Dictionary).duplicate(true) if e.get("piece") is Dictionary else {},
		}
		if at >= 0:
			if not by_step.has(at):
				by_step[at] = []
			(by_step[at] as Array).append(id)
	for key: Variant in by_step:
		(by_step[key] as Array).sort()
	reactive.sort()


## Вызывается из World.step() в фиксированном порядке модулей.
func on_step(s: int) -> void:
	for id: Variant in by_step.get(s, []):
		fire(str(id))
	# Реактивные: по состоянию мира, в порядке кода; раз за жизнь или на каждом новом «стало верно».
	for id: String in reactive:
		if bool(events[id]["once"]):
			if not WorldState.fired_once.has(id) and Rules.check(events[id]["when"]):
				WorldState.fired_once.append(id)
				fire(id)
			continue
		var on: bool = Rules.check(events[id]["when"])
		var was: bool = WorldState.when_active.has(id)
		if on and not was:
			WorldState.when_active.append(id)
			fire(id)
		elif not on and was:
			WorldState.when_active.erase(id)
	if WorldState.event_queue.is_empty():
		return
	var due: Array = []
	var rest: Array = []
	for q: Variant in WorldState.event_queue:
		var entry: Array = q
		if int(entry[0]) <= s:
			due.append(entry)
		else:
			rest.append(entry)
	if due.is_empty():
		return
	WorldState.event_queue = rest
	for q: Variant in due:
		var entry: Array = q
		fire(str(entry[1]), str(entry[2]) if entry.size() > 2 else "")


## Сработать сейчас: первая подходящая ветка — if/then, else_if по порядку, иначе else.
## parent — звено цепочки, которое прямо вызвало событие (event:, event_in:); по умолчанию —
## то, чьи последствия сейчас применяются.
func fire(id: String, parent: String = CURRENT_CAUSE) -> void:
	if not events.has(id):
		push_error("Timeline: нет события «%s»" % id)
		return
	if _depth >= MAX_CHAIN:
		push_error("Timeline: слишком длинная цепочка событий на «%s»" % id)
		return
	var e: Dictionary = events[id]
	if Orders.postpone(e):
		return  # приказ ещё не отдан: тот, кто велит, идёт искать Ноя (#756)
	_depth += 1
	var branch: Array[Dictionary] = []
	var keys: Array[String] = Rules.condition_keys(e["when"])
	Rules.condition_keys(e["if"], keys)
	var main: bool = Rules.check(e["if"])
	if main:
		branch = e["then"]
	else:
		var matched: bool = false
		for b: Variant in e["else_if"]:
			var br: Dictionary = b
			if Rules.check(br["if"]):
				branch = br["then"]
				Rules.condition_keys(br["if"], keys)
				matched = true
				break
		if not matched:
			branch = e["else"]
	if parent == CURRENT_CAUSE:
		parent = Rules.cause_link
	var link: String = Knowledge.chain_begin("e:" + id, keys, parent)
	var outer: String = Rules.cause_link
	Rules.cause_link = link
	Rules.apply(branch)
	if main and str(e.get("deed", "")) != "" and not RunState.building and not RunState.simulating:
		Head.note_deed(str(e["deed"]))
	Rules.cause_link = outer
	_depth -= 1
	if main and not (e.get("task", {}) as Dictionary).is_empty() and not WorldState.fired_once.has(id):
		WorldState.fired_once.append(id)  # приказ отдан — по этой отметке его видит Orders
	if main and not (e["lines"] as Array).is_empty():
		Perception.overhear(e["lines"])
	# Мысль Ноя — в шаге смерти нет (мир откатится), в пассивном прогоне и расчёте срыва — тоже.
	var thought: String = str(e.get("thought", ""))
	# Спящий ничего не слышит и не узнаёт (#573): событие, которое его будит, к этому месту уже разбудило.
	if main and thought != "" and not DeathMark.pending() and not Body.asleep() \
			and not RunState.building and not RunState.simulating:
		Head.noah_thought.emit("event", thought)
	if not RunState.building:
		Knowledge.chain_end(link, Knowledge.witnessed_event(id))
	if not branch.is_empty() or (main and not (e["lines"] as Array).is_empty()):
		fired.emit(id, str(e["label"]))


## Поставить событие в очередь мира (event_in). Очередь откатывается вместе с миром.
func schedule(id: String, at_step: int) -> void:
	WorldState.event_queue.append([at_step, id, Rules.cause_link])
