extends Node
## Разговоры (раздел 8). Синхронный проигрыватель диалогов из <папка арки>/dialogues/*.dialogue
## (формат Dialogue Manager 4, читает DialogueScript) на том же языке условий и последствий. Разговор идёт между шагами мира: время стоит,
## каждый выбор — команда say:<id ответа>, положение в разговоре — часть WorldState.
##
## Рычаг «страх» (аура смерти, раздел 16): виден со стадии стресса из stress.json → fear_from.
## Слабый (npcs.json → fear: weak, по умолчанию) говорит то, что иначе не сказал бы, сильный
## (fear: strong) злится. Каждое использование растит witchcraft.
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
const LIE_EXPOSE_MINUTES: int = 10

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
	var from: String = str(ArcData.stress_data().get("fear_from", "nightmares"))
	if not (Rules.ctx()["stages"] as Dictionary).has(from):
		errors.append("stress.json — fear_from: нет стадии «%s»" % from)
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
		var options: Array = []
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
			option_index[oid] = [did, str(nid), options.size()]
			var cond: Array[Dictionary] = Rules.compile_conditions(od.get("if", []), "%s [%s]" % [at, oid], errors)
			# Ответ на факте (#uses=) виден только тому, кто факт знает: без условия fact: он висел бы и у
			# того, кто ничего не знает (аудит 11.12, О3).
			if uses != "" and not _has_fact_condition(cond, uses):
				errors.append("%s [%s] — #uses=%s без условия [if check(\"fact:%s\") /]" % [at, oid, uses, uses])
			options.append({
				"id": oid, "text": str(od.get("text", "")), "type": str(od.get("type", "")),
				"if": cond,
				"do": Rules.compile_effects(od.get("do", []), "%s [%s]" % [at, oid], errors),
				"next": next, "uses": uses, "lie_sources": lie_sources, "risky": bool(od.get("risky", false)),
				"angry": angry,
			})
		# Окно без выхода (аудит 11.12, О3): если условие есть у всех ответов узла, может не остаться ни
		# одного — разговор встанет, время стоит. Хотя бы один ответ — без условия (страх #fear виден
		# только с поздних стадий — тоже условие).
		var all_conditional: bool = not options.is_empty()
		for o: Dictionary in options:
			all_conditional = all_conditional and (not (o["if"] as Array).is_empty() or str(o["type"]) == "fear")
		if all_conditional:
			errors.append("%s — у всех ответов есть условие: может не остаться ни одного (нужен ответ без условия)" % at)
		var lines: Array = []
		for l: Variant in nd.get("lines", []):
			var ld: Dictionary = l
			lines.append({"who": str(ld.get("who", who)), "text": str(ld.get("text", "")), "mood": str(ld.get("mood", "")),
					"if": Rules.compile_conditions(ld.get("if", []), at, errors)})
		nodes[str(nid)] = {"lines": lines, "options": options,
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
func available() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_open():
		return out
	var ids: Array = dialogues.keys()
	ids.sort()
	for did: Variant in ids:
		var d: Dictionary = dialogues[did]
		var who: String = str(d["who"])
		if str(WorldState.npcs[who]["out"]) != "" or int(WorldState.npc_state(who, "awake")) == 0:
			continue
		if Rules.dist(WorldState.noah_cell(), WorldState.person_cell(who)) > Actions.NEAR:
			continue
		if Rules.check(d["if"]):
			out.append({"id": "talk:" + str(did), "label": "%s: %s" % [d["label"], ArcData.npc_name(who)]})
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
	LoopManager.save_requested = true  # положение в разговоре — в сохранение (раздел 5)
	_enter()


func current_node() -> Dictionary:
	if not is_open():
		return {}
	var d: Dictionary = WorldState.dialogue
	if d["node"] == HOW:
		return _how_node()
	return dialogues[d["id"]]["nodes"][d["node"]]


## Ответы, доступные сейчас: [{id, text, type, risky}].
func options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Variant in current_node().get("options", []):
		var od: Dictionary = o
		if Rules.check(od["if"]) and _lever_open(od):
			out.append({"id": od["id"], "text": od["text"], "type": od["type"], "risky": od["risky"],
					"prev": str(od.get("prev", ""))})
	return out


## «Откуда знаешь?»: ответ, который Ной в прошлый раз дал этому человеку, — выбрать одним нажатием.
## Пусто — прошлого ответа нет или он сейчас недоступен.
func repeat_option() -> String:
	for o: Dictionary in options():
		if str(o["prev"]) != "":
			return str(o["id"])
	return ""


## Страх виден только с поздних стадий стресса.
func _lever_open(od: Dictionary) -> bool:
	if str(od.get("type", "")) != "fear":
		return true
	return Development.stage_index() >= fear_stage()


func fear_stage() -> int:
	var from: String = str(ArcData.stress_data().get("fear_from", "nightmares"))
	return int((Rules.ctx()["stages"] as Dictionary).get(from, 99))


func _say(oid: String) -> void:
	if not is_open():
		return
	LoopManager.save_requested = true  # каждый выбор в разговоре — в сохранение
	var chosen: Dictionary = {}
	for o: Variant in current_node().get("options", []):
		if (o as Dictionary)["id"] == oid and Rules.check((o as Dictionary)["if"]) and _lever_open(o):
			chosen = o
	if chosen.is_empty():
		return
	var d: Dictionary = WorldState.dialogue
	var who: String = str(dialogues[d["id"]]["who"])
	if d["node"] == HOW:
		SessionLog.how_answer(who, oid, repeat_option())
		_answer_how(oid, who)
		return
	# Ссылка на факт, которого в этой жизни не было, — «Откуда знаешь?».
	if str(chosen["uses"]) != "" and Knowledge.is_impossible(str(chosen["uses"])):
		d["back"] = d["node"]
		d["fact"] = chosen["uses"]
		d["option"] = oid
		d["node"] = HOW
		_show()
		return
	_take(chosen)


func _take(chosen: Dictionary) -> void:
	said.emit(str(WorldState.dialogue["id"]), str(chosen["id"]))
	Rules.apply(chosen["do"])
	var d: Dictionary = WorldState.dialogue
	var next: String = str(chosen["next"])
	if str(chosen.get("type", "")) == "fear":
		# Страх: колдовство заметнее; сильный злится и идёт в свой узел.
		WorldState.set_counter("witchcraft", WorldState.counter("witchcraft") + 1)
		var who: String = str(dialogues[d["id"]]["who"])
		if str(ArcData.npcs()[who].get("fear", "weak")) == "strong":
			WorldState.set_npc_state(who, "mood", "angry")
			next = str(chosen.get("angry", "")) if str(chosen.get("angry", "")) != "" else "end"
	if next == "end" or not is_open():
		_close()
		return
	d["node"] = next
	_enter()


## Общий узел. Ответы строятся сами: соврать, сославшись на того, кто мог рассказать;
## промолчать. «Сам видел» здесь недоступно: в этой жизни Ной этого не видел.
## Ответ, который Ной в прошлый раз дал этому человеку, — первым, с пометкой, чем кончилось
## («поверил» / «не поверил», Head.how_answers): это память о прошлом разе, а не обещание.
func _how_node() -> Dictionary:
	var d: Dictionary = WorldState.dialogue
	var who: String = str(dialogues[d["id"]]["who"])
	var opts: Array = []
	var src: Dictionary = _find_option(str(d["option"]))
	for ls: Variant in src.get("lie_sources", []):
		if str(ls) != who:
			opts.append({"id": "how.lie." + str(ls), "text": "%s рассказал." % ArcData.npc_name(str(ls)),
					"type": "lie", "if": [] as Array[Dictionary], "risky": true})
	opts.append({"id": "how.silent", "text": "…(промолчать)", "type": "", "if": [] as Array[Dictionary], "risky": true})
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
	Head.how_answers[who] = {"answer": oid, "result": "disbelieved" if silent else "believed"}
	Head.dirty = true
	if silent:
		# Промолчал (или соврал так, что не поверили) — это и есть колдовство.
		WorldState.witchcraft += 1
		_close()
		return
	WorldState.lies.append([who, source, str(d["fact"]), WorldState.step, 0])
	d["node"] = d["back"]
	_take(original)


## Вход в узел: его последствия (do на уровне узла) — один раз, при переходе.
func _enter() -> void:
	var node: Dictionary = current_node()
	Rules.apply(node.get("effects", [] as Array[Dictionary]))
	if is_open():
		_show()


## Показ узла: слышанными помечаются только реплики, которые прозвучали (current_lines — с учётом
## условий), а не все реплики узла (аудит 11.12, К8).
func _show() -> void:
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
	if not new_keys.is_empty() and not SnapshotBuilder.building and not Development.simulating:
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
			out.append({"who": l["who"], "text": l["text"], "mood": str(l.get("mood", "")),
					"key": "%s:%s:%d" % [d["id"], d["node"], i]})
	return out


func _close() -> void:
	WorldState.dialogue = {}
	closed.emit()


## Ложь вскрывается, если собеседник и тот, на кого Ной сослался, побудут рядом.
func on_step(_s: int) -> void:
	for l: Variant in WorldState.lies:
		var lie: Array = l
		if int(lie[4]) < 0:
			continue
		if Perception.present(str(lie[0])) and Perception.present(str(lie[1])) \
				and Rules.dist(WorldState.person_cell(str(lie[0])), WorldState.person_cell(str(lie[1]))) <= Rules.NEAR_CELLS:
			lie[4] = int(lie[4]) + 1
			if int(lie[4]) >= LIE_EXPOSE_MINUTES * Clock.STEPS_PER_MINUTE:
				lie[4] = -1
				WorldState.witchcraft += 1
				# Ложь вскрылась: в памяти о прошлом разе — «не поверил».
				var last: Dictionary = Head.how_answers.get(str(lie[0]), {})
				if str(last.get("answer", "")) == "how.lie." + str(lie[1]) and not SnapshotBuilder.building \
						and not Development.simulating:
					last["result"] = "disbelieved"
					Head.dirty = true
