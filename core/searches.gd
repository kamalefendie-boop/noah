class_name Searches
## Обыск без поимки — «покажи карманы» (решение автора 15.12; #297). Строгий человек (все черты
## catches.json → search.traits) видит Ноя, и есть повод: Ной в подозрительном месте (zones), этот
## человек знает о краже Ноя (knows_acts — Молва), или заметность Ноя (Drama.notice) не ниже
## notice_from. Тогда он сам идёт к Ною, как кредитор, и рядом требует показать карманы, называя
## повод. Ответ — в том же окне, что откуп (WorldState.catch_offer с what = search): показать —
## обыск по правилам поимки, но сама поимка не считается (Catches.punish с searched_only);
## откупиться — если берёт; отказаться — как поимка этим человеком и минус доверие. Обыск — руки и
## карманы: тайник не находят. Нет раздела search — обыска нет.

const WHAT: String = "search"
const KEYS: Array[String] = ["traits", "zones", "knows_acts", "notice_from", "cooldown_minutes",
		"give_up_minutes", "refuse_trust", "lines"]
## Тексты окна и реплик без сеттинга; catches.json → search.lines их заменяет. {name} — кто требует.
const LINES: Dictionary = {
	"zone": "Что ты тут забыл? Покажи карманы.",
	"knows": "Говорят, ты руки распускаешь. Покажи карманы.",
	"notice": "Больно ты на виду. Покажи карманы.",
	"show": "Показать карманы",
	"give": "Отдать: {item}",
	"refuse": "Не показывать",
	"clean": "Ладно. Иди.",
}

static var _on: bool = false
static var _traits: Array[String] = []
static var _zones: Array[String] = []
static var _acts: Array[String] = []
static var _notice_from: int = 0
static var _cooldown: int = 240
static var _give_up: int = 30
static var _refuse_trust: int = -1
static var _lines: Dictionary = {}


static func load_arc(errors: Array[String]) -> void:
	var raw: Variant = ArcData.catches_data().get("search", {})
	_on = raw is Dictionary and not (raw as Dictionary).is_empty()
	if not _on:
		return
	var d: Dictionary = raw
	var at: String = "catches.json — search"
	for k: Variant in d:
		if not KEYS.has(str(k)) and not str(k).begins_with("_"):
			errors.append("%s: неизвестное поле «%s» (%s)" % [at, k, ", ".join(KEYS)])
	_traits = _strings(d.get("traits", ["punishes", "hates_thieves"]), at + ".traits", errors)
	var catalog: Dictionary = ArcData.traits_catalog().get("traits", {})
	for t: String in _traits:
		if not catalog.has(t):
			errors.append("%s.traits: нет черты «%s» в traits.json" % [at, t])
	if _traits.is_empty():
		errors.append("%s.traits: нужна хоть одна черта — иначе обыскивает каждый" % at)
	_zones = _strings(d.get("zones", []), at + ".zones", errors)
	for z: String in _zones:
		if not (Rules.ctx()["zone_rects"] as Dictionary).has(z):
			errors.append("%s.zones: нет зоны «%s»" % [at, z])
	_acts = _strings(d.get("knows_acts", ["theft"]), at + ".knows_acts", errors)
	var acts: Dictionary = ArcData.relations_data().get("acts", {})
	for a: String in _acts:
		if not acts.has(a):
			errors.append("%s.knows_acts: нет поступка «%s» в relations.json" % [at, a])
	_notice_from = _int(d, "notice_from", 0, at, errors)
	_cooldown = _int(d, "cooldown_minutes", 240, at, errors)
	_give_up = _int(d, "give_up_minutes", 30, at, errors)
	_refuse_trust = int(d.get("refuse_trust", -1))
	_lines = {}
	var lines: Variant = d.get("lines", {})
	if not lines is Dictionary:
		errors.append("%s.lines: словарь {%s}" % [at, ", ".join(LINES.keys())])
	else:
		for k: Variant in lines:
			if not LINES.has(str(k)):
				errors.append("%s.lines: неизвестная строка «%s»" % [at, k])
			_lines[str(k)] = str((lines as Dictionary)[k])


static func enabled() -> bool:
	return _on


static func line(key: String) -> String:
	return str(_lines.get(key, LINES[key]))


## Требует ли этот человек карманы по чертам (все черты search.traits).
static func strict(code: String) -> bool:
	if not _on:
		return false
	var has: Array[String] = Faces.traits_of(Faces.subject_of(code))
	for t: String in _traits:
		if not has.has(t):
			return false
	return true


## Повод требовать карманы у Ноя сейчас: zone, knows, notice или "" — повода нет.
static func reason(code: String) -> String:
	var noah: Vector2i = WorldState.noah_cell()
	for z: String in _zones:
		if Rules.in_zone(noah, z):
			return "zone"
	var known: Array = FacesState.of().knows_noah.get(code, [])
	for a: String in _acts:
		if known.has(a):
			return "knows"
	if _notice_from > 0 and Drama.notice() >= _notice_from:
		return "notice"
	return ""


