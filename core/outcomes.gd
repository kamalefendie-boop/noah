extends Node
## Исходы арки (раздел 5, «Исходы, пути и наследие», «Реиграбельность между прохождениями»).
## Каталог исходов и эпилог — данные арки (outcomes.json); код не знает ни одного исхода.
##
## Итог арки — запись летописи: исход, строки эпилога по условиям (кто жив, что сломано,
## каким стал Ной) и наследие для следующих арок. Память дара — отдельный файл вне сохранения:
## какие исходы уже найдены во всех прохождениях.

const DEFAULT_GIFT_PATH: String = "user://gift_memory.json"
const GIFT_VERSION: int = 1

var gift_path: String = DEFAULT_GIFT_PATH
## Каталог текущей арки: код -> {title, text, hidden}.
var catalog: Dictionary = {}
## Худший исход (поле worst в outcomes.json): им арка кончается на втором пределе (каркас, раздел 5; #119).
var worst: String = ""
## Вид исхода (ревью избыточности B11): "" — спасение (без катастрофы), retreat — исход-отступление
## (дешёвый плохой, но свой), catastrophe — кризис случился. Читает тест 4 (Paths.audit).
const KINDS: Array[String] = ["", "retreat", "catastrophe"]
## Эпилог: [{if: [условия], text, outcomes: [коды]}]; outcomes пустой — строка для любого исхода.
var _epilogue: Array[Dictionary] = []
var _carry: Array[String] = []


## Реплики разговоров, слышанные в любом прохождении (память дара, «heard»): ключ «диалог:узел:номер».
## Кэш файла, читается один раз.
var _heard: Dictionary = {}
var _heard_loaded: bool = false


func reset(test_gift_path: String) -> void:
	gift_path = test_gift_path
	_heard = {}
	_heard_loaded = false


## Конец арки условием на мир (каркас, раздел 17; #135): outcomes.json → end.if. Пусто — арку кончают
## только последствия arc_end: в данных.
var _end_if: Array[Dictionary] = []


func load_arc(errors: Array[String]) -> void:
	catalog = {}
	worst = ""
	_end_if = Rules.compile_world_conditions((ArcData.outcomes_end() as Dictionary).get("if", []), "outcomes.json: end", errors)
	var src: Dictionary = ArcData.outcomes()
	for id: Variant in src:
		var o: Dictionary = src[id]
		if str(o.get("title", "")).is_empty():
			errors.append("outcomes.json: у исхода «%s» нет title" % id)
		var kind: String = str(o.get("kind", ""))
		if not KINDS.has(kind):
			errors.append("outcomes.json: у исхода «%s» kind бывает retreat, catastrophe или пусто (спасение)" % id)
		if bool(o.get("worst", false)):
			if worst != "":
				errors.append("outcomes.json: худший исход (worst) один, а помечены «%s» и «%s»" % [worst, id])
			else:
				worst = str(id)
		catalog[str(id)] = {"title": str(o.get("title", id)), "text": str(o.get("text", "")),
				"hidden": bool(o.get("hidden", false)), "kind": kind,
				# if — когда арку кончило условие end, исход — первый по порядку, чьи условия мира верны.
				"if": Rules.compile_world_conditions(o.get("if", []), "outcomes.json: %s, if" % id, errors)}
	_epilogue = []
	var i: int = 0
	for e: Variant in ArcData.epilogue():
		var line: Dictionary = e
		var where: String = "outcomes.json: эпилог, строка %d" % (i + 1)
		var only: Array[String] = []
		for o: Variant in line.get("outcomes", []):
			if not catalog.has(str(o)):
				errors.append("%s — нет такого исхода «%s»" % [where, o])
			only.append(str(o))
		if str(line.get("text", "")).is_empty():
			errors.append("%s — пустой text" % where)
		_epilogue.append({"if": Rules.compile_conditions(line.get("if", []), where, errors),
				"text": str(line.get("text", "")), "outcomes": only})
		i += 1
	_carry = []
	for f: Variant in ArcData.carry_flags():
		if not ArcData.declared_flags().has(str(f)):
			errors.append("outcomes.json: carry — нет такого флага «%s»" % f)
		_carry.append(str(f))


func title(id: String) -> String:
	return str((catalog.get(id, {}) as Dictionary).get("title", id))


## Условие конца арки выполнено (#135): исход по миру — первый по порядку в outcomes.json, чьи условия
## if верны (без if — подходит всегда); ни один не подошёл — худший. "" — конца нет. Систему не
## интересует, что в мире случилось: она знает только «условие конца выполнено».
func end_reached() -> String:
	if _end_if.is_empty() or WorldState.arc_outcome != "" or not Rules.check(_end_if):
		return ""
	for id: Variant in catalog:
		if Rules.check((catalog[id] as Dictionary)["if"]):
			return str(id)
	return worst_outcome()


