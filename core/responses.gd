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

const TYPES: Array[String] = StateSchema.CHANGE_TYPES
const KINDS: Array[String] = ["line", "reaction", "scene", "last_words", "thought", "recall", "met_dead"]
## Виды, которые договаривают вслух рядом с Ноем (строкой над говорящим).
const SPOKEN: Array[String] = ["line", "last_words", "recall"]
const FIELDS: Array[String] = ["id", "type", "kind", "text", "if", "participants", "role", "once", "cooldown",
		"speaker", "witness", "past", "traits"]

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
	if kind not in KINDS or not raw.get("text") is String or raw.text.is_empty():
		errors.append("%s: нужны kind (%s) и непустой text" % [at, "/".join(KINDS)])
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
	var conditions: Array[Dictionary] = Rules.compile_world_conditions(raw.get("if", []), at, errors)
	var traits: Dictionary = special.traits
	var score: int = conditions.size() + participants.size() + int(role != "") + int(special.speaker != "") \
			+ int(special.witness) + int(special.past != "") + traits.size()
	var rule: Dictionary = {"id": id, "kind": kind, "text": raw.text, "role": role, "score": score,
			"conditions": conditions, "participants": participants, "once": raw.get("once", false),
			"cooldown": int(delay), "speaker": special.speaker, "witness": special.witness,
			"past": special.past, "traits": traits}
	_by_id[id] = rule
	if kind == "met_dead":
		_met_dead.append(rule)
		return
	if score == 0:
		if defaults.has(type) or raw.get("once", false) or delay != 0 or kind not in ["line", "reaction", "scene"]:
			errors.append("%s: нужен единственный неограниченный ответ по умолчанию" % at)
			return
		defaults[type] = id
	if not _rules.has(type):
		_rules[type] = []
	_rules[type].append(rule)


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
	return {"speaker": speaker, "witness": bool(raw.get("witness", false)) or (kind == "last_words"),
			"past": past, "traits": traits}


## Первый присутствующий исполнитель по порядку из данных. Если некому говорить,
## пробуем следующее совпадение вплоть до общего ответа без привязки к человеку.
static func _speaker(role: String) -> String:
	for who: String in _roles.get(role, []):
		if WorldState.npcs.has(who) and WorldState.npcs[who].out == "":
			return who
	return ""


static func _matches(rule: Dictionary, type: String, participants: Dictionary) -> bool:
	for key: String in rule.participants:
		if participants.get(key) != rule.participants[key]:
			return false
	for key: String in rule.traits:
		var who: String = str(participants.get(key, ""))
		if not ArcData.npcs().has(who) or not Faces.traits_of(Faces.subject_of(who)).has(rule.traits[key]):
			return false
	if rule.past != "" and not _earlier(rule.past, str(participants.get("who", "")), type):
		return false
	return Rules.check(rule.conditions)


## В журнале этой жизни уже было изменение такого типа с этим человеком.
static func _earlier(type: String, who: String, now_type: String) -> bool:
	if who == "" or who == "noah":
		return false
	for ch: Dictionary in WorldState.changes:
		if ch["type"] == type and str((ch["participants"] as Dictionary).get("who", "")) == who \
				and not (type == now_type and int(ch["step"]) == WorldState.step):
			return true
	return false


## Кто говорит: Ной, участник изменения или исполнитель роли. Пусто — ответ некому сказать.
static func _voice(rule: Dictionary, participants: Dictionary) -> String:
	if rule.speaker == "noah":
		return "noah"
	if rule.speaker != "":
		var who: String = str(participants.get(rule.speaker, ""))
		if not WorldState.npcs.has(who):
			return ""
		# Последние слова говорит умирающий; остальные — только тот, кто на месте.
		var out: String = str(WorldState.npcs[who].out)
		return who if out == "" or (rule.kind == "last_words" and out == "dead") else ""
	return _speaker(rule.role)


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


## Ной рядом: слышит без обрывков.
static func near_noah(cell: Vector2i) -> bool:
	return cell.x >= 0 and Rules.dist(cell, WorldState.noah_cell()) <= Perception.HEAR_FULL


static func _witnessed(rule: Dictionary, participants: Dictionary, speaker: String) -> bool:
	var own: bool = participants.get("who") == "noah"
	if not rule.witness and not (rule.kind == "thought" and not own):
		return true
	return own or near_noah(cell_of(participants, "" if speaker == "noah" else speaker))


## Вызывать только из логики мира. Неизменяемые тексты в снимок не копируются.
static func record(type: String, participants: Dictionary) -> void:
	if not _rules.has(type):
		return
	for rule: Dictionary in _rules[type]:
		if WorldState.response_steps.has(rule.id):
			var last: int = WorldState.response_steps[rule.id]
			if rule.once or WorldState.step - last < rule.cooldown:
				continue
		if not _matches(rule, type, participants):
			continue
		var speaker: String = _voice(rule, participants)
		if (rule.role != "" or rule.speaker != "") and speaker.is_empty():
			continue
		if not _witnessed(rule, participants, speaker):
			continue
		if rule.once or rule.cooldown > 0:
			WorldState.response_steps[rule.id] = WorldState.step
		var change: Dictionary = {"step": WorldState.step, "type": type, "participants": participants.duplicate(),
				"response": rule.id, "speaker": speaker}
		WorldState.changes.append(change)
		_present(change)
		return


## Показ: внутренний голос — мыслью Ноя, сказанное — строкой над говорящим, если Ной рядом.
## Мир от показа не зависит; без графики и в расчётах не показываем.
static func _present(change: Dictionary) -> void:
	if RunState.building or RunState.simulating:
		return
	var said: Dictionary = describe(change)
	if said.is_empty():
		return
	if said.kind == "thought":
		Head.noah_thought.emit("event", str(said.text))
	elif said.kind in SPOKEN and said.speaker != "" and said.speaker != "noah" \
			and near_noah(cell_of(change.participants, str(said.speaker))):
		Perception.overheard.emit(str(said.speaker), Relations.say(str(said.text)))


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
	return {"kind": rule.kind, "text": str(rule.text).format(values), "speaker": change.speaker}


## Подстановки: участники, их имена ({имя} — who) и говорящий ({свидетель}).
static func _values(participants: Dictionary, speaker: String) -> Dictionary:
	var values: Dictionary = participants.duplicate()
	var who: String = str(participants.get("who", ""))
	if ArcData.npcs().has(who):
		values["имя"] = ArcData.npc_name(who)
	if speaker != "" and speaker != "noah":
		values["свидетель"] = ArcData.npc_name(speaker)
	return values
