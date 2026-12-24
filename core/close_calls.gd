class_name CloseCalls
extends RefCounted
## Обошёл свою смерть (решение автора 24.12.2026, #562): угроза, от которой Ной уже умирал (пара «способ +
## исполнитель», Head.deaths), снова рядом, а он спрятался, ушёл или отговорился — то же очко, что за
## пережитую угрозу, одно на пару за арку (Growth.dodged_pair). Без «рядом» очка нет: не ходить туда
## вовсе — не поступок, иначе очко давала бы любая смерть (каркас, раздел 7).
##
## Рядом — раз в игровую минуту, по миру:
##   место    — событие, которое калечит, убивает или начинает бой: всё, кроме места Ноя, уже сошлось, а
##              сам он не дальше near метров от этого места (или в нём, но его спасает укрытие, спутник);
##   ловец    — человек рядом и взялся бы за Ноя, если бы разглядел (или уже присматривается, гонится): тот,
##              кто убивал, или любой, чья поимка сейчас кончится той же смертью (изгоя ведут на ту же петлю);
##   засада   — враг затихшего боя, который Ноя не заметил.
## Ушёл заранее — тоже ушёл: был у опасного места не раньше чем left_minutes назад, а когда беда пришла,
## его там уже нет. Началось — Head.close_calls; кончилось (clear_minutes подряд не рядом, порог дальше —
## far) или Ной пересидел hold_minutes — обошёл. Поймали или ранили за это время — не обошёл. Ловца и
## засаду Ной должен был увидеть (или его заметили), иначе очко пришло бы ни за что.
##   донос    — приходит сам, где бы Ной ни был, поэтому «рядом» здесь ни при чём: прошёл час той смерти,
##              доносчики из неё не донесли, а Ной в этой жизни кого-то из них уговорил или остановил.
## Мир не меняется, только голова.

## Числа — data/tuning.json (threat_*).
static var NEAR: int
static var FAR: int
static var CLEAR_MINUTES: int
static var HOLD_MINUTES: int
## За сколько минут до события со временем (at) его место уже опасно.
static var LEAD_MINUTES: int
## Сколько минут назад Ной ещё мог быть у опасного места, чтобы это был уход, а не «я там и не был».
static var LEFT_MINUTES: int

## Запись Head.close_calls: at — с какого шага угроза рядом (-1 — не рядом), wounds — сколько тогда было ран,
## off — сколько минут её уже нет, seen — Ной о ней знает, away — из какого места (код события) ушёл до неё,
## was — у каких опасных мест недавно был: код события -> шаг.
const IDLE: Dictionary = {"at": -1, "wounds": 0, "off": 0, "seen": false, "away": "", "was": {}}

## Опасные места из событий арки: [{id, at, once, conds, hits: [«способ|исполнитель»], foes: [исполнитель]}].
static var _spots: Array[Dictionary] = []


## peace:кто — последствие «разошлись без крови»: человек уже готов был напасть, а Ной его остановил.
## Ставит автор разговора или события там, где другой ответ кончился бы побоями (#562).
static func register_words() -> void:
	Rules.register_effect_word("peace", _compile_peace, func(e: Dictionary) -> void: Growth.parted(str(e["who"])))


static func _compile_peace(_kind: String, arg: String, at: String, errors: Array[String]) -> Dictionary:
	if not ArcData.npcs().has(arg):
		errors.append("%s — нужно «peace:кто», нет такого человека «%s»" % [at, arg])
		return {}
	return {"k": "peace", "who": arg}


static func load_arc(_errors: Array[String]) -> void:
	_spots = []
	var ids: Array = Timeline.events.keys()
	ids.sort()
	for id: Variant in ids:
		var e: Dictionary = Timeline.events[id]
		if (e["when"] as Array).is_empty() and int(e["at"]) < 0:
			continue  # срабатывает только по чужому слову (event:) — своего места у него нет
		var branches: Array = [{"if": e["if"], "then": e["then"]}]
		branches.append_array(e["else_if"])
		for b: Dictionary in branches:
			var conds: Array = (e["when"] as Array) + (b["if"] as Array)
			var found: Dictionary = strikes(b["then"])
			if _needs_place(conds) and not ((found["hits"] as Array).is_empty() and (found["foes"] as Array).is_empty()):
				_spots.append({"id": str(id), "at": int(e["at"]), "once": bool(e["once"]), "conds": conds,
						"hits": found["hits"], "foes": found["foes"]})


