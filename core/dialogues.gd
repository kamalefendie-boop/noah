extends Node
## Разговоры (раздел 8). Синхронный проигрыватель диалогов из <папка арки>/dialogues/*.dialogue
## (формат Dialogue Manager 4, читает DialogueScript) на том же языке условий и последствий. Разговор идёт между шагами мира: время стоит,
## каждый выбор — команда say:<id ответа>, положение в разговоре — часть WorldState.
##
## Рычаг «страх» (аура смерти, раздел 16): виден со стадии стресса из stress.json → threaten_from.
## Слабый духом (npcs.json → nerve: weak, по умолчанию) говорит то, что иначе не сказал бы, крепкий
## (nerve: strong) злится. До #281 поле звалось fear — старое имя читается. Каждое использование растит witchcraft.
##
## Жестокие реплики (раздел 8) — не рычаг и не колдовство: #cruel виден со стадии stress.json →
## cruel.from; #cruel_of=<ID> со стадии cruel.takes_over_from встаёт на место ответа <ID> того же
## узла. Цену платит движок (_cruel): собеседник зол и hurt = 1 до конца жизни, в голове — cruel_to
## (близость с ним не лечит до конца арки), поступок cruel.deed, мысль cruel.thought.
##
## Узел «Откуда знаешь?» общий: если ответ ссылается на факт (uses), которого Ной в этой
## жизни не узнавал, собеседник спрашивает, откуда он знает. Соврать с источником —
## ложь может вскрыться; промолчать — растёт witchcraft. Броски и «убеждение» не используются.

## Для интерфейса: открылся узел / разговор закончен.
signal node_shown(dialogue: String, node: String)
signal closed
## Выбран ответ (для проверки путей: ключ «say:ID»).
signal said(dialogue: String, option: String)

const HOW: String = "how_do_you_know"
## Вопрос собеседника в узле «Откуда знаешь?», если в файле разговора нет «# how: …» (аудит 11.12, О2).
const HOW_LINE: String = "А ты откуда это знаешь?"
## Ложь вскрывается, если собеседник и тот, на кого сослался Ной, побудут рядом столько минут.
static var LIE_EXPOSE_MINUTES: int  # data/tuning.json (аудит В5)

## Код -> {who, if, start, nodes {узел -> {lines, options}}}
var dialogues: Dictionary = {}
## Код ответа -> [диалог, узел, номер]
var option_index: Dictionary = {}
## Для интерфейса: реплики последнего показа, которых Ной раньше не слышал (ключи).
var fresh_keys: Dictionary = {}




## Читает все <папка арки>/dialogues/*.dialogue (формат Dialogue Manager, см. DialogueScript).
## Код разговора — имя файла.
func load_arc(errors: Array[String]) -> void:
	dialogues = {}
	option_index = {}
	var from: String = _threaten_from()
	if not (Rules.ctx()["stages"] as Dictionary).has(from):
		errors.append("stress.json — threaten_from: нет стадии «%s»" % from)
	_check_cruel_data(errors)
	var dir: DirAccess = DirAccess.open(dir_path())
	if dir == null:
		return
	var files: Array = Array(dir.get_files())
	files.sort()
	for f: Variant in files:
		var file: String = str(f)
		if not file.ends_with(".dialogue"):
			continue
		var did: String = file.get_basename()
		var parsed: Dictionary = DialogueScript.parse(FileAccess.get_file_as_string(dir_path() + file), file, errors)
		_compile(did, parsed, file, errors)


