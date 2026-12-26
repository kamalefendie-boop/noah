class_name Troubles
extends RefCounted
## Беда сама приходит к Ною (решение автора 26.12.2026; #680). Драматург давит тем сильнее, чем Ной
## заметнее; эти события находят и тихого. Сюжета в них нет: люди подбираются по чертам.
##
## Данные — data/troubles.json, общие для арок; включает их файл арки <арка>/troubles.json: gap_hours — сколько
## часов отдыха между бедами, first_day — с какого дня, zone — где живут люди, которых можно брать, places —
## какая зона арки стоит за местом из сценария, fight — её бой с засадой, off — какие беды не нужны. Нет файла —
## выключено.
##
## Беда: time — час, cast — роли (черты, как в шаблонах Драматурга; nameless — только безымянный, asleep — можно
## спящего, friend — можно друга Ноя, boss — это главный, в другие роли его не берут), nodes — сценарий, начиная с
## «start», answers — кнопки Ноя. Шаг сценария — один из шести:
##   seek — человек ищет Ноя minutes минут: где его видят, где видел сам, где тот спит, потом обходит лагерь (bed —
##          только там, где спит, или где увидел сам); after — сколько минут сперва кричит на весь лагерь, а потом
##          идёт; with — кто идёт с ним, reach — с какого расстояния нашёл, quiet — без знака, run — бегом. Итог:
##          found или lost;
##   goto — человек идёт к другому (to) и возится у него linger минут, всего не дольше minutes; Ной видел — знает (saw).
##          Итог: then;
##   send — Ною велено за minutes минут прийти на место (to — places арки; ближе meters); with идут следом, отстав
##          на behind метров. Итог: came или late;
##   hold — Ной должен стоять рядом с человеком или на месте to (meters) minutes минут. Итог: stay или left;
##   wait — до часа «ЧЧ:ММ» или, если он пуст, minutes минут; mark — над кем знак. Итог: then;
##   do   — сразу then.
## says у шага — слова в его начале (loud — слышит весь лагерь), task — что Ною велено ({place} — место), rouse — кого поднять, stop — итог, которым шаг кончается раньше срока, как
## только выполнено условие. Итог — список веток, берётся первая подходящая: if — условия мира, times —
## который раз эта беда приходит (не меньше), then — последствия, says — слова, again — через сколько дней
## придут снова, go — следующий шаг (нет — беда кончилась). Кроме ролей в строках есть {boss} и {fight}.
## Кнопка answers: near — рядом с кем (или near_place — не дальше скольких метров от места шага), nodes — в каких
## шагах, if — условия, unseen — пока человек не видит, needs — что Ной знает или взял: heard — слышал (и в прошлой
## жизни), saw — видел сам (или уже умер так: died — причина), got и другое — то, что дала (gives) другая кнопка.
## Кто-то из нужных людей уснул, погиб или дерётся — беды нет.
##
## warn — друг Ноя чует беду заранее (решение автора 27.12.2026, #556): когда до неё не больше hours часов, друг
## (Relations.friend), который видит Ноя с meters метров, говорит одну из says. Раз на беду; нет беды — молчит.

const DATA: String = ArcData.TROUBLES
const ARC: String = "troubles.json"
const RESULTS: Dictionary = {"seek": ["found", "lost"], "goto": ["then"], "send": ["came", "late"],
		"hold": ["stay", "left"], "wait": ["then"], "do": ["then"]}
const NODE_KEYS: Array[String] = ["seek", "goto", "send", "hold", "wait", "do", "to", "with", "minutes", "after",
		"linger", "behind", "meters", "reach", "bed", "quiet", "run", "rouse", "stop", "mark", "says", "loud", "task",
		"found", "lost", "came", "late", "stay", "left", "then"]
const BRANCH_KEYS: Array[String] = ["if", "times", "then", "says", "again", "go"]
const SLOT_KEYS: Array[String] = ["traits", "not_traits", "if", "nameless", "asleep", "friend", "boss"]
const ANSWER_KEYS: Array[String] = ["id", "label", "near", "near_place", "nodes", "if", "unseen", "needs", "died",
		"gives", "then", "says", "go"]
## О Ное: guarded — рядом тот, кто им дорожит и заступится (спит — проснётся); has_wine — вино у него: в руках,
## в тайнике или брошено на землю.
const ABOUT_NOAH: Array[String] = ["guarded", "has_wine"]
const REACH: int = 2
const GUARD_METERS: int = 4
## На сколько метров дальше слышно того, кто зовёт на весь лагерь (after).
const SHOUT_METERS: int = 25
const WARN_KEYS: Array[String] = ["hours", "meters", "says"]
const ASKED: int = 4
## Сколько минут ждут, пока найдётся кому начать.
const TRY_MINUTES: int = 60
## Именной без Ноя не погибает — слёг на столько минут.
const LAID_UP_MINUTES: int = 360
## Сколько минут те, кто шёл за Ноем, бегут к начавшемуся бою.
const AID_MINUTES: int = 40
## Чужая кража, в которой обвинили Ноя (Thefts): такой вещи нет.
const FRAMED: String = "trouble"
const POISONED: String = "trouble_poison"