## Чем последствия бьют Ноя, вместе с событиями, которые они зовут: hits — «способ|исполнитель» ран и
## смертей, foes — враги боёв, которые они начинают.
static func strikes(effects: Array, seen: Array[String] = []) -> Dictionary:
	var hits: Array[String] = []
	var foes: Array[String] = []
	for e: Dictionary in effects:
		match str(e["k"]):
			"die", "wound":
				var by: String = str(e.get("by", ""))
				if by == "":
					by = ArcData.death_killer(str(e["cause"]))
				hits.append("%s|%s" % [ArcData.death_way(str(e["cause"])), by])
			"start_combat":
				for u: Variant in (Combat.combats.get(str(e["id"]), {}) as Dictionary).get("units", []):
					if str((u as Dictionary).get("side", "")) != Combat.OURS:
						foes.append(_code(u))
			"event", "event_in":
				var id: String = str(e["id"])
				if seen.has(id) or not Timeline.events.has(id):
					continue
				seen.append(id)
				var ev: Dictionary = Timeline.events[id]
				var lists: Array = [ev["then"], ev["else"]]
				for b: Dictionary in ev["else_if"]:
					lists.append(b["then"])
				for l: Array in lists:
					var inner: Dictionary = strikes(l, seen)
					hits.append_array(inner["hits"])
					foes.append_array(inner["foes"])
	return {"hits": hits, "foes": foes}


## Последствия ранят или убьют Ноя либо втянут его в бой (для тестов и проверок данных).
static func harms(effects: Array) -> bool:
	var found: Dictionary = strikes(effects)
	return not (found["hits"] as Array).is_empty() or not (found["foes"] as Array).is_empty()


## Раз в игровую минуту (Systems). Пока Ной спит, беда может прийти и уйти; что обошёл её, он поймёт,
## проснувшись.
static func on_minute(s: int) -> void:
	if not Growth.counts():
		return
	var asleep: bool = Body.asleep()
	var open: Array[Array] = Growth.open_threats()
	for key: Variant in Head.close_calls.keys():
		if not open.has(Array(str(key).split("|", true, 1))):
			Head.close_calls.erase(key)  # с этой угрозой Ной уже справился иначе
	for pair: Array in open:
		var way: String = str(pair[0])
		var by: String = str(pair[1])
		if not asleep and _informers_stopped(way, by, s):
			Growth.dodged_pair(way, by)
			continue
		var key: String = "%s|%s" % [way, by]
		var t: Dictionary = Head.close_calls.get(key, IDLE).duplicate(true)
		if int(t["at"]) > s:
			t = IDLE.duplicate(true)
		if int(t["at"]) >= 0 and _struck(t):
			_calm(t)
		if _watch(way, by, t, s) and not asleep:
			_calm(t)
			if bool(t["seen"]):
				Growth.dodged_pair(way, by)
				Head.close_calls.erase(key)
				continue
		_note_places(way, by, t["was"], s)
		if t == IDLE:
			Head.close_calls.erase(key)
		else:
			Head.close_calls[key] = t


## Арка кончилась, а угроза ещё рядом: Ной дожил до конца целым — обошёл.
static func settle() -> void:
	for pair: Array in Growth.open_threats():
		var t: Dictionary = Head.close_calls.get("%s|%s" % pair, IDLE)
		if int(t["at"]) >= 0 and bool(t["seen"]) and not _struck(t):
			Growth.dodged_pair(str(pair[0]), str(pair[1]))
	Head.close_calls = {}


static func _calm(t: Dictionary) -> void:
	t["at"] = -1
	t["off"] = 0
	t["away"] = ""


## Угроза рядом, продолжается или кончилась в эту минуту. true — кончилась (или Ной её пересидел).
static func _watch(way: String, by: String, t: Dictionary, s: int) -> bool:
	var on: bool = int(t["at"]) >= 0
	var near: int = threat(way, by, FAR if on else NEAR, s)
	if near == 0:
		var left: String = _left_in_time(way, by, t, s)
		if left != "":
			near = KNOWN
			t["away"] = left
	if near > 0:
		if not on:
			t["at"] = s
			t["wounds"] = WorldState.noah_wounds
			t["seen"] = false
		t["off"] = 0
		t["seen"] = bool(t["seen"]) or near == KNOWN
		return s - int(t["at"]) >= HOLD_MINUTES * Clock.STEPS_PER_MINUTE
	if not on:
		return false
	t["off"] = int(t["off"]) + 1
	return int(t["off"]) >= CLEAR_MINUTES


