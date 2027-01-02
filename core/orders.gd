class_name Orders
extends RefCounted
## Приказы, которые отдаёт событие, а не распорядок (events.json → task; #561): {text, until, done}.
## Отдан — событие случилось главной веткой (WorldState.fired_once); висит, пока не верно done и не вышел
## срок until. Наказаний нет: это только «что мне велели» на экране (DayTasks). Поручения по частям дня — Errands.
##
## Приказ находит Ноя (#756): by — кто велит, seek — сколько минут ищет, call — чем зовёт (варианты), zone — где
## обходит. Пришёл час, а Ноя рядом нет — зовёт на весь лагерь и идёт искать (Seeker, как беды); раз в CALL_MINUTES
## зовёт снова. Нашёл — событие случается, спящего растолкает. Спрятался, срок вышел, сам уснул или дерётся — приказа
## не было. place — куда велено: там знак поручения, и туда Ною можно.

## Раз во сколько минут зовёт тот, кто ищет (data/tuning.json → order_call_minutes).
static var CALL_MINUTES: int
const KEYS: Array[String] = ["text", "until", "done", "place", "by", "seek", "call", "zone"]


static func compile(raw: Variant, where: String, errors: Array[String]) -> Dictionary:
	if not raw is Dictionary:
		errors.append("%s — task: нужен словарь {text, until, done}" % where)
		return {}
	var d: Dictionary = raw
	for key: Variant in d:
		if not KEYS.has(str(key)):
			errors.append("%s — task: неизвестное поле «%s»" % [where, key])
	var text: String = str(d.get("text", "")).strip_edges()
	var until: int = Clock.try_parse_time(str(d.get("until", "")))
	if text == "":
		errors.append("%s — task: нужны слова text" % where)
	if until < 0:
		errors.append("%s — task: не разобрать срок until «%s»" % [where, d.get("until", "")])
	var done: Array[Dictionary] = Rules.compile_world_conditions(d.get("done", []), where + " task", errors)
	if done.is_empty():
		errors.append("%s — task: нужно условие done" % where)
	var by: String = str(d.get("by", ""))
	var seek: int = int(d.get("seek", 0))
	var cries: Array = d.get("call", [])
	for zone: String in [str(d.get("place", "")), str(d.get("zone", ""))]:
		if zone != "" and not ArcData.zones().has(zone):
			errors.append("%s — task: нет места «%s»" % [where, zone])
	if by != "" and not ArcData.npcs().has(by):
		errors.append("%s — task: нет человека by «%s»" % [where, by])
	if (by != "") != (seek > 0) or by != "" and (cries.is_empty() or str(d.get("zone", "")) == ""):
		errors.append("%s — task: кто ищет Ноя — by, seek (минуты), call (чем зовёт) и zone (где) вместе" % where)
	return {"text": text, "until": until, "done": done, "place": str(d.get("place", "")), "by": by, "seek": seek,
			"call": cries.map(func(w: Variant) -> String: return str(w)), "zone": str(d.get("zone", ""))}


## Слова приказов, которые висят сейчас, — в порядке кодов событий. Первым — кто зовёт.
static func open_texts() -> Array[String]:
	var out: Array[String] = []
	if Troubles.task() != "":
		out.append(Troubles.task())  # велел тот, кто пришёл к Ною сам (#680)
	if caller() != "":
		out.append("%s зовёт" % ArcData.npc_name(caller()))
	for task: Dictionary in _open():
		out.append(str(task["text"]))
	return out


static func _open() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array = WorldState.fired_once.duplicate()
	ids.sort()
	for id: Variant in ids:
		var e: Dictionary = Timeline.events.get(str(id), {})
		var task: Dictionary = e.get("task", {})
		if not task.is_empty() and WorldState.step < int(task["until"]) and not Rules.check(task["done"]):
			out.append(task)
	return out


## Место первого приказа, у которого оно есть; пусто — идти никуда не велено.
static func place_zone() -> String:
	for task: Dictionary in _open():
		if str(task["place"]) != "":
			return str(task["place"])
	return ""