static var _on: bool = false
static var _arc: Dictionary = {}
static var _list: Dictionary = {}
static var _omen: Dictionary = {}


static func register_words() -> void:
	Rules.register_check_word("noah", _compile_noah, _check_noah)
	Rules.register_effect_word("fell", _compile_who, _do_fell)
	Rules.register_effect_word("accuse", _compile_two, _do_accuse)
	Rules.register_effect_word("acquit", _compile_two, _do_acquit)
	Rules.register_effect_word("feed_poison", _compile_poison, _do_poison)


static func enabled() -> bool:
	return _on


# --- данные ---------------------------------------------------------------------

static func load_arc(errors: Array[String]) -> void:
	_arc = ArcData._clean(ARC)
	_on = not _arc.is_empty()
	_list = {}
	_omen = {}
	if not _on:
		return
	if not ArcData.zones().has(str(_arc.get("zone", ""))):
		errors.append("%s — zone: место, где живут люди" % ARC)
	_omen = ArcData._clean(DATA).get("warn", {})
	if not _omen.is_empty():
		_keys(_omen, WARN_KEYS, "troubles.json — warn", errors)
		if int(_omen.get("hours", 0)) <= 0 or int(_omen.get("meters", 0)) <= 0 or (_omen.get("says", []) as Array).is_empty():
			errors.append("troubles.json — warn: нужны hours и meters больше нуля и says — варианты слов")
	var raw: Dictionary = ArcData._clean(DATA).get("troubles", {})
	for o: Variant in _arc.get("off", []):
		if not raw.has(o):
			errors.append("%s — off: нет беды «%s»" % [ARC, o])
	for place: Variant in _arc.get("places", {}):
		if not ArcData.zones().has(str(_arc["places"][place])):
			errors.append("%s — places.%s: нет такой зоны" % [ARC, place])
	var ids: Array = raw.keys()
	ids.sort()
	for id: String in ids:
		if not (_arc.get("off", []) as Array).has(id):
			_check(id, raw[id], errors)
			_list[id] = raw[id]


static func _check(id: String, t: Dictionary, errors: Array[String]) -> void:
	var at: String = "troubles.json: %s" % id
	if _minute_of(str(t.get("time", ""))) < 0:
		errors.append("%s — time: «ЧЧ:ММ»" % at)
	var codes: Array[String] = ArcData.npc_codes()
	var sample: Dictionary = {}
	var catalog: Dictionary = ArcData.traits_catalog().get("traits", {})
	for role: String in t.get("cast", {}):
		var slot: Dictionary = t["cast"][role]
		_keys(slot, SLOT_KEYS, "%s — cast.%s" % [at, role], errors)
		for tag: Variant in (slot.get("traits", []) as Array) + (slot.get("not_traits", []) as Array):
			if not catalog.has(tag):
				errors.append("%s — cast.%s: нет черты «%s»" % [at, role, tag])
		sample[role] = codes[sample.size() % codes.size()]
	var roles: Array = sample.keys()
	sample = _names(sample)
	if str(sample["boss"]) == "":
		sample["boss"] = codes[0]
	var nodes: Dictionary = t.get("nodes", {})
	if not nodes.has("start"):
		errors.append("%s — nodes: нужен шаг start" % at)
	for name: String in nodes:
		var n: Dictionary = nodes[name]
		var where: String = "%s — %s" % [at, name]
		_keys(n, NODE_KEYS, where, errors)
		var kind: String = _kind(n)
		if kind == "":
			errors.append("%s — нужно одно из: %s" % [where, ", ".join(RESULTS.keys())])
			continue
		for role: Variant in [n.get("seek"), n.get("goto"), n.get("send"), n.get("hold"), n.get("mark"),
				n.get("to") if kind == "goto" else null] + (n.get("with", []) as Array) + (n.get("rouse", []) as Array):
			if role != null and not roles.has(role):
				errors.append("%s — нет роли «%s»" % [where, role])
		if (kind == "send" or kind == "hold" and n.has("to")) and _place(str(n.get("to", ""))).x < 0:
			errors.append("%s — to: у арки нет места «%s» (%s → places)" % [where, n.get("to", ""), ARC])
		if kind == "wait" and _minute_of(str(n["wait"])) < 0 and not (str(n["wait"]) == "" and n.has("minutes")):
			errors.append("%s — wait: «ЧЧ:ММ»" % where)
		_check_says(n, sample, where, errors)
		for key: String in (RESULTS[kind] as Array) + ["stop"]:
			for b: Dictionary in n.get(key, []):
				_check_branch(b, nodes, sample, "%s.%s" % [where, key], errors)
	for a: Dictionary in t.get("answers", []):
		var here: String = "%s — answers.%s" % [at, a.get("id", "")]
		_keys(a, ANSWER_KEYS, here, errors)
		if not sample.has(a.get("near", "")) and not a.has("near_place") or str(a.get("label", "")) == "":
			errors.append("%s — нужны near (роль) или near_place (метры) и label" % here)
		for name: Variant in a.get("nodes", []):
			if not nodes.has(name):
				errors.append("%s — нет шага «%s»" % [here, name])
		_check_branch({"if": a.get("if", []), "then": a.get("then", []), "says": a.get("says", []), "go": a.get("go", "")}, nodes, sample, here, errors)


