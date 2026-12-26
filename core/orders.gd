class_name Orders
extends RefCounted
## Приказы, которые отдаёт событие, а не распорядок (events.json → task; #561): {text, until, done}.
## Отдан — событие случилось главной веткой (WorldState.fired_once); висит, пока не верно done и не вышел
## срок until. Своего состояния нет, наказаний нет: это только «что мне велели» на экране (DayTasks).
## Поручения по частям дня — Errands.


static func compile(raw: Variant, where: String, errors: Array[String]) -> Dictionary:
	if not raw is Dictionary:
		errors.append("%s — task: нужен словарь {text, until, done}" % where)
		return {}
	var d: Dictionary = raw
	for key: Variant in d:
		if not str(key) in ["text", "until", "done"]:
			errors.append("%s — task: неизвестное поле «%s»" % [where, key])
	var text: String = str(d.get("text", "")).strip_edges()
	var until: int = Clock.try_parse_time(str(d.get("until", "")))
	if text == "":
		errors.append("%s — task: нужны слова text" % where)
	if until < 0:
		errors.append("%s — task: не разобрать срок until «%s»" % [where, d.get("until", "")])
	var done: Array[Dictionary] = Rules.compile_world_conditions(d.get("done", []), where + " task", errors)
	if done.is_empty():
		errors.append("%s — task: нужно условие done" % where)
	return {"text": text, "until": until, "done": done}


## Слова приказов, которые висят сейчас, — в порядке кодов событий.
static func open_texts() -> Array[String]:
	var out: Array[String] = []
	if Troubles.task() != "":
		out.append(Troubles.task())  # велел тот, кто пришёл к Ною сам (#680)
	var ids: Array = WorldState.fired_once.duplicate()
	ids.sort()
	for id: Variant in ids:
		var e: Dictionary = Timeline.events.get(str(id), {})
		var task: Dictionary = e.get("task", {})
		if not task.is_empty() and WorldState.step < int(task["until"]) and not Rules.check(task["done"]):
			out.append(str(task["text"]))
	return out
