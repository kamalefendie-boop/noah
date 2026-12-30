class_name ArcData
extends RefCounted
## Данные текущей арки из её папки (data/arcs.json: порядок арок и папки).
## Всё сюжетное (места, время, точки возврата, причины смерти, исходы) лежит только в данных,
## код их не знает.

const ARCS_FILE: String = "res://data/arcs.json"
## Файлы арки, которых может не быть: тогда считается, что они пустые.
const OPTIONAL: Array[String] = ["variants.json", "outcomes.json", "deeds.json", "prologue.json", "nameless.json",
		"designs.json", "drama.json", "troubles.json", "kinds.json", "fatigue.json", "senses.json", "murder.json"]
## Причины, по которым человек выбывает, если арка не объявила своих (flags.json → out_reasons).
const DEFAULT_OUT_REASONS: Dictionary = {"dead": "погиб", "gone": "ушёл", "captive": "схвачен"}

static var _cache: Dictionary = {}
static var _arc_id: String = ""
static var _arc_dir: String = ""
## Для тестов: свой список арок вместо data/arcs.json ([{id, dir, title}]).
static var arcs_override: Array = []
## Заглушки для тестов систем (TestKit.reset без demo). Игра идёт по data/arcs.json — там серая
## арка; её содержание автору не пересказывать (очередь, «Серая арка — сюрприз для автора»).
const TEST_ARC: Dictionary = {"id": "arc1", "dir": "res://data/arc1/", "title": "Заглушки (тесты систем)"}


# --- цепочка арок ---------------------------------------------------------

## Арки по порядку: [{id, dir, title}].
static func arcs() -> Array[Dictionary]:
	var src: Array = arcs_override
	if src.is_empty():
		var parsed: Variant = load_json(ARCS_FILE)
		if parsed is Dictionary:
			src = (parsed as Dictionary).get("arcs", [])
	var out: Array[Dictionary] = []
	for a: Variant in src:
		var d: Dictionary = a
		var dir_path: String = str(d.get("dir", "res://data/%s/" % d["id"]))
		out.append({"id": str(d["id"]), "dir": dir_path if dir_path.ends_with("/") else dir_path + "/",
				"title": str(d.get("title", d["id"]))})
	return out


static func arc_id() -> String:
	if _arc_id.is_empty():
		_select(str(arcs()[0]["id"]))
	return _arc_id


## Папка данных текущей арки (с «/» на конце).
static func dir() -> String:
	arc_id()
	return _arc_dir


## Перейти на арку: дальше все данные читаются из её папки.
static func use_arc(id: String) -> bool:
	if not has_arc(id):
		push_error("ArcData: нет арки «%s» в списке арок" % id)
		return false
	_select(id)
	return true


static func _select(id: String) -> void:
	for a: Dictionary in arcs():
		if a["id"] == id:
			_arc_id = id
			_arc_dir = str(a["dir"])
	clear_cache()


static func has_arc(id: String) -> bool:
	return _arc_index(id) >= 0


static func arc_title(id: String) -> String:
	for a: Dictionary in arcs():
		if a["id"] == id:
			return str(a["title"])
	return id


## Арка id идёт раньше текущей.
static func arc_before_current(id: String) -> bool:
	return _arc_index(id) >= 0 and _arc_index(id) < _arc_index(arc_id())


## Следующая арка после текущей или "" — история кончилась.
static func next_arc_id() -> String:
	var i: int = _arc_index(arc_id())
	var list: Array[Dictionary] = arcs()
	return str(list[i + 1]["id"]) if i >= 0 and i + 1 < list.size() else ""


static func first_arc_id() -> String:
	return str(arcs()[0]["id"])


static func _arc_index(id: String) -> int:
	var list: Array[Dictionary] = arcs()
	for i: int in range(list.size()):
		if list[i]["id"] == id:
			return i
	return -1


## Подмена файлов арки для тестов механизмов, которых нет в данных демо (например, варианты мира с
## двумя вариантами): rel_path -> разобранный JSON. clear_cache её не трогает; TestKit.reset чистит.
static var overlay: Dictionary = {}


## Разобранный JSON из папки арки или по полному пути к общим данным. Наружу отдаётся копия.
static func load_json(rel_path: String) -> Variant:
	var value: Variant = _cached_json(rel_path)
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	if value is Array:
		return (value as Array).duplicate(true)
	return value