func _compile(did: String, dd: Dictionary, where: String, errors: Array[String]) -> void:
	var who: String = str(dd.get("who", ""))
	if not ArcData.npcs().has(who):
		errors.append("%s — в «# who:» нет человека «%s»" % [where, who])
		return
	var src_nodes: Dictionary = dd.get("nodes", {})
	var nodes: Dictionary = {}
	for nid: Variant in src_nodes:
		var nd: Dictionary = src_nodes[nid]
		var at: String = "%s ~ %s" % [where, nid]
		var raw_options: Array = nd.get("options", [])
		if raw_options.is_empty():
			# Узел без ответов: одна кнопка «дальше».
			raw_options = [{"id": "%s.%s.next" % [did, nid], "text": "…", "type": "", "if": [], "do": [],
					"next": nd.get("next", "end") if str(nd.get("next", "")) != "" else "end",
					"uses": "", "lie_sources": [], "risky": false}]
		var found: Array = []
		for o: Variant in raw_options:
			var od: Dictionary = o
			var oid: String = str(od.get("id", ""))
			if oid.is_empty() or option_index.has(oid):
				errors.append("%s — у ответа нет [ID:…] или он повторяется: «%s»" % [at, oid])
				continue
			var next: String = str(od.get("next", ""))
			if next == "":
				next = str(nd.get("next", "")) if str(nd.get("next", "")) != "" else "end"
			if next != "end" and not src_nodes.has(next):
				errors.append("%s — нет узла «%s»" % [at, next])
			var angry: String = str(od.get("angry", ""))
			if angry != "" and angry != "end" and not src_nodes.has(angry):
				errors.append("%s — #angry: нет узла «%s»" % [at, angry])
			var uses: String = str(od.get("uses", ""))
			if uses != "" and not (Rules.ctx()["facts"] as Dictionary).has(uses):
				errors.append("%s — #uses: нет факта «%s»" % [at, uses])
			var lie_sources: Array = []
			for ls: Variant in od.get("lie_sources", []):
				if not ArcData.npcs().has(str(ls)):
					errors.append("%s — #lie: нет человека «%s»" % [at, ls])
				lie_sources.append(str(ls))
			option_index[oid] = [did, str(nid), found.size()]
			var cond: Array[Dictionary] = Rules.compile_conditions(od.get("if", []), "%s [%s]" % [at, oid], errors)
			# Ответ на факте (#uses=) виден только тому, кто факт знает: без условия fact: он висел бы и у
			# того, кто ничего не знает (аудит 11.12, О3).
			if uses != "" and not _has_fact_condition(cond, uses):
				errors.append("%s [%s] — #uses=%s без условия [if check(\"fact:%s\") /]" % [at, oid, uses, uses])
			# Жестокий ответ (раздел 8): #cruel и/или #cruel_of=<ID>. Со страхом вместе нельзя — это
			# разные системы (страх — колдовство, жестокость — нет).
			var cruel_tag: bool = bool(od.get("cruel", false))
			var cruel_of: String = str(od.get("cruel_of", ""))
			if (cruel_tag or cruel_of != "") and str(od.get("type", "")) == "threaten":
				errors.append("%s [%s] — #cruel и #threaten в одном ответе нельзя: жестокость — не запугивание" % [at, oid])
			found.append({
				"id": oid, "text": str(od.get("text", "")), "type": str(od.get("type", "")),
				"if": cond,
				"do": Rules.compile_effects(od.get("do", []), "%s [%s]" % [at, oid], errors),
				"next": next, "uses": uses, "lie_sources": lie_sources, "risky": bool(od.get("risky", false)),
				"angry": angry,
				"cruel": cruel_tag or cruel_of != "", "cruel_tag": cruel_tag, "cruel_of": cruel_of,
			})
		# #cruel_of — только на ответ того же узла, не на себя и не на жестокий; на один ответ — одна подмена.
		var ids: Dictionary = {}
		for o: Dictionary in found:
			ids[str(o["id"])] = o
		var taken: Dictionary = {}
		for o: Dictionary in found:
			var of: String = str(o["cruel_of"])
			if of == "":
				continue
			if not ids.has(of) or of == str(o["id"]):
				errors.append("%s [%s] — #cruel_of: в этом узле нет ответа «%s»" % [at, o["id"], of])
			elif bool((ids[of] as Dictionary)["cruel"]):
				errors.append("%s [%s] — #cruel_of=%s: подменять можно только мягкий ответ" % [at, o["id"], of])
			elif taken.has(of):
				errors.append("%s [%s] — #cruel_of=%s: этот ответ уже подменяет «%s»" % [at, o["id"], of, taken[of]])
			else:
				taken[of] = str(o["id"])
		# Окно без выхода (аудит 11.12, О3): если условие есть у всех ответов узла, может не остаться ни
		# одного — разговор встанет, время стоит. Хотя бы один ответ — без условия (запугивание #threaten и жестокий
		# ответ видны только с поздних стадий — тоже условие).
		var all_conditional: bool = not found.is_empty()
		for o: Dictionary in found:
			all_conditional = all_conditional and (not (o["if"] as Array).is_empty() or str(o["type"]) == "threaten"
					or bool(o["cruel"]))
		if all_conditional:
			errors.append("%s — у всех ответов есть условие: может не остаться ни одного (нужен ответ без условия)" % at)
		var lines: Array = []
		for l: Variant in nd.get("lines", []):
			var ld: Dictionary = l
			lines.append({"who": str(ld.get("who", who)), "text": str(ld.get("text", "")), "mood": str(ld.get("mood", "")),
					"if": Rules.compile_conditions(ld.get("if", []), at, errors)})
		nodes[str(nid)] = {"lines": lines, "options": found,
				"effects": Rules.compile_effects(nd.get("effects", []), at, errors)}
	var start: String = str(dd.get("start", ""))
	if not nodes.has(start):
		errors.append("%s — нет ни одного узла «~ …»" % where)
		return
	dialogues[did] = {
		"who": who, "start": start, "nodes": nodes, "label": str(dd.get("label", "Поговорить")),
		"if": Rules.compile_conditions(dd.get("if", []), where + " # if", errors),
		# Как собеседник спрашивает «Откуда знаешь?» (# how:), по умолчанию — HOW_LINE.
		"how": str(dd.get("how", "")) if str(dd.get("how", "")) != "" else HOW_LINE,
	}