static func _check_branch(b: Dictionary, nodes: Dictionary, sample: Dictionary, at: String, errors: Array[String]) -> void:
	_keys(b, BRANCH_KEYS, at, errors)
	Drama._bind(b.get("if", []), sample, false, at + " — if", errors)
	Drama._bind(b.get("then", []), sample, true, at + " — then", errors)
	_check_says(b, sample, at, errors)
	if str(b.get("go", "")) != "" and not nodes.has(b["go"]):
		errors.append("%s — go: нет шага «%s»" % [at, b["go"]])


static func _check_says(d: Dictionary, sample: Dictionary, at: String, errors: Array[String]) -> void:
	for variant: Array in d.get("says", []):
		for line: Dictionary in variant:
			if not sample.has(line.get("who", "")) or str(line.get("text", "")) == "":
				errors.append("%s — says: [[{who: роль, text}], …] — варианты слов" % at)


## Роли и то, что в строках есть всегда: главный и бой арки.
static func _names(cast: Dictionary) -> Dictionary:
	return cast.merged({"boss": Witnesses.report_to(), "fight": str(_arc.get("fight", ""))})


## Клетка места арки; нет такого — x < 0.
static func _place(place: String) -> Vector2i:
	var cells: Array = Schedules.spots.get(str((_arc.get("places", {}) as Dictionary).get(place, "")), [])
	return cells[0] if not cells.is_empty() else Vector2i(-1, -1)


static func _keys(d: Dictionary, known: Array[String], at: String, errors: Array[String]) -> void:
	for k: Variant in d:
		if not known.has(str(k)):
			errors.append("%s — неизвестное поле «%s»" % [at, k])


static func _kind(n: Dictionary) -> String:
	for k: String in RESULTS:
		if n.has(k):
			return k
	return ""


static func _minute_of(clock: String) -> int:
	var p: PackedStringArray = clock.split(":")
	if p.size() != 2 or not p[0].is_valid_int() or not p[1].is_valid_int() or p[0].to_int() > 23 or p[1].to_int() > 59:
		return -1
	return p[0].to_int() * 60 + p[1].to_int()


# --- ход ----------------------------------------------------------------------------

## Состояние без бед, которых в данных уже нет (старое сохранение).
static func _now() -> TroublesState:
	var st: TroublesState = TroublesState.of()
	if st.id != "" and not _list.has(st.id):
		st.clear_now()
	if not _list.has(st.next_id):
		st.next_id = ""
	return st


## Пока Ной стоит, где велено, с него не спускают глаз.
static func on_step(_s: int) -> void:
	var st: TroublesState = _now()
	if not _on or st.id == "":
		return
	var n: Dictionary = _list[st.id]["nodes"][st.node]
	if n.has("hold") and not n.has("to") and _up(str(st.cast[n["hold"]])):
		var npc: Dictionary = WorldState.npcs[str(st.cast[n["hold"]])]
		if (npc["path"] as Array).is_empty():
			npc["dir"] = Rules.dir_towards(Vector2i(int(npc["x"]), int(npc["y"])), WorldState.noah_cell())


## В снимки точек возврата беды не попадают: их собирают на зерне 0, и у всех игр порядок был бы один, а Ной
## просыпался бы посреди чужого приказа (#686).
static func on_minute(s: int) -> void:
	if not _on or RunState.building or RunState.no_noah or not WorldState.combat.is_empty() or WorldState.noah_frozen() or DeathMark.pending():
		return
	var st: TroublesState = _now()
	if st.id != "":
		_run(st, s)
		return
	if st.next_id == "":
		_plan(st, s)
	if st.next_id != "" and s >= st.next_at:
		_begin(st, s)
	elif st.next_id != "" and not st.warned:
		_warn(st, s)


## До беды недолго, а рядом друг: предупредит. Следующей в этой жизни — другими словами.
static func _warn(st: TroublesState, s: int) -> void:
	if _omen.is_empty() or Body.asleep() or st.next_at - s > int(_omen["hours"]) * Clock.STEPS_PER_HOUR:
		return
	for code: String in ArcData.npc_codes():
		if not Relations.friend(code) or not _up(code) or not Perception.can_see(code, "noah") \
				or Grid.metres(WorldState.person_cell(code), WorldState.noah_cell()) > int(_omen["meters"]):
			continue
		st.warned = true
		var said: Array = _omen["says"]
		var before: int = 0
		for id: Variant in st.times:
			before += int(st.times[id])
		var v: int = (_roll("trouble_warn", "trouble_says", said.size()) + before) % said.size()
		Perception.overhear([{"id": "trouble_warn_%d_%d" % [before, v], "who": code, "text": str(said[v]), "fact": ""}])
		return


