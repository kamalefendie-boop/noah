extends Node
## Знания (раздел 8): факты, догадки, зацепки, обрывки подслушанного, невозможное знание.
## Голова (Head.facts) — что Ной знает; мир (WorldState.learned) — что он узнал в этой жизни.

## Для интерфейса: Ной узнал новый факт.
signal fact_learned(id: String)
## Для интерфейса: Ной сам догадался (строка мысли).
signal guessed(id: String, thought: String)
## Для интерфейса: догадка проверилась — обвёл (confirmed) или зачеркнул; строка мысли.
signal guess_checked(id: String, confirmed: bool, thought: String)
## Для интерфейса: в журнал легла новая цепочка (или известная стала длиннее).
signal chain_found(text: String)

const CATEGORIES: Array[String] = ["fact", "secret", "routine", "word", "guess"]
const MAX_LEADS_SHOWN: int = 3

## Зацепки: [{id, text, opens, closes}] в порядке файла.
var leads: Array[Dictionary] = []
## Догадки (раздел 8): [{id, from, text, thought, true, confirms, refutes}] в порядке файла.
## Как только все факты from есть в голове, Ной догадывается сам; confirms / refutes — факты,
## которые догадку подтверждают или опровергают (обвёл или зачеркнул).
var deductions: Array[Dictionary] = []
## Общеизвестные факты (facts.json → common: true; #136): знать их не стыдно — никогда не
## невозможное знание. Пассивного Ноя и алиби в снимках больше нет (каркас 14.12, раздел 17).
var common: Dictionary = {}
## «Травы и раны» 3 — по ранам понять, кто и чем убит: тело -> [{id, if}] (facts.json →
## wounds_of, wounds_if).
var _wounds: Dictionary = {}


func load_arc(errors: Array[String]) -> void:
	leads = []
	deductions = []
	common = {}
	_wounds = {}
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
		if fd.has("blur") and not str(fd.get("text", "")).contains(str(fd["blur"])):
			errors.append("facts.json: %s — blur должен быть куском text" % id)
		for key: String in ["routine_of", "word_for"]:
			if fd.has(key) and not ArcData.npcs().has(str(fd[key])):
				errors.append("facts.json: %s — %s: нет человека «%s»" % [id, key, fd[key]])
		var body: String = str(fd.get("wounds_of", ""))
		if body != "":
			if not ArcData.npcs().has(body):
				errors.append("facts.json: %s — wounds_of: нет человека «%s»" % [id, body])
			else:
				if not _wounds.has(body):
					_wounds[body] = []
				(_wounds[body] as Array).append({"id": id,
						"if": Rules.compile_conditions(fd.get("wounds_if", []), "facts.json: %s wounds_if" % id, errors)})
		for src: Variant in fd.get("sources", []):
			var sd: Dictionary = src
			var at: int = Clock.try_parse_time(str(sd.get("at", "")))
			if at < 0:
				errors.append("facts.json: %s — не разобрать время источника" % id)
		if bool(fd.get("common", false)):
			common[id] = true
	for d: Variant in ArcData.deductions():
		var dd: Dictionary = d
		var did: String = str(dd.get("id", ""))
		var where: String = "deductions.json: %s" % did
		if did.is_empty() or seen.has(did):
			errors.append("%s — у догадки пустой код или он совпадает с фактом" % where)
			continue
		var lists: Dictionary = {}
		var bad: bool = false
		for key: String in ["from", "confirms", "refutes"]:
			var list: Array[String] = []
			# Опираться можно на факты и на догадки выше по файлу.
			for f: Variant in dd.get(key, []):
				if not seen.has(str(f)) or str(f) == did:
					errors.append("%s — %s: нет факта «%s»" % [where, key, f])
					bad = true
				list.append(str(f))
			lists[key] = list
		if (lists["from"] as Array).size() < 2:
			errors.append("%s — from: нужно хотя бы два факта" % where)
			bad = true
		if bad:
			continue
		seen[did] = true
		var text: String = str(dd.get("text", ""))
		deductions.append({"id": did, "from": lists["from"], "text": text, "true": bool(dd.get("true", false)),
				"thought": str(dd.get("thought", "Погоди… " + text)),
				"confirms": lists["confirms"], "refutes": lists["refutes"],
				"confirmed_thought": str(dd.get("confirmed_thought", "Так и есть.")),
				"refuted_thought": str(dd.get("refuted_thought", "Нет. Не так это было."))})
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
		# Кто и где (#337, необязательно): только связь журнала — зацепка видна на карточке человека,
		# щелчок открывает карточку. В тексте зацепки ничего не добавляется.
		var who: String = str(ld.get("who", ""))
		var place: String = str(ld.get("place", ""))
		if who != "" and not ArcData.npcs().has(who):
			errors.append("%s: who «%s» — нет такого человека (npcs.json)" % [where, who])
		if place != "" and not ArcData.zones().has(place):
			errors.append("%s: place «%s» — нет такого места (zones.json)" % [where, place])
		leads.append({
			"id": str(ld.get("id", "")),
			"text": str(ld.get("text", "")),
			"who": who,
			"place": place,
			"opens": Rules.compile_conditions(ld.get("opens_on", []), where + " opens_on", errors),
			"closes": Rules.compile_conditions(ld.get("closes_on", []), where + " closes_on", errors),
		})