## Только для чтения внутри ArcData. Не отдаём наружу ссылки на изменяемые данные кэша.
static func _cached_json(rel_path: String) -> Variant:
	if overlay.has(rel_path):
		return overlay[rel_path]
	if not _cache.has(rel_path):
		var path: String = rel_path if rel_path.begins_with("res://data/") else dir() + rel_path
		var text: String = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		if text.is_empty():
			if OPTIONAL.has(rel_path):
				_cache[rel_path] = {}
				return {}
			push_error("ArcData: не прочитать %s" % path)
			return null
		var parsed: Variant = JSON.parse_string(text)
		if parsed == null:
			push_error("ArcData: битый JSON в %s" % path)
			return null
		if rel_path == "map.json" and parsed is Dictionary and parsed.get("painted_camp", false):
			# Обновляем только геометрию. Точки действий остаются у арки. Сетка рисованного лагеря —
			# в папке самой арки (tools/bake_camp_terrain.gd).
			var terrain: Dictionary = load_json("painted_terrain.json")
			for key: String in ["props", "low_cells", "bush_cells", "rooms"]:
				parsed[key] = terrain[key]
		_cache[rel_path] = parsed
	return _cache[rel_path]


static func clear_cache() -> void:
	_cache.clear()
	_frozen.clear()


## Разобранные файлы для чтения (без служебных ключей): rel_path -> данные только для чтения.
## Горячие функции (npcs(), zones(), items()… — зовутся каждый шаг мира) отдают их без копии:
## аудит Fable 11 декабря 2026, П3 — глубокая копия на каждый вызов стоила ~50 мкс. Менять нельзя —
## Godot выдаст ошибку «read-only»; нужна своя копия — .duplicate(true).
static var _frozen: Dictionary = {}


## Сделать данные только для чтения на всю глубину.
static func _freeze(v: Variant) -> void:
	if v is Dictionary:
		for k: Variant in (v as Dictionary):
			_freeze((v as Dictionary)[k])
		(v as Dictionary).make_read_only()
	elif v is Array:
		for x: Variant in (v as Array):
			_freeze(x)
		(v as Array).make_read_only()


# --- причины смерти -------------------------------------------------------

const ALL_CAUSES: String = "deaths.json + troubles.json"
const TROUBLES: String = "res://data/troubles.json"


## Причины арки; если в ней включены беды (Troubles, #680) — и общие, из data/troubles.json.
static func death_causes() -> Dictionary:
	var own: Dictionary = _clean("deaths.json").get("causes", {})
	if _clean("troubles.json").is_empty():
		return own
	if not _frozen.has(ALL_CAUSES) or not overlay.is_empty():
		_frozen[ALL_CAUSES] = own.merged(_clean(TROUBLES).get("deaths", {}))
	return _frozen[ALL_CAUSES]


## Кто убил Ноя этой смертью (поле killer в deaths.json). Устарело (каркас 14.12, #116): исполнитель
## берётся из мира в момент смерти; killer — только запасной исполнитель для данных без него.
static func death_killer(cause: String) -> String:
	return str((death_causes().get(cause, {}) as Dictionary).get("killer", ""))


## Закрытый список способов смерти (каркас, раздел 2; deaths.json → ways). Пусто — данные ещё по старому.
static func death_ways() -> Dictionary:
	return _clean("deaths.json").get("ways", {})


## Способ смерти по причине (deaths.json → causes.<код>.way). Без поля — сам код причины: данные,
## ещё не переведённые на каркас, работают как раньше (пара «код + исполнитель»).
static func death_way(cause: String) -> String:
	return str((death_causes().get(cause, {}) as Dictionary).get("way", cause))


## Непонятная смерть (раздел 5, «Смерть», п. 4): журнал пишет только это, причины Ной не знает.
const UNCLEAR_DEATH: String = "Не знаю, что это было."


static func is_unclear_death(cause: String) -> bool:
	return bool((death_causes().get(cause, {}) as Dictionary).get("unclear", false))


## Запись о смерти словами Ноя (журнал, страница «Ной»).
static func death_words(cause: String) -> String:
	if is_unclear_death(cause):
		return UNCLEAR_DEATH
	var info: Dictionary = death_causes().get(cause, {})
	return str(info.get("noah", info.get("label", cause)))


## Подпись причины для игрока: у непонятной смерти — без причины.
static func death_label(cause: String) -> String:
	if is_unclear_death(cause):
		return UNCLEAR_DEATH
	return str((death_causes().get(cause, {}) as Dictionary).get("label", cause))


static func has_death_cause(cause: String) -> bool:
	return death_causes().has(cause)