## Что придёт следующим: сперва те, кто обещал вернуться, потом то, чего ещё не было, — по броску мира.
static func _plan(st: TroublesState, s: int) -> void:
	while not st.again.is_empty() and not _list.has(st.again[0]["id"]):
		st.again.remove_at(0)
	if not st.again.is_empty():
		st.next_id = str(st.again[0]["id"])
		st.next_at = maxi(int(st.again[0]["at"]), s)
		return
	if st.free == 0:
		st.free = maxi(s, (int(_arc.get("first_day", 1)) - 1) * Clock.STEPS_PER_DAY)
	var order: Array = []
	for id: String in _list:
		if not _cast(id, false).is_empty():
			order.append([int(st.times.get(id, 0)) + int(st.missed.get(id, 0)), _roll(id, "trouble", 1000000), id])
	if order.is_empty():
		return
	order.sort()
	st.next_id = str(order[0][2])
	st.next_at = _next(str(_list[st.next_id]["time"]), maxi(s, st.free))


## Бросок, который весь этот проход игры один и тот же, а в новой игре другой: в следующей жизни придут те же люди
## в тот же час.
static func _roll(what: String, why: String, count: int) -> int:
	return Rng.world_roll(what, Head.playthrough_seed, why, count)


## Ближайший шаг с этим часом, не раньше from.
static func _next(clock: String, from: int) -> int:
	var at: int = from / Clock.STEPS_PER_DAY * Clock.STEPS_PER_DAY + _minute_of(clock) * Clock.STEPS_PER_MINUTE
	return at if at >= from else at + Clock.STEPS_PER_DAY


static func _begin(st: TroublesState, s: int) -> void:
	var back: Dictionary = st.again[0] if not st.again.is_empty() and str(st.again[0]["id"]) == st.next_id else {}
	var cast: Dictionary = _cast(st.next_id, true, back.get("cast", {}))
	if cast.is_empty():
		if s < st.next_at + TRY_MINUTES * Clock.STEPS_PER_MINUTE:
			return  # подождём: кто-то проснётся или вернётся
		if back.is_empty():
			st.missed[st.next_id] = int(st.missed.get(st.next_id, 0)) + 1
		else:
			st.again.remove_at(0)
		st.next_id = ""
		st.warned = false
		return
	if not back.is_empty():
		st.again.remove_at(0)
	st.clear_now()
	st.warned = false
	st.id = st.next_id
	st.cast = cast
	st.next_id = ""
	st.times[st.id] = int(st.times.get(st.id, 0)) + 1
	Trace.write("search", [str(st.cast.values()[0]), "trouble_" + st.id])
	_enter(st, "start", s)


## Кто сыграет беду: {роль: код}; пусто — некому. now — прямо сейчас, иначе — есть ли такие люди вообще;
## same — те же люди, что в прошлый раз.
static func _cast(id: String, now: bool, same: Dictionary = {}) -> Dictionary:
	var cast: Dictionary = {}
	return cast if _fill(id, (_list[id]["cast"] as Dictionary).keys(), 0, cast, now, same) else {}


static func _fill(id: String, roles: Array, i: int, cast: Dictionary, now: bool, same: Dictionary) -> bool:
	if i >= roles.size():
		return true
	var role: String = str(roles[i])
	var slot: Dictionary = _list[id]["cast"][role]
	var order: Array = []
	for code: String in ArcData.npc_codes():
		if not cast.values().has(code) and (same.is_empty() or str(same[role]) == code) and _fits(slot, code) \
				and (not now or _ready(slot, code)):
			order.append([_roll(code, "trouble:%s:%s" % [id, role], 1000000), code])
	order.sort()
	for item: Array in order:
		cast[role] = str(item[1])
		if _fill(id, roles, i + 1, cast, now, same):
			return true
		cast.erase(role)
	return false


## Подходит по чертам и в лагере.
static func _fits(slot: Dictionary, code: String) -> bool:
	if str(WorldState.npcs[code]["out"]) != "" or (code == Witnesses.report_to()) != bool(slot.get("boss", false)) \
			or bool(slot.get("nameless", false)) and str((ArcData.npcs()[code] as Dictionary).get("nameless", "")) == "":
		return false
	var has: Array[String] = Faces.traits_of(Faces.subject_of(code))
	return (slot.get("traits", []) as Array).all(func(tag: Variant) -> bool: return has.has(str(tag))) \
			and not (slot.get("not_traits", []) as Array).any(func(tag: Variant) -> bool: return has.has(str(tag)))


## Может сейчас: на месте, не друг Ною и не боится его.
static func _ready(slot: Dictionary, code: String) -> bool:
	return Rules.in_zone(WorldState.person_cell(code), str(_arc["zone"])) \
			and (_up(code) or bool(slot.get("asleep", false)) and _laid(code)) \
			and (bool(slot.get("friend", false)) or not Relations.friend(code) and not Relations.avoids(code)) \
			and Drama._true(slot.get("if", []), {"self": code})