## Опасные места этой угрозы: само событие бьёт этой парой или начинает бой с этим врагом.
static func _spots_of(way: String, by: String) -> Array[Dictionary]:
	var fights: bool = Growth.dodge_ways(way).has("combat")
	var out: Array[Dictionary] = []
	for spot: Dictionary in _spots:
		if (spot["hits"] as Array).has("%s|%s" % [way, by]) or fights and (spot["foes"] as Array).has(by):
			out.append(spot)
	return out


## У каких опасных мест Ной сейчас, пришла туда беда или ещё нет; давние — забыть.
static func _note_places(way: String, by: String, was: Dictionary, s: int) -> void:
	for id: Variant in was.keys():
		if int(was[id]) > s or s - int(was[id]) > LEFT_MINUTES * Clock.STEPS_PER_MINUTE:
			was.erase(id)
	for spot: Dictionary in _spots_of(way, by):
		var there: bool = true
		for c: Dictionary in spot["conds"]:
			there = there and (not _about_place(c) or _near_true(c, NEAR))
		if there:
			was[spot["id"]] = s


## Беда пришла туда, откуда Ной недавно ушёл: в условиях события сошлось всё, кроме него самого. Код
## события или пусто. Уже началось — следит за тем же местом.
static func _left_in_time(way: String, by: String, t: Dictionary, s: int) -> String:
	var on: bool = int(t["at"]) >= 0
	for spot: Dictionary in _spots_of(way, by):
		if (t["away"] == spot["id"] if on else (t["was"] as Dictionary).has(spot["id"])) and _spot_live(spot, -1, s):
			return str(spot["id"])
	return ""


## Доносчики смерти этой парой (Head.deaths → chain) не донесли, хотя час той смерти прошёл, и хотя бы на
## одного из них Ной в этой жизни действовал: уговорил, задобрил или остановил.
static func _informers_stopped(way: String, by: String, s: int) -> bool:
	for i: int in range(Head.deaths.size() - 1, -1, -1):
		var d: Dictionary = Head.deaths[i]
		if Head.death_way_of(d) != way or Head.death_by_of(d) != by or str(d.get("arc", "")) != Head.arc:
			continue
		if s < int(d["step"]) + Rescues.margin_steps():
			return false
		var acted: bool = false
		for l: Variant in d.get("chain", []):
			if str((l as Array)[0]) == "reported":
				var who: String = str((l as Array)[1])
				if str(FacesState.of().reports.get(who, "")) == "done":
					return false
				acted = acted or Rescues.acted_on(who)
		return acted
	return false


const UNSEEN: int = 1
const KNOWN: int = 2


## Рядом ли угроза сейчас, не дальше reach метров: 0 — нет, UNSEEN — рядом, но Ной о ней не знает, KNOWN.
static func threat(way: String, by: String, reach: int, s: int) -> int:
	var how: Array = Growth.dodge_ways(way)
	for spot: Dictionary in _spots_of(way, by):
		if _spot_live(spot, reach, s):
			return KNOWN  # здесь его уже убивали — место он помнит
	var best: int = 0
	if how.has("catch"):
		best = _hunters(way, by, reach)
	if best < KNOWN and how.has("combat"):
		best = maxi(best, _ambush(by, reach))
	return best


## Беда у этого места сейчас, а Ной не дальше reach метров от него; reach -1 — где Ной, неважно.
static func _spot_live(spot: Dictionary, reach: int, s: int) -> bool:
	var at: int = int(spot["at"])
	if at >= 0:
		if s >= at or s < at - LEAD_MINUTES * Clock.STEPS_PER_MINUTE:
			return false
	elif bool(spot["once"]) and WorldState.fired_once.has(spot["id"]):
		return false
	for c: Dictionary in spot["conds"]:
		if not (reach < 0 and _about_place(c)) and not _near_true(c, reach):
			return false
	return true


