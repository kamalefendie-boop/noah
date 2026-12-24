class_name Responses
extends RefCounted
## Отклик. Правила и порядок замещения ролей — данные арки. Вся память выбора — в мире.
## Поля ответа: id, type, kind, text, if, participants, role, once, cooldown (в шагах),
## speaker, witness, past, traits. У типа ровно один безусловный ответ без ограничений.
##
## Особые реакции (#123) — тоже ответы движка, своим видом (kind):
##   last_words — говорит сам участник (speaker, по умолчанию who), Ной рядом и слышит;
##   thought    — внутренний голос Ноя (говорящий — Ной; чужое изменение — только при Ное);
##   recall     — «Помнишь, когда ты…»: в журнале этой жизни раньше было изменение past с тем же who;
##   met_dead   — встреча с тем, чью смерть Ной видел в прошлой жизни. Не ответ миру: голова видит
##                живого (Meetings), движок только подбирает строку; тип всегда died.
## witness — изменение случилось рядом с Ноем (слышно без обрывков). traits — {участник: черта}.
## far — что слышно издалека (обрывок): тогда ответ слышен до HEAR_FRAGMENT, полностью — до HEAR_FULL.
##
## Встревание (speaker: bystander): говорит любой подходящий из тех, кто заметил повод (не спит, на месте,
## не участник, не в бою, не собеседник Ноя, не дальше обрывков речи). Заметил поступок Ноя — видел его (тот же список, что сдвигает
## отношения, Relations.act); прочий повод — видит его клетку или слышит её целиком. Условия на говорящего:
## speaker_traits — его черты (и умения teaches:навык), speaker_named — только именной, speaker_relation — {шкала: порог}
## к Ною (порог ≥ 0 — не ниже, < 0 — не выше). Именной выигрывает у безымянного, при равенстве —
## Rng.world_roll. pause — минуты, пока тот же человек не встрянет снова (ResponsesState.of().response_steps["@кто"]).
## group_pause — минуты, пока не встревают все, кто слышал реплику целиком (перерыв у группы, #329;
## response_steps["~кто"] — шаг, до которого он молчит).
##
## Слух (#123, шаг 4): сказанное вслух человеком о поступке Ноя (повод noah_acted с act) сразу узнают все,
## кто слышал целиком (не спят, до HEAR_FULL от говорящего), — как пересказ, слабее увиденного (Relations.hear).
##
## Отложенный ответ (#123, шаг 4): after — через сколько игровых минут ответ сработает; then — что он сделает
## в мире (последствия языка условий); без text ответ только меняет мир. В if и then можно подставлять
## участников и говорящего: «trust:{speaker}<0», «trust:{who}-2». Ответ с after в момент повода только
## встаёт в очередь (ResponsesState.of().responses_later; once и cooldown считаются с этой минуты); в срок условия
## и участники проверяются заново: выбыл говорящий — ответа нет, спит — ждёт, пока проснётся.

const TYPES: Array[String] = StateSchema.CHANGE_TYPES
const KINDS: Array[String] = ["line", "reaction", "scene", "last_words", "thought", "recall", "met_dead"]
## Виды, которые договаривают вслух рядом с Ноем (строкой над говорящим).
const SPOKEN: Array[String] = ["line", "last_words", "recall"]
const FIELDS: Array[String] = ["id", "type", "kind", "text", "if", "participants", "role", "once", "cooldown",
		"speaker", "witness", "past", "traits", "far", "speaker_traits", "speaker_named", "speaker_relation", "pause", "group_pause", "after", "then"]
const BYSTANDER: String = "bystander"
const SCALES: Array[String] = ["trust", "fear"]

static var _rules: Dictionary = {}
static var _roles: Dictionary = {}
static var _by_id: Dictionary = {}
static var _met_dead: Array[Dictionary] = []


static func enabled() -> bool:
	return not _rules.is_empty()


