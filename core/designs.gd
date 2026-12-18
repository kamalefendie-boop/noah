class_name Designs
extends RefCounted
## Замыслы именных (каркас 14.12, раздел 12 «Живые персонажи»; #127). Данные — <арка>/designs.json:
## у человека желание и страх (грани на странице «Люди», узнаются, как черты: shows — проявление в мире,
## Faces), противоречие (только для автора), стадии замысла — шаги к желанию: условие на мир (if) →
## последствия (then); распорядок стадии пишется в schedules.json условием plan:кто==стадия. К желанию
## человек идёт сам: раз в игровую минуту (World) берётся следующая стадия, если её условие верно.
## Выбыл человек — нить обрывается на своей стадии. Нить опирается не больше чем на двух людей (leans_on);
## выбыла опора — нить переходит на запасную ветку (fallback) с начала. Итоги (results, 2–3) считаются
## в конце арки — первый, чьи if верны — и пишутся в летопись (Outcomes.compose). Состояние нитей —
## в мире: FacesState.of().plans (кто -> {stage, branch}), откатывается.

const MAIN: String = "main"
const FALLBACK: String = "fallback"
const MAX_LEANS: int = 2

## Кто -> {leans_on, main: [{id, if, then}], fallback: [...], results: [{id, label, if}]}; порядок — по коду.
static var _plans: Dictionary = {}


## Слово языка условий замыслов (реестр систем, шаг 3; #235): plan:кто==стадия — нить сейчас на стадии,
## plan:кто>=стадия — дошла или дальше. Разбор по данным и проверка — здесь.
static func register_words() -> void:
	Rules.register_check_word("plan", _compile_plan, _check_plan)


