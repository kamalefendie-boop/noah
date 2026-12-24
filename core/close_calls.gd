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
## Началось — Head.close_calls; кончилось (clear_minutes подряд не рядом, порог дальше — far) или Ной
## пересидел hold_minutes — обошёл. Поймали или ранили за это время — не обошёл. Ловца и засаду Ной
## должен был увидеть (или его заметили), иначе очко пришло бы ни за что. Мир не меняется, только голова.

## Числа — data/tuning.json (threat_*).
static var NEAR: int
static var FAR: int
static var CLEAR_MINUTES: int
static var HOLD_MINUTES: int
## За сколько минут до события со временем (at) его место уже опасно.
static var LEAD_MINUTES: int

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


## Раз в игровую минуту (Systems). Спит — ждёт: обошёл или нет, Ной поймёт, проснувшись.
static func on_minute(s: int) -> void:
	if not Growth.counts() or Body.asleep():
		return
	var open: Array[Array] = Growth.open_threats()
	if open.is_empty():
		Head.close_calls = {}
		return
	for pair: Array in open:
		var way: String = str(pair[0])
		var by: String = str(pair[1])
		var key: String = "%s|%s" % [way, by]
		var t: Dictionary = Head.close_calls.get(key, {})
		if not t.is_empty() and (int(t["at"]) > s or _struck(t)):
			Head.close_calls.erase(key)
			t = {}
		var near: int = threat(way, by, NEAR if t.is_empty() else FAR, s)
		if near > 0:
			if t.is_empty():
				t = {"at": s, "wounds": WorldState.noah_wounds, "off": 0, "seen": false}
				Head.close_calls[key] = t
			t["off"] = 0
			t["seen"] = bool(t["seen"]) or near == KNOWN
			if s - int(t["at"]) < HOLD_MINUTES * Clock.STEPS_PER_MINUTE:
				continue
		elif t.is_empty():
			continue
		else:
			t["off"] = int(t["off"]) + 1
			if int(t["off"]) < CLEAR_MINUTES:
				continue
		Head.close_calls.erase(key)
		if bool(t["seen"]):
			Growth.dodged_pair(way, by)


const UNSEEN: int = 1
const KNOWN: int = 2


## Рядом ли угроза сейчас, не дальше reach метров: 0 — нет, UNSEEN — рядом, но Ной о ней не знает, KNOWN.
static func threat(way: String, by: String, reach: int, s: int) -> int:
	var how: Array = Growth.dodge_ways(way)
	for spot: Dictionary in _spots:
		if ((spot["hits"] as Array).has("%s|%s" % [way, by]) or how.has("combat") and (spot["foes"] as Array).has(by)) \
				and _spot_live(spot, reach, s):
			return KNOWN  # здесь его уже убивали — место он помнит
	var best: int = 0
	if how.has("catch"):
		best = _hunters(way, by, reach)
	if best < KNOWN and how.has("combat"):
		best = maxi(best, _ambush(by, reach))
	return best


static func _spot_live(spot: Dictionary, reach: int, s: int) -> bool:
	var at: int = int(spot["at"])
	if at >= 0:
		if s >= at or s < at - LEAD_MINUTES * Clock.STEPS_PER_MINUTE:
			return false
	elif bool(spot["once"]) and WorldState.fired_once.has(spot["id"]):
		return false
	for c: Dictionary in spot["conds"]:
		if not _near_true(c, reach):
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