## Есть ли среди условий «fact:<факт>» (не «!fact:»).
static func _has_fact_condition(conds: Array[Dictionary], fact: String) -> bool:
	for c: Dictionary in conds:
		if str(c["k"]) == "fact" and str(c.get("name", "")) == fact and not bool(c.get("neg", false)):
			return true
	return false


## Папка разговоров текущей арки.
func dir_path() -> String:
	return ArcData.dir() + "dialogues/"


func is_open() -> bool:
	return not WorldState.dialogue.is_empty()


func handles(verb: String) -> bool:
	return verb == "talk" or verb == "say"


## Разговоры, которые можно начать здесь и сейчас (собеседник рядом, условия выполнены).
## На экране кнопок разговора нет: заговорить — щелчок по человеку (camp._click, решено
## автором 13 декабря 2026); список нужен щелчку, путям и боту.
func available() -> Array[Dictionary]:
	return _talks("", true)


## Разговоры с этим человеком; need_near — только если он рядом (иначе — подойти и заговорить).
func talks_with(who: String, need_near: bool = true) -> Array[Dictionary]:
	return _talks(who, need_near)


## Для подсветки достаточно первого подходящего разговора. Порядок и подписи нужны меню.
func has_talk_with(who: String, need_near: bool = true) -> bool:
	if is_open():
		return false
	for did: String in dialogues:
		var d: Dictionary = dialogues[did]
		if d["who"] == who and _offered(d, who, need_near):
			return true
	return false


func _offered(d: Dictionary, who: String, need_near: bool) -> bool:
	if str(WorldState.npcs[who]["out"]) != "" or int(WorldState.npc_state(who, "awake")) == 0:
		return false
	if need_near and Grid.metres(WorldState.noah_cell(), WorldState.person_cell(who)) > Actions.NEAR:
		return false
	return Rules.check(d["if"])