static func load_arc(errors: Array[String]) -> void:
	_rules = {}
	_roles = {}
	_by_id = {}
	_met_dead = []
	var files: Array[String] = []
	var folder: String = ArcData.dir() + "responses"
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder):
			if file.ends_with(".json"):
				files.append("responses/" + file)
	for path: String in ArcData.overlay:
		if path.begins_with("responses/") and path.ends_with(".json") and not files.has(path):
			files.append(path)
	if files.is_empty():
		return  # арка ещё без Отклика
	files.sort()
	var entries: Dictionary = {}
	for path: String in files:
		var data: Variant = ArcData.load_json(path)
		if not data is Dictionary or not data.get("roles", {}) is Dictionary or not data.get("responses", []) is Array:
			errors.append("%s: нужны словарь roles и список responses" % path)
			continue
		for role: String in data.get("roles", {}):
			var people: Variant = data.roles[role]
			if role.is_empty() or _roles.has(role) or not people is Array or people.is_empty():
				errors.append("%s: пустая или повторная роль «%s»" % [path, role])
				continue
			for person: Variant in people:
				if not person is String or not ArcData.npcs().has(person):
					errors.append("%s: неизвестный исполнитель роли «%s»" % [path, role])
			_roles[role] = people
		entries[path] = data.get("responses", [])
	# Роль может быть объявлена и в следующем файле.
	var defaults: Dictionary = {}
	for path: String in entries:
		for raw: Variant in entries[path]:
			if not raw is Dictionary:
				errors.append("%s: ответ должен быть объектом" % path)
				continue
			_compile(raw, path, defaults, errors)
	_met_dead.sort_custom(_better)
	for type: String in TYPES:
		if not defaults.has(type):
			errors.append("responses: нет ответа по умолчанию для «%s»" % type)
		else:
			# При равной точности выигрывает меньший код, порядок файлов и словарей не важен.
			_rules[type].sort_custom(_better)


static func _better(a: Dictionary, b: Dictionary) -> bool:
	return a.id < b.id if a.score == b.score else a.score > b.score