## Спит сам, а не свалился.
static func _laid(code: String) -> bool:
	var n: Dictionary = WorldState.npcs[code]
	return str(n["out"]) == "" and str(n["activity"]) == "sleep" and int(n["knocked_until"]) == 0


static func _up(code: String) -> bool:
	return Perception.present(code) and WorldState.npc_state(code, "awake") == 1 and not Perception._in_fight(code)


static func _enter(st: TroublesState, name: String, s: int) -> void:
	st.node = name
	st.last = TroublesState.NOWHERE.duplicate()
	st.bed = false
	var n: Dictionary = _list[st.id]["nodes"][name]
	var kind: String = _kind(n)
	for role: Variant in n.get("rouse", []):
		if _laid(str(st.cast[role])):
			WorldState.set_npc_state(str(st.cast[role]), "awake", 1)
			_stand(str(st.cast[role]), s)
	st.until = s + int(n.get("minutes", 0)) * Clock.STEPS_PER_MINUTE
	match kind:
		"hold", "send":
			var c: Vector2i = _place(str(n["to"])) if n.has("to") else WorldState.person_cell(str(st.cast[n["hold"]]))
			st.spot = [c.x, c.y]
		"wait":
			if str(n["wait"]) != "":
				st.until = _next(str(n["wait"]), s + 1)
	_say(st, n, name, SHOUT_METERS if n.has("after") or n.has("loud") else 0)
	if n.has("task") and not RunState.building and not RunState.simulating:
		Head.noah_thought.emit("warned", task() + ".")
	if kind == "do":
		_resolve(st, n.get("then", []), name, s)


static func _run(st: TroublesState, s: int) -> void:
	var n: Dictionary = _list[st.id]["nodes"][st.node]
	var kind: String = _kind(n)
	for b: Dictionary in n.get("stop", []):
		if Drama._true(b.get("if", []), _names(st.cast)):
			_play(st, b, st.node + "_stop", s)
			return
	if (["seek", "goto"].has(kind) or kind == "hold" and not n.has("to")) and not _up(str(st.cast[n[kind]])):
		_finish(st, s)
		return
	var spot: Vector2i = Vector2i(st.spot[0], st.spot[1])
	match kind:
		"seek":
			_seek(st, n, s)
		"hold":
			if not n.has("to"):
				Witnesses.walk_to(str(st.cast[n["hold"]]), spot, s)
			if Body.asleep() or Grid.metres(WorldState.noah_cell(), spot) > int(n.get("meters", REACH)):
				_resolve(st, n.get("left", []), "left", s)
			elif s >= st.until:
				_resolve(st, n.get("stay", []), "stay", s)
		"goto":
			_visit(st, n, s)
		"send":
			_follow(st, n, s)
			if not Body.asleep() and Grid.metres(WorldState.noah_cell(), spot) <= int(n.get("meters", REACH)):
				_resolve(st, n.get("came", []), "came", s)
			elif s >= st.until:
				_resolve(st, n.get("late", []), "late", s)
		"wait":
			if s >= st.until:
				_resolve(st, n.get("then", []), "then", s)


## Пришёл к другому и возится у него. Ной видит их рядом — знает, что было.
static func _visit(st: TroublesState, n: Dictionary, s: int) -> void:
	var who: String = str(st.cast[n["goto"]])
	var goal: Vector2i = WorldState.person_cell(str(st.cast[n["to"]]))
	var there: bool = Grid.metres(WorldState.person_cell(who), goal) <= REACH
	if there and not st.bed:
		st.bed = true  # дошёл
		st.until = s + int(n.get("linger", 0)) * Clock.STEPS_PER_MINUTE
	if there and not Body.asleep() and Perception.can_see("noah", who) and not st.marks.has("saw"):
		st.marks.append("saw")
	if s >= st.until:
		_resolve(st, n.get("then", []), "then", s)
		return
	Witnesses.walk_to(who, goal, s)


## Идут следом за Ноем, но не рядом.
static func _follow(st: TroublesState, n: Dictionary, s: int) -> void:
	for role: Variant in n.get("with", []):
		var who: String = str(st.cast[role])
		if _up(who):
			var far: bool = Grid.metres(WorldState.person_cell(who), WorldState.noah_cell()) > int(n["behind"])
			Witnesses.walk_to(who, WorldState.noah_cell() if far else WorldState.person_cell(who), s)