## Тяжёлая смерть: поле причины, иначе — способа (deaths.json → ways.<способ>.heavy).
static func is_heavy_death(cause: String) -> bool:
	var info: Dictionary = death_causes().get(cause, {})
	if info.has("heavy"):
		return bool(info["heavy"])
	return bool((death_ways().get(death_way(cause), {}) as Dictionary).get("heavy", false))


# --- точки возврата -------------------------------------------------------

## Точки возврата, отсортированные по шагу: [{id, step, label, snapshot}].
static func return_points() -> Array[Dictionary]:
	var d: Dictionary = load_json("return_points.json")
	var out: Array[Dictionary] = []
	for p: Variant in d.get("points", []):
		var src: Dictionary = p
		out.append({
			"id": str(src["id"]),
			"step": Clock.parse_time(str(src["time"])),
			"label": str(src.get("label", "")),
			"snapshot": str(src["snapshot"]),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["step"]) < int(b["step"]))
	return out


static func first_point_id() -> String:
	var points: Array[Dictionary] = return_points()
	return str(points[0]["id"])


static func point(point_id: String) -> Dictionary:
	for p: Dictionary in return_points():
		if p["id"] == point_id:
			return p
	push_error("ArcData: нет точки возврата %s" % point_id)
	return {}


## Число из return_points.json арки, иначе общее из data/return_points.json (#117).
static func return_setting(key: String) -> int:
	var d: Dictionary = _clean("return_points.json")
	if not d.has(key):
		d = _clean("res://data/return_points.json")
	return int(d[key])


## Список из настроек возврата (части дня для ночного сна и т. п.): арки, иначе общий.
static func return_list(key: String) -> Array:
	var d: Dictionary = _clean("return_points.json")
	if not d.has(key):
		d = _clean("res://data/return_points.json")
	return d.get(key, []) as Array


## Окно повтора от точки возврата. Арка без своей настройки берёт общее значение.
static func replay_window_minutes() -> int:
	var d: Dictionary = _clean("return_points.json")
	if not d.has("replay_window_minutes"):
		d = _clean("res://data/return_points.json")
	return int(d["replay_window_minutes"])


## Снимок точки возврата (копия, можно менять).
static func snapshot(point_id: String) -> Dictionary:
	var p: Dictionary = point(point_id)
	var snap: Variant = load_json("snapshots/" + str(p["snapshot"]))
	if snap == null:
		return {}
	return snap


# --- карта ----------------------------------------------------------------

static func map() -> Dictionary:
	return load_json("map.json")


static func map_size() -> Vector2i:
	var m: Dictionary = _cached_json("map.json")
	return Vector2i(int(m["width"]), int(m["height"]))


## Все клетки, занятые предметами карты.
static func blocked_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var terrain: Dictionary = _cached_json("map.json")
	for p: Variant in terrain.get("props", []):
		var prop: Dictionary = p
		var x: int = int(prop["x"])
		var y: int = int(prop["y"])
		var w: int = int(prop.get("w", 1))
		var h: int = int(prop.get("h", 1))
		for dx: int in range(w):
			for dy: int in range(h):
				out.append(Vector2i(x + dx, y + dy))
	return out


# --- живой лагерь ---------------------------------------------------------

## Словарь из файла без служебных ключей (начинаются с «_»). Только для чтения, из кэша (см. _frozen);
## подмена файла в тестах (overlay) читается каждый раз заново.
static func _clean(rel_path: String) -> Dictionary:
	if _frozen.has(rel_path) and not overlay.has(rel_path):
		return _frozen[rel_path]
	var d: Variant = load_json(rel_path)
	var out: Dictionary = {}
	if d is Dictionary:
		for key: Variant in (d as Dictionary):
			if not str(key).begins_with("_"):
				out[str(key)] = (d as Dictionary)[key]
	if overlay.has(rel_path):
		return out
	_freeze(out)
	_frozen[rel_path] = out
	return out


static func npcs() -> Dictionary:
	return _clean("npcs.json")


## Ритм Драматурга (<арка>/drama.json, необязательный; #128): нет файла — Драматург выключен.
static func drama() -> Dictionary:
	return _clean("drama.json")


## Замыслы именных (<арка>/designs.json, необязательный; #127): кто -> замысел.
static func designs() -> Dictionary:
	return _clean("designs.json")


## Роли (data/roles.json, общий для всех арок; #126).
static func roles_data() -> Dictionary:
	return _clean("res://data/roles.json")