## Раз в минуту: никто не идёт — первый по коду строгий человек, который видит Ноя и у которого есть
## повод, идёт к нему. Ной спит, в бою, в разговоре или уже стоит перед окном — никто не идёт.
static func on_minute(s: int) -> void:
	if not _on:
		return
	var st: SearchesState = SearchesState.of()
	if st.by != "" or _noah_busy():
		return
	for code: String in ArcData.npc_codes():
		if int(st.rest.get(code, 0)) > s or not _free(code) or not strict(code):
			continue
		if not Perception.can_see(code, "noah"):
			continue
		var why: String = reason(code)
		if why == "":
			continue
		st.by = code
		st.why = why
		st.until = s + _give_up * Clock.STEPS_PER_MINUTE
		Trace.write("search", [code, why])
		_head_to_noah(code)
		return


## Каждый шаг: идущий дошёл — окно; потерял повод видеть (выбыл, уснул, бой, разговор) или не
## успел за give_up_minutes — бросает. Путь к Ною пересчитывается раз в минуту (Ной ходит).
static func on_step(s: int) -> void:
	if not _on:
		return
	var st: SearchesState = SearchesState.of()
	if st.by == "":
		return
	var code: String = st.by
	if not _free(code) or s >= st.until or Combat.is_active():
		_stop(code, s)
		return
	if _noah_busy():
		return
	if Grid.metres(WorldState.person_cell(code), WorldState.noah_cell()) <= 1:
		WorldState.catch_offer = {"by": code, "what": WHAT}
		st.by = ""
		_release(code)
		if not Catches.interactive or RunState.building or RunState.simulating:
			answer("show", s)  # без игрока (тесты, пути, снимки) Ной показывает карманы
		return
	if s % Clock.STEPS_PER_MINUTE == 0:
		_head_to_noah(code)


## Ответы в окне обыска: показать; отдать вино (если берёт и есть чем); не показывать.
static func options() -> Array[Dictionary]:
	var by: String = str(WorldState.catch_offer.get("by", ""))
	var out: Array[Dictionary] = [{"id": "show", "text": line("show")}]
	if by != "" and Catches.takes_bribes(by) and Catches.wine_for(by) != "":
		out.append({"id": "give", "text": line("give").replace("{item}", ArcData.item_name(Catches.wine_for(by)))})
	out.append({"id": "refuse", "text": line("refuse")})
	return out


## Что говорит требующий: свой повод.
static func offer_line() -> String:
	var why: String = SearchesState.of().why
	return line(why if LINES.has(why) else "notice")


static func answer(choice: String, s: int) -> void:
	var by: String = str(WorldState.catch_offer.get("by", ""))
	var ok: bool = false
	for o: Dictionary in options():
		if o["id"] == choice:
			ok = true
	if by == "" or not ok:
		return
	WorldState.catch_offer = {}
	SearchesState.of().why = ""
	SearchesState.of().rest[by] = s + _cooldown * Clock.STEPS_PER_MINUTE
	match choice:
		"show":
			Trace.write("search", [by, "shown"])
			if Catches.punish(by, true) == "":
				Perception.overhear([{"id": "search_clean_" + by, "who": by, "text": line("clean"), "fact": ""}])
		"give":
			Trace.write("search", [by, "paid"])
			Catches._averted(by, Catches.next_punishment(by, 0))  # нашёл бы и побил, а Ной откупился (#562)
			WorldState.take_item(Catches.wine_for(by))
		_:
			Trace.write("search", [by, "refused"])
			Relations.shift(by, Relations.NOAH, "trust", _refuse_trust)
			Catches.punish(by)


static func _noah_busy() -> bool:
	return Combat.is_active() or Dialogues.is_open() or Catches.offer_open() or WorldState.noah_sleep != "" \
			or WorldState.noah_frozen()


## Может ли человек идти к Ною: на месте, не спит, не идёт взыскивать долг и не послан за ним.
static func _free(code: String) -> bool:
	var n: Dictionary = WorldState.npcs[code]
	return Perception.present(code) and int((n["states"] as Dictionary).get("awake", 1)) == 1 \
			and str(n.get("activity", "")) != "sleep" and int(n.get("debt_until", 0)) != -1 and not Hunts.holds(code)


static func _head_to_noah(code: String) -> void:
	var n: Dictionary = WorldState.npcs[code]
	var noah: Vector2i = WorldState.noah_cell()
	var goto: Array = n["goto"]
	if goto.is_empty() or int(goto[0]) != noah.x or int(goto[1]) != noah.y:
		n["goto"] = [noah.x, noah.y, SearchesState.of().until]
		n["entry"] = -3  # Schedules проложит путь заново


## Бросил: отдыхает, как после обыска, и возвращается к распорядку.
static func _stop(code: String, s: int) -> void:
	var st: SearchesState = SearchesState.of()
	st.by = ""
	st.why = ""
	st.rest[code] = s + _cooldown * Clock.STEPS_PER_MINUTE
	Trace.write("search", [code, "gave_up"])
	_release(code)


static func _release(code: String) -> void:
	var n: Dictionary = WorldState.npcs[code]
	if not (n["goto"] as Array).is_empty():
		n["goto"] = []
		n["entry"] = -3


static func _strings(v: Variant, at: String, errors: Array[String]) -> Array[String]:
	var out: Array[String] = []
	if not v is Array:
		errors.append("%s: список строк" % at)
		return out
	for x: Variant in v:
		out.append(str(x))
	return out


static func _int(d: Dictionary, key: String, fallback: int, at: String, errors: Array[String]) -> int:
	var v: Variant = d.get(key, fallback)
	if not (v is float or v is int) or float(v) < 0.0 or float(v) != floorf(float(v)):
		errors.append("%s.%s: целое от нуля" % [at, key])
		return fallback
	return int(v)