static func _seek(st: TroublesState, n: Dictionary, s: int) -> void:
	var who: String = str(st.cast[n["seek"]])
	var at: Vector2i = WorldState.person_cell(who)
	var noah: Vector2i = WorldState.noah_cell()
	var near: int = Grid.metres(at, noah)
	if not bool(n.get("quiet", false)) and (st.heard or Perception.can_see("noah", who)):
		_notice(st)
	if Perception.can_see(who, "noah") or not bool(n.get("bed", false)) and _pointed(who):
		st.last = [noah.x, noah.y]
	var party: Array = ([n["seek"]] + (n.get("with", []) as Array)).map(func(role: String) -> String: return str(st.cast[role]))
	party = party.filter(_up)
	if s < st.until - (int(n["minutes"]) - int(n.get("after", 0))) * Clock.STEPS_PER_MINUTE:
		for code: String in party:
			_stand(code, s)
		return
	if near <= int(n.get("reach", REACH)) and (Perception.can_see(who, "noah") or near <= 1 and not WorldState.hidden):
		_resolve(st, n.get("found", []), "found", s)
		return
	if s >= st.until:
		_resolve(st, n.get("lost", []), "lost", s)
		return
	var goal: Vector2i = Vector2i(-1, -1)
	if st.last != TroublesState.NOWHERE:
		goal = Vector2i(st.last[0], st.last[1])
		if Grid.metres(at, goal) <= 1:
			st.last = TroublesState.NOWHERE.duplicate()
	elif not st.bed or bool(n.get("bed", false)):
		goal = Hunts._bed_spot(who)
		st.bed = Grid.metres(at, goal) <= 1
	else:
		goal = _corner(who, s)  # там нет — обходит лагерь
		st.last = [goal.x, goal.y]
	if goal.x >= 0:
		for code: String in party:
			Witnesses.walk_to(code, goal, s)
			if bool(n.get("run", false)):
				WorldState.npcs[code]["gait"] = "run"


## Стоит, где стоит: распорядок не уводит и не укладывает спать.
static func _stand(code: String, s: int) -> void:
	Witnesses.walk_to(code, WorldState.person_cell(code), s)


## Куда заглянуть дальше: люди помнят, в какой стороне видели Ноя, — одно из ASKED мест ближе всего к нему. Ной
## спрятался — никто не знает: любое место лагеря.
static func _corner(who: String, s: int) -> Vector2i:
	var places: Array = []
	for z: String in Schedules.spots:
		var spots: Array = Schedules.spots[z]
		if not spots.is_empty() and Rules.in_zone(spots[0], str(_arc["zone"])):
			places.append([0 if WorldState.hidden else Grid.metres(spots[0], WorldState.noah_cell()), z])
	places.sort()
	var count: int = places.size() if WorldState.hidden else mini(ASKED, places.size())
	return Schedules.spots[places[Rng.world_roll(who, s, "trouble_look", count)][1]][0]


## Кто-то видит Ноя и покажет, где он: не друг и не тот, кто его боится.
static func _pointed(who: String) -> bool:
	for code: String in ArcData.npc_codes():
		if code != who and Perception.present(code) and not Relations.friend(code) and not Relations.avoids(code) \
				and Perception.can_see(code, "noah"):
			return true
	return false


## Ной понял, что идут к нему.
static func _notice(st: TroublesState) -> void:
	if st.seen or Body.asleep():
		return
	st.seen = true
	Errands.stop_auto("noticed")
	if not RunState.building and not RunState.simulating:
		Head.noah_thought.emit("warned", str(ArcData._clean(DATA).get("thought", "")))


## Итог шага: первая подходящая ветка.
static func _resolve(st: TroublesState, branches: Array, key: String, s: int) -> void:
	for i: int in branches.size():
		var b: Dictionary = branches[i]
		if int(b.get("times", 0)) > int(st.times[st.id]) or not Drama._true(b.get("if", []), _names(st.cast)):
			continue
		_play(st, b, "%s_%s_%d" % [st.node, key, i], s)
		return
	_finish(st, s)


static func _play(st: TroublesState, b: Dictionary, key: String, s: int) -> void:
	_say(st, b, key)
	var wounds: int = WorldState.noah_wounds
	var errors: Array[String] = []
	var effects: Array[Dictionary] = Drama._bind(b.get("then", []), _names(st.cast), true, "", errors)
	Rules.apply(effects)
	if WorldState.noah_wounds > wounds and not DeathMark.pending():
		st.hurt = true
		for e: Dictionary in effects:
			if str(e["k"]) == "wound":
				Growth.survived(str(e["by"]), "combat")  # та же рука, что убивала, а Ной жив
	if DeathMark.pending():
		return
	if b.has("again"):
		var day: int = s + int(b["again"]) * Clock.STEPS_PER_DAY
		st.again.append({"at": _next(str(_list[st.id]["time"]), day - Clock.STEPS_PER_HOUR * 6), "id": st.id,
				"cast": st.cast.duplicate()})
	var go: String = str(b.get("go", ""))
	if go != "":
		_enter(st, go, s)
	else:
		_finish(st, s)