## Числа подгонки боя (data/combat.json, общий для всех арок; аудит В5).
static func combat_tuning() -> Dictionary:
	return _clean("res://data/combat.json")


## Отношения (data/relations.json, общий для всех арок; #125).
static func relations_data() -> Dictionary:
	return _clean("res://data/relations.json")


## Каталог черт по граням (data/traits.json, общий для всех арок; #124).
static func traits_catalog() -> Dictionary:
	return _clean("res://data/traits.json")


## Наборы черт безымянных по виду (nameless.json арки; #124): вид -> {label, traits, count [от, до]}.
static func nameless() -> Dictionary:
	return _clean("nameless.json")


## Поля человека в npcs.json. Неизвестное поле — ошибка загрузки (World.check_npcs, аудит 11.12, О3):
## опечатка иначе молча ничего не делает. Поле с «_» в начале — пояснение. Сила — power, как у бойцов
## в combats/*.json.
const NPC_KEYS: Array[String] = ["name", "portrait", "woman", "fighter", "armor", "weapon", "damage", "power",
		"wounds_max", "reach", "traits", "nerve", "fear", "wake_kills", "catch_zones", "on_catch", "on_flog",
		"own_rules", "keeps_at", "bribe", "on_broken_promise", "snitch", "toward_noah", "on_crime",
		"idler_line", "light", "tolerance", "stamina", "character", "nameless", "to_noah", "relations", "roles", "cause"]
## Поля, которые переименованы: старое -> новое.
const NPC_RENAMED: Dictionary = {"strength": "power"}


## Коды людей в фиксированном порядке (по коду). Копия — её можно менять.
static func npc_codes() -> Array[String]:
	if _frozen.has("__npc_codes") and not overlay.has("npcs.json"):
		return (_frozen["__npc_codes"] as Array[String]).duplicate()
	var out: Array[String] = []
	for key: Variant in npcs():
		out.append(str(key))
	out.sort()
	if not overlay.has("npcs.json"):
		_frozen["__npc_codes"] = out.duplicate()
	return out


static func needs_given_name(person: Dictionary) -> bool:
	return str(person.get("nameless", "")) != "" and not person.has("portrait") and not bool(person.get("woman", false))


static func npc_key(code: String) -> String:
	return arc_id() + "/npc/" + code


## Имя принадлежит прохождению. Для жителей и бойцов действует один порядок выбора,
## без расхода случайных чисел мира. Исключаем имена сюжетных персонажей.
static func given_names(ids: Array[String]) -> Dictionary:
	var pool: Array = _cached_json("res://data/portrait_parts.json").names.duplicate()
	for person: Dictionary in npcs().values():
		pool.erase(str(person.get("name", "")))
	var roster: Dictionary = {}
	for uid: String in ids:
		if pool.is_empty():
			break
		var key := "%d/%s/name" % [Head.playthrough_seed, uid]
		roster[uid] = pool.pop_at(key.sha256_text().left(8).hex_to_int() % pool.size())
	roster.make_read_only()
	return roster


static func npc_name(code: String) -> String:
	var people := npcs()
	var person: Dictionary = people.get(code, {})
	var original := str(person.get("name", code))
	if Head.playthrough_seed == 0 or not needs_given_name(person):
		return original
	# Не собираем и не сортируем весь состав при каждой подписи. Подмены данных
	# не должны оставлять имена в кэше основной арки.
	var cacheable := not overlay.has("npcs.json")
	var names: Dictionary
	if cacheable and _frozen.get("__name_seed") == Head.playthrough_seed:
		names = _frozen["__names"]
	else:
		var ids: Array[String] = []
		for uid: String in npc_codes():
			if needs_given_name(people[uid]):
				ids.append(npc_key(uid))
		names = given_names(ids)
		if cacheable:
			_frozen["__name_seed"] = Head.playthrough_seed
			_frozen["__names"] = names
	return str(names.get(npc_key(code), original))


static func zones() -> Dictionary:
	return _clean("zones.json")


static func activities() -> Dictionary:
	return _clean("activities.json")


static func schedules() -> Dictionary:
	return _clean("schedules.json")


static func events() -> Array:
	var d: Dictionary = _clean("events.json")
	return d.get("events", [])


static func declared_flags() -> Dictionary:
	return _clean("flags.json").get("flags", {})


static func declared_counters() -> Dictionary:
	return _clean("flags.json").get("counters", {})


static func start() -> Dictionary:
	return _clean("start.json")


