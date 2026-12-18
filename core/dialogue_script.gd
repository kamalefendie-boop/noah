class_name DialogueScript
extends RefCounted
## Чтение файлов .dialogue в формате Dialogue Manager 4 (подмножество).
## Файлы пишутся и подсвечиваются в редакторе плагина, а проигрывает их наш синхронный
## движок (core/dialogues.gd), чтобы каждый выбор был обычной командой шага мира.
##
## Что понимается:
##   # who: <код>          — собеседник (код из npcs.json); ещё # label: … и # if: условие;
##   # how: реплика        — как он спрашивает «Откуда знаешь?» (по умолчанию Dialogues.HOW_LINE)
##   using World           — чтобы писать check(…) и apply(…) без «World.»
##   ~ cue                 — узел разговора; первый — начало
##   Имя: Реплика.         — реплика (имя — как в npcs.json, «Ной» — сам Ной); [if check("…") /] — условие;
##                           [#mood=angry] — с каким лицом сказано (портрет calm / wary / angry / afraid / …)
##   - Ответ [if check("…") /] [#fact, #risky, #uses=факт, #lie=кто|кто] [ID:код] => cue
##     Рычаг #fear (страх, с поздних стадий стресса): слабый идёт в cue, сильный злится —
##     #angry=узел (без него разговор кончается).
##     Жестокий ответ #cruel (не рычаг; виден со stress.json → cruel.from) и #cruel_of=<ID> (со стадии
##     cruel.takes_over_from встаёт на место ответа <ID> того же узла; без #cruel до неё не виден).
##       do apply("…")     — последствие ответа (с отступом под ответом)
##       => cue            — куда дальше (или => END)
##   do apply("…")         — последствие при входе в узел
##   => cue                — узел без ответов: «дальше» сюда
## В условии — только check("…"), можно через and и с not; в do — только apply("…").

const LEVERS: Array[String] = ["fact", "lie", "favor", "leverage", "threaten"]
## Старые имена рычагов: #fear — теперь #threaten (запугать; #281: слово fear значило четыре вещи).
const LEVERS_RENAMED: Dictionary = {"fear": "threaten"}


## Разобрать текст файла. Ошибки — в errors с именем файла и номером строки.
static func parse(text: String, file: String, errors: Array[String]) -> Dictionary:
	var meta: Dictionary = {"who": "", "label": "Поговорить", "if": [], "start": "", "how": ""}
	var nodes: Dictionary = {}
	var node: Dictionary = {}
	var last_option: Dictionary = {}
	var names: Dictionary = _names()
	var lines: PackedStringArray = text.split("\n")
	for i: int in range(lines.size()):
		var raw: String = lines[i].replace("\r", "")
		var where: String = "%s:%d" % [file, i + 1]
		var indented: bool = raw.begins_with("\t") or raw.begins_with("  ")
		var line: String = raw.strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("#"):
			var m: RegExMatch = RegEx.create_from_string("^#\\s*(who|label|if|how)\\s*:\\s*(.+)$").search(line)
			if m != null:
				var key: String = m.get_string(1)
				var value: String = m.get_string(2).strip_edges()
				if key == "if":
					var conds: Array = []
					for c: String in value.split(";", false):
						conds.append(c.strip_edges())
					meta["if"] = conds
				else:
					meta[key] = value
			continue
		if line.begins_with("using "):
			continue
		if line.begins_with("~ "):
			var cue: String = line.substr(2).strip_edges()
			node = {"lines": [], "effects": [], "options": [], "next": ""}
			nodes[cue] = node
			last_option = {}
			if meta["start"] == "":
				meta["start"] = cue
			continue
		if node.is_empty():
			errors.append("%s — строка до первого «~ узел»" % where)
			continue
		if indented and not last_option.is_empty():
			if line.begins_with("do "):
				var eff: String = _mutation(line.substr(3), where, errors)
				if eff != "":
					(last_option["do"] as Array).append(eff)
			elif line.begins_with("=> "):
				last_option["next"] = _target(line.substr(3))
			else:
				errors.append("%s — под ответом пока можно только do и =>; реплики вынеси в отдельный ~ узел" % where)
			continue
		last_option = {}
		if line.begins_with("- "):
			var opt: Dictionary = _response(line.substr(2), where, errors)
			(node["options"] as Array).append(opt)
			last_option = opt
		elif line.begins_with("do "):
			var eff: String = _mutation(line.substr(3), where, errors)
			if eff != "":
				(node["effects"] as Array).append(eff)
		elif line.begins_with("=> "):
			node["next"] = _target(line.substr(3))
		elif line.begins_with("if ") or line.begins_with("elif ") or line.begins_with("else") or line.begins_with("match ") or line.begins_with("while "):
			errors.append("%s — блоки if/match/while пока не поддерживаются: условие ставь на реплику или ответ" % where)
		else:
			var m: RegExMatch = RegEx.create_from_string("^([^:\\[\\]]+):\\s*(.+)$").search(line)
			if m == null:
				errors.append("%s — не понять строку: «%s»" % [where, line])
				continue
			var speaker: String = m.get_string(1).strip_edges()
			if not names.has(speaker):
				errors.append("%s — нет человека с именем «%s»" % [where, speaker])
				continue
			var body: String = m.get_string(2)
			var cond: Array = _condition(body, where, errors)
			var mood: String = ""
			var mm: RegExMatch = RegEx.create_from_string("#mood=([a-z_]+)").search(body)
			if mm != null:
				mood = mm.get_string(1)
			(node["lines"] as Array).append({"who": names[speaker], "text": _clean(body), "if": cond, "mood": mood})
	return {"who": meta["who"], "label": meta["label"], "if": meta["if"], "start": meta["start"], "how": meta["how"],
			"nodes": nodes}