static func _compile(raw: Dictionary, path: String, defaults: Dictionary, errors: Array[String]) -> void:
	var id: String = str(raw.get("id", ""))
	var type: String = str(raw.get("type", ""))
	var at: String = "%s (%s)" % [path, id]
	for key: String in raw:
		if key not in FIELDS:
			errors.append("%s: неизвестное поле «%s», говорящего задаёт role или speaker" % [at, key])
	if not raw.get("id") is String or id.is_empty() or _by_id.has(id) or type not in TYPES:
		errors.append("%s: пустой или повторный id либо неизвестный тип «%s»" % [at, type])
		return
	var role: String = str(raw.get("role", ""))
	if role != "" and not _roles.has(role):
		errors.append("%s: неизвестная роль «%s»" % [at, role])
		return
	var delay: Variant = raw.get("cooldown", 0)
	if not (delay is int or delay is float) or int(delay) != delay or delay < 0 or not raw.get("once", false) is bool:
		errors.append("%s: cooldown — целое число шагов от нуля, once — логическое значение" % at)
		return
	var kind: String = str(raw.get("kind", ""))
	var later: Variant = raw.get("after", 0)
	if not (later is int or later is float) or int(later) != later or int(later) < 0 or not raw.get("then", []) is Array:
		errors.append("%s: after — целые минуты от нуля, then — список последствий" % at)
		return
	var then_raw: Array = raw.get("then", [])
	if kind not in KINDS or not raw.get("text", "") is String or (str(raw.get("text", "")).is_empty() and then_raw.is_empty()):
		errors.append("%s: нужны kind (%s) и непустой text (без text — только с then)" % [at, "/".join(KINDS)])
		return
	if kind == "met_dead" and (raw.has("after") or raw.has("then")):
		errors.append("%s: met_dead — только показ, без after и then" % at)
		return
	if not raw.get("participants", {}) is Dictionary or not raw.get("if", []) is Array:
		errors.append("%s: нужны словарь participants и список if" % at)
		return
	var participants: Dictionary = raw.get("participants", {})
	for key: String in participants:
		if not participants[key] is String or key.is_empty():
			errors.append("%s: участники задаются строками" % at)
			return
	var special: Dictionary = _special(raw, kind, type, role, at, errors)
	if special.is_empty():
		return
	var if_raw: Array = raw.get("if", [])
	var conditions: Array[Dictionary] = []
	var effects: Array[Dictionary] = []
	if _templated(if_raw):
		_check_template(if_raw, at, false, errors)
	else:
		if_raw = []
		conditions = Rules.compile_world_conditions(raw.get("if", []), at, errors)
	if _templated(then_raw):
		_check_template(then_raw, at, true, errors)
	else:
		effects = Rules.compile_effects(then_raw, at, errors)
		then_raw = []
	var traits: Dictionary = special.traits
	var by: Dictionary = special.bystander
	var score: int = conditions.size() + if_raw.size() + participants.size() + int(role != "") + int(special.speaker != "") \
			+ int(special.witness) + int(special.past != "") + traits.size() + (by.traits as Array).size() \
			+ int(by.named) + (by.relation as Dictionary).size()
	var rule: Dictionary = {"id": id, "kind": kind, "text": str(raw.get("text", "")), "role": role, "score": score,
			"conditions": conditions, "participants": participants, "once": raw.get("once", false),
			"cooldown": int(delay), "speaker": special.speaker, "witness": special.witness,
			"past": special.past, "traits": traits, "far": special.far, "by": by,
			"if_raw": if_raw, "then_raw": then_raw, "then": effects,
			"after": int(later) * Clock.STEPS_PER_MINUTE}
	_by_id[id] = rule
	if kind == "met_dead":
		_met_dead.append(rule)
		return
	if score == 0:
		if defaults.has(type) or raw.get("once", false) or delay != 0 or kind not in ["line", "reaction", "scene"] \
				or int(later) != 0 or not raw.get("then", []).is_empty():
			errors.append("%s: нужен единственный неограниченный ответ по умолчанию" % at)
			return
		defaults[type] = id
	if not _rules.has(type):
		_rules[type] = []
	_rules[type].append(rule)


## В строках условий или последствий есть подстановки {участник} / {speaker}.
static func _templated(list: Array) -> bool:
	for item: Variant in list:
		if str(item).contains("{"):
			return true
	return false


## Проверка шаблона при загрузке: подставляем на место каждого {ключа} какого-нибудь человека арки.
static func _check_template(list: Array, at: String, effects: bool, errors: Array[String]) -> void:
	var codes: Array[String] = ArcData.npc_codes()
	if codes.is_empty():
		errors.append("%s: подстановки в if/then — в арке нет людей" % at)
		return
	var values: Dictionary = {}
	var keys: RegEx = RegEx.create_from_string("\\{([a-z_]+)\\}")
	for item: Variant in list:
		for m: RegExMatch in keys.search_all(str(item)):
			values[m.get_string(1)] = codes[0]
	var bound: Array = []
	for item: Variant in list:
		bound.append(str(item).format(values))
	if effects:
		Rules.compile_effects(bound, at, errors)
	else:
		Rules.compile_world_conditions(bound, at, errors)


## Шаблон с подставленными участниками и говорящим. Не собрался (нет такого участника) — ok = false.
static func _bound(list: Array, participants: Dictionary, speaker: String, effects: bool) -> Dictionary:
	var values: Dictionary = participants.duplicate()
	values["speaker"] = speaker
	var bound: Array = []
	for item: Variant in list:
		bound.append(str(item).format(values))
	var errors: Array[String] = []
	var out: Array[Dictionary] = Rules.compile_effects(bound, "", errors) if effects \
			else Rules.compile_world_conditions(bound, "", errors)
	return {"ok": errors.is_empty(), "list": out}