## Что Ной поймёт по ранам этого тела («Травы и раны» 3): факты, которых ещё нет в голове.
func wound_facts(body: String) -> Array[String]:
	var out: Array[String] = []
	for w: Variant in _wounds.get(body, []):
		var wd: Dictionary = w
		if not Head.facts.has(wd["id"]) and Rules.check(wd["if"]):
			out.append(str(wd["id"]))
	return out


## Узнать факт: в мир (эта жизнь) и в голову (навсегда). В момент смерти — ничего:
## знание приходит только из жизни до неё (раздел 5, «Смерть», п. 4).
func learn(id: String) -> void:
	if DeathMark.pending():
		return
	if not WorldState.learned.has(id):
		WorldState.learned.append(id)
	_count_life(id)
	_to_head(id)


## В голову (навсегда): журнал, облегчение, зацепки, догадки. Догадка приходит только сюда — в мире
## (WorldState.learned) её нет: иначе отпечаток жизни зависел бы от того, догадался ли Ной раньше,
## и «Повторить путь» расходился бы на такой жизни (аудит 11.12, Д1).
func _to_head(id: String) -> void:
	if Head.facts.has(id):
		return
	if Head.forgotten.has(id):
		# Забытое при срыве вспомнилось (#118): запись возвращается, но новым не считается — очка нет;
		# в журнале встаёт к старым, а не к узнанным в этой жизни.
		Head.forgotten.erase(id)
		Head.facts.insert(Head.facts_at_life_start, id)
		Head.facts_at_life_start += 1
	else:
		Head.facts.append(id)
	Head.dirty = true  # облегчения за важный факт больше нет (каркас, раздел 9; #120)
	update_leads()
	fact_learned.emit(id)
	_deduce()
	_check_guesses()


## Факт узнан в этой жизни (считается раз за жизнь). Вторая и третья жизнь — «стало твёрже»:
## новое для цены застоя; с третьей запись не портится, клякса с неё сходит. Четвёртая — уже не новое.
func _count_life(id: String) -> void:
	if RunState.building or RunState.simulating:
		return
	var e: Array = Head.fact_lives.get(id, [0, -1])
	if int(e[1]) == Head.total_lives:
		return
	var n: int = int(e[0]) + 1
	Head.fact_lives[id] = [n, Head.total_lives]
	Head.dirty = true
	if n > 1 and n <= Head.FIRM_LIVES:
		Head.note_new()
	if Head.is_firm(id):
		Head.corrupted.erase(id)


## Срыв позади. Твёрдые факты остались (#696) — значит, остались и догадки, которые целиком из них
## следуют: правило «все факты в голове — догадка в журнале» держится и здесь. Новым это не считается.
func after_breakdown() -> void:
	_deduce()
	_check_guesses()
	update_leads()
	Head.facts_at_life_start = Head.facts.size()
	Head.news_at_life_start = Head.news


## Ной догадывается сам (раздел 8, «Догадки»): все факты правила в голове — догадка ложится
## в журнал, строка мысли. Верна ли она, не сообщается. Порядок — как в файле.
func _deduce() -> void:
	for r: Dictionary in deductions:
		if Head.facts.has(r["id"]):
			continue
		var all: bool = true
		for f: String in r["from"]:
			all = all and Head.facts.has(f)
		if all:
			_count_life(str(r["id"]))
			_to_head(str(r["id"]))
			guessed.emit(str(r["id"]), str(r["thought"]))


## Проверенная догадка: узнан факт, который её подтверждает или опровергает, — Ной обводит или
## зачёркивает запись своей рукой. Один раз; для цены застоя это новое.
func _check_guesses() -> void:
	for r: Dictionary in deductions:
		var gid: String = str(r["id"])
		if not Head.facts.has(gid) or Head.guess_marks.has(gid):
			continue
		var mark: String = ""
		for f: String in r["confirms"]:
			if Head.facts.has(f):
				mark = "confirmed"
				break
		if mark == "":
			for f: String in r["refutes"]:
				if Head.facts.has(f):
					mark = "refuted"
					break
		if mark == "":
			continue
		Head.guess_marks[gid] = mark
		Head.note_new()
		var ok: bool = mark == "confirmed"
		guess_checked.emit(gid, ok, str(r["confirmed_thought"] if ok else r["refuted_thought"]))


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