static func _names() -> Dictionary:
	var out: Dictionary = {"Ной": "noah"}
	var npcs: Dictionary = ArcData.npcs()
	for code: Variant in npcs:
		out[str((npcs[code] as Dictionary).get("name", code))] = str(code)
	return out


static func _target(text: String) -> String:
	var t: String = text.strip_edges().trim_suffix("!")
	return "end" if t == "END" else t


static func _response(body: String, where: String, errors: Array[String]) -> Dictionary:
	var next: String = ""
	var arrow: int = body.rfind("=> ")
	if arrow >= 0:
		next = _target(body.substr(arrow + 3))
		body = body.substr(0, arrow)
	var opt: Dictionary = {"id": "", "text": "", "type": "", "if": _condition(body, where, errors), "do": [],
			"next": next, "uses": "", "lie_sources": [], "risky": false, "angry": "", "cruel": false, "cruel_of": ""}
	var idm: RegExMatch = RegEx.create_from_string("\\[ID:([^\\]]+)\\]").search(body)
	if idm == null:
		errors.append("%s — у ответа нет [ID:…]: он нужен для записи выбора" % where)
	else:
		opt["id"] = idm.get_string(1).strip_edges()
	for tm: RegExMatch in RegEx.create_from_string("\\[#([^\\]]*)\\]").search_all(body):
		for tag: String in tm.get_string(1).split(","):
			var t: String = tag.strip_edges().trim_prefix("#")
			t = str(LEVERS_RENAMED.get(t, t))
			if LEVERS.has(t):
				opt["type"] = t
			elif t == "risky":
				opt["risky"] = true
			elif t == "cruel":
				opt["cruel"] = true
			elif t.begins_with("cruel_of="):
				opt["cruel_of"] = t.substr(9).strip_edges()
			elif t.begins_with("uses="):
				opt["uses"] = t.substr(5)
			elif t.begins_with("lie="):
				opt["lie_sources"] = Array(t.substr(4).split("|", false))
			elif t.begins_with("angry="):
				opt["angry"] = _target(t.substr(6))
			elif t != "":
				errors.append("%s — непонятный тег «#%s»" % [where, t])
	opt["text"] = _clean(body)
	return opt


## Условие [if … /]: только check("…"), через and, можно с not. Вернёт список строк языка.
static func _condition(body: String, where: String, errors: Array[String]) -> Array:
	var out: Array = []
	var m: RegExMatch = RegEx.create_from_string("\\[if\\s+(.+?)\\s*/\\]").search(body)
	if m == null:
		return out
	for part: String in m.get_string(1).split(" and "):
		var p: String = part.strip_edges()
		var neg: bool = p.begins_with("not ")
		if neg:
			p = p.substr(4).strip_edges()
		var cm: RegExMatch = RegEx.create_from_string("^(?:World\\.)?check\\(\"([^\"]+)\"\\)$").search(p)
		if cm == null:
			errors.append("%s — в условии пока можно только check(\"…\") через and: «%s»" % [where, part])
			continue
		var c: String = cm.get_string(1)
		if neg:
			c = c.substr(1) if c.begins_with("!") else "!" + c
		out.append(c)
	return out


static func _mutation(text: String, where: String, errors: Array[String]) -> String:
	var m: RegExMatch = RegEx.create_from_string("^(?:World\\.)?apply\\(\"([^\"]+)\"\\)$").search(text.strip_edges())
	if m == null:
		errors.append("%s — в do пока можно только apply(\"…\")" % where)
		return ""
	return m.get_string(1)


## Текст без служебных скобок Dialogue Manager.
static func _clean(text: String) -> String:
	var t: String = RegEx.create_from_string("\\[if\\s+.+?/\\]").sub(text, "", true)
	t = RegEx.create_from_string("\\[#[^\\]]*\\]").sub(t, "", true)
	t = RegEx.create_from_string("\\[ID:[^\\]]+\\]").sub(t, "", true)
	t = RegEx.create_from_string("\\[(wait|speed|next)[^\\]]*\\]").sub(t, "", true)
	return t.strip_edges()