## Куда велели идти, туда и можно: само место и всё, что на нём лежит.
static func pass_zones() -> Array:
	var out: Array = []
	for task: Dictionary in _open():
		var spots: Array = Schedules.spots.get(str(task["place"]), [])
		if not spots.is_empty():
			out.append_array(ArcData.zones().keys().filter(func(z: String) -> bool:
				return z == str(task["place"]) or Rules.in_zone(spots[0], z)))
	return out


# --- приказ ищет Ноя ------------------------------------------------------------------

## Событие случится позже: тот, кто велит, Ноя ещё не нашёл. Зовёт Timeline, когда пришёл час события.
static func postpone(e: Dictionary) -> bool:
	var task: Dictionary = e.get("task", {})
	if task.is_empty() or str(task["by"]) == "" or not Rules.check(e["if"]):
		return false
	var who: String = str(task["by"])
	if not _able(who):
		return true
	if Grid.metres(WorldState.person_cell(who), WorldState.noah_cell()) <= Rules.NEAR_CELLS \
			and (not WorldState.hidden or Perception.can_see(who, "noah")):
		_rouse()
		return false
	if RunState.building:
		return true  # снимки точек возврата — с Ноем, который никуда не ходит: ради него не ищут
	var s: int = WorldState.step
	var last: Array[int] = Seeker.NOWHERE.duplicate()
	OrdersState.of().calls.append({"id": str(e["id"]), "until": s + int(task["seek"]) * Clock.STEPS_PER_MINUTE,
			"call": s, "last": last, "bed": false, "heard": false})
	return true


static func on_minute(s: int) -> void:
	var st: OrdersState = OrdersState.of()
	if st.calls.is_empty() or not WorldState.combat.is_empty():
		return
	for c: Dictionary in st.calls.duplicate():
		if not _seek(c, s):
			st.calls.erase(c)


## false — больше не ищет: нашёл, не смог или вышел срок.
static func _seek(c: Dictionary, s: int) -> bool:
	var e: Dictionary = Timeline.events.get(str(c["id"]), {})
	var task: Dictionary = e.get("task", {})
	if task.is_empty() or s >= int(c["until"]) or not Rules.check(e["if"]):
		return false
	var who: String = str(task["by"])
	if not _able(who):
		return false
	if Seeker.found(who, Rules.NEAR_CELLS):
		_rouse()
		Timeline.fire(str(c["id"]), "")
		return false
	if s >= int(c["call"]):
		c["call"] = s + CALL_MINUTES * Clock.STEPS_PER_MINUTE
		_call(c, who, task["call"], s)
	if not bool(c["heard"]) and not Body.asleep() and Perception.can_see("noah", who):
		c["heard"] = true
	if Seeker.knows_where(who):
		c["last"] = [WorldState.noah_x, WorldState.noah_y] as Array[int]
	var step: Dictionary = Seeker.next_step(who, c["last"], bool(c["bed"]), str(task["zone"]), s)
	c["last"] = step["last"]
	c["bed"] = step["bed"]
	if (step["cell"] as Vector2i).x >= 0:
		Witnesses.walk_to(who, step["cell"], s)
	return true


static func _call(c: Dictionary, who: String, words: Array, s: int) -> void:
	var v: int = Rng.world_roll(who, s, "order_call", words.size())
	Perception.overhear([{"id": "order_%s_%d" % [c["id"], v], "who": who, "text": str(words[v]), "fact": "", "loud": true}])
	var far: int = Perception.HEAR_FRAGMENT + Perception.SHOUT
	if not Body.asleep() and Grid.metres(WorldState.person_cell(who), WorldState.noah_cell()) <= far:
		c["heard"] = true


## Спящего растолкают. Это не пробуждение: точка возврата не двигается.
static func _rouse() -> void:
	if Body.asleep():
		Body.wake("order")


## На ногах и не дерётся.
static func _able(who: String) -> bool:
	return Perception.present(who) and WorldState.npc_state(who, "awake") == 1 and not Perception._in_fight(who)


## Кто зовёт Ноя сейчас, если Ной это знает; пусто — никто.
static func caller() -> String:
	for c: Dictionary in OrdersState.of().calls:
		if bool(c["heard"]):
			return str((Timeline.events.get(str(c["id"]), {}) as Dictionary).get("task", {}).get("by", ""))
	return ""