## Условие с поправкой на место Ноя: «Ной там» и «Ной рядом с ним» верно уже в reach метрах, а «Ноя там
## нет» не мешает — это и есть то, чем он спасается. Остальное — как есть.
static func _near_true(c: Dictionary, reach: int) -> bool:
	var neg: bool = bool(c.get("neg", false))
	match str(c["k"]):
		"at":
			if str(c["who"]) == "noah":
				return neg or zone_metres(str(c["zone"])) <= reach
		"near":
			var other: String = _near_other(c)
			if other != "":
				return neg or str(WorldState.npcs[other]["out"]) == "" \
						and Grid.metres(WorldState.noah_cell(), WorldState.person_cell(other)) <= reach
		"any", "atleast":
			if _about_place(c):
				var hits: int = 0
				for sub: Dictionary in c["list"]:
					hits += 1 if _near_true(sub, reach) else 0
				return neg or hits >= int(c.get("n", 1))
	return Rules.check_one(c)


## С кем рядом должен быть Ной (near:), пусто — условие не о нём.
static func _near_other(c: Dictionary) -> String:
	if str(c["a"]) == "noah":
		return str(c["b"])
	return str(c["a"]) if str(c["b"]) == "noah" else ""


static func _about_place(c: Dictionary) -> bool:
	match str(c["k"]):
		"at":
			return str(c["who"]) == "noah"
		"near":
			return _near_other(c) != ""
		"any", "atleast":
			for sub: Dictionary in c["list"]:
				if _about_place(sub):
					return true
	return false


## Есть ли у события место, к которому можно подойти: хоть одно «Ной там» без отрицания.
static func _needs_place(conds: Array) -> bool:
	for c: Dictionary in conds:
		if _about_place(c) and not bool(c.get("neg", false)):
			return true
	return false


## Сколько метров от Ноя до зоны, 0 — он в ней.
static func zone_metres(zone: String) -> int:
	var r: Rect2i = Rules.ctx()["zone_rects"][zone]
	var noah: Vector2i = WorldState.noah_cell()
	return Grid.metres(noah, noah.clamp(r.position, r.end - Vector2i.ONE))


## Ловцы рядом: сам убийца или тот, чья поимка сейчас ведёт к той же смерти.
static func _hunters(way: String, by: String, reach: int) -> int:
	var best: int = 0
	for code: String in ArcData.npc_codes():
		if best == KNOWN:
			break
		var near: int = _hunter(code, reach)
		if near > best and (code == by or (strikes(Catches.next_punishment(code, 1))["hits"] as Array).has("%s|%s" % [way, by])):
			best = near
	return best


## Человек рядом и взялся бы за Ноя сейчас: идёт за долгом, присматривается, гонится или просто ещё
## не разглядел.
static func _hunter(by: String, reach: int) -> int:
	if not WorldState.npcs.has(by) or not Perception.present(by) \
			or Grid.metres(WorldState.noah_cell(), WorldState.person_cell(by)) > reach:
		return 0
	var n: Dictionary = WorldState.npcs[by]
	var onto: bool = Catches.collecting(by) or int(n["chase"]) > 0 or int(n["notice"]) >= Senses.notice_glance()
	if not onto and str(Perception._violation(by).get("kind", "")) != "catch":
		return 0
	return KNOWN if onto or Perception.can_see("noah", by) else UNSEEN


## Враг затихшего боя рядом, а Ноя не заметил.
static func _ambush(by: String, reach: int) -> int:
	var c: Dictionary = WorldState.quiet_combat
	if c.is_empty():
		return 0
	var best: int = 0
	for uid: String in Combat.unit_ids(c):
		if _code(c["units"][uid]) != by or not Combat.active(c, uid) or Combat.unit_side(c, uid) == Combat.OURS:
			continue
		var cell: Vector2i = Combat.pos(c, uid)
		if Grid.metres(WorldState.noah_cell(), CombatGrid.world(cell, c)) <= reach:
			best = maxi(best, KNOWN if Combat.noah_sees_cell(c, cell) else UNSEEN)
	return best


static func _code(u: Dictionary) -> String:
	return str(u["npc"]) if str(u.get("npc", "")) != "" else "kind:" + str(u.get("kind", ""))


## С тех пор как угроза рядом, Ноя ранили или поймали.
static func _struck(t: Dictionary) -> bool:
	if WorldState.noah_wounds > int(t["wounds"]):
		return true
	for i: int in range(WorldState.observations.size() - 1, -1, -1):
		var o: Array = WorldState.observations[i]
		if int(o[0]) < int(t["at"]):
			return false
		if str(o[2]).begins_with("caught:"):
			return true
	return false