## Поля особых реакций. Пусто — ошибка уже записана.
static func _special(raw: Dictionary, kind: String, type: String, role: String, at: String,
		errors: Array[String]) -> Dictionary:
	var speaker: String = str(raw.get("speaker", ""))
	match kind:
		"last_words", "recall":
			speaker = speaker if speaker != "" else "who"
		"thought":
			speaker = "noah"
		"met_dead":
			speaker = "who"
	var past: String = str(raw.get("past", ""))
	var traits: Variant = raw.get("traits", {})
	if not raw.get("witness", false) is bool or not raw.get("speaker", "") is String or not raw.get("past", "") is String:
		errors.append("%s: witness — логическое значение, speaker и past — строки" % at)
		return {}
	if speaker == BYSTANDER and kind not in ["line", "recall"]:
		errors.append("%s: встревает только сказанное (line, recall)" % at)
		return {}
	if speaker != "" and role != "":
		errors.append("%s: говорящего задаёт что-то одно — role или speaker" % at)
		return {}
	if kind == "thought" and raw.has("speaker") and str(raw.speaker) != "noah":
		errors.append("%s: внутренний голос говорит только Ной" % at)
		return {}
	if (kind == "recall") != (past != ""):
		errors.append("%s: past — только у recall, и у recall он обязателен" % at)
		return {}
	if past != "" and past not in TYPES:
		errors.append("%s: неизвестный тип past «%s»" % [at, past])
		return {}
	if kind == "met_dead" and (type != "died" or role != "" or raw.has("if") or raw.has("once") or raw.has("cooldown")):
		errors.append("%s: met_dead — только тип died, без role, if, once и cooldown" % at)
		return {}
	if not traits is Dictionary:
		errors.append("%s: traits — словарь «участник: черта»" % at)
		return {}
	for key: Variant in traits:
		if not traits[key] is String or Faces.facet_of(str(traits[key])) == "":
			errors.append("%s: неизвестная черта «%s»" % [at, traits[key]])
			return {}
	var far: Variant = raw.get("far", "")
	if not far is String or (str(far) != "" and kind not in SPOKEN):
		errors.append("%s: far — строка и только у сказанного (%s)" % [at, "/".join(SPOKEN)])
		return {}
	var by: Dictionary = _bystander_fields(raw, speaker, at, errors)
	if by.is_empty():
		return {}
	return {"speaker": speaker, "witness": bool(raw.get("witness", false)) or (kind == "last_words"),
			"past": past, "traits": traits, "far": str(far), "bystander": by}


## Условия на встрявшего. Пусто — ошибка записана.
static func _bystander_fields(raw: Dictionary, speaker: String, at: String, errors: Array[String]) -> Dictionary:
	var keys: Array[String] = ["speaker_traits", "speaker_named", "speaker_relation", "pause", "group_pause"]
	if speaker != BYSTANDER:
		for key: String in keys:
			if raw.has(key):
				errors.append("%s: %s — только у speaker: bystander" % [at, key])
				return {}
		return {"traits": [], "named": false, "relation": {}, "pause": 0, "group_pause": 0}
	var traits: Variant = raw.get("speaker_traits", [])
	var relation: Variant = raw.get("speaker_relation", {})
	var pause: Variant = raw.get("pause", 0)
	var group: Variant = raw.get("group_pause", 0)
	if not traits is Array or not raw.get("speaker_named", false) is bool or not relation is Dictionary \
			or not _minutes_ok(pause) or not _minutes_ok(group):
		errors.append("%s: speaker_traits — список, speaker_named — логическое, speaker_relation — словарь, pause и group_pause — минуты" % at)
		return {}
	for t: Variant in traits:
		var skill: bool = str(t).get_slice(":", 0) == StateSchema.TEACHES and ArcData.skills().has(str(t).get_slice(":", 1))
		if not t is String or not skill and Faces.facet_of(str(t)) == "":
			errors.append("%s: неизвестная черта говорящего «%s»" % [at, t])
			return {}
	for scale: Variant in relation:
		var v: Variant = relation[scale]
		if not SCALES.has(str(scale)) or not (v is int or v is float) or int(v) != v:
			errors.append("%s: speaker_relation — {trust|fear: целое}" % at)
			return {}
	var names: Array[String] = []
	for t: Variant in traits:
		names.append(str(t))
	return {"traits": names, "named": bool(raw.get("speaker_named", false)), "relation": relation,
			"pause": int(pause) * Clock.STEPS_PER_MINUTE, "group_pause": int(group) * Clock.STEPS_PER_MINUTE}