static func _compile_plan(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var pc: Dictionary = Rules.split_compare(arg)
	if pc.is_empty() or not ["==", ">="].has(str(pc["op"])):
		errors.append("%s — нужно «plan:кто==стадия» или «plan:кто>=стадия»" % at)
		return {}
	var pw: String = str(pc["lhs"])
	var pd: Dictionary = ArcData.designs().get(pw, {})
	var ids: Array = []
	for key: String in ["stages", "fallback"]:
		for st: Variant in pd.get(key, []):
			ids.append(str((st as Dictionary).get("id", "")))
	if not ids.has(str(pc["rhs"])):
		errors.append("%s — у замысла «%s» нет стадии «%s» (designs.json)" % [at, pw, pc["rhs"]])
		return {}
	return {"k": "plan", "who": pw, "stage": str(pc["rhs"]), "exact": str(pc["op"]) == "=="}


static func _check_plan(c: Dictionary) -> bool:
	return reached(str(c["who"]), str(c["stage"]), bool(c["exact"]))


static func load_arc(errors: Array[String]) -> void:
	_plans = {}
	var data: Dictionary = ArcData.designs()
	var people: Array = data.keys()
	people.sort()
	for who: Variant in people:
		var w: String = str(who)
		var at: String = "designs.json: %s" % w
		if not ArcData.npcs().has(w) or str((ArcData.npcs()[w] as Dictionary).get("nameless", "")) != "":
			errors.append("%s — замысел бывает только у именного человека из npcs.json" % at)
			continue
		var d: Dictionary = data[who]
		var leans: Array[String] = []
		for p: Variant in d.get("leans_on", []):
			if not ArcData.npcs().has(str(p)) or str(p) == w:
				errors.append("%s — leans_on: нет такого человека «%s»" % [at, p])
			else:
				leans.append(str(p))
		if leans.size() > MAX_LEANS:
			errors.append("%s — нить опирается не больше чем на %d людей (leans_on)" % [at, MAX_LEANS])
		for fc: String in StateSchema.DESIGN_FACETS:
			if not d.has(fc) or str((d[fc] as Dictionary).get("label", "")) == "" \
					or ((d[fc] as Dictionary).get("shows", []) as Array).is_empty():
				errors.append("%s — %s: нужны label и shows (как мир показывает его)" % [at, fc])
		var seen: Dictionary = {}
		var branches: Dictionary = {}
		for b: String in [MAIN, FALLBACK]:
			var key: String = "stages" if b == MAIN else "fallback"
			var list: Array[Dictionary] = []
			for s: Variant in d.get(key, []):
				var sd: Dictionary = s
				var sid: String = str(sd.get("id", ""))
				if sid == "" or seen.has(sid):
					errors.append("%s — %s: пустой или повторный id стадии «%s»" % [at, key, sid])
					continue
				seen[sid] = true
				var where: String = "%s, стадия %s" % [at, sid]
				list.append({"id": sid, "if": Rules.compile_world_conditions(sd.get("if", []), where, errors),
						"then": Rules.compile_effects(sd.get("then", []), where, errors)})
			branches[b] = list
		if (branches[MAIN] as Array).size() < 4 or (branches[MAIN] as Array).size() > 6:
			errors.append("%s — стадий замысла 4–6 (stages)" % at)
		if not leans.is_empty() and (branches[FALLBACK] as Array).is_empty():
			errors.append("%s — есть опоры (leans_on), нужна запасная ветка (fallback)" % at)
		var ends: Array[Dictionary] = []
		for r: Variant in d.get("results", []):
			var rd: Dictionary = r
			var rid: String = str(rd.get("id", ""))
			if rid == "" or str(rd.get("label", "")) == "":
				errors.append("%s — у итога нужны id и label" % at)
				continue
			ends.append({"id": rid, "label": str(rd["label"]),
					"if": Rules.compile_world_conditions(rd.get("if", []), "%s, итог %s" % [at, rid], errors)})
		if ends.size() < 2 or ends.size() > 3:
			errors.append("%s — итогов 2–3 (results)" % at)
		_plans[w] = {"leans_on": leans, MAIN: branches[MAIN], FALLBACK: branches[FALLBACK], "results": ends}


## Желание или страх человека (facet — StateSchema.WANT / FEAR): {label, shows} или пусто.
static func facet(who: String, name: String) -> Dictionary:
	return (ArcData.designs().get(who, {}) as Dictionary).get(name, {})


static func has_plan(who: String) -> bool:
	return _plans.has(who)


## Где нить сейчас: {stage, branch}; stage "" — ещё не начата.
static func state(who: String) -> Dictionary:
	return FacesState.of().plans.get(who, {"stage": "", "branch": MAIN})


## Код стадии и её номер в своей ветке (-1 — не начата / нет такой).
static func stage(who: String) -> String:
	return str(state(who)["stage"])


static func index_of(who: String, stage_id: String) -> Dictionary:
	if not _plans.has(who):
		return {}
	for b: String in [MAIN, FALLBACK]:
		var list: Array = _plans[who][b]
		for i: int in range(list.size()):
			if str((list[i] as Dictionary)["id"]) == stage_id:
				return {"branch": b, "index": i}
	return {}


## plan:кто==стадия — нить сейчас на этой стадии; plan:кто>=стадия — дошла до неё или дальше в той же
## ветке.
static func reached(who: String, stage_id: String, exact: bool) -> bool:
	var now: String = stage(who)
	if now == "":
		return false
	if exact:
		return now == stage_id
	var want: Dictionary = index_of(who, stage_id)
	var cur: Dictionary = index_of(who, now)
	return not want.is_empty() and str(want["branch"]) == str(cur["branch"]) and int(cur["index"]) >= int(want["index"])


## Раз в игровую минуту (World): каждый человек с замыслом — по коду — делает не больше одного шага.
static func on_minute() -> void:
	for who: String in _plans:
		if str(WorldState.npcs[who]["out"]) != "":
			continue  # нить обрывается на своей стадии
		var p: Dictionary = _plans[who]
		var st: Dictionary = state(who)
		var branch: String = str(st["branch"])
		var stage_id: String = str(st["stage"])
		if branch == MAIN and _lost_support(p["leans_on"]):
			branch = FALLBACK
			stage_id = ""
			FacesState.of().plans[who] = {"stage": "", "branch": FALLBACK}
		var list: Array = p[branch]
		var next: int = 0 if stage_id == "" else int(index_of(who, stage_id).get("index", -1)) + 1
		if next < 0 or next >= list.size():
			continue
		var s: Dictionary = list[next]
		if not Rules.check(s["if"]):
			continue
		FacesState.of().plans[who] = {"stage": str(s["id"]), "branch": branch}
		Rules.apply(s["then"])


static func _lost_support(leans: Array) -> bool:
	for p: Variant in leans:
		if str(WorldState.npcs[str(p)]["out"]) != "":
			return true
	return false


## Итоги людей в конце арки: кто -> код итога (первый, чьи if верны; нет — нет записи).
static func results() -> Dictionary:
	var out: Dictionary = {}
	for who: String in _plans:
		for r: Dictionary in _plans[who]["results"]:
			if Rules.check(r["if"]):
				out[who] = str(r["id"])
				break
	return out


static func result_label(who: String, result_id: String) -> String:
	for r: Dictionary in (_plans.get(who, {}) as Dictionary).get("results", []):
		if str(r["id"]) == result_id:
			return str(r["label"])
	return ""
