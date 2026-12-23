extends GutTest
## Слои кода (раздел 4 «Слои»; решение автора 15 декабря 2026 — меньше связей). Нижний слой — время,
## случайность, данные арки, файл сохранения, формы данных, мир и голова — не зовёт модули выше себя.
## Тогда правка в бою, восприятии или петле не доходит до часов и состояния мира, а нижний слой
## можно менять, глядя только на него. Новое обращение вверх — ошибка этого теста: перенесите знание
## вниз (форму данных — в StateSchema / CombatSchema) или зовите нижний слой сверху.

## Файлы нижнего слоя (core/<имя>.gd).
const LOW_NAMED: Array[String] = ["clock", "rng", "arc_data", "save_file", "state_schema", "combat_schema",
		"world_state", "head", "run_state", "death_mark", "grid", "trace"]
## Части мира систем (реестр систем, шаг 2; #233) — тоже нижний слой: core/state_part.gd, state_parts.gd
## и каждый core/<система>_state.gd. Новая часть сюда не дописывается.
var LOW: Array[String] = _low()


static func _low() -> Array[String]:
	var out: Array[String] = LOW_NAMED.duplicate()
	for f: String in DirAccess.get_files_at("res://core/"):
		var file: String = f.get_basename()
		if f.ends_with(".gd") and (file.ends_with("_state") or file.begins_with("state_part")) and not out.has(file):
			out.append(file)
	return out
## Верхний слой — петля и обвязка: шаг мира, смерть и возврат, развитие Ноя, исходы, повтор, снимки,
## пути, пролог, предвидение (память прошлой жизни), лог сессии, проводка слов языка условий (rule_words). Средний — системы мира (всё остальное в core/, кроме LOW и SIDE, в том
## числе рост Ноя Growth и исходы Outcomes): они не зовут верхний слой (шаг 2, #148).
const TOP: Array[String] = ["world", "loop_manager", "development", "replay", "snapshots",
		"snapshot_builder", "session_log", "prologue", "foresight", "paths", "rule_words", "systems"]
## Сбоку — без состояния мира, зовут только нижний слой: настройки, мысли, варианты, разбор разговоров,
## запись жизни.
const SIDE: Array[String] = ["settings", "thoughts", "variants", "dialogue_script", "recorder"]
## Системы мира не зовут верхний слой совсем (шаг 2b, #148): лог — через Trace, рост — Growth,
## ход Ноя — Body, слова языка условий — реестр Rules (RuleWords).
const SYSTEMS_UP_LEFT: Dictionary = {}


func _module_names() -> Dictionary:
	var names: Dictionary = {}  # имя в коде -> файл
	for prop: Dictionary in ProjectSettings.get_property_list():
		var key: String = str(prop["name"])
		if key.begins_with("autoload/"):
			var path: String = str(ProjectSettings.get_setting(key)).trim_prefix("*")
			if path.begins_with("res://core/"):
				names[key.trim_prefix("autoload/")] = path.get_file().get_basename()
	var re: RegEx = RegEx.create_from_string("(?m)^class_name (\\w+)")
	for f: String in DirAccess.get_files_at("res://core/"):
		if not f.ends_with(".gd"):
			continue
		var m: RegExMatch = re.search(FileAccess.get_file_as_string("res://core/" + f))
		if m != null:
			names[m.get_string(1)] = f.get_basename()
	return names


## Текст файла без комментариев.
func _code(file: String) -> String:
	var out: PackedStringArray = []
	for line: String in FileAccess.get_file_as_string("res://core/%s.gd" % file).split("\n"):
		var cut: int = line.find("#")
		out.append(line if cut < 0 else line.substr(0, cut))
	return "\n".join(out)


func test_low_layer_does_not_call_upwards() -> void:
	var names: Dictionary = _module_names()
	for low: String in LOW:
		assert_true(FileAccess.file_exists("res://core/%s.gd" % low), low)
	var found: Array[String] = []
	for low: String in LOW + SIDE:
		var code: String = _code(low)
		for code_name: Variant in names:
			var target: String = names[code_name]
			if LOW.has(target):
				continue
			if RegEx.create_from_string("(?<![\\w.])%s\\." % code_name).search(code) != null:
				found.append("%s → %s" % [low, code_name])
	assert_eq(found, [] as Array[String], "нижний слой зовёт верхний")


func test_systems_do_not_call_the_loop_layer() -> void:
	var names: Dictionary = _module_names()
	var counts: Dictionary = {}
	for f: String in DirAccess.get_files_at("res://core/"):
		var file: String = f.get_basename()
		if not f.ends_with(".gd") or LOW.has(file) or TOP.has(file) or SIDE.has(file):
			continue
		var code: String = _code(file)
		for code_name: Variant in names:
			if not TOP.has(str(names[code_name])):
				continue
			var n: int = RegEx.create_from_string("(?<![\\w.])%s\\." % code_name).search_all(code).size()
			if n > 0:
				counts[code_name] = int(counts.get(code_name, 0)) + n
	assert_eq(counts, SYSTEMS_UP_LEFT, "системы мира зовут петлю и обвязку (см. SYSTEMS_UP_LEFT)")


## Язык условий не знает систем (шаг 3, #152): только нижний слой; слова систем — через реестр.
func test_rules_call_only_the_low_layer() -> void:
	var names: Dictionary = _module_names()
	var code: String = _code("rules")
	var found: Array[String] = []
	for code_name: Variant in names:
		var target: String = names[code_name]
		if LOW.has(target) or target == "rules":
			continue
		if RegEx.create_from_string("(?<![\\w.])%s\\." % code_name).search(code) != null:
			found.append(str(code_name))
	assert_eq(found, [] as Array[String], "rules.gd зовёт системы")