static func _minutes_ok(v: Variant) -> bool:
	return (v is int or v is float) and int(v) == v and int(v) >= 0


## Первый присутствующий исполнитель по порядку из данных. Если некому говорить,
## пробуем следующее совпадение вплоть до общего ответа без привязки к человеку.
static func _speaker(role: String) -> String:
	for who: String in _roles.get(role, []):
		if WorldState.npcs.has(who) and WorldState.npcs[who].out == "":
			return who
	return ""


static func _matches(rule: Dictionary, type: String, participants: Dictionary, speaker: String = "") -> bool:
	for key: String in rule.participants:
		if participants.get(key) != rule.participants[key]:
			return false
	for key: String in rule.traits:
		var who: String = str(participants.get(key, ""))
		if not ArcData.npcs().has(who) or not Faces.traits_of(Faces.subject_of(who)).has(rule.traits[key]):
			return false
	if rule.past != "" and not _earlier(rule.past, str(participants.get("who", "")), type):
		return false
	if not (rule.if_raw as Array).is_empty():
		var b: Dictionary = _bound(rule.if_raw, participants, speaker, false)
		return b.ok and Rules.check(b.list)
	return Rules.check(rule.conditions)


## В журнале этой жизни уже было изменение такого типа с этим человеком.
static func _earlier(type: String, who: String, now_type: String) -> bool:
	if who == "" or who == "noah":
		return false
	for ch: Dictionary in ResponsesState.of().changes:
		if ch["type"] == type and str((ch["participants"] as Dictionary).get("who", "")) == who \
				and not (type == now_type and int(ch["step"]) == WorldState.step):
			return true
	return false


## Кто говорит: Ной, участник изменения или исполнитель роли. Пусто — ответ некому сказать.
static func _voice(rule: Dictionary, type: String, participants: Dictionary, seen: Array = []) -> String:
	if rule.speaker == "noah":
		return "noah"
	if rule.speaker == BYSTANDER:
		return _bystander(rule, type, participants, seen)
	if rule.speaker != "":
		var who: String = str(participants.get(rule.speaker, ""))
		if not WorldState.npcs.has(who):
			return ""
		# Последние слова говорит умирающий; остальные — только тот, кто на месте.
		var out: String = str(WorldState.npcs[who].out)
		if rule.kind != "last_words" and WorldState.npc_state(who, "awake") == 0:
			return ""  # спящий не заговорит (#487)
		return who if out == "" or (rule.kind == "last_words" and out == "dead") else ""
	return _speaker(rule.role)