## Всё, люди идут по своим делам. Ной цел, а эти люди его уже убивали — обошёл.
static func _finish(st: TroublesState, s: int) -> void:
	var fight: bool = not WorldState.combat.is_empty() or not WorldState.quiet_combat.is_empty()
	if fight:
		for role: Variant in (_list[st.id]["nodes"][st.node] as Dictionary).get("with", []):
			_aid(str(st.cast[role]), s)
	for code: Variant in st.cast.values() if not fight else []:
		var n: Dictionary = WorldState.npcs[str(code)]
		if not (n["goto"] as Array).is_empty() and str(n["out"]) == "":
			n["goto"] = []
			n["entry"] = -3
			n["gait"] = "walk"
	if not st.hurt:
		for d: Dictionary in Head.deaths:
			if str(d["cause"]).begins_with("trouble_") and st.cast.values().has(Head.death_by_of(d)):
				Growth.dodged_pair(Head.death_way_of(d), Head.death_by_of(d))
	Trace.write("search", [str(st.cast.values()[0]), "trouble_end"])
	st.clear_now()
	st.free = s + int(_arc.get("gap_hours", 12)) * Clock.STEPS_PER_HOUR


## Шёл за Ноем, а впереди начался бой: бежит туда.
static func _aid(who: String, s: int) -> void:
	if not _up(who):
		return
	Witnesses.walk_to(who, WorldState.noah_cell(), s)
	WorldState.npcs[who]["goto"][2] = s + AID_MINUTES * Clock.STEPS_PER_MINUTE
	WorldState.npcs[who]["gait"] = "run"


## Слова: вариант по броску мира, в следующий раз — другой; {роль} в словах — имя человека.
static func _say(st: TroublesState, d: Dictionary, key: String, louder: int = 0) -> void:
	var variants: Array = d.get("says", [])
	if variants.is_empty():
		return
	var prefix: String = "trouble_%s_%s" % [st.id, key]
	var v: int = (_roll(prefix, "trouble_says", variants.size()) + int(st.times[st.id])) % variants.size()
	var names: Dictionary = {}
	for role: Variant in st.cast:
		names[role] = ArcData.npc_name(str(st.cast[role]))
	var lines: Array = []
	for line: Dictionary in variants[v]:
		lines.append({"id": "%s_%d_%d" % [prefix, v, lines.size()], "who": str(st.cast[line["who"]]),
				"text": str(line["text"]).format(names), "fact": ""})
	Perception.overhear(lines, louder)
	for line: Dictionary in lines:
		var far: int = Grid.metres(WorldState.person_cell(line["who"]), WorldState.noah_cell())
		st.heard = st.heard or not Body.asleep() and far <= Perception.HEAR_FRAGMENT + louder


# --- Ной -------------------------------------------------------------------------------

## Над кем знак: идёт к Ною или не спускает с него глаз.
static func marked() -> String:
	var st: TroublesState = _now()
	if st.id == "" or not _on:
		return ""
	var n: Dictionary = _list[st.id]["nodes"][st.node]
	var role: String = str(n.get("mark", "" if bool(n.get("quiet", false)) else n.get("seek", n.get("hold", ""))))
	return str(st.cast.get(role, ""))


## Что Ною велено сейчас — для строки поручения; пусто — ничего.
static func task() -> String:
	var st: TroublesState = _now()
	if not _on or st.id == "":
		return ""
	var n: Dictionary = _list[st.id]["nodes"][st.node]
	return str(n.get("task", "")).format({"place": str((ArcData.zones().get(place_zone(), {}) as Dictionary).get("label", ""))})


## Зона, куда Ною велено прийти; пусто — никуда.
static func place_zone() -> String:
	var st: TroublesState = _now()
	if not _on or st.id == "":
		return ""
	var n: Dictionary = _list[st.id]["nodes"][st.node]
	return str(_arc["places"][n["to"]]) if ["send", "hold"].has(_kind(n)) and n.has("to") else ""


## Куда велели идти, туда и можно: все места на этой клетке.
static func pass_zones() -> Array:
	if place_zone() == "":
		return []
	var spot: Vector2i = _place(str(_list[TroublesState.of().id]["nodes"][TroublesState.of().node]["to"]))
	return ArcData.zones().keys().filter(func(z: String) -> bool: return Rules.in_zone(spot, z))