## Невозможное знание (#136): две отметки — в голове «знает» (Head.facts, не откатывается) и в мире
## «узнал в этой жизни» (WorldState.learned, откатывается). Невозможное — в голове есть, в мире нет и
## факт не общеизвестный (common). Догадки в мире нет (Д1): она невозможна, если невозможен хоть один
## факт, из которого она сложена.
func is_impossible(id: String, depth: int = 0) -> bool:
	if not Head.facts.has(id) or common.has(id):
		return false
	for r: Dictionary in deductions:
		if r["id"] == id:
			for f: String in r["from"]:
				if depth < 8 and is_impossible(f, depth + 1):
					return true
			return false
	return not WorldState.learned.has(id)


## Последняя реплика, услышанная через hear_line, принесла Ною новое (часть, которой он не слышал).
var last_heard_new: bool = false


## Подслушать реплику: близко — целиком, дальше — обрывок. Обрывки из разных жизней
## складываются в Head; когда собраны все части — факт узнан.
func hear_line(line: Dictionary, distance: int, full_radius: int) -> String:
	# В шаге смерти (после отметки die) обрывки не копятся: момент смерти ничего не даёт (К5).
	if DeathMark.pending():
		last_heard_new = false
		return ""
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
		# В одной жизни расстояние не меняет обрывок. В следующей — первый пропуск,
		# в том числе у старых сохранений, где части собраны не по порядку.
		var last: Array = Head.fragment_lives.get(id, [-1, 0])
		var idx: int = clampi(int(last[1]), 0, parts.size() - 1)
		if int(last[0]) != Head.total_lives and before < parts.size():
			for i: int in range(parts.size()):
				if not got.has(i):
					idx = i
					got.append(i)
					got.sort()
					Head.fragment_lives[id] = [Head.total_lives, i]
					break
		# Реплика из одного куска слышна целиком; у обрывка многоточие вместо точки, а не после неё.
		heard = parts[idx].strip_edges() if parts.size() == 1 \
				else "…%s…" % parts[idx].strip_edges().trim_prefix("…").rstrip(".…")
	Head.fragments[id] = got
	Head.dirty = true
	# Новизна для памяти Ноя за все жизни.
	last_heard_new = got.size() > before
	# Фраза сложилась целиком впервые — новое и для цены застоя.
	if got.size() >= parts.size() and before < parts.size():
		Head.note_new()
		Trace.write("phrase", [id])
	if got.size() >= parts.size() and before < parts.size():
		Faces.hear_ref(str(line.get("trait", "")))  # слух о черте (#124)
	if got.size() >= parts.size() and str(line.get("fact", "")) != "":
		var fact: String = str(line["fact"])
		if distance <= full_radius or parts.size() == 1:
			learn(fact)
		else:
			# Из обрывков разных жизней факт сложился только в голове, как догадка.
			_count_life(fact)
			_to_head(fact)
	return heard


## Неполные фразы для журнала. Даже после загрузки показываем только услышанные части.
func unfinished_lines() -> Array[String]:
	var out: Array[String] = []
	for id: String in Head.fragments:
		var got: Array = Head.fragments[id]
		if got.is_empty() or not Timeline.line_text.has(id):
			continue
		var parts: PackedStringArray = str(Timeline.line_text[id]).split("|")
		if got.size() >= parts.size():
			continue
		for i: int in range(parts.size()):
			parts[i] = parts[i].strip_edges() if got.has(i) else "[не разобрал]"
		out.append(" … ".join(parts))
	return out


# --- цепочки журнала (раздел 11, «Глубина без порога входа») ---------------------------------
# Звено — действие Ноя («a:код») или событие («e:код»). Звено связано с предыдущим, если сработало по
# состоянию, которое то изменило (Rules.apply пишет, кто последним менял флаг, состояние человека,
# счётчик, предмет, вещь, выбытие), или если его прямо вызвало (event:, event_in:). Мир помнит
# связи этой жизни (WorldState.chain_*), голова — цепочки, где Ной видел или слышал хотя бы два звена
# с текстом (chain_text у действия или события). Новая цепочка — новое для цены застоя, не факт.