## Кто встрянет: подходящие из заметивших повод, именной раньше безымянного, при равенстве — бросок мира.
## seen — кто видел поступок Ноя (Relations.act).
static func _bystander(rule: Dictionary, type: String, participants: Dictionary, seen: Array) -> String:
	var at: Vector2i = cell_of(participants, "")
	if at.x < 0 or not WorldState.combat.is_empty():
		return ""
	var by: Dictionary = rule.by
	var involved: Array = participants.values()
	var partner: String = str((Dialogues.dialogues.get(str(WorldState.dialogue.get("id", "")), {}) as Dictionary).get("who", ""))
	var named: Array[String] = []
	var others: Array[String] = []
	var codes: Array = WorldState.npcs.keys()
	codes.sort()
	for who: String in codes:
		if involved.has(who) or str(WorldState.npcs[who].out) != "" or WorldState.npc_state(who, "awake") == 0:
			continue
		if who == partner or not _noticed(who, type, at, seen):
			continue
		var last: int = int(ResponsesState.of().response_steps.get("@" + who, -1))
		if last >= 0 and WorldState.step - last < int(by.pause):
			continue
		if WorldState.step < int(ResponsesState.of().response_steps.get("~" + who, -1)):
			continue
		var has: Array[String] = Faces.traits_of(Faces.subject_of(who))
		var fits: bool = true
		for t: String in by.traits:
			fits = fits and has.has(t)
		for scale: String in by.relation:
			var need: int = int(by.relation[scale])
			var v: int = Relations.value(who, Relations.NOAH, scale)
			fits = fits and (v >= need if need >= 0 else v <= need)
		var is_named: bool = str((ArcData.npcs().get(who, {}) as Dictionary).get("nameless", "")) == ""
		if not fits or (by.named and not is_named):
			continue
		(named if is_named else others).append(who)
	var pool: Array[String] = named if not named.is_empty() else others
	if pool.is_empty():
		return ""
	return pool[Rng.world_roll(str(rule.id), WorldState.step, "bystander:" + type, pool.size())]


## Заметил ли человек повод и стоит не дальше обрывков речи (встревают вслух, издали не кричат):
## поступок Ноя — видел (seen), прочее — видит клетку или слышит её целиком.
static func _noticed(who: String, type: String, at: Vector2i, seen: Array) -> bool:
	var cell: Vector2i = WorldState.person_cell(who)
	if Grid.metres(cell, at) > Perception.HEAR_FRAGMENT:
		return false
	if type == "noah_acted":
		return seen.has(who)
	return Perception.can_see_cell(cell, WorldState.person_dir(who), at) \
			or Perception.can_hear(who, at, Perception.HEAR_FULL)


## Перерыв у группы: все, кто слышал реплику целиком (и сам говорящий), не встревают group_pause.
static func _hush_group(speaker: String, steps: int) -> void:
	var at: Vector2i = WorldState.person_cell(speaker)
	var codes: Array = WorldState.npcs.keys()
	codes.sort()
	for who: String in codes:
		if who == speaker or Grid.metres(WorldState.person_cell(who), at) <= Perception.HEAR_FULL:
			ResponsesState.of().response_steps["~" + who] = WorldState.step + steps


## Где случилось изменение: клетка говорящего, участника who или cell «x,y». Нет клетки — (-1, -1).
static func cell_of(participants: Dictionary, speaker: String) -> Vector2i:
	for who: String in [speaker, str(participants.get("who", ""))]:
		if who == "noah" or WorldState.npcs.has(who):
			return WorldState.person_cell(who)
	return cell_from(str(participants.get("cell", "")))


## Клетка из записи «x,y». Нет — (-1, -1).
static func cell_from(text: String) -> Vector2i:
	var parts: PackedStringArray = text.split(",")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		return Vector2i(int(parts[0]), int(parts[1]))
	return Vector2i(-1, -1)


## Ной рядом: слышит без обрывков (или с обрывками — до HEAR_FRAGMENT).
static func near_noah(cell: Vector2i, fragments: bool = false) -> bool:
	var reach: int = Perception.HEAR_FRAGMENT if fragments else Perception.HEAR_FULL
	return cell.x >= 0 and Grid.metres(cell, WorldState.noah_cell()) <= reach


static func _witnessed(rule: Dictionary, participants: Dictionary, speaker: String) -> bool:
	var own: bool = participants.get("who") == "noah"
	if not rule.witness and not (rule.kind == "thought" and not own):
		return true
	return own or near_noah(cell_of(participants, "" if speaker == "noah" else speaker), rule.far != "")


