class_name Thoughts
extends RefCounted
## Мысли Ноя — один канал («Летопись», раздел 14; ревью избыточности B7). Только показ:
## мир не читает и не меняет. Каждая система кладёт мысль своим видом (data/thoughts.json → kinds);
## на экране одна строка; первой идёт самая важная группа (order); следующая ждёт, пока Ной не
## сделает шаг, — кроме групп no_wait (цена и опасность: решение автора 18.12, #353), они встают
## сразу, как и виды no_wait_kinds (приказ или предупреждение из события, «сейчас упаду»: через полтора
## часа игры они врут, #537); после возврата — только самая важная. Мысль на кнопке при наведении сюда не входит.

const DATA_PATH: String = "res://data/thoughts.json"

static var _loaded: bool = false
static var _order: Array[String] = []
## Группы, которые не ждут шага Ноя (thoughts.json → no_wait).
static var _no_wait: Array[String] = []
## Отдельные виды, которые не ждут шага (thoughts.json → no_wait_kinds).
static var _no_wait_kinds: Array[String] = []
static var _kinds: Dictionary = {}
static var _border: Dictionary = {}
static var _follow_lost: Dictionary = {}
static var _killer_seen: String = ""
static var _catch: Dictionary = {}
static var _how: Dictionary = {}
static var _duration: Dictionary = {}
static var _body: Dictionary = {}
static var _collapse_wake: String = ""
static var _foreknown: String = ""
## Вид мысли → не чаще раза в столько секунд (thoughts.json → seldom, #561).
static var _seldom: Dictionary = {}
## Виды, которые молчат, пока идут уроки пролога (thoughts.json → not_in_lessons, #561).
static var _not_in_lessons: Array = []
## Идут ли уроки — ставит Prologue: мысли верхний слой не зовут.
static var lessons: Callable
## Вид из seldom → сколько секунд показа ещё молчать.
static var _rest: Dictionary = {}
static var _style: Dictionary = {}
## Цвет строки мысли, если у группы нет своего (style).
const DEFAULT_COLOR: Color = Color(0.92, 0.84, 0.66)
static var _queue: Array[Dictionary] = []
static var _seq: int = 0
static var _left: float = 0.0
## Сколько всего держится строка, которая на экране.
static var _full: float = 0.0
## Столько секунд на экране — уже прочитано.
const READ_SECONDS: float = 1.5
static var _moved: bool = true
## Что на экране сейчас: {kind, text, rank, seq}; пусто — ничего.
static var current: Dictionary = {}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var d: Dictionary = {}
	if FileAccess.file_exists(DATA_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			d = parsed
	if d.is_empty():
		push_error("thoughts.json: не прочитать")
	for g: Variant in d.get("order", []):
		_order.append(str(g))
	for g: Variant in d.get("no_wait", []):
		_no_wait.append(str(g))
	for k: Variant in d.get("no_wait_kinds", []):
		_no_wait_kinds.append(str(k))
	_kinds = d.get("kinds", {})
	_border = d.get("border", {})
	_follow_lost = d.get("follow_lost", {})
	_killer_seen = str(d.get("killer_seen", ""))
	_catch = d.get("catch", {})
	_how = d.get("how", {})
	_duration = d.get("duration", {})
	_body = d.get("body", {})
	_collapse_wake = str(d.get("collapse_wake", ""))
	_foreknown = str(d.get("foreknown", ""))
	_seldom = d.get("seldom", {})
	_not_in_lessons = d.get("not_in_lessons", [])
	_style = d.get("style", {})


## Ошибки таблицы: группа вида не из order, нет мысли для границы места или обрыва слежки.
static func check_data() -> Array[String]:
	_ensure_loaded()
	var errors: Array[String] = []
	for group: String in _no_wait:
		if not _order.has(group):
			errors.append("thoughts.json: no_wait «%s» — нет такой группы в order" % group)
	for kind: String in _no_wait_kinds:
		if not _kinds.has(kind):
			errors.append("thoughts.json: no_wait_kinds «%s» — нет такого вида в kinds" % kind)
	for group: Variant in _style:
		var st: Variant = _style[group]
		var color: Variant = (st as Dictionary).get("color", [1, 1, 1]) if st is Dictionary else null
		if not _order.has(str(group)) or not color is Array or (color as Array).size() != 3 \
				or not (st as Dictionary).get("flinch", false) is bool:
			errors.append("thoughts.json: style «%s» — группа из order, color из трёх чисел, flinch логическое" % group)
	if float(_duration.get("per_char", 0)) <= 0 or float(_duration.get("min", 0)) <= 0 \
			or float(_duration.get("max", 0)) < float(_duration.get("min", 0)):
		errors.append("thoughts.json: неверное время показа мысли")
	for kind: String in ["hunger", "sleepy", "collapsing", "poison", "poison_half"]:
		if body_text(kind).is_empty() or _kinds.get(kind) != "state":
			errors.append("thoughts.json: нет мысли о состоянии «%s»" % kind)
	for key: String in ["lost", "outcast", "flog"]:
		if catch_text(key).is_empty():
			errors.append("thoughts.json: catch — нет слов «%s»" % key)
	for kind: String in ["lead_open", "lead_closed"]:
		if _kinds.get(kind) != "hint":
			errors.append("thoughts.json: нет подсказки «%s»" % kind)
	if _collapse_wake.is_empty() or _kinds.get("collapse_wake") != "state":
		errors.append("thoughts.json: нет мысли состояния при пробуждении на земле")
	if not _foreknown.contains("{name}") or not _foreknown.contains("{text}"):
		errors.append("thoughts.json: foreknown — нужны {name} и {text}")
	for k: Variant in _seldom.keys() + _not_in_lessons:
		if not _kinds.has(str(k)) or float(_seldom.get(k, 1.0)) <= 0.0:
			errors.append("thoughts.json: seldom, not_in_lessons «%s» — вид из kinds, секунды больше нуля" % k)
	for k: Variant in _kinds:
		if not _order.has(str(_kinds[k])):
			errors.append("thoughts.json: у вида «%s» группа «%s» не из order" % [k, _kinds[k]])
	for acc: String in ["suspicious", "forbidden"]:
		if str(_border.get(acc, "")) == "":
			errors.append("thoughts.json: нет border.%s" % acc)
	if _killer_seen == "":
		errors.append("thoughts.json: нет killer_seen")
	for why: String in ["lost", "gone"]:
		if str(_follow_lost.get(why, "")) == "":
			errors.append("thoughts.json: нет follow_lost.%s" % why)
	for kind: String in ["disbelieved", "lie_exposed"]:
		if how_text(kind) == "":
			errors.append("thoughts.json: нет how.%s" % kind)
	return errors


static func duration(line: String) -> float:
	_ensure_loaded()
	return clampf(line.length() * float(_duration["per_char"]), float(_duration["min"]), float(_duration["max"]))


static func body_text(kind: String) -> String:
	_ensure_loaded()
	return str(_body.get(kind, ""))


static func collapse_wake_text() -> String:
	_ensure_loaded()
	return _collapse_wake


## Реплика, которую Ной уже слышал в прошлой жизни и ждёт сейчас (Foresight).
static func foreknown_text(who_name: String, line: String) -> String:
	_ensure_loaded()
	return _foreknown.replace("{name}", who_name).replace("{text}", line)


## Мысль о последствиях ответа в узле «Откуда знаешь?».
static func how_text(kind: String) -> String:
	_ensure_loaded()
	return str(_how.get(kind, ""))


## Ной узнал своего убийцу в новой жизни (#121): {name} — кто.
static func killer_seen_text(who_name: String) -> String:
	_ensure_loaded()
	return _killer_seen.replace("{name}", who_name)


## Мысль при обрыве слежки (World.follow_step): why — lost (потерял из виду) или gone (выбыл).
static func follow_lost_text(why: String, who_name: String) -> String:
	_ensure_loaded()
	return str(_follow_lost.get(why, "")).replace("{name}", who_name)


## Важность вида: меньше — важнее. Неизвестный вид — ошибка и самая низкая важность.
## Цвет строки мысли этого вида (style группы; нет — общий).
static func color_of(kind: String) -> Color:
	_ensure_loaded()
	var st: Variant = _style.get(str(_kinds.get(kind, "")), {})
	var c: Variant = (st as Dictionary).get("color", []) if st is Dictionary else []
	if c is Array and (c as Array).size() == 3:
		return Color(float(c[0]), float(c[1]), float(c[2]))
	return DEFAULT_COLOR


## Вздрагивает ли портрет Ноя, когда мысль этого вида встаёт на экран.
static func flinches(kind: String) -> bool:
	_ensure_loaded()
	var st: Variant = _style.get(str(_kinds.get(kind, "")), {})
	return st is Dictionary and bool((st as Dictionary).get("flinch", false))


static func rank_of(kind: String) -> int:
	_ensure_loaded()
	if not _kinds.has(kind):
		push_error("Мысль Ноя: неизвестный вид «%s» (data/thoughts.json → kinds)" % kind)
		return _order.size()
	return _order.find(str(_kinds[kind]))


## Мысль при входе в место с таким доступом: своя у зоны (zones.json → thought), иначе общая.
static func border_text(access: String, zone_thought: String = "") -> String:
	_ensure_loaded()
	return zone_thought if zone_thought != "" else str(_border.get(access, ""))


## Положить мысль. Тот же вид в очереди заменяется новой строкой. Важнее той, что на экране, —
## встаёт на экран сразу, а та возвращается в очередь.
static func push(kind: String, line: String) -> void:
	if line == "" or str(current.get("text", "")) == line or _muted(kind):
		return
	for i: int in range(_queue.size() - 1, -1, -1):
		if str(_queue[i]["kind"]) == kind:
			_queue.remove_at(i)
	_seq += 1
	var e: Dictionary = {"kind": kind, "text": line, "rank": rank_of(kind), "seq": _seq}
	if not current.is_empty() and int(e["rank"]) < int(current["rank"]):
		if _full - _left < READ_SECONDS:
			_queue.append(current)  # не успели прочесть — покажем потом; прочитанное дважды не показываем (#537)
		_show(e)
		return
	_queue.append(e)


## Мысль не нужна: идут уроки пролога или такую же показали только что. Узнанное всё равно в журнале.
static func _muted(kind: String) -> bool:
	_ensure_loaded()
	return float(_rest.get(kind, 0.0)) > 0.0 or (_not_in_lessons.has(kind) and lessons.is_valid() and bool(lessons.call()))


## Ной сделал шаг (сдвинулся или начал действие): можно показать следующую.
static func step_taken() -> void:
	_moved = true


## Ход времени показа. true — строка на экране сменилась (или погасла).
static func tick(delta: float) -> bool:
	var changed: bool = false
	for kind: Variant in _rest:
		_rest[kind] = float(_rest[kind]) - delta
	if not current.is_empty():
		_left -= delta
		if _left <= 0.0:
			current = {}
			changed = true
	if current.is_empty() and not _queue.is_empty():
		var best: int = _best(not _moved)
		if best >= 0:
			_show(_queue.pop_at(best))
			changed = true
	return changed


## Возврат после смерти: из всех мыслей — одна, самая важная, сразу на экран; остальное забыто.
static func after_return(cands: Array[Dictionary]) -> void:
	clear()
	for c: Dictionary in cands:
		push(str(c["kind"]), str(c["text"]))
	if not _queue.is_empty():
		_show(_queue.pop_at(_best(false)))
	_queue.clear()


static func text() -> String:
	return str(current.get("text", ""))


static func has_kind(kind: String) -> bool:
	if current.get("kind") == kind:
		return true
	for entry: Dictionary in _queue:
		if entry["kind"] == kind:
			return true
	return false


static func queued() -> int:
	return _queue.size()


static func clear() -> void:
	_queue.clear()
	_rest.clear()
	current = {}
	_left = 0.0
	_moved = true


static func _show(e: Dictionary) -> void:
	current = e
	_full = duration(str(e["text"]))
	_left = _full
	_moved = false
	if _seldom.has(e["kind"]):
		_rest[e["kind"]] = float(_seldom[e["kind"]])


## Слова после поимки: lost, outcast, flog.
static func catch_text(key: String) -> String:
	_ensure_loaded()
	return str(_catch.get(key, ""))


## Снять мысль, которая уже неправда (Ной упал — «сейчас упаду» поздно).
static func drop(kind: String) -> void:
	for i: int in range(_queue.size() - 1, -1, -1):
		if str(_queue[i]["kind"]) == kind:
			_queue.remove_at(i)


static func _waits_not(e: Dictionary) -> bool:
	return _no_wait_kinds.has(str(e["kind"])) or (int(e["rank"]) < _order.size() and _no_wait.has(_order[int(e["rank"])]))


## Место самой важной мысли в очереди; urgent — только среди тех, что не ждут шага. -1 — такой нет.
static func _best(urgent: bool) -> int:
	var best: int = -1
	for i: int in range(_queue.size()):
		var a: Dictionary = _queue[i]
		if urgent and not _waits_not(a):
			continue
		if best < 0 or int(a["rank"]) < int(_queue[best]["rank"]) \
				or (int(a["rank"]) == int(_queue[best]["rank"]) and int(a["seq"]) < int(_queue[best]["seq"])):
			best = i
	return best
