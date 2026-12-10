extends Node
## Знания (раздел 8): факты, догадки, зацепки, обрывки подслушанного, невозможное знание.
## Голова (Head.facts) — что Ной знает; мир (WorldState.learned) — что он узнал в этой жизни.

## Для интерфейса: Ной узнал новый факт.
signal fact_learned(id: String)

const CATEGORIES: Array[String] = ["fact", "secret", "routine", "word", "guess"]
const MAX_LEADS_SHOWN: int = 3

## Зацепки: [{id, text, opens, closes}] в порядке файла.
var leads: Array[Dictionary] = []
## Догадки: «a|b» (коды по алфавиту) -> {id, text, true}.
var deductions: Dictionary = {}
## Пассивные источники: [[шаг, факт]] — что пассивный Ной застаёт сам (алиби в снимках).
var passive_sources: Array = []


func load_arc(errors: Array[String]) -> void:
	leads = []
	deductions = {}
	passive_sources = []
	var seen: Dictionary = {}
	for f: Variant in ArcData.facts():
		var fd: Dictionary = f
		var id: String = str(fd.get("id", ""))
		if id.is_empty() or seen.has(id):
			errors.append("facts.json: пустой или повторный id «%s»" % id)
			continue
		seen[id] = true
		if not CATEGORIES.has(str(fd.get("category", "fact"))):
			errors.append("facts.json: %s — категории: %s" % [id, ", ".join(CATEGORIES)])
		for src: Variant in fd.get("sources", []):
			var sd: Dictionary = src
			var at: int = Clock.try_parse_time(str(sd.get("at", "")))
			if at < 0:
				errors.append("facts.json: %s — не разобрать время источника" % id)
			elif bool(sd.get("passive", false)):
				passive_sources.append([at, id])
	for d: Variant in ArcData.deductions():
		var dd: Dictionary = d
		var from: Array = dd.get("from", [])
		if from.size() != 2 or not seen.has(str(from[0])) or not seen.has(str(from[1])):
			errors.append("deductions.json: %s — from должен быть из двух известных фактов" % dd.get("id", ""))
			continue
		deductions[_pair(str(from[0]), str(from[1]))] = {"id": str(dd["id"]), "text": str(dd.get("text", "")), "true": bool(dd.get("true", false))}
	# Непонятные смерти: одна-две на арку, у каждой — зацепка-вопрос (opens_on «death:причина»).
	var unclear: Array[String] = []
	for cause: Variant in ArcData.death_causes():
		if ArcData.is_unclear_death(str(cause)):
			unclear.append(str(cause))
	if unclear.size() > 2:
		errors.append("deaths.json: непонятных смертей больше двух на арку (%s)" % ", ".join(unclear))
	for cause: String in unclear:
		var has_lead: bool = false
		for l: Variant in ArcData.leads():
			if ((l as Dictionary).get("opens_on", []) as Array).has("death:" + cause):
				has_lead = true
		if not has_lead:
			errors.append("deaths.json: у непонятной смерти «%s» нет зацепки (leads.json, opens_on «death:%s»)" % [cause, cause])
	for l: Variant in ArcData.leads():
		var ld: Dictionary = l
		var where: String = "leads.json: %s" % ld.get("id", "")
		leads.append({
			"id": str(ld.get("id", "")),
			"text": str(ld.get("text", "")),
			"opens": Rules.compile_conditions(ld.get("opens_on", []), where + " opens_on", errors),
			"closes": Rules.compile_conditions(ld.get("closes_on", []), where + " closes_on", errors),
		})


static func _pair(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


## Узнать факт: в мир (эта жизнь) и в голову (навсегда). В момент смерти — ничего:
## знание приходит только из жизни до неё (раздел 5, «Смерть», п. 4).
func learn(id: String) -> void:
	if LoopManager.has_pending_death():
		return
	if not WorldState.learned.has(id):
		WorldState.learned.append(id)
	if Head.facts.has(id):
		return
	Head.facts.append(id)
	Head.dirty = true
	if ArcData.fact_important(id):
		Development.relieve("fact:" + id, "important_fact")
	update_leads()
	fact_learned.emit(id)


## Отметить зацепки, которые открылись (порядок открытия — для «свежие сверху»).
func update_leads() -> void:
	for l: Dictionary in leads:
		if not Head.lead_order.has(l["id"]) and Rules.check(l["opens"]):
			Head.lead_order[l["id"]] = Head.lead_order.size()
			Head.dirty = true


## Открытые зацепки, свежие сверху. limit <= 0 — все.
func open_leads(limit: int = MAX_LEADS_SHOWN) -> Array[Dictionary]:
	update_leads()
	var out: Array[Dictionary] = []
	for l: Dictionary in leads:
		if Head.lead_order.has(l["id"]) and not Rules.check(l["closes"]):
			out.append(l)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(Head.lead_order[a["id"]]) > int(Head.lead_order[b["id"]]))
	if limit > 0 and out.size() > limit:
		out = out.slice(0, limit)
	return out


func is_lead_open(id: String) -> bool:
	for l: Dictionary in open_leads(0):
		if l["id"] == id:
			return true
	return false


## Связать два факта в журнале. Вернёт код догадки или пусто, если связи нет.
## Верна ли догадка — не сообщается.
func deduce(a: String, b: String) -> String:
	if not Head.facts.has(a) or not Head.facts.has(b):
		return ""
	var key: String = _pair(a, b)
	if not deductions.has(key):
		return ""
	var id: String = str(deductions[key]["id"])
	learn(id)
	return id


## Невозможное знание: Ной знает факт, но в этой жизни его не узнавал.
func is_impossible(id: String) -> bool:
	return Head.facts.has(id) and not WorldState.learned.has(id)


## Факты, которые пассивный Ной застал к шагу step (алиби в снимке точки).
func passive_facts_until(step: int) -> Array[String]:
	var out: Array[String] = []
	for p: Variant in passive_sources:
		var e: Array = p
		if int(e[0]) <= step and not out.has(str(e[1])):
			out.append(str(e[1]))
	return out


## Последняя реплика, услышанная через hear_line, принесла Ною новое (часть, которой он не слышал).
var last_heard_new: bool = false


## Подслушать реплику: близко — целиком, дальше — обрывок. Обрывки из разных жизней
## складываются в Head; когда собраны все части — факт узнан.
func hear_line(line: Dictionary, distance: int, full_radius: int) -> String:
	var parts: PackedStringArray = str(line["text"]).split("|")
	var id: String = str(line["id"])
	var got: Array = Head.fragments.get(id, [])
	var before: int = got.size()
	var heard: String = ""
	if distance <= full_radius:
		got = []
		for i: int in range(parts.size()):
			got.append(i)
		heard = " ".join(parts)
	else:
		var idx: int = (distance - full_radius - 1) % parts.size()
		if not got.has(idx):
			got.append(idx)
			got.sort()
		heard = "…%s…" % parts[idx].strip_edges()
	Head.fragments[id] = got
	Head.dirty = true
	# Новое — часть, которой Ной ещё не слышал (останавливает автопоручение и ожидание).
	last_heard_new = got.size() > before
	# Фраза сложилась целиком впервые — новое и для цены застоя.
	if got.size() >= parts.size() and before < parts.size():
		Head.note_new()
	if got.size() >= parts.size() and str(line.get("fact", "")) != "":
		learn(str(line["fact"]))
	return heard