## Мир помнит неделю (аудит 17.12, Н1; решение автора 17.12): записи журнала старше
## return_points.json → keep_wake_days дней уходят. Поступки Ноя (noah_acted) и долг (relation_changed с
## relation: debt) помнятся всю жизнь — на них стоят спасение и «помнишь…».
static func forget_old() -> void:
	var entries: Array[Dictionary] = ResponsesState.of().changes
	if entries.is_empty():
		return
	var oldest: int = WorldState.step - ArcData.return_setting("keep_wake_days") * Clock.STEPS_PER_DAY
	if int(entries[0]["step"]) >= oldest:
		return
	var kept: Array[Dictionary] = []
	for ch: Dictionary in entries:
		if int(ch["step"]) >= oldest or _lifelong(ch):
			kept.append(ch)
	ResponsesState.of().changes = kept


static func _lifelong(ch: Dictionary) -> bool:
	return ch["type"] == "noah_acted" or (ch["type"] == "relation_changed" \
			and str((ch["participants"] as Dictionary).get("relation", "")) == "debt")


## Вызывать только из логики мира. Неизменяемые тексты в снимок не копируются.
## seen — кто видел поступок Ноя (для встревания; Relations.act).
static func record(type: String, participants: Dictionary, seen: Array = []) -> void:
	if not _rules.has(type):
		return
	for rule: Dictionary in _rules[type]:
		if ResponsesState.of().response_steps.has(rule.id):
			var last: int = ResponsesState.of().response_steps[rule.id]
			if rule.once or WorldState.step - last < rule.cooldown:
				continue
		var speaker: String = _voice(rule, type, participants, seen)
		if (rule.role != "" or rule.speaker != "") and speaker.is_empty():
			continue
		if not _matches(rule, type, participants, speaker):
			continue
		if not _witnessed(rule, participants, speaker):
			continue
		if rule.once or rule.cooldown > 0:
			ResponsesState.of().response_steps[rule.id] = WorldState.step
		if rule.speaker == BYSTANDER and int(rule.by.pause) > 0:
			ResponsesState.of().response_steps["@" + speaker] = WorldState.step
		if rule.speaker == BYSTANDER and int(rule.by.group_pause) > 0:
			_hush_group(speaker, int(rule.by.group_pause))
		if int(rule.after) > 0:
			ResponsesState.of().responses_later.append({"at": WorldState.step + int(rule.after), "response": rule.id,
					"type": type, "participants": participants.duplicate(), "speaker": speaker})
		else:
			_fire(rule, type, participants, speaker)
		return


## Ответ сработал: запись в журнал, последствия в мире, слух, показ.
static func _fire(rule: Dictionary, type: String, participants: Dictionary, speaker: String) -> void:
	var change: Dictionary = {"step": WorldState.step, "type": type, "participants": participants.duplicate(),
			"response": rule.id, "speaker": speaker}
	ResponsesState.of().changes.append(change)
	if not (rule.then_raw as Array).is_empty():
		var b: Dictionary = _bound(rule.then_raw, participants, speaker, true)
		if b.ok:
			Rules.apply(b.list)
	elif not (rule.then as Array).is_empty():
		Rules.apply(rule.then)
	_spread(rule, participants, speaker)
	_present(change)


## Сказанное вслух о поступке Ноя узнают все, кто слышал целиком.
static func _spread(rule: Dictionary, participants: Dictionary, speaker: String) -> void:
	var act: String = str(participants.get("act", ""))
	if act == "" or str(rule.text) == "" or rule.kind not in SPOKEN or not WorldState.npcs.has(speaker):
		return
	var at: Vector2i = WorldState.person_cell(speaker)
	var codes: Array = WorldState.npcs.keys()
	codes.sort()
	for who: String in codes:
		if who == speaker or str(WorldState.npcs[who].out) != "" or WorldState.npc_state(who, "awake") == 0:
			continue
		if Grid.metres(WorldState.person_cell(who), at) <= Perception.HEAR_FULL:
			Relations.hear(who, act, speaker)