func _talks(only: String, need_near: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_open():
		return out
	var ids: Array = dialogues.keys()
	ids.sort()
	for did: Variant in ids:
		var d: Dictionary = dialogues[did]
		var who: String = str(d["who"])
		if only != "" and who != only:
			continue
		if _offered(d, who, need_near):
			out.append({"id": "talk:" + str(did), "who": who, "label": "%s: %s" % [d["label"], ArcData.npc_name(who)]})
	return out


func command(verb: String, arg: String) -> void:
	if verb == "talk":
		_open(arg)
	elif verb == "say":
		_say(arg)


func _open(did: String) -> void:
	var ok: bool = false
	for a: Dictionary in available():
		if a["id"] == "talk:" + did:
			ok = true
	if not ok:
		return
	WorldState.path.clear()
	Actions.interrupt()
	WorldState.dialogue = {"id": did, "node": dialogues[did]["start"], "back": "", "fact": "", "option": ""}
	RunState.save_requested = true  # положение в разговоре — в сохранение (раздел 5)
	_enter()


func current_node() -> Dictionary:
	if not is_open():
		return {}
	var d: Dictionary = WorldState.dialogue
	if d["node"] == HOW:
		return _how_node()
	if Gossip.is_node(str(d["node"])):
		return Gossip.node(str(dialogues[d["id"]]["who"]), str(d["node"]))  # сплетни (#279)
	return dialogues[d["id"]]["nodes"][d["node"]]


## Ответы для показа. impossible — собеседник спросит об источнике, heard — все реплики
## следующего узла уже слышаны. Конец разговора и пустой узел этого не доказывают.
func options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for od: Dictionary in _visible_options():
		out.append({"id": od["id"], "text": od["text"], "type": od["type"], "risky": od["risky"],
				"impossible": _asks_how(od), "heard": _heard_node(_next_node(od)),
				"cruel": bool(od.get("cruel", false)), "prev": str(od.get("prev", ""))})
	return out


func _asks_how(od: Dictionary) -> bool:
	if bool(od.get("impossible", false)):
		return true  # сплетня о деле из прошлой жизни (Gossip, #279)
	var fact: String = str(od.get("uses", ""))
	return fact != "" and Knowledge.is_impossible(fact)


## Крепость духа против запугивания (npcs.json → nerve: weak | strong; старое имя поля — fear, #281).
static func nerve(who: String) -> String:
	var nd: Dictionary = ArcData.npcs().get(who, {})
	return str(nd.get("nerve", nd.get("fear", "weak")))


func _next_node(od: Dictionary) -> String:
	if str(od["type"]) == "threaten":
		var who: String = str(dialogues[WorldState.dialogue["id"]]["who"])
		if nerve(who) == "strong":
			return str(od["angry"]) if str(od["angry"]) != "" else "end"
	return str(od.get("next", "end"))


func _heard_node(node: String) -> bool:
	if node == "end":
		return false
	var did: String = str(WorldState.dialogue["id"])
	var target: Dictionary = dialogues[did]["nodes"].get(node, {})
	var lines: Array = target.get("lines", [])
	for i: int in range(lines.size()):
		if not Head.heard.has("%s:%s:%d" % [did, node, i]):
			return false
	return not lines.is_empty()


## Ответы узла, которые видны сейчас (сами записи узла), по порядку. «На грани» жестокий ответ с
## #cruel_of встаёт на место мягкого (если его условие выполнено) — мягкого нет.
func _visible_options() -> Array[Dictionary]:
	var opts: Array = current_node().get("options", [])
	var takeover: Dictionary = {}
	if Growth.stage_index() >= cruel_stage("takes_over_from"):
		for o: Variant in opts:
			var od: Dictionary = o
			if str(od.get("cruel_of", "")) != "" and Rules.check(od["if"]):
				takeover[str(od["cruel_of"])] = od
	var out: Array[Dictionary] = []
	for o: Variant in opts:
		var od: Dictionary = o
		if takeover.has(str(od["id"])):
			out.append(takeover[str(od["id"])])
		elif takeover.has(str(od.get("cruel_of", ""))):
			continue  # уже стоит на месте мягкого
		elif Rules.check(od["if"]) and _lever_open(od):
			out.append(od)
	# Сплетни (#279): на первом узле разговора — рассказать о людях, наговорить, заступиться.
	var d: Dictionary = WorldState.dialogue
	if is_open() and str(d["node"]) == str(dialogues[d["id"]]["start"]) \
			and Gossip.can_open(str(dialogues[d["id"]]["who"])):
		out.append(Gossip.open_option())
	if is_open() and str(d["node"]) == str(dialogues[d["id"]]["start"]) and not opts.is_empty():
		out.append_array(Head.life_pages.offers(str(dialogues[d.id].who), out))
	return out


## «Откуда знаешь?»: ответ, который Ной в прошлый раз дал этому человеку, — выбрать одним нажатием.
## Пусто — прошлого ответа нет или он сейчас недоступен.
func repeat_option() -> String:
	for o: Dictionary in options():
		if str(o["prev"]) != "":
			return str(o["id"])
	return ""


## Страх и жестокие ответы видны только с поздних стадий стресса: #cruel — с cruel.from; ответ только
## с #cruel_of сам по себе не виден (он встаёт на место мягкого «на грани», _visible_options).
func _lever_open(od: Dictionary) -> bool:
	if bool(od.get("cruel", false)):
		return bool(od.get("cruel_tag", false)) and Growth.stage_index() >= cruel_stage("from")
	if str(od.get("type", "")) != "threaten":
		return true
	return Growth.stage_index() >= fear_stage()


## Настройки жестоких реплик арки (stress.json → cruel).
static func cruel_data() -> Dictionary:
	return ArcData.stress_data().get("cruel", {})


## Индекс стадии из stress.json → cruel: key — from (по умолчанию «кошмары») или takes_over_from
## («на грани»). Нет такой стадии — недостижимо (ошибка данных при загрузке).
func cruel_stage(key: String) -> int:
	var id: String = str(cruel_data().get(key, "nightmares" if key == "from" else "edge"))
	return int((Rules.ctx()["stages"] as Dictionary).get(id, 99))


## Проверка stress.json → cruel при загрузке: стадии есть, вид поступка — в deeds.json, тексты не пусты.
func _check_cruel_data(errors: Array[String]) -> void:
	var cr: Dictionary = cruel_data()
	if cr.is_empty():
		errors.append("stress.json — нет cruel (жестокие реплики: from, takes_over_from, deed, thought, closeness_thought)")
		return
	var stage_ids: Dictionary = Rules.ctx()["stages"]
	for key: String in ["from", "takes_over_from"]:
		if cr.has(key) and not stage_ids.has(str(cr[key])):
			errors.append("stress.json — cruel.%s: нет стадии «%s»" % [key, cr[key]])
	var deed: String = str(cr.get("deed", ""))
	if not ArcData.deeds().has(deed):
		errors.append("stress.json — cruel.deed: нет вида поступка «%s» в deeds.json" % deed)
	for key: String in ["thought", "closeness_thought"]:
		if str(cr.get(key, "")) == "":
			errors.append("stress.json — нет cruel.%s" % key)


## С какой стадии виден рычаг «страх» (stress.json → threaten_from; старое имя — fear_from, #281).
static func _threaten_from() -> String:
	var sd: Dictionary = ArcData.stress_data()
	return str(sd.get("threaten_from", sd.get("fear_from", "nightmares")))


func fear_stage() -> int:
	var from: String = _threaten_from()
	return int((Rules.ctx()["stages"] as Dictionary).get(from, 99))


func _say(oid: String) -> void:
	if not is_open():
		return
	RunState.save_requested = true  # каждый выбор в разговоре — в сохранение
	var chosen: Dictionary = {}
	for od: Dictionary in _visible_options():
		if str(od["id"]) == oid:
			chosen = od
	if chosen.is_empty():
		return
	var d: Dictionary = WorldState.dialogue
	var who: String = str(dialogues[d["id"]]["who"])
	Head.life_pages.choice(str(d.id), str(d.node), oid, str(chosen.text) if str(chosen.get("uses","")) == "" else "")
	Rescues.note_acted(who)  # разговор — Ной действовал на человека (журнал Отклика, #141)
	if d["node"] == HOW:
		Trace.write("how_answer", [who, oid, repeat_option()])
		_answer_how(oid, who)
		return
	if Gossip.is_node(str(d["node"])):
		var next: String = Gossip.answer(who, oid)
		d["node"] = next if next != "" else d["back"]
		_show()
		return
	if oid == Gossip.OPEN:
		d["back"] = d["node"]
		d["node"] = Gossip.NODE
		_show()
		return
	# Ссылка на факт, которого в этой жизни не было, — «Откуда знаешь?».
	if _asks_how(chosen):
		if oid.begins_with(Head.life_pages.PREFIX):
			Head.ink.visits[who] = true
		d["back"] = d["node"]
		d["fact"] = chosen["uses"]
		d["option"] = oid
		d["node"] = HOW
		_show()
		return
	_take(chosen)


func _take(chosen: Dictionary) -> void:
	var next: String = _next_node(chosen)
	said.emit(str(WorldState.dialogue["id"]), str(chosen["id"]))
	Rules.apply(chosen["do"])
	# Ответ убил Ноя (die:): мир этого шага откатится — дальше в голову ничего не пишем (аудит 14.12, В8).
	if DeathMark.pending():
		_close()
		return
	var d: Dictionary = WorldState.dialogue
	if str(chosen.get("type", "")) == "lie":
		Growth.relieve("deceit:" + str(dialogues[d["id"]]["who"]), "deceit")  # ложь-рычаг сошла с рук (#120)
	if str(chosen.get("type", "")) == "threaten":
		# Запугать: колдовство заметнее; крепкий духом злится и идёт в свой узел.
		WorldState.set_counter("witchcraft", WorldState.counter("witchcraft") + 1)
		var who: String = str(dialogues[d["id"]]["who"])
		Relations.act("threat", who)  # отношения (#125)
		if nerve(who) == "strong":
			WorldState.set_npc_state(who, "mood", "angry")
		else:
			Growth.relieve("threaten:" + who, "threaten")  # запугал — опора злодея (#120), раз за арку с каждым
	if bool(chosen.get("cruel", false)):
		_cruel(str(dialogues[d["id"]]["who"]), str(chosen["id"]))
	if next == "end" or not is_open():
		_close()
		return
	d["node"] = next
	_enter()


## Цена жестокого ответа (раздел 8, «Жестокие реплики»). Мир: собеседник зол и hurt = 1 до конца
## жизни. Голова (не в пассивном прогоне, не в расчёте срыва и не в шаге смерти): cruel_to — близость с
## ним до конца арки не лечит; поступок cruel.deed; мысль cruel.thought (вид cruel), «на грани» — без
## мысли. witchcraft не растёт: это не колдовство.
func _cruel(who: String, oid: String) -> void:
	WorldState.set_npc_state(who, "mood", "angry")
	WorldState.set_npc_state(who, "hurt", 1)
	Relations.act("cruel", who)  # отношения (#125)
	if RunState.building or RunState.simulating or DeathMark.pending():
		return
	var cr: Dictionary = cruel_data()
	var edge: bool = Growth.stage_index() >= cruel_stage("takes_over_from")
	Head.cruel_to[who] = true
	Head.dirty = true
	Head.note_deed(str(cr.get("deed", "")))
	if not edge:
		Head.noah_thought.emit("cruel", str(cr.get("thought", "")))
	Trace.write("cruel", [who, oid, edge])


## Общий узел. Ответы строятся сами: соврать, сославшись на того, кто мог рассказать;
## промолчать. «Сам видел» здесь недоступно: в этой жизни Ной этого не видел.
## Ответ, который Ной в прошлый раз дал этому человеку, — первым, с пометкой, чем кончилось
## («поверил» / «не поверил», Head.how_answers): это память о прошлом разе, а не обещание.
func _how_node() -> Dictionary:
	var d: Dictionary = WorldState.dialogue
	var who: String = str(dialogues[d["id"]]["who"])
	var opts: Array = []
	var src: Dictionary = _find_option(str(d["option"]))
	if str(d.option).begins_with(Head.life_pages.PREFIX):
		src = {"lie_sources": Head.life_pages.sources(who)}
	for ls: Variant in src.get("lie_sources", []):
		if str(ls) != who:
			opts.append({"id": "how.lie." + str(ls), "text": "%s рассказал." % ArcData.npc_name(str(ls)),
					"type": "lie", "if": [] as Array[Dictionary], "risky": _can_compare_stories(who, str(ls))})
	opts.append({"id": "how.silent", "text": "…(промолчать)", "type": "", "if": [] as Array[Dictionary], "risky": false})
	var last: Dictionary = Head.how_answers.get(who, {})
	for i: int in range(opts.size()):
		if (opts[i] as Dictionary)["id"] == str(last.get("answer", "")):
			var o: Dictionary = opts[i]
			o["prev"] = "поверил" if str(last.get("result", "")) == "believed" else "не поверил"
			opts.remove_at(i)
			opts.push_front(o)
			break
	return {"lines": [{"who": who, "text": str(dialogues[d["id"]]["how"]), "if": [] as Array[Dictionary]}], "options": opts,
			"effects": [] as Array[Dictionary]}


func _find_option(oid: String) -> Dictionary:
	if not option_index.has(oid):
		return {}
	var ix: Array = option_index[oid]
	return dialogues[ix[0]]["nodes"][ix[1]]["options"][int(ix[2])]


func _answer_how(oid: String, who: String) -> void:
	var d: Dictionary = WorldState.dialogue
	var original: Dictionary = _find_option(str(d["option"]))
	var source: String = oid.trim_prefix("how.lie.") if oid.begins_with("how.lie.") else ""
	# Сослался на того, кого в лагере уже нет (убит, ушёл, похищен), — не поверили сразу, как при
	# молчании (решение автора, аудит 11.12, М7в): спросить не у кого.
	var silent: bool = oid == "how.silent" or (source != "" and str(WorldState.npcs[source]["out"]) != "")
	# Память о прошлом разе: промолчал — не поверил; соврал — поверил, пока ложь не вскрылась.
	# В шаге смерти голову не трогаем: мир откатится (аудит 14.12, В8).
	if not DeathMark.pending():
		Head.how_answers[who] = {"answer": oid, "result": "disbelieved" if silent else "believed"}
		Head.dirty = true
	if silent:
		# Промолчал (или соврал так, что не поверили) — это и есть колдовство.
		WorldState.witchcraft += 1
		_how_thought("disbelieved")
		_close()
		return
	if not _same_lie(who, source, str(d["fact"])):
		WorldState.lies.append([who, source, str(d["fact"]), WorldState.step, 0])
	Growth.relieve("deceit:" + who, "deceit")  # ложь сошла с рук — опора трикстера (#120)
	if str(d.option).begins_with(Head.life_pages.PREFIX):
		said.emit(str(d.id), str(d.option))
		_close()
		if not RunState.simulating and not RunState.building:
			Head.noah_thought.emit("foreknown", str(Head.life_pages.cfg.phrases.lie))
		return
	d["node"] = d["back"]
	_take(original)


## Та же ложь тому же человеку ещё не вскрылась — второй раз не копится (#487).
static func _same_lie(who: String, source: String, fact: String) -> bool:
	for l: Variant in WorldState.lies:
		if str(l[0]) == who and str(l[1]) == source and str(l[2]) == fact and int(l[4]) >= 0:
			return true
	return false


## Вход в узел: его последствия (do на уровне узла) — один раз, при переходе.
func _enter() -> void:
	var node: Dictionary = current_node()
	Rules.apply(node.get("effects", [] as Array[Dictionary]))
	if DeathMark.pending():
		_close()  # узел убил Ноя: реплики не прозвучали (аудит 14.12, В8)
		return
	if is_open():
		_show()


## Показ узла: слышанными помечаются только реплики, которые прозвучали (current_lines — с учётом
## условий), а не все реплики узла (аудит 11.12, К8).
func _show() -> void:
	if DeathMark.pending():
		return  # мир откатится: слышанными не помечаем (аудит 14.12, В8)
	var d: Dictionary = WorldState.dialogue
	fresh_keys = {}
	var new_keys: Array[String] = []
	for l: Dictionary in current_lines():
		var key: String = str(l["key"])
		if not Head.heard.has(key):
			Head.heard[key] = true
			Head.dirty = true
			# Слышал в прошлом прохождении — тоже серая (память дара помнит реплики).
			if not Outcomes.gift_heard(key):
				fresh_keys[key] = true
				new_keys.append(key)
	if not new_keys.is_empty() and not RunState.building and not RunState.simulating:
		Outcomes.note_heard(new_keys)
	node_shown.emit(str(d["id"]), str(d["node"]))


## Реплики узла, которые сейчас звучат (с учётом условий): [{who, text, key}].
func current_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_open():
		return out
	var d: Dictionary = WorldState.dialogue
	var lines: Array = current_node().get("lines", [])
	for i: int in range(lines.size()):
		var l: Dictionary = lines[i]
		if Rules.check(l.get("if", [] as Array[Dictionary])):
			out.append({"who": l["who"], "text": Relations.say(str(l["text"])), "mood": str(l.get("mood", "")),
					"key": "%s:%s:%d" % [d["id"], d["node"], i]})
	return out


func _close() -> void:
	WorldState.dialogue = {}
	closed.emit()


func _how_thought(kind: String) -> void:
	if not RunState.building and not RunState.simulating and not DeathMark.pending():
		Head.noah_thought.emit(kind, Thoughts.how_text(kind))


## Риск у ответа и проверка лжи зависят от одного и того же соседства.
func _can_compare_stories(who: String, source: String) -> bool:
	return Perception.present(who) and Perception.present(source) \
			and Grid.metres(WorldState.person_cell(who), WorldState.person_cell(source)) <= Rules.NEAR_CELLS


## Ложь вскрывается, если собеседник и тот, на кого Ной сослался, побудут рядом.
func on_step(_s: int) -> void:
	for l: Variant in WorldState.lies:
		var lie: Array = l
		if int(lie[4]) < 0:
			continue
		if _can_compare_stories(str(lie[0]), str(lie[1])):
			lie[4] = int(lie[4]) + 1
			if int(lie[4]) >= LIE_EXPOSE_MINUTES * Clock.STEPS_PER_MINUTE:
				# Один разговор — одно разоблачение: всё, что Ной валил на этого человека, вскрылось разом (#487).
				for other: Variant in WorldState.lies:
					if other[0] == lie[0] and other[1] == lie[1]:
						other[4] = -1
				WorldState.witchcraft += 1
				Relations.act("lie_exposed", str(lie[0]), [str(lie[0])])  # отношения (#125)
				_how_thought("lie_exposed")
				# Ложь вскрылась: в памяти о прошлом разе — «не поверил».
				var last: Dictionary = Head.how_answers.get(str(lie[0]), {})
				if str(last.get("answer", "")) == "how.lie." + str(lie[1]) and not RunState.building \
						and not RunState.simulating:
					last["result"] = "disbelieved"
					Head.dirty = true