## Начать звено: связь с предыдущим — прямой вызов (parent) или самое свежее изменение состояния,
## которое читают условия звена (keys). Вернёт код звена в мире.
func chain_begin(base: String, keys: Array[String], parent: String) -> String:
	var link: String = "%s@%d" % [base, WorldState.step]
	var prev: String = parent
	if prev == "":
		var best_step: int = -1
		for k: String in keys:
			if not WorldState.chain_cause.has(k):
				continue
			var c: Array = WorldState.chain_cause[k]
			if int(c[1]) > best_step or (int(c[1]) == best_step and str(c[0]) > prev):
				prev = str(c[0])
				best_step = int(c[1])
	if prev == link:
		prev = ""
	WorldState.chain_prev[link] = [prev, false]
	return link


## Звено сработало. Если Ной его видел и у него есть текст — собрать цепочку назад по связям
## из видимых звеньев с текстом; от двух звеньев — в журнал.
func chain_end(link: String, witnessed: bool) -> void:
	# Пассивный Ной снимков ничего не видел: его звенья в мире остаются невидимыми.
	if not witnessed or RunState.building or RunState.simulating or not WorldState.chain_prev.has(link):
		return
	(WorldState.chain_prev[link] as Array)[1] = true
	if link_text(link) == "":
		return
	var ids: Array = [link_base(link)]
	var cur: String = str((WorldState.chain_prev[link] as Array)[0])
	var guard: int = 0
	while cur != "" and WorldState.chain_prev.has(cur) and guard < 64:
		var rec: Array = WorldState.chain_prev[cur]
		if bool(rec[1]) and link_text(cur) != "":
			ids.push_front(link_base(cur))
		cur = str(rec[0])
		guard += 1
	if ids.size() >= 2 and Head.add_chain(ids):
		chain_found.emit(chain_line(ids))


## «a:код@шаг» -> «a:код».
static func link_base(link: String) -> String:
	return link.substr(0, link.rfind("@"))  # в коде действия-класса тоже «@» (действие@цель)


## Текст звена мира («a:код@шаг», «e:код@шаг»): chain_text у действия (a:) или события (e:).
func link_text(link: String) -> String:
	return base_text(link_base(link))


## Текст звена по его коду без шага («a:код», «a:действие@цель», «e:код» — так звенья лежат в
## Head.chains). У действия на класс — chain_text с именем цели (Actions._add). Второй раз link_base
## не режется: у действия на класс он отрезал бы «@цель», и звено в журнале было бы пустым.
func base_text(base: String) -> String:
	var id: String = base.substr(2)
	if base.begins_with("a:"):
		return str((Actions.actions.get(id, {}) as Dictionary).get("chain_text", ""))
	if base.begins_with("e:"):
		return str((Timeline.events.get(id, {}) as Dictionary).get("chain_text", ""))
	return ""


## Строка журнала: «звено → звено → …» (звенья — коды без шага, как в Head.chains).
func chain_line(ids: Array) -> String:
	var parts: Array[String] = []
	for i: Variant in ids:
		parts.append(base_text(str(i)))
	return " → ".join(parts)


## Видел или слышал ли Ной событие: место события (place) у него на глазах или он там; кого-то из
## участников он видит или стоит так близко, что слышит. Спящий не видит и не слышит ничего.
func witnessed_event(id: String) -> bool:
	if Body.asleep() or not Timeline.events.has(id):
		return false
	var e: Dictionary = Timeline.events[id]
	var me: Vector2i = WorldState.noah_cell()
	var place: String = str(e.get("place", ""))
	if place != "":
		var rect: Rect2i = Rules.ctx()["zone_rects"][place]
		if rect.has_point(me) or Perception.can_see_cell(me, WorldState.noah_dir, rect.get_center()):
			return true
	for who: Variant in e.get("people", []):
		var code: String = str(who)
		var out: String = str(WorldState.npcs[code]["out"])
		if out != "" and out != "dead":
			continue  # ушёл из мира; спящего и мёртвого видно (свалился от травы — тоже звено)
		if Perception.can_see("noah", code) or Grid.metres(WorldState.person_cell(code), me) <= Perception.HEAR_FRAGMENT:
			return true
	return false


# --- знание в мире (раздел 8, «Знание в мире»; только показ поверх Head) -------------------

## Ной выследил распорядок человека: знает факт с routine_of == кто.
func routine_known(who: String) -> bool:
	return _known_with("routine_of", who)


## Ной знает «слово» (пароль, имя), которое действует на этого человека: факт с word_for == кто.
func word_known(who: String) -> bool:
	return _known_with("word_for", who)


func _known_with(key: String, who: String) -> bool:
	for f: Variant in ArcData.facts():
		var fd: Dictionary = f
		if str(fd.get(key, "")) == who and Head.facts.has(str(fd["id"])):
			return true
	return false
