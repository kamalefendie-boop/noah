class_name Responses
extends RefCounted
## Отклик. Правила и порядок замещения ролей — данные арки. Вся память выбора — в мире.
## Поля ответа: id, type, kind (line/reaction/scene), text, if, participants, role,
## once, cooldown (в шагах). У типа ровно один безусловный ответ без ограничений.

const TYPES: Array[String] = ["died", "wounded", "item_lost", "item_found", "revealed",
		"role_changed", "relation_changed", "left", "arrived", "place_changed"]

static var _rules: Dictionary = {}
static var _roles: Dictionary = {}
static var _by_id: Dictionary = {}


static func enabled() -> bool:
	return not _rules.is_empty()


static func load_arc(errors: Array[String]) -> void:
	_rules = {}
	_roles = {}
	_by_id = {}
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
	for type: String in TYPES:
		if not defaults.has(type):
			errors.append("responses: нет ответа по умолчанию для «%s»" % type)
		else:
			# При равной точности выигрывает меньший код, порядок файлов и словарей не важен.
			_rules[type].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return a.id < b.id if a.score == b.score else a.score > b.score)


static func _compile(raw: Dictionary, path: String, defaults: Dictionary, errors: Array[String]) -> void:
	var id: String = str(raw.get("id", ""))
	var type: String = str(raw.get("type", ""))
	var at: String = "%s (%s)" % [path, id]
	for key: String in raw:
		if key not in ["id", "type", "kind", "text", "if", "participants", "role", "once", "cooldown"]:
			errors.append("%s: неизвестное поле «%s», говорящего задаёт role" % [at, key])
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
	if raw.get("kind") not in ["line", "reaction", "scene"] or not raw.get("text") is String or raw.text.is_empty():
		errors.append("%s: нужны kind (line/reaction/scene) и непустой text" % at)
		return
	if not raw.get("participants", {}) is Dictionary or not raw.get("if", []) is Array:
		errors.append("%s: нужны словарь participants и список if" % at)
		return
	var participants: Dictionary = raw.get("participants", {})
	for key: String in participants:
		if not participants[key] is String or key.is_empty():
			errors.append("%s: участники задаются строками" % at)
			return
	var conditions: Array[Dictionary] = Rules.compile_world_conditions(raw.get("if", []), at, errors)
	var score: int = conditions.size() + participants.size() + int(role != "")
	if score == 0:
		if defaults.has(type) or raw.get("once", false) or delay != 0:
			errors.append("%s: нужен единственный неограниченный ответ по умолчанию" % at)
			return
		defaults[type] = id
	var rule: Dictionary = {"id": id, "kind": raw.kind, "text": raw.text, "role": role, "score": score,
			"conditions": conditions, "participants": participants, "once": raw.get("once", false), "cooldown": int(delay)}
	_by_id[id] = rule
	if not _rules.has(type):
		_rules[type] = []
	_rules[type].append(rule)


## Первый присутствующий исполнитель по порядку из данных. Если некому говорить,
## пробуем следующее совпадение вплоть до общего ответа без привязки к человеку.
static func _speaker(role: String) -> String:
	for who: String in _roles.get(role, []):
		if WorldState.npcs.has(who) and WorldState.npcs[who].out == "":
			return who
	return ""


static func _matches(rule: Dictionary, participants: Dictionary) -> bool:
	for key: String in rule.participants:
		if participants.get(key) != rule.participants[key]:
			return false
	return Rules.check(rule.conditions)


## Вызывать только из логики мира. Неизменяемые тексты в снимок не копируются.
static func record(type: String, participants: Dictionary) -> void:
	if not _rules.has(type):
		return
	for rule: Dictionary in _rules[type]:
		if WorldState.response_steps.has(rule.id):
			var last: int = WorldState.response_steps[rule.id]
			if rule.once or WorldState.step - last < rule.cooldown:
				continue
		if not _matches(rule, participants):
			continue
		var speaker: String = _speaker(rule.role)
		if rule.role != "" and speaker.is_empty():
			continue
		if rule.once or rule.cooldown > 0:
			WorldState.response_steps[rule.id] = WorldState.step
		WorldState.changes.append({"step": WorldState.step, "type": type, "participants": participants.duplicate(),
				"response": rule.id, "speaker": speaker})
		return


## Чтение не расходует право на ответ. Подстановки берутся из записи, не из текущих ролей.
static func describe(change: Dictionary) -> Dictionary:
	var rule: Dictionary = _by_id.get(change.response, {})
	if rule.is_empty():
		return {}
	var values: Dictionary = change.participants.duplicate()
	if change.speaker != "":
		values["свидетель"] = ArcData.npc_name(change.speaker)
	return {"kind": rule.kind, "text": str(rule.text).format(values), "speaker": change.speaker}