## Исход второго предела: помеченный worst. Пока в данных арки он не помечен — отступление,
## затем последний в каталоге (данные серой арки переводит на каркас чат «Идеи», #129).
func worst_outcome() -> String:
	if worst != "":
		return worst
	var last: String = ""
	for id: Variant in catalog:
		if str((catalog[id] as Dictionary)["kind"]) == "retreat":
			return str(id)
		last = str(id)
	return last


## Итог арки, пока мир ещё на месте: {arc, outcome, title, text, epilogue, legacy, lives, deaths, stage,
## cracked, limit}. limit — арка кончилась вторым пределом.
func compose(outcome: String, limit: bool = false) -> Dictionary:
	var lines: Array = []
	for line: Dictionary in _epilogue:
		var only: Array[String] = line["outcomes"]
		if (only.is_empty() or only.has(outcome)) and Rules.check(line["if"]):
			lines.append(line["text"])
	var arc: String = Head.arc
	var legacy: Array = ["%s:outcome=%s" % [arc, outcome]]
	for who: String in ArcData.npc_codes():
		var out: String = str(WorldState.npcs[who]["out"])
		if out != "":
			legacy.append("%s:out:%s=%s" % [arc, who, out])
	for f: String in _carry:
		if bool(WorldState.flags.get(f, false)):
			legacy.append("%s:flag:%s" % [arc, f])
	# Итоги замыслов именных (#127): в летопись — строкой эпилога и пометкой для следующих арок.
	var res: Dictionary = Designs.results()
	for who: String in ArcData.npc_codes():
		if res.has(who):
			legacy.append("%s:plan:%s=%s" % [arc, who, res[who]])
			lines.append("%s — %s" % [ArcData.npc_name(who), Designs.result_label(who, str(res[who]))])
	var deaths: int = 0
	for d: Dictionary in Head.deaths:
		if str(d.get("arc", "")) == arc:
			deaths += 1
	return normalize_record({
		"arc": arc,
		"outcome": outcome,
		"title": title(outcome),
		"text": str((catalog.get(outcome, {}) as Dictionary).get("text", "")),
		"epilogue": lines,
		"legacy": legacy,
		"lives": Head.life,
		"deaths": deaths,
		"stage": str(Growth.stage()["id"]),
		"cracked": Head.cracked,
		"limit": limit,
	})


## Запись летописи после JSON: типы по схеме.
func normalize_record(e: Variant) -> Dictionary:
	return StateSchema.chronicle_record(e)


## Исходы текущей арки для экрана итога: [{id, title, found, current}], скрытые ненайденные не попадают.
func board(current: String) -> Array[Dictionary]:
	var found: Array[String] = found_outcomes(Head.arc)
	var out: Array[Dictionary] = []
	for id: Variant in catalog:
		var known: bool = found.has(str(id)) or str(id) == current
		if bool((catalog[id] as Dictionary)["hidden"]) and not known:
			continue
		out.append({"id": str(id), "title": title(str(id)), "found": known, "current": str(id) == current})
	return out


# --- память дара (вне сохранения) -----------------------------------------

func read_gift() -> Dictionary:
	var d: Dictionary = SaveFile.read(gift_path)
	if int(d.get("version", 0)) != GIFT_VERSION:
		return {"version": GIFT_VERSION, "playthroughs": 0, "found": {}}
	return d


func found_outcomes(arc: String) -> Array[String]:
	var out: Array[String] = []
	for o: Variant in (read_gift().get("found", {}) as Dictionary).get(arc, []):
		out.append(str(o))
	return out


## Строки для Head.gift: «арка:outcome=код».
func gift_entries() -> Array[String]:
	var out: Array[String] = []
	var found: Dictionary = read_gift().get("found", {})
	var arcs: Array = found.keys()
	arcs.sort()
	for arc: Variant in arcs:
		var list: Array = found[arc]
		list.sort()
		for o: Variant in list:
			out.append("%s:outcome=%s" % [arc, o])
	return out


func note_new_playthrough() -> void:
	var d: Dictionary = read_gift()
	d["playthroughs"] = int(d.get("playthroughs", 0)) + 1
	SaveFile.write(gift_path, d)


## Память дара помнит реплики: слышанное в прошлых прохождениях в окне разговора серое и после
## новой игры (только показ; мир и Head.heard не трогает).
func gift_heard(key: String) -> bool:
	if not _heard_loaded:
		_heard_loaded = true
		for k: Variant in read_gift().get("heard", []):
			_heard[str(k)] = true
	return _heard.has(key)


func note_heard(keys: Array[String]) -> void:
	gift_heard("")  # загрузить кэш
	var added: bool = false
	for k: String in keys:
		if not _heard.has(k):
			_heard[k] = true
			added = true
	if not added:
		return
	var d: Dictionary = read_gift()
	var list: Array = _heard.keys()
	list.sort()
	d["heard"] = list
	SaveFile.write(gift_path, d)


func remember(arc: String, outcome: String) -> void:
	var d: Dictionary = read_gift()
	var found: Dictionary = d.get("found", {})
	var list: Array = found.get(arc, [])
	if not list.has(outcome):
		list.append(outcome)
	found[arc] = list
	d["found"] = found
	SaveFile.write(gift_path, d)