static func passive_commands() -> Array:
	return _clean("passive.json").get("commands", [])


# --- знания, вещи, действия, развитие ------------------------------------

static func facts() -> Array:
	return _clean("facts.json").get("facts", [])


static func fact_text(id: String) -> String:
	for f: Variant in facts():
		if (f as Dictionary)["id"] == id:
			return str((f as Dictionary).get("text", id))
	for d: Variant in deductions():
		if (d as Dictionary)["id"] == id:
			return str((d as Dictionary).get("text", id))
	return id


## Что клякса закрывает в испорченной записи (facts.json → blur; ревью избыточности B12): кусок
## текста — имя, время или место. Нет в данных — "" (тогда — первое имя в тексте, см. LifeWords.blot_part).
static func fact_blur(id: String) -> String:
	for f: Variant in facts():
		if (f as Dictionary)["id"] == id:
			return str((f as Dictionary).get("blur", ""))
	return ""


static func fact_category(id: String) -> String:
	for f: Variant in facts():
		if (f as Dictionary)["id"] == id:
			return str((f as Dictionary).get("category", "fact"))
	return "guess"


static func deductions() -> Array:
	return _clean("deductions.json").get("deductions", [])


static func leads() -> Array:
	return _clean("leads.json").get("leads", [])


static func items() -> Dictionary:
	return _clean("items.json").get("items", {})


static func item_name(id: String) -> String:
	return str(items().get(id, {}).get("name", id))


static func objects() -> Array:
	return _clean("objects.json").get("objects", [])


static func actions() -> Array:
	return _clean("actions.json").get("actions", [])


## Виды поступков арки: код -> как Ной их называет (deeds.json; раздел 5, «Поступки»).
static func deeds() -> Dictionary:
	return _clean("deeds.json").get("deeds", {})


static func errands_data() -> Dictionary:
	return _clean("errands.json")



static func skills() -> Dictionary:
	return _clean("skills.json").get("skills", {})


static func stress_data() -> Dictionary:
	return _clean("stress.json")


## Правила поимок (решено автором 10 декабря 2026): порка, петля, чем откупиться.
static func catches_data() -> Dictionary:
	return _clean("catches.json")


## Виды бойцов (не люди): код -> {name, traits}. Повадки вида — черты, код существ не знает.
static func kinds() -> Dictionary:
	return _clean("kinds.json")


## Усталость в бою (fatigue.json, раздел 15): прибавка по выносливости, пороги ступеней.
static func fatigue_data() -> Dictionary:
	return _clean("fatigue.json")


## Скрытность: свет, шум, внимание (senses.json).
static func senses_data() -> Dictionary:
	return _clean("senses.json")


## Убийство в лагере (раздел 9): последствия находки тела и доклада свидетеля.
static func murder_data() -> Dictionary:
	return _clean("murder.json")


## Бои из <папка арки>/combats/*.json: код (имя файла) -> данные.
static func combats() -> Dictionary:
	if _cache.has("__combats"):
		return (_cache["__combats"] as Dictionary).duplicate(true)
	var out: Dictionary = {}
	var folder: DirAccess = DirAccess.open(dir() + "combats")
	if folder != null:
		for f: String in folder.get_files():
			if f.ends_with(".json"):
				var d: Variant = load_json("combats/" + f)
				if d is Dictionary:
					out[f.get_basename()] = d
	_cache["__combats"] = out
	return out.duplicate(true)


# --- исходы и варианты ----------------------------------------------------

## Каталог исходов: код -> {title, text, hidden}.
static func outcomes() -> Dictionary:
	return _clean("outcomes.json").get("outcomes", {})


## Строки эпилога по порядку: [{if, text, outcomes}].
## Конец арки условием на мир (#135): {if: [условия мира]} или {} — арку кончают только arc_end:.
static func outcomes_end() -> Dictionary:
	return _clean("outcomes.json").get("end", {})


static func epilogue() -> Array:
	return _clean("outcomes.json").get("epilogue", [])


## Флаги, которые уходят в наследие следующим аркам.
static func carry_flags() -> Array:
	return _clean("outcomes.json").get("carry", [])


## Переменные мира: код -> {options: [...], weights: [...]}.
static func variants() -> Dictionary:
	return _clean("variants.json").get("variables", {})


## Причины, по которым человек выбывает из арки: код -> подпись.
static func out_reasons() -> Dictionary:
	var d: Dictionary = _clean("flags.json")
	return d.get("out_reasons", DEFAULT_OUT_REASONS)