## Раз в игровую минуту (World.step): отложенные ответы, чей срок пришёл, — по порядку постановки.
static func on_minute() -> void:
	forget_old()
	if ResponsesState.of().responses_later.is_empty():
		return
	var due: Array[Dictionary] = []
	var kept: Array[Dictionary] = []
	for entry: Dictionary in ResponsesState.of().responses_later:
		(due if int(entry.at) <= WorldState.step else kept).append(entry)
	ResponsesState.of().responses_later = kept
	for entry: Dictionary in due:
		var rule: Dictionary = _by_id.get(str(entry.response), {})
		var speaker: String = str(entry.speaker)
		if rule.is_empty():
			continue
		if WorldState.npcs.has(speaker):
			if str(WorldState.npcs[speaker].out) != "":
				continue
			if WorldState.npc_state(speaker, "awake") == 0:
				ResponsesState.of().responses_later.append(entry)
				continue
		if _matches(rule, str(entry.type), entry.participants, speaker):
			_fire(rule, str(entry.type), entry.participants, speaker)


## Показ: внутренний голос — мыслью Ноя, сказанное — строкой над говорящим, если Ной рядом.
## Мир от показа не зависит; без графики и в расчётах не показываем.
static func _present(change: Dictionary) -> void:
	if RunState.building or RunState.simulating or Body.asleep():
		return  # спящий не слышит (#573)
	var said: Dictionary = describe(change)
	if said.is_empty() or str(said.text) == "":
		return
	if said.kind == "thought":
		Head.noah_thought.emit("event", str(said.text))
	elif said.kind in SPOKEN and said.speaker != "" and said.speaker != "noah":
		var at: Vector2i = cell_of(change.participants, str(said.speaker))
		var text: String = str(said.text) if near_noah(at) else (str(said.get("far", "")) if near_noah(at, true) else "")
		if text != "":
			Perception.overheard.emit(str(said.speaker), Relations.say(speech(text)))


## Сказанное без имени и кавычек: «Имя: «…»» в данных — для журнала, а строка на экране имя и
## кавычки ставит сама (#487: было «Щука: «Щука: «…»»»).
static func speech(text: String) -> String:
	var at: int = text.find(": «")
	if at > 0 and text.ends_with("»") and not text.substr(0, at).contains("«"):
		return text.substr(at + 3, text.length() - at - 4)
	return text


## Строка встречи с тем, чью смерть Ной видел (самое точное совпадение). Пусто — сказать нечего.
## Только чтение: право на ответ не расходует, мир не меняет.
static func met_dead_text(who: String) -> String:
	var participants: Dictionary = {"who": who}
	for rule: Dictionary in _met_dead:
		if _matches(rule, "died", participants):
			return str(rule.text).format(_values(participants, ""))
	return ""


## Чтение не расходует право на ответ. Подстановки берутся из записи, не из текущих ролей.
static func describe(change: Dictionary) -> Dictionary:
	var rule: Dictionary = _by_id.get(change.response, {})
	if rule.is_empty():
		return {}
	var values: Dictionary = _values(change.participants, str(change.speaker))
	var said: Dictionary = {"kind": rule.kind, "text": str(rule.text).format(values), "speaker": change.speaker}
	if rule.far != "":
		said["far"] = str(rule.far).format(values)
	return said


## Подстановки: участники, их имена ({имя} — who) и говорящий ({свидетель}).
static func _values(participants: Dictionary, speaker: String) -> Dictionary:
	var values: Dictionary = participants.duplicate()
	var who: String = str(participants.get("who", ""))
	if ArcData.npcs().has(who):
		values["имя"] = ArcData.npc_name(who)
	if speaker != "" and speaker != "noah":
		values["свидетель"] = ArcData.npc_name(speaker)
	return values