static func builtin_actions(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: Dictionary in _answers(cell):
		out.append({"id": "b:trouble:" + str(a["id"]), "rank": 0, "label": str(a["label"]) if not a.has("near")
				else "%s: %s" % [a["label"], ArcData.npc_name(str(_names(TroublesState.of().cast)[a["near"]]))]})
	return out


static func _answers(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var st: TroublesState = _now()
	if not _on or st.id == "":
		return out
	for a: Dictionary in _list[st.id].get("answers", []):
		if (a["nodes"] as Array).has(st.node) and _close(st, a, cell) and Drama._true(a.get("if", []), _names(st.cast)) \
				and (a.get("needs", []) as Array).all(func(what: String) -> bool: return _has(st, a, what)) \
				and not st.marks.has(str(a.get("gives", ""))):
			out.append(a)
	return out


static func _close(st: TroublesState, a: Dictionary, cell: Vector2i) -> bool:
	if a.has("near_place"):
		return Grid.metres(cell, Vector2i(st.spot[0], st.spot[1])) <= int(a["near_place"])
	var who: String = str(_names(st.cast)[a["near"]])
	if who == "" or not Perception.present(who) and not bool(a.get("unseen", false)) \
			or str(WorldState.npcs[who]["out"]) != "" or Grid.metres(cell, WorldState.person_cell(who)) > 1:
		return false
	return not bool(a.get("unseen", false)) or not Perception.can_see(who, "noah")


static func _has(st: TroublesState, a: Dictionary, what: String) -> bool:
	match what:
		"heard":
			return st.heard or _remembers(st.id)
		"saw":
			return st.marks.has("saw") or Head.deaths.any(func(d: Dictionary) -> bool:
				return str(d["cause"]) == str(a.get("died", "-")) and st.cast.values().has(Head.death_by_of(d)))
	return st.marks.has(what)


## Слышал в прошлой жизни.
static func _remembers(id: String) -> bool:
	return Head.fragments.keys().any(func(k: String) -> bool: return k.begins_with("trouble_%s_" % id))


static func answer(id: String) -> void:
	var st: TroublesState = TroublesState.of()
	for a: Dictionary in _answers(WorldState.noah_cell()):
		if str(a["id"]) != id:
			continue
		if a.has("near"):
			Rescues.note_acted(str(_names(st.cast)[a["near"]]))
		var needs: Array = a.get("needs", [])
		if needs.has("heard") and not st.heard or needs.has("saw") and not st.marks.has("saw"):
			WorldState.witchcraft += 1  # говорит о том, чего в этой жизни не слышал и не видел
		if a.has("gives"):
			st.marks.append(str(a["gives"]))
		else:
			_play(st, a, "answer_" + id, WorldState.step)
		return


# --- слова языка мира ----------------------------------------------------------------------

static func _compile_noah(_kind_: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	if not ABOUT_NOAH.has(arg):
		errors.append("%s — noah: %s" % [at, ", ".join(ABOUT_NOAH)])
		return {}
	return {"k": "noah", "what": arg}


static func _check_noah(c: Dictionary) -> bool:
	if str(c["what"]) == "has_wine":
		return _wine_away()
	for code: String in ArcData.npc_codes():
		if str(WorldState.npcs[code]["out"]) == "" and Relations.friend(code) \
				and Grid.metres(WorldState.noah_cell(), WorldState.person_cell(code)) <= GUARD_METERS:
			return true
	return false


static func _wine_away() -> bool:
	for it: String in Catches._bribe_items.get(Catches.snitch_bribe, []):
		if WorldState.has_item(it) or WorldState.ground.any(func(g: Array) -> bool: return str(g[2]) == it) \
				or WorldState.stashes.values().any(func(l: Array) -> bool: return l.has(it)):
			return true
	return false


static func _compile_who(kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	if not ArcData.npcs().has(arg):
		errors.append("%s — %s: нет человека «%s»" % [at, kind, arg])
		return {}
	return {"k": kind, "who": arg}


static func _compile_two(kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var p: PackedStringArray = arg.split(",")
	if p.size() != 2 or not ArcData.npcs().has(p[0]) or not ArcData.npcs().has(p[1]):
		errors.append("%s — нужно «%s:вор,хозяин»" % [at, kind])
		return {}
	return {"k": kind, "thief": p[0], "owner": p[1]}


static func _compile_poison(kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	var p: PackedStringArray = arg.split(",")
	if p.size() != 2 or not ArcData.npcs().has(p[0]) or not p[1].is_valid_int() or p[1].to_int() < 1:
		errors.append("%s — нужно «%s:кто сыпал,часы»" % [at, kind])
		return {}
	return {"k": kind, "who": p[0], "hours": p[1].to_int()}


## Погиб без Ноя. Именной — слёг: сюжет арки на нём не рвётся.
static func _do_fell(e: Dictionary) -> void:
	var who: String = str(e["who"])
	var named: bool = str((ArcData.npcs()[who] as Dictionary).get("nameless", "")) == ""
	var errors: Array[String] = []
	Rules.apply(Rules.compile_effects(["knock_out:%s,%d" % [who, LAID_UP_MINUTES] if named else "out:%s=dead" % who], "fell", errors))


## Вор показал на Ноя, и ему поверили: главный посылает за Ноем, как за настоящего вора (Hunts).
static func _do_accuse(e: Dictionary) -> void:
	Thefts.stolen(FRAMED, [str(e["thief"]), str(e["owner"])] as Array[String])
	Hunts.order(Witnesses.report_to(), Hunts.THEFT, str(e["thief"]), WorldState.step)


## Нашёлся настоящий вор: этой кражи за Ноем больше нет, а о ней узнает лагерь.
static func _do_acquit(e: Dictionary) -> void:
	while FacesState.of().thefts.any(func(d: Dictionary) -> bool: return str(d["item"]) == FRAMED):
		Thefts.punished_with(FRAMED)
	Relations.shift(str(e["owner"]), str(e["thief"]), "trust", -2)


## Ной съел чужой яд.
static func _do_poison(e: Dictionary) -> void:
	WorldState.poison(Growth.poison_hours(int(e["hours"])), POISONED, str(e["who"]))
