extends Node
## Бой (раздел 15) — часть того же мира. Пошаговый и детерминированный.
##
## Порядок хода: в начале хода каждый боец выбирает план (цель и способ) только по отпечатку
## боя; потом ходит Ной (время стоит, World.step только применяет команды); потом остальные
## в постоянном порядке выполняют план или срывают его; потом мир живёт round_steps шагов.
##
## Внимание и спина (решено 10 декабря 2026): каждый смотрит на цель плана и видит только
## то, что в конусе. Удар от того, кого цель не видит, — две раны, для всех. Занятый боец
## на шаги не оборачивается. Боец бережёт спину от свободного противника и бьёт в открытую
## спину, если она рядом. Код не знает ни одного персонажа: всё — данные боя и людей.
##
## Вне очереди (одна реакция за ход у каждого): атака по возможности — кто видит противника
## в досягаемости, бьёт его, если тот уходит из-под удара (шаг или поворот спиной), но только
## если у бьющего нет в досягаемости другого противника; зона удара — копьё или тяжёлое оружие
## бьёт того, кто входит в его клетки. Правило одно для всех, и для Ноя.
##
## Ной в бою — боец «noah» стороны camp, но его состояние живёт в WorldState (клетка, раны).
## Люди лагеря в бою — бойцы с кодом человека; их клетка и раны пишутся и в WorldState.npcs.
##
## Команды боя: cmove:x,y · cthrow:<боец>,<body|arm|leg>,<auto|hit|precise|miss> · cstab:<боец> · cend
##
## Бой разбит на части (13 декабря 2026). Здесь — данные, начало и конец боя, порядок хода, видимость,
## пути, ходьба и повороты, показ, драка и on_step. Остальное — статические классы рядом:
##   CombatAI       (combat_ai.gd)       боевой дух, выбор плана, срывы, выбор места, обход клеток под ударом, бегство
##   CombatStrikes  (combat_strikes.gd)  удары и броня, броски и мини-игра, раны, удары вне очереди, зоны удара
##   CombatHolds    (combat_holds.gd)    хватка («щит из мяса»), похищение и ношение
##   CombatNoah     (combat_noah.gd)     ход Ноя: команды, шаг, голова, затаиться, засада
##   CombatFatigue  (combat_fatigue.gd)  усталость, бой затихает, «Напасть»
##   CombatMemory   (combat_memory.gd)   память боя, планы и значки, «увидел — знаю»
##   CombatGoals    (combat_goals.gd)    цели боя
## Состояние у всех одно: WorldState.combat и переменные этого файла. Части зовут друг друга напрямую
## (CombatAI._act → CombatStrikes._strike), общее — через Combat. Снаружи всё по-прежнему через Combat
## (обёртки — в конце файла); тесты внутренних функций зовут части напрямую.

## Для интерфейса: что случилось в бою.
signal combat_log(text: String)
signal combat_ended(outcome: String)
## Для игрока (лента боя, U13): строка, о ком она и слово над ним. Пока идёт расчёт хода остальных,
## строки не шлются сразу, а ложатся в показ (show_events, вид «say»): WorldView отдаёт их, когда
## доиграет до этого места. Только показ — в мир не пишет.
signal told(text: String, who: String, word: String)

const NOAH: String = "noah"
const CAMP: String = "camp"
const NOAH_MOVES: int = 4
## Здоровье Ноя — в полуранах (решено автором 10 декабря 2026): 4 полураны, удар в бою снимает
## одну рану — две полураны, удар в спину — четыре. Полурана — мелкие побои вне боя (wound:1,…).
const NOAH_WOUNDS_MAX: int = 4
const WOUND_HALVES: int = 2
## Насколько Ной в бою поворачивает голову без тела: шагов по 45° в каждую сторону.
const HEAD_TURN: int = 2
## Сколько клеток проходит боец за ход, если в данных не сказано иное.
const UNIT_MOVES: int = 3
const ZONE_FAR: float = 0.05
## Ключ реакции бойца в его памяти боя (не план: значком не показывается).
const REACT_KEY: String = "!react"
const ZONE_TREMOR: float = 0.05
## Точный бросок — центральная полоса такой доли от зоны.
const PRECISE_SHARE: float = 0.5  # 0,3 → 0,5: «точный» шире (ревью UX, U16)
## Центр полосы хватки (вывернулся) — доля полосы; осталась прежней, когда «точный» стал шире.
const GRAB_CENTER_SHARE: float = 0.3
## Бой слышно на столько клеток: люди лагеря в этом радиусе подтягиваются.
const JOIN_HEAR: int = 7
## Драка без Ноя длится не дольше стольких ходов.
const BRAWL_ROUNDS: int = 8
const TRAITS: Array[String] = ["coward", "berserk", "leader", "thief", "fearsome", "superstitious", "meat_shield",
		"abductor", "preys_on_weak"]
const AIS: Array[String] = ["melee", "ranged", "civilian"]
## Стиль боя из данных: keep_distance — держит дистанцию своей досягаемости; flanker — обходит,
## чтобы бить в спину; skirmisher — стрелок: бьёт открытых, отходит, если подошли.
const STYLES: Array[String] = ["", "keep_distance", "flanker", "skirmisher"]
## Насколько ИИ боится подставиться под удар вне очереди (на одну ожидаемую рану).
const RISK: int = 300
## Погоня (решено автором 13 декабря 2026): сколько ходов враги гонятся за Ноем за краем места боя,
## пока видят его (по умолчанию; в данных боя — chase_turns). Потом отстают — Ной ушёл.
const CHASE_TURNS: int = 4
## Свои с врагами дерутся без Ноя: досчитать не больше стольких ходов (тем же кодом, без пауз).
const FINISH_ROUNDS: int = 12
## Укрытие держит издалека: по цели в укрытии стреляют только с этой дистанции и ближе.
const COVER_CLOSE: int = 2
## Боевые эффекты брошенных вещей (items.json → combat): камень оглушает (цель теряет
## действие), горшок — дым на SMOKE_TURNS ходов, масло — лужа, вошедший падает.
const ITEM_EFFECTS: Array[String] = ["stun", "smoke", "oil"]
const SMOKE_TURNS: int = 2
## «Пуганый»: Ною легче увернуться от хватки (полоса шире) и затаившихся он видит дальше.
const GRAB_JUMPY: float = 0.1
const JUMPY_SIGHT: int = 2
## Подготовка доходит до боя (раздел 13): что состояние предмета делает с тем, кто им дерётся.
const GEAR_EFFECTS: Array[String] = ["breaks_on_first_hit", "no_shoot"]
## Что делает с бойцом доза из мирной фазы (items.json → dose → combat): weak — входит в бой раненым.
const DOSE_COMBAT: Array[String] = ["weak"]
## Действие с предметом на поле (objects.json → combat_actions): что творится вокруг предмета.
const FIELD_AREAS: Array[String] = ["", "smoke", "oil", "down"]
## Сколько предметов на поле подсвечено (раздел 15: не больше двух-трёх).
const FIELD_SHOWN: int = 3
## Причина смерти Ноя в бою, если ранивший неизвестен или у него нет cause (свои, люди лагеря);
## проверяется при загрузке (deaths.json, аудит 11.12, О1).
const FALLBACK_CAUSE: String = "debug"
## Причина смерти Ноя, когда им прикрылись (щит из мяса) и удар по держащему пришёлся в него.
const SHIELD_CAUSE: String = "used_as_shield"
## Выносливость бойца (stamina; раздел 15, «Усталость»): по ней прибавка усталости за раунд.
const STAMINAS: Array[String] = ["tough", "normal", "weak"]
## Ступени усталости: свежий, запыхался, выдохся.
const FRESH: int = 0
const WINDED: int = 1
const SPENT: int = 2

## Код боя -> {label, zone, round_steps, units, camp, on_win, on_flee}
var combats: Dictionary = {}
## Человек лагеря -> [[предмет, {состояние: эффект}]] — чем он дерётся (objects.json → wielder).
var _gear: Dictionary = {}
## Предмет -> [{id, label, from, state, area, noise}] — что с ним можно сделать в бою.
var field_actions_data: Dictionary = {}
## Вещь с дозой -> {исход дозы: эффект в бою} (items.json → dose → combat).
var _dose_combat: Dictionary = {}
## Показ хода остальных — только для интерфейса, в мир и сохранение не входит.
## События по порядку: step (боец шагнул), turn, hit, grab; slow — целятся в Ноя (показ на x1,
## иначе на x5). show_from — где стояли бойцы до хода; show_serial растёт с каждой пачкой.
var show_events: Array[Dictionary] = []
var show_from: Dictionary = {}
var show_serial: int = 0
var _showing: bool = false
var _show_slow: bool = false
## Кто в этом действии ударил, выстрелил или схватил самого Ноя: боец -> true. Только на время
## одного _act в ходе остальных (в мир не входит): такой план Ной помнит, даже не видя бойца (Б1).
var _hit_noah: Dictionary = {}
## Кто сейчас делает свой ход (_act_shown): шаги и удары в свой ход — работа, от неё устают.
var _actor: String = ""
## Только для тестов систем: бой не затихает, даже если враги Ноя ещё не видели (проверяют другое —
## удар в спину, засаду, броню). TestKit.reset() возвращает false.
var no_quiet: bool = false


func load_arc(errors: Array[String]) -> void:
	combats = {}
	var data: Dictionary = ArcData.combats()
	for id: Variant in data:
		var cd: Dictionary = data[id]
		var where: String = "combats/%s.json" % id
		var zone: String = str(cd.get("zone", ""))
		if not ArcData.zones().has(zone):
			errors.append("%s — нет зоны «%s»" % [where, zone])
		var units: Array = []
		for u: Variant in cd.get("units", []):
			var ud: Dictionary = u
			var uid: String = str(ud.get("id", ""))
			var cell: Array = ud.get("cell", [0, 0])
			if not World.is_walkable(Vector2i(int(cell[0]), int(cell[1]))):
				errors.append("%s — %s стоит на занятой клетке" % [where, uid])
			if str(ud.get("side", "enemy")) != CAMP and not ArcData.has_death_cause(str(ud.get("cause", ""))):
				errors.append("%s — %s: нет причины смерти «%s»" % [where, uid, ud.get("cause", "")])
			if not ["none", "light", "plate"].has(str(ud.get("armor", "none"))):
				errors.append("%s — %s: armor бывает none, light, plate" % [where, uid])
			if not ["light", "heavy"].has(str(ud.get("weapon", "light"))):
				errors.append("%s — %s: weapon бывает light, heavy" % [where, uid])
			if int(ud.get("poison_hours", 0)) > 0 and not ArcData.has_death_cause("poison"):
				errors.append("%s — %s: яд без причины смерти «poison» в deaths.json" % [where, uid])
			if not STYLES.has(str(ud.get("style", ""))):
				errors.append("%s — %s: style бывает %s" % [where, uid, ", ".join(STYLES)])
			for t: Variant in ud.get("traits", []):
				if not TRAITS.has(str(t)):
					errors.append("%s — %s: неизвестная черта «%s» (%s)" % [where, uid, t, ", ".join(TRAITS)])
			# Опечатка в виде или повадке иначе молча меняет бойца (аудит, К23).
			var kind: String = str(ud.get("kind", ""))
			if kind != "human" and not ArcData.kinds().has(kind):
				errors.append("%s — %s: kind — human или вид из kinds.json, а не «%s»" % [where, uid, kind])
			if not AIS.has(str(ud.get("ai", "melee"))):
				errors.append("%s — %s: ai бывает %s" % [where, uid, ", ".join(AIS)])
			if not STAMINAS.has(str(ud.get("stamina", "normal"))):
				errors.append("%s — %s: stamina бывает %s" % [where, uid, ", ".join(STAMINAS)])
			units.append(ud)
		var camp: Array[String] = []
		for n: Variant in cd.get("camp", []):
			if not ArcData.npcs().has(str(n)):
				errors.append("%s — camp: нет человека «%s»" % [where, n])
			else:
				camp.append(str(n))
		var guard: String = ""
		if cd.has("noah_guard"):
			guard = str(cd["noah_guard"])
			var ally: bool = camp.has(guard)
			# Как и при старте боя, участник из units имеет приоритет над camp.
			for unit: Dictionary in units:
				if str(unit.get("id", "")) == guard:
					ally = str(unit.get("side", "enemy")) == CAMP
			if not cd["noah_guard"] is String or guard == "" or guard == NOAH or not ally:
				errors.append("%s — noah_guard: нужен свой боец или человек из camp этого боя" % where)
				guard = ""
		var attacker: String = str(cd.get("attacker", "enemy"))
		if not ["enemy", CAMP, NOAH].has(attacker):
			errors.append("%s — attacker бывает enemy, camp или noah (кто напал — ходит первым; noah — сам Ной)" % where)
		combats[str(id)] = {
			"label": str(cd.get("label", id)),
			"attacker": attacker,
			"zone": zone,
			"round_steps": int(cd.get("round_steps", 16)),
			"chase_turns": int(cd.get("chase_turns", CHASE_TURNS)),
			"units": units,
			"camp": camp, "noah_guard": guard,
			"on_win": Rules.compile_effects(cd.get("on_win", []), where, errors),
			"on_flee": Rules.compile_effects(cd.get("on_flee", []), where, errors),
			"goals": CombatGoals.compile_goals(cd.get("goals", []), units, where, errors),
		}
	_load_field(errors)
	if not ArcData.has_death_cause(FALLBACK_CAUSE):
		errors.append("deaths.json: нет причины «%s» — ею умирает Ной в бою, когда ранивший неизвестен (Combat.FALLBACK_CAUSE)" % FALLBACK_CAUSE)
	if not ArcData.has_death_cause(SHIELD_CAUSE):
		errors.append("deaths.json: нет причины «%s» — ею умирает Ной, когда им прикрылись (Combat.SHIELD_CAUSE)" % SHIELD_CAUSE)
	if not ArcData.items().has(KNIFE_ITEM):
		errors.append("items.json: нет вещи «%s» — нож Ноя в бою (Combat.KNIFE_ITEM)" % KNIFE_ITEM)
	for it: Variant in ArcData.items():
		var eff: String = str((ArcData.items()[it] as Dictionary).get("combat", ""))
		if eff != "" and not ITEM_EFFECTS.has(eff):
			errors.append("items.json: %s — combat бывает %s" % [it, ", ".join(ITEM_EFFECTS)])
	for n: Variant in ArcData.npcs():
		if n != "_note" and not ["weak", "strong"].has(str((ArcData.npcs()[n] as Dictionary).get("fear", "weak"))):
			errors.append("npcs.json: %s — fear бывает weak или strong" % n)
		var nd: Dictionary = ArcData.npcs()[n]
		for t: Variant in nd.get("traits", []):
			if not TRAITS.has(str(t)):
				errors.append("npcs.json: %s — неизвестная черта «%s»" % [n, t])
		if not ["none", "light", "plate"].has(str(nd.get("armor", "none"))):
			errors.append("npcs.json: %s — armor бывает none, light, plate" % n)
		if not ["light", "heavy"].has(str(nd.get("weapon", "light"))):
			errors.append("npcs.json: %s — weapon бывает light, heavy" % n)
		if not STAMINAS.has(str(nd.get("stamina", "normal"))):
			errors.append("npcs.json: %s — stamina бывает %s" % [n, ", ".join(STAMINAS)])
		if nd.has("wake_kills") and not ArcData.has_death_cause(str(nd["wake_kills"])):
			errors.append("npcs.json: %s — wake_kills: нет причины смерти «%s»" % [n, nd["wake_kills"]])
	CombatFatigue._check_fatigue(errors)
	for k: Variant in ArcData.kinds():
		for t: Variant in ((ArcData.kinds()[k] as Dictionary).get("traits", []) as Array):
			if not TRAITS.has(str(t)):
				errors.append("kinds.json: %s — неизвестная черта «%s»" % [k, t])


## Предметы окружения в бою (раздел 13): чем дерутся люди лагеря (wielder + combat), что можно
## сделать с предметом на поле (combat_actions); доза из мирной фазы в бою (items.json → dose → combat).
func _load_field(errors: Array[String]) -> void:
	_gear = {}
	field_actions_data = {}
	_dose_combat = {}
	for o: Variant in ArcData.objects():
		var od: Dictionary = o
		var oid: String = str(od.get("id", ""))
		var at: String = "objects.json: %s" % oid
		var states: Array = od.get("states", [])
		var fx: Dictionary = od.get("combat", {})
		for st: Variant in fx:
			if not states.has(st) or not GEAR_EFFECTS.has(str(fx[st])):
				errors.append("%s combat — {состояние: %s}" % [at, " / ".join(GEAR_EFFECTS)])
		if od.has("wielder"):
			var w: String = str(od["wielder"])
			if not ArcData.npcs().has(w):
				errors.append("%s wielder — нет человека «%s»" % [at, w])
			elif not fx.is_empty():
				if not _gear.has(w):
					_gear[w] = []
				(_gear[w] as Array).append([oid, fx])
		var acts: Array[Dictionary] = []
		for a: Variant in od.get("combat_actions", []):
			var ad: Dictionary = a
			var from: Array = ad.get("from", [])
			for f: Variant in from:
				if not states.has(f):
					errors.append("%s combat_actions.%s from — нет состояния «%s»" % [at, ad.get("id", ""), f])
			if not states.has(str(ad.get("state", ""))):
				errors.append("%s combat_actions.%s state — нет состояния «%s»" % [at, ad.get("id", ""), ad.get("state", "")])
			if not FIELD_AREAS.has(str(ad.get("area", ""))):
				errors.append("%s combat_actions.%s area — бывает smoke, oil, down или пусто" % [at, ad.get("id", "")])
			acts.append({"id": str(ad.get("id", "")), "label": str(ad.get("label", ad.get("id", ""))), "from": from,
					"state": str(ad.get("state", "")), "area": str(ad.get("area", "")), "noise": int(ad.get("noise", 0))})
		if not acts.is_empty():
			field_actions_data[oid] = acts
	for it: Variant in ArcData.items():
		var dose: Dictionary = (ArcData.items()[it] as Dictionary).get("dose", {})
		var dc: Dictionary = dose.get("combat", {})
		for k: Variant in dc:
			if not ["low", "right", "high", "lethal"].has(str(k)) or not DOSE_COMBAT.has(str(dc[k])):
				errors.append("items.json: %s dose.combat — {low|right|high|lethal: %s}" % [it, " / ".join(DOSE_COMBAT)])
		if not dc.is_empty():
			_dose_combat[str(it)] = dc


# --- состояние --------------------------------------------------------------

## Приводит состояние боя к типам после JSON (раздел 4).
static func _str_list(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array:
		for x: Variant in v:
			out.append(str(x))
	return out


func normalize(c: Variant) -> Dictionary:
	if not c is Dictionary or (c as Dictionary).is_empty():
		return {}
	var src: Dictionary = c
	var units: Dictionary = {}
	var src_units: Dictionary = src.get("units", {})
	for uid: Variant in src_units:
		units[str(uid)] = _normalize_unit(src_units[uid])
	_fill_order(units)
	var knives: Array = []
	for k: Variant in src.get("knives", []):
		knives.append([int((k as Array)[0]), int((k as Array)[1])])
	var morale: Dictionary = {}
	var src_morale: Dictionary = src.get("morale", {})
	for k: Variant in src_morale:
		morale[str(k)] = int(src_morale[k])
	var smoke: Array = []
	for k: Variant in src.get("smoke", []):
		smoke.append([int((k as Array)[0]), int((k as Array)[1]), int((k as Array)[2])])
	var oil: Array = []
	for k: Variant in src.get("oil", []):
		oil.append([int((k as Array)[0]), int((k as Array)[1])])
	var held: Dictionary = {}
	var src_held: Dictionary = src.get("held", {})
	if not src_held.is_empty():
		held = {"by": str(src_held["by"]), "grip": str(src_held["grip"])}
	var goals: Dictionary = {}
	var src_goals: Dictionary = src.get("goals", {})
	for k: Variant in src_goals:
		goals[str(k)] = str(src_goals[k])
	var grab: Dictionary = {}
	var src_grab: Dictionary = src.get("grab", {})
	if not src_grab.is_empty():
		grab = {"by": str(src_grab["by"]), "zone": float(src_grab["zone"])}
	var pending: Array = []
	for p: Variant in src.get("pending", []):
		pending.append(str(p))
	var result: Dictionary = {
		"id": str(src.get("id", "")), "turn": int(src.get("turn", 1)), "phase": str(src.get("phase", "noah")),
		"resume": int(src.get("resume", 0)), "moves": int(src.get("moves", NOAH_MOVES)),
		"acted": bool(src.get("acted", false)), "units": units, "knives": knives,
		"start_fp": str(src.get("start_fp", "")), "morale": morale,
		"noah": bool(src.get("noah", true)), "zone": str(src.get("zone", "")),
		"until_wound": bool(src.get("until_wound", false)), "ended": bool(src.get("ended", false)),
		"noah_reacted": bool(src.get("noah_reacted", false)),
		"smoke": smoke, "oil": oil, "ambush": bool(src.get("ambush", false)), "held": held, "grab": grab,
		"after": str(src.get("after", "")), "startled": bool(src.get("startled", false)),
		"jumped": bool(src.get("jumped", false)),
		"engaged_turns": int(src.get("engaged_turns", 0)), "routed": _str_list(src.get("routed", [])),
		"avengers": _str_list(src.get("avengers", [])),
		"attacker": str(src.get("attacker", "enemy")), "queue": _str_list(src.get("queue", [])),
		"qi": int(src.get("qi", 0)), "chase": int(src.get("chase", 0)),
		"second_knife": bool(src.get("second_knife", false)), "goals": goals,
		"pending": pending, "noah_tired": int(src.get("noah_tired", 0)),
		"noah_worked": bool(src.get("noah_worked", false)), "noah_down": int(src.get("noah_down", 0)),
		"announced": bool(src.get("announced", false)),
	}
	# Не меняем снимки и отпечатки боёв без стража.
	if str(src.get("noah_guard", "")) != "":
		result["noah_guard"] = str(src["noah_guard"])
	return result


func _normalize_unit(v: Variant) -> Dictionary:
	var u: Dictionary = v
	var traits: Array = []
	for t: Variant in u.get("traits", []):
		traits.append(str(t))
	var seen: Dictionary = {}
	var src_seen: Dictionary = u.get("seen", {})
	for k: Variant in src_seen:
		seen[str(k)] = [int((src_seen[k] as Array)[0]), int((src_seen[k] as Array)[1])]
	var plan: Dictionary = {}
	var src_plan: Dictionary = u.get("plan", {})
	if not src_plan.is_empty():
		plan = {"way": str(src_plan.get("way", "wait")), "target": str(src_plan.get("target", "")),
				"cell": [int((src_plan.get("cell", [0, 0]) as Array)[0]), int((src_plan.get("cell", [0, 0]) as Array)[1])]}
	return {
		"name": str(u.get("name", "")), "side": str(u.get("side", "enemy")), "npc": str(u.get("npc", "")),
		"kind": str(u.get("kind", "")), "x": int(u["x"]), "y": int(u["y"]), "dir": int(u.get("dir", 0)),
		"wounds": int(u.get("wounds", 0)), "wounds_max": int(u.get("wounds_max", 2)),
		"armor": str(u.get("armor", "none")), "ai": str(u.get("ai", "melee")),
		"reach": int(u.get("reach", 1)), "range": int(u.get("range", 0)), "moves": int(u.get("moves", UNIT_MOVES)),
		"cause": str(u.get("cause", "")), "power": int(u.get("power", 1)), "traits": traits,
		"weapon": str(u.get("weapon", "light")), "style": str(u.get("style", "")),
		"armor_front": bool(u.get("armor_front", false)), "reacted": bool(u.get("reacted", false)),
		"poison_hours": int(u.get("poison_hours", 0)),
		"woman": bool(u.get("woman", false)), "carry": str(u.get("carry", "")),
		"hidden": bool(u.get("hidden", false)),
		"out": str(u.get("out", "")), "down": int(u.get("down", 0)), "lost": int(u.get("lost", 0)),
		"loot": int(u.get("loot", 0)), "grudge": str(u.get("grudge", "")), "hurt_by": str(u.get("hurt_by", "")),
		"seen": seen, "plan": plan, "gear": str(u.get("gear", "")), "broken": bool(u.get("broken", false)),
		"stamina": str(u.get("stamina", "normal")), "tired": int(u.get("tired", 0)),
		"worked": bool(u.get("worked", false)), "order": int(u.get("order", -1)),
	}


## Порядок вступления в бой (аудит К1, #111): равные по дистанции ходят в этом порядке, а не в порядке
## ключей словаря — после загрузки ключи идут по алфавиту. Бойцу без номера (старое сохранение)
## номер дают по порядку словаря, после уже выданных.
static func _fill_order(units: Dictionary) -> void:
	var next: int = 0
	for uid: Variant in units:
		next = maxi(next, int((units[uid] as Dictionary)["order"]) + 1)
	for uid: Variant in units:
		var u: Dictionary = units[uid]
		if int(u["order"]) < 0:
			u["order"] = next
			next += 1


static func _next_order(c: Dictionary) -> int:
	var next: int = 0
	for uid: Variant in c["units"]:
		next = maxi(next, int((c["units"][uid] as Dictionary)["order"]) + 1)
	return next


## Память боя (раздел 15, «Память боя — по бойцам»): бой -> боец -> план -> сколько раз Ной видел,
## как боец его выполнял. Старый формат (по отпечаткам ходов) при загрузке отбрасывается.
func normalize_memory(m: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not m is Dictionary:
		return out
	for cid: Variant in (m as Dictionary):
		var units: Dictionary = {}
		var src: Dictionary = (m as Dictionary)[cid] if (m as Dictionary)[cid] is Dictionary else {}
		for uid: Variant in src:
			if not src[uid] is Dictionary:
				continue
			var plans: Dictionary = {}
			for plan: Variant in src[uid]:
				var n: Variant = src[uid][plan]
				if n is float or n is int:
					plans[str(plan)] = int(n)
			if not plans.is_empty():
				units[str(uid)] = plans
		out[str(cid)] = units
	return out


## Виденные реакции по видам оружия (раздел 15, «увидел — знаю»): вид -> сколько раз.
func normalize_reactions(m: Variant) -> Dictionary:
	var out: Dictionary = {}
	if m is Dictionary:
		for k: Variant in (m as Dictionary):
			out[str(k)] = int((m as Dictionary)[k])
	return out


func is_active() -> bool:
	return not WorldState.combat.is_empty()


func is_noah_turn() -> bool:
	return is_active() and WorldState.combat["phase"] == "noah"


## Бой ждёт ввода Ноя: его ход или ответ на хватку. Время мира в это время стоит.
func waits_for_noah() -> bool:
	return is_active() and ["noah", "grab"].has(str(WorldState.combat["phase"]))


func is_grab() -> bool:
	return is_active() and WorldState.combat["phase"] == "grab"


func handles(verb: String) -> bool:
	return ["cmove", "cthrow", "cstab", "cend", "chide", "cfree", "cgrab", "cface", "cuse"].has(verb)


# --- начало и конец --------------------------------------------------------

## Нож на земле в мире (items.json → knife, слот knives): подобрал — ещё один нож на перевязи.
const KNIFE_ITEM: String = "knife"


func start(id: String) -> void:
	if not combats.has(id):
		return
	# Второй бой, пока идёт первый, не теряется: откладывается и начнётся, как только кончится
	# текущий (ревью Fable 11.12, П12). Тот же бой, что идёт, или уже отложенный — не второй раз.
	if is_active():
		var c: Dictionary = WorldState.combat
		if str(c["id"]) != id and not (c["pending"] as Array).has(id):
			(c["pending"] as Array).append(id)
			tell("Бой «%s» — после этого" % str(combats[id]["label"]))
		return
	# Затихший бой с тем же кодом начинается снова (первыми — враги); другой затихший — забыт.
	if not WorldState.quiet_combat.is_empty():
		if str(WorldState.quiet_combat["id"]) == id:
			CombatFatigue._resume(WorldState.quiet_combat, "enemy", "")
			return
		CombatFatigue._forget_quiet()
	# Взгляд в начале боя — по направлению движения, а не по курсору (раздел 15).
	WorldState.noah_dir = WorldState.noah_heading
	var cd: Dictionary = combats[id]
	var units: Dictionary = {}
	for u: Variant in cd["units"]:
		var ud: Dictionary = u
		var cell: Array = ud["cell"]
		var unit: Dictionary = ud.duplicate(true)
		unit["x"] = cell[0]
		unit["y"] = cell[1]
		# Безымянные люди (из файла боя, не из npcs.json) прикрываются Ноем всегда.
		# Черты вида (kinds.json): код не знает существ, повадки вида — данные.
		var kind_traits: Array = (ArcData.kinds().get(str(unit.get("kind", "")), {}) as Dictionary).get("traits", [])
		if not kind_traits.is_empty():
			var merged: Array = (unit.get("traits", []) as Array).duplicate()
			for t: Variant in kind_traits:
				if not merged.has(t):
					merged.append(t)
			unit["traits"] = merged
		if str(unit.get("kind", "")) == "human" and str(unit.get("npc", "")) == "":
			var traits: Array = (unit.get("traits", []) as Array).duplicate()
			if not traits.has("meat_shield"):
				traits.append("meat_shield")
			unit["traits"] = traits
		unit["order"] = units.size()
		units[str(ud["id"])] = _normalize_unit(unit)
	var goals: Dictionary = {}
	for g: Dictionary in cd.get("goals", []):
		goals[str(g["id"])] = ""
	var c: Dictionary = normalize({"id": id, "turn": 1, "phase": "noah", "units": units, "zone": cd["zone"], "noah": true,
			"goals": goals, "attacker": str(cd.get("attacker", "enemy")), "noah_guard": cd.get("noah_guard", "")})
	WorldState.combat = c
	_collect_knives(c)
	show_events.clear()
	show_from = {}
	for n: String in cd["camp"]:
		_join(c, n)
	_begin_turn(c)
	# Враги никого со стороны Ноя не заметили (тихий вход) — бой сразу затихает и ждёт в мире.
	if CombatFatigue._maybe_quiet(c):
		return
	_enter_noah()
	tell("Бой: %s" % cd["label"])
	c["announced"] = true
	CombatGoals._announce_goals(cd)
	_run_queue(c, WorldState.step)


## Ножи, оставшиеся на земле в месте боя, — снова ножи на поле.
func _collect_knives(c: Dictionary) -> void:
	for i: int in range(WorldState.ground.size() - 1, -1, -1):
		var g: Array = WorldState.ground[i]
		if str(g[2]) == KNIFE_ITEM and Rules.in_zone(Vector2i(int(g[0]), int(g[1])), str(c["zone"])):
			(c["knives"] as Array).append([int(g[0]), int(g[1])])
			WorldState.ground.remove_at(i)


## Ной вступает в бой: просыпается, бросает автопоручение, путь, слежку и дело; крупная ноша мешает
## драться — падает под ноги (руки заняты — бросать нельзя, раздел 13).
func _enter_noah() -> void:
	Body.wake()
	Errands.stop_auto("combat")
	var hands: String = str(WorldState.items["hands"])
	if hands != "":
		WorldState.items["hands"] = ""
		WorldState.ground.append([WorldState.noah_x, WorldState.noah_y, hands])
	WorldState.path.clear()
	WorldState.follow = ""
	Actions.interrupt()


# --- бой затихает; Ной нападает первым (решено автором 13 декабря 2026) ---------------------


## Человек лагеря вступает в бой своей стороной (или как небоец, если не дерётся).
func _join(c: Dictionary, code: String) -> void:
	if (c["units"] as Dictionary).has(code) or not WorldState.npcs.has(code):
		return
	var w: Dictionary = WorldState.npcs[code]
	if str(w["out"]) != "":
		return
	var nd: Dictionary = ArcData.npcs()[code]
	var fighter: bool = bool(nd.get("fighter", false))
	c["units"][code] = _normalize_unit({
		"name": str(nd.get("name", code)), "side": CAMP, "npc": code, "kind": "human",
		"x": int(w["x"]), "y": int(w["y"]), "dir": int(w["dir"]), "wounds": int(w["wounds"]),
		"wounds_max": int(nd.get("wounds_max", 3)), "armor": str(nd.get("armor", "none")),
		"ai": "melee" if fighter else "civilian", "reach": int(nd.get("reach", 1)),
		"power": int(nd.get("power", 1)) if fighter else 0, "traits": nd.get("traits", []),
		"weapon": str(nd.get("weapon", "light")), "woman": bool(nd.get("woman", false)),
		"stamina": str(nd.get("stamina", "normal")), "order": _next_order(c),
	})
	_prepared(c, code)
	tell("%s вступает в бой" % nd.get("name", code) if fighter else "%s в бою — бежит" % nd.get("name", code))


## Кто из людей лагеря видит бой или слышит его — подтягивается (раздел 15, «Стык с миром»).
func _join_nearby(c: Dictionary) -> void:
	if not bool(c["noah"]):
		return
	var codes: Array = ArcData.npcs().keys()
	codes.sort()
	for n: Variant in codes:
		var code: String = str(n)
		if (c["units"] as Dictionary).has(code) or not WorldState.npcs.has(code):
			continue
		var w: Dictionary = WorldState.npcs[code]
		if str(w["out"]) != "" or int((w["states"] as Dictionary)["awake"]) == 0:
			continue
		var here: Vector2i = Vector2i(int(w["x"]), int(w["y"]))
		for uid: String in _ids(c):
			var u: Dictionary = c["units"][uid]
			if str(u["out"]) != "" or str(u["side"]) == CAMP:
				continue
			var there: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
			if Rules.dist(here, there) <= JOIN_HEAR or Perception.can_see_cell(here, int(w["dir"]), there):
				_join(c, code)
				break


func _end(c: Dictionary, outcome: String) -> void:
	_sync_all(c)
	# После боя распорядок снова ведёт людей лагеря — иначе стоят, где их бросил бой (как в brawl()).
	for uid: String in _ids(c):
		var code: String = str(c["units"][uid]["npc"])
		if code != "" and WorldState.npcs.has(code):
			WorldState.npcs[code]["entry"] = -3
	if not bool(c["noah"]):
		c["ended"] = true
		return
	var cd: Dictionary = combats.get(c["id"], {})
	# Брошенные и не подобранные ножи остаются лежать: их можно поднять и после боя.
	for k: Variant in c["knives"]:
		WorldState.ground.append([int((k as Array)[0]), int((k as Array)[1]), KNIFE_ITEM])
	var closed: Array[Array] = CombatGoals._close_goals(c, outcome)
	if end_line(outcome) != "":
		tell(end_line(outcome))
	for g: Array in closed:
		tell(CombatGoals.goal_line(str(c["id"]), str(g[0]), str(c["goals"][g[0]])))
	var pending: Array = (c["pending"] as Array).duplicate()
	WorldState.combat = {}
	for g: Array in closed:
		Rules.apply(g[1])
	if outcome == "win" and not cd.is_empty():
		Rules.apply(cd["on_win"])
	elif outcome == "flee" and not cd.is_empty():
		Rules.apply(cd["on_flee"])
	combat_ended.emit(outcome)
	# Отложенные бои — по порядку постановки: первый начинается, остальные ждут уже его конца.
	for id: Variant in pending:
		start(str(id))


# --- цели боя ----------------------------------------------------------------


## Человек лагеря вступил в бой: состояние его оружия (objects.json → wielder, combat) и доза из
## мирной фазы (items.json → dose → combat) — часть его в бою (раздел 13). Входит в отпечаток боя.
func _prepared(c: Dictionary, code: String) -> void:
	var u: Dictionary = c["units"][code]
	for pair: Variant in _gear.get(code, []):
		var fx: Dictionary = (pair as Array)[1]
		var effect: String = str(fx.get(str(WorldState.objects.get(str((pair as Array)[0]), "")), ""))
		if effect == "":
			continue
		u["gear"] = effect
		if effect == "no_shoot" and str(u["ai"]) == "ranged":
			u["ai"] = "melee"
	var items: Array = _dose_combat.keys()
	items.sort()
	for it: Variant in items:
		var tier: String = Actions.dose_tier(code, str(it))
		if str((_dose_combat[it] as Dictionary).get(tier, "")) == "weak":
			# Ослаб (живот крутит, вялый) — входит в бой раненым, но на ногах.
			u["wounds"] = mini(int(u["wounds"]) + 1, maxi(int(u["wounds"]), int(u["wounds_max"]) - 1))


# --- предметы на поле ---------------------------------------------------------

## Что Ной может сделать с предметами на поле сейчас (раздел 15: подсвечено не больше двух-трёх):
## [{object, action, label, cell, near}] — ближние первыми. near — дотянется в этот ход (рядом).
func field_actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_noah_turn() or bool(WorldState.combat["acted"]) or CombatHolds._holder(WorldState.combat) != "":
		return out
	var zone: String = str(WorldState.combat["zone"])
	var ids: Array = field_actions_data.keys()
	ids.sort()
	for oid: Variant in ids:
		var cell: Vector2i = Actions.object_cells.get(oid, Vector2i(-1, -1))
		if zone == "" or not Rules.in_zone(cell, zone):
			continue
		for a: Dictionary in field_actions_data[oid]:
			var from: Array = a["from"]
			if from.is_empty() or from.has(str(WorldState.objects.get(oid, ""))):
				out.append({"object": str(oid), "action": str(a["id"]), "label": str(a["label"]), "cell": cell,
						"near": Rules.dist(WorldState.noah_cell(), cell) <= 1})
				break
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da: int = Rules.dist(WorldState.noah_cell(), a["cell"])
		var db: int = Rules.dist(WorldState.noah_cell(), b["cell"])
		return da < db if da != db else str(a["object"]) < str(b["object"]))
	return out.slice(0, FIELD_SHOWN)


## Действие Ноя с предметом на поле (команда cuse:предмет,действие): рядом, своим действием хода.
func _noah_use(oid: String, aid: String) -> void:
	var c: Dictionary = WorldState.combat
	var act: Dictionary = {}
	for fa: Dictionary in field_actions():
		if fa["object"] == oid and fa["action"] == aid and bool(fa["near"]):
			for a: Dictionary in field_actions_data[oid]:
				if a["id"] == aid:
					act = a
	if act.is_empty():
		return
	c["acted"] = true
	WorldState.hidden = false
	c["ambush"] = false
	var cell: Vector2i = Actions.object_cells[oid]
	_turn(c, NOAH, Rules.dir_towards(WorldState.noah_cell(), cell))
	WorldState.objects[oid] = str(act["state"])
	tell("Ной: %s" % act["label"])
	if int(act["noise"]) > 0:
		_noise(c, cell, int(act["noise"]))
	_area(c, str(act["area"]), cell, str(Actions.object_labels.get(oid, oid)))


## Что творится вокруг клетки: дым 3×3, лужа 3×3 (поскользнулись), или все рядом падают.
func _area(c: Dictionary, kind: String, at: Vector2i, what: String) -> void:
	match kind:
		"smoke":
			var until: int = int(c["turn"]) + SMOKE_TURNS
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var cell: Vector2i = at + Vector2i(dx, dy)
					if _smoke_at(c, cell):
						for k: Variant in c["smoke"]:
							if int((k as Array)[0]) == cell.x and int((k as Array)[1]) == cell.y:
								(k as Array)[2] = maxi(int((k as Array)[2]), until)
					else:
						(c["smoke"] as Array).append([cell.x, cell.y, until])
			tell("Дым вокруг: %s" % what)
		"oil":
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var cell: Vector2i = at + Vector2i(dx, dy)
					if World.is_walkable(cell) and not _oil_at(c, cell):
						(c["oil"] as Array).append([cell.x, cell.y])
			tell("Лужа под ногами: %s" % what)
			for id: String in _all(c):
				if id != NOAH and _active(c, id) and _oil_at(c, _pos(c, id)):
					_slip(c, id)
		"down":
			for id: String in _all(c):
				if id != NOAH and _active(c, id) and Rules.dist(_pos(c, id), at) <= 1:
					_slip(c, id)
			tell("Рядом с ним все падают: %s" % what)


## Люди лагеря: клетка, взгляд, раны, смерть — обратно в мир.
func _sync_all(c: Dictionary) -> void:
	for uid: String in _ids(c):
		_sync(c, uid)


func _sync(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var code: String = str(u["npc"])
	if code == "" or not WorldState.npcs.has(code):
		return
	var w: Dictionary = WorldState.npcs[code]
	w["x"] = int(u["x"])
	w["y"] = int(u["y"])
	w["dir"] = int(u["dir"])
	w["wounds"] = int(u["wounds"])
	w["path"] = []
	if ["dead", "abducted"].has(str(u["out"])):
		w["out"] = str(u["out"])


# --- отпечаток и память намерений ----------------------------------------

## Только то, что относится к бою: бойцы (клетка, взгляд, раны, статусы, что видели, кто
## ранил), ножи на поле, боевой дух, ход, день/ночь, Ной. План не входит: он из отпечатка выводится.
func fingerprint() -> String:
	return _fp(WorldState.combat)


func _fp(c: Dictionary) -> String:
	var units: Dictionary = {}
	for uid: Variant in c["units"]:
		var u: Dictionary = (c["units"][uid] as Dictionary).duplicate(true)
		u.erase("plan")
		u.erase("hurt_by")
		u.erase("worked")  # отметка хода — только для усталости в конце раунда
		u.erase("order")  # порядок вступления (#111): отпечатки и память боя прежние
		u.erase("stamina")  # выносливость не меняется; в положении — сама усталость
		if int(u["tired"]) == 0:
			u.erase("tired")  # свежий: отпечатки прежних боёв не меняются
		units[uid] = u
	# Всё, что меняет решение бойца, — часть положения (раздел 15, «План и срыв»): у людей лагеря
	# долг и опьянение (они в мире), у всех — свет их клетки, предметы окружения на поле боя.
	var states: Dictionary = {}
	var lit: Dictionary = {}
	var aura: bool = false
	for uid: Variant in c["units"]:
		var u: Dictionary = c["units"][uid]
		var code: String = str(u["npc"])
		if code != "" and WorldState.npcs.has(code):
			states[uid] = [int(WorldState.npc_state(code, "drunk")), 1 if Catches.owed_in_time(code) else 0]
		lit[uid] = Senses.light_at(Vector2i(int(u["x"]), int(u["y"])))
		aura = aura or (u["traits"] as Array).has("superstitious") or (u["traits"] as Array).has("coward")
	var objects: Dictionary = {}
	for id: Variant in Actions.object_cells:
		if str(c["zone"]) != "" and Rules.in_zone(Actions.object_cells[id], str(c["zone"])):
			objects[id] = WorldState.objects.get(id, "")
	var data: Dictionary = {
		"turn": c["turn"], "units": units, "knives": c["knives"], "morale": c["morale"],
		"day": Clock.is_daylight(WorldState.step), "smoke": c["smoke"], "oil": c["oil"], "held": c["held"],
		"startled": c["startled"], "states": states, "lit": lit, "objects": objects,
	}
	if c.has("noah_guard"):
		data["noah_guard"] = c["noah_guard"]
	if str(c["attacker"]) != "enemy":
		data["attacker"] = c["attacker"]  # кто напал — ходит первым (по умолчанию враги — не пишется)
	if not (c["avengers"] as Array).is_empty():
		data["avengers"] = c["avengers"]  # только когда есть: иначе отпечатки прежних боёв не меняются
	if not (c["routed"] as Array).is_empty():
		data["routed"] = c["routed"]  # только когда есть: иначе отпечатки прежних боёв не меняются
	if int(c["noah_tired"]) > 0:
		data["noah_tired"] = c["noah_tired"]  # только когда устал: иначе отпечатки прежних боёв не меняются
	if int(c["noah_down"]) > 0:
		data["noah_down"] = c["noah_down"]
	if bool(c["jumped"]):
		data["jumped"] = true  # только когда уже вздрогнул: иначе отпечатки прежних боёв не меняются
	if Catches.is_outcast():
		data["outcast"] = true  # только когда изгой: иначе память прошлых боёв не сбивается
	if bool(c["noah"]):
		# Стадия стресса Ноя меняет решения только суеверных и трусов (аура смерти): она часть
		# положения, только если такие в бою есть — иначе смена стадии стирала бы всю память боя.
		data["noah"] = [WorldState.noah_x, WorldState.noah_y, WorldState.noah_dir, WorldState.noah_heading, WorldState.noah_wounds,
				WorldState.items["knives"], WorldState.hidden, Development.stage_index() if aura else -1,
				Senses.light_at(WorldState.noah_cell())]
	return JSON.stringify(data, "", true).sha256_text()


## Начало хода: кто вступил, кто кого видит, боевой дух, отпечаток, планы, память и значки.
func _begin_turn(c: Dictionary) -> void:
	_join_nearby(c)
	for uid: String in _ids(c):
		(c["units"][uid] as Dictionary)["hurt_by"] = ""
		(c["units"][uid] as Dictionary)["reacted"] = false
		(c["units"][uid] as Dictionary)["worked"] = false
	c["noah_reacted"] = false
	c["noah_worked"] = false
	c["ambush"] = false
	var smoke: Array = []
	for k: Variant in c["smoke"]:
		if int((k as Array)[2]) > int(c["turn"]):
			smoke.append(k)
	c["smoke"] = smoke
	CombatHolds._holder(c)
	_refresh_knowledge(c)
	CombatAI._update_morale(c)
	c["start_fp"] = _fp(c)
	var order: Array[String] = _plan_order(c)
	for uid: String in order:
		var u: Dictionary = c["units"][uid]
		u["plan"] = {} if str(u["out"]) != "" else CombatAI._choose_plan(c, uid)
		CombatAI._face_plan(c, uid)
	# Хватка — тоже план, если Ной рядом уже в начале хода (значок «схватит Ноя»). Решается после
	# всех планов: страх смерти считается по тому, кто в кого метит.
	for uid: String in order:
		if _active(c, uid) and CombatHolds._wants_grab(c, uid):
			c["units"][uid]["plan"] = {"way": "grab", "target": NOAH, "cell": [0, 0]}
	c["queue"] = _turn_order(c)
	c["qi"] = 0
	if not bool(c["noah"]):
		return
	# Ход идёт по очереди (_run_queue); Ной — в очереди своей стороны. Первый в очереди — сразу его ход.
	c["phase"] = "noah" if not (c["queue"] as Array).is_empty() and str(c["queue"][0]) == NOAH else "others"
	c["moves"] = CombatFatigue._noah_moves(c)
	c["acted"] = false
	c["second_knife"] = false
	# «Пуганый»: вздрогнул от громкого рядом — этот ход без действия, только шаги.
	if bool(c["startled"]):
		c["startled"] = false
		c["acted"] = true
		tell("Ной никак не опомнится: действие потеряно")
	for uid: String in order:
		if _active(c, uid) and str((c["units"][uid]["plan"] as Dictionary).get("target", "")) == NOAH:
			CombatMemory._note_turn(c)  # кто-то целится в Ноя — ход не пустой
			break
	CombatMemory._compute_shown(c)


## Значки этого хода: боец -> {value, seen}. Только интерфейс: в мир не входит, считается из
## Head.combat_memory в начале хода (после загрузки — заново, тем же способом).
var _shown: Dictionary = {}
var _shown_for: String = ""


func _ids(c: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for uid: Variant in c["units"]:
		out.append(str(uid))
	out.sort()
	return out


## Порядок выбора планов: сначала чужие стороны, потом свои — свои видят, кто целится в Ноя.
func _plan_order(c: Dictionary) -> Array[String]:
	var first: Array[String] = []
	var last: Array[String] = []
	for uid: String in _ids(c):
		if str(c["units"][uid]["side"]) == CAMP:
			last.append(uid)
		else:
			first.append(uid)
	return first + last


func _active(c: Dictionary, id: String) -> bool:
	# Драка до первой раны кончилась — даже удар вне очереди посреди шага её не продолжит.
	if bool(c["ended"]):
		return false
	if id == NOAH:
		return bool(c["noah"]) and WorldState.noah_wounds < NOAH_WOUNDS_MAX
	return (c["units"] as Dictionary).has(id) and str(c["units"][id]["out"]) == ""


func _pos(c: Dictionary, id: String) -> Vector2i:
	if id == NOAH:
		return WorldState.noah_cell()
	return Vector2i(int(c["units"][id]["x"]), int(c["units"][id]["y"]))


## Куда боец смотрит телом. У Ноя — тело (noah_heading), а не голова: голова за курсором — только
## для того, что видит игрок (noah_sees), спина и удары вне очереди — по телу (B9: «взгляд не наказуем»).
func _dir(c: Dictionary, id: String) -> int:
	return WorldState.noah_heading if id == NOAH else int(c["units"][id]["dir"])


func _side(c: Dictionary, id: String) -> String:
	return CAMP if id == NOAH else str(c["units"][id]["side"])


func _civilian(c: Dictionary, id: String) -> bool:
	return id != NOAH and str(c["units"][id]["ai"]) == "civilian"


func _down(c: Dictionary, id: String) -> bool:
	if id == NOAH:
		return int(c["noah_down"]) > 0
	return int(c["units"][id]["down"]) > 0


func _has_trait(c: Dictionary, id: String, t: String) -> bool:
	return id != NOAH and (c["units"][id]["traits"] as Array).has(t)


func _wounds_left(c: Dictionary, id: String) -> int:
	if id == NOAH:
		# Сколько ещё ударов выдержит: полураны округляются вверх (одна полурана — ещё один удар).
		return (NOAH_WOUNDS_MAX - WorldState.noah_wounds + WOUND_HALVES - 1) / WOUND_HALVES
	return int(c["units"][id]["wounds_max"]) - int(c["units"][id]["wounds"])


## Насколько боец опасен для людей: сила × оставшиеся раны. Ной слаб.
func _danger(c: Dictionary, id: String) -> int:
	if id == NOAH:
		return 1
	return int(c["units"][id]["power"]) * _wounds_left(c, id)


## Все, кто сейчас в бою (и Ной).
func _all(c: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if _active(c, NOAH):
		out.append(NOAH)
	for uid: String in _ids(c):
		if _active(c, uid):
			out.append(uid)
	return out


func _opponents(c: Dictionary, a: String, b: String) -> bool:
	return _side(c, a) != _side(c, b)


## a видит b прямо сейчас: конус a, свет, луч. Спрятавшегося Ноя — только вплотную.
## head — конус Ноя по голове (что видит игрок); иначе — по телу.
func _sees(c: Dictionary, a: String, b: String, head: bool = false) -> bool:
	var pa: Vector2i = _pos(c, a)
	var pb: Vector2i = _pos(c, b)
	if b == NOAH and WorldState.hidden and Rules.dist(pa, pb) > Perception.VIEW_HIDDEN:
		return false
	# Затаившегося бойца видно только вблизи; «Пуганый» Ной замечает дальше.
	if b != NOAH and bool(c["units"][b]["hidden"]) and Rules.dist(pa, pb) > _hidden_sight(a):
		return false
	return _see(c, pa, WorldState.noah_dir if head and a == NOAH else _dir(c, a), pb)


func _hidden_sight(a: String) -> int:
	return Perception.VIEW_HIDDEN + (JUMPY_SIGHT if a == NOAH and Development.has_scar("jumpy") else 0)


## Исполнитель смерти Ноя от бойца (каркас, раздел 2; #116): человек — его код, безымянный —
## «kind:вид», не видел Ной этого бойца — «неизвестный».
func executor(uid: String) -> String:
	var c: Dictionary = WorldState.combat
	if c.is_empty() or not (c["units"] as Dictionary).has(uid) or not noah_sees(uid):
		return LoopManager.UNKNOWN
	var u: Dictionary = c["units"][uid]
	if str(u["npc"]) != "":
		return str(u["npc"])
	return "kind:" + str(u["kind"]) if str(u["kind"]) != "" else LoopManager.UNKNOWN


## Видит ли Ной бойца сейчас (конус головы, свет, дым, затаившийся).
func noah_sees(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	return not c.is_empty() and (c["units"] as Dictionary).has(uid) and _active(c, NOAH) and _sees(c, NOAH, uid, true)


## Видит ли взгляд из from клетку to в бою: конус, свет, стены — и дым (сквозь него и внутри
## него не видно; вплотную — видно).
func _see(c: Dictionary, from: Vector2i, dir: int, to: Vector2i) -> bool:
	return Perception.can_see_cell(from, dir, to) and (Rules.dist(from, to) <= 1 or not _smoke_between(c, from, to))


func _smoke_at(c: Dictionary, cell: Vector2i) -> bool:
	for k: Variant in c["smoke"]:
		if int((k as Array)[0]) == cell.x and int((k as Array)[1]) == cell.y:
			return true
	return false


## Дым на линии между клетками, включая их самих.
func _smoke_between(c: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if (c["smoke"] as Array).is_empty():
		return false
	var x: int = a.x
	var y: int = a.y
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	while true:
		if _smoke_at(c, Vector2i(x, y)):
			return true
		if x == b.x and y == b.y:
			return false
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy
	return false


func _oil_at(c: Dictionary, cell: Vector2i) -> bool:
	for k: Variant in c["oil"]:
		if int((k as Array)[0]) == cell.x and int((k as Array)[1]) == cell.y:
			return true
	return false


## Поскользнулся в масле: боец падает (лежит до своего следующего действия), Ной теряет шаги.
func _slip(c: Dictionary, id: String) -> void:
	if id == NOAH:
		c["moves"] = 0
		tell("Ной поскользнулся в масле")
		return
	var u: Dictionary = c["units"][id]
	if int(u["down"]) > 0:
		return
	u["down"] = 1
	tell("%s поскользнулся и упал" % u["name"])
	CombatHolds._release(c, id)


## Каждый боец запоминает, где видел противников (последнее место).
func _refresh_knowledge(c: Dictionary) -> void:
	for uid: String in _ids(c):
		if not _active(c, uid):
			continue
		var u: Dictionary = c["units"][uid]
		for o: String in _all(c):
			if o != uid and _opponents(c, uid, o) and _sees(c, uid, o):
				var p: Vector2i = _pos(c, o)
				(u["seen"] as Dictionary)[o] = [p.x, p.y]


## Противники, о которых боец знает (видел в этом бою) и которые ещё в бою.
func _known(c: Dictionary, uid: String) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = c["units"][uid]["seen"]
	for o: String in _all(c):
		if o != uid and _opponents(c, uid, o) and seen.has(o):
			out.append(o)
	return out


func _occupied(c: Dictionary, except: String = "") -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for id: String in _all(c):
		if id != except:
			out.append(_pos(c, id))
	return out


## Путь по клеткам с занятыми клетками бойцов. Без первой клетки (где стоит).
## occ_in — занятые клетки, если уже посчитаны (_occupied того же бойца; копируется).
## Конечная клетка должна быть свободна: на клетку другого бойца пути нет (двое на одной клетке не стоят).
func _path(c: Dictionary, who: String, to: Vector2i, solid_units: bool = true, occ_in: Variant = null) -> Array[Vector2i]:
	var occ: Array[Vector2i] = []
	if solid_units:
		occ = (occ_in as Array[Vector2i]).duplicate() if occ_in != null else _occupied(c, who)
	var from: Vector2i = _pos(c, who)
	if to != from and occ.has(to):
		return [] as Array[Vector2i]
	for cell: Vector2i in occ:
		World.grid.set_point_solid(cell, true)
	var p: Array[Vector2i] = []
	if World.is_walkable(to) and (to == from or not occ.has(to)):
		p = World.grid.get_id_path(from, to)
	for cell: Vector2i in occ:
		World.grid.set_point_solid(cell, false)
	if not p.is_empty():
		p.remove_at(0)
	return p


## Клетки, куда боец дойдёт за ход (с самой клеткой, где стоит): клетка -> длина пути.
func _reachable(c: Dictionary, uid: String) -> Dictionary:
	var out: Dictionary = {}
	var me: Vector2i = _pos(c, uid)
	var moves: int = CombatFatigue._moves(c, uid)
	var occ: Array[Vector2i] = _occupied(c, uid)
	out[me] = 0
	for dx: int in range(-moves, moves + 1):
		for dy: int in range(-moves, moves + 1):
			var cell: Vector2i = me + Vector2i(dx, dy)
			if cell == me or occ.has(cell) or not World.is_walkable(cell):
				continue
			var p: Array[Vector2i] = _path(c, uid, cell, true, occ)
			if not p.is_empty() and p.size() <= moves:
				out[cell] = p.size()
	return out


func _in_reach(c: Dictionary, uid: String, from: Vector2i, target: String) -> bool:
	var to: Vector2i = _pos(c, target)
	var d: int = Rules.dist(from, to)
	return d >= 1 and d <= int(c["units"][uid]["reach"]) and (d <= 1 or Perception.line_clear(from, to))


## Дотянется ли за этот ход (грубо: дальность хода плюс досягаемость).
func _reachable_now(c: Dictionary, uid: String, target: String) -> bool:
	var u: Dictionary = c["units"][uid]
	var d: int = Rules.dist(_pos(c, uid), _pos(c, target))
	if str(u["ai"]) == "ranged":
		return d <= int(u["range"]) + CombatFatigue._moves(c, uid)
	return d <= CombatFatigue._moves(c, uid) + int(u["reach"])


## Если стоять в from лицом по dir, будут ли видны все эти бойцы.
func _cone_has(c: Dictionary, from: Vector2i, dir: int, ids: Array[String]) -> bool:
	for id: String in ids:
		if not Perception.can_see_cell(from, dir, _pos(c, id)):
			return false
	return true


## Шум: оборачивается только тот, у кого нет цели. Занятый боец на шаги не смотрит.
func _noise(c: Dictionary, cell: Vector2i, radius: int) -> void:
	for uid: String in _ids(c):
		if not _active(c, uid) or not _opponents(c, uid, NOAH):
			continue
		var u: Dictionary = c["units"][uid]
		var p: Dictionary = u["plan"]
		if not p.is_empty() and str(p["target"]) != "":
			continue
		if Rules.dist(_pos(c, uid), cell) <= radius:
			_turn(c, uid, Rules.dir_towards(_pos(c, uid), cell))
			(u["seen"] as Dictionary)[NOAH] = [cell.x, cell.y]


## Чья-то смерть рядом — шум: кто без цели и в пределах DEATH_NOISE клеток, оборачивается
## на упавшего (раздел 15: боец без цели оборачивается на шум). Где Ной, он от этого не знает.
const DEATH_NOISE: int = 6


func _death_noise(c: Dictionary, cell: Vector2i) -> void:
	for uid: String in _ids(c):
		if not _active(c, uid):
			continue
		var p: Dictionary = c["units"][uid]["plan"]
		if not p.is_empty() and str(p["target"]) != "":
			continue
		if Rules.dist(_pos(c, uid), cell) <= DEATH_NOISE and _pos(c, uid) != cell:
			_turn(c, uid, Rules.dir_towards(_pos(c, uid), cell))


func _unit_sees_noah(u: Dictionary) -> bool:
	if WorldState.hidden and Rules.dist(Vector2i(int(u["x"]), int(u["y"])), WorldState.noah_cell()) > Perception.VIEW_HIDDEN:
		return false
	return _see(WorldState.combat, Vector2i(int(u["x"]), int(u["y"])), int(u["dir"]), WorldState.noah_cell())


## Поворот: кто держит бойца и оказывается у него за спиной, бьёт вне очереди (уже в спину).
## Поворот всем телом (у Ноя — и голова к телу). Кто держит поворачивающегося под ударом и оказался
## у него за спиной, бьёт вне очереди. Голова Ноя в свой ход (look) сюда не ходит: за взгляд удара нет
## (ревью избыточности B9).
func _turn(c: Dictionary, id: String, dir: int) -> void:
	var old: int = WorldState.noah_heading if id == NOAH else _dir(c, id)
	if id == NOAH:
		WorldState.noah_dir = old  # сначала голова к телу: спина — по телу
	if dir == old:
		return
	var me: Vector2i = _pos(c, id)
	var behind: Array[String] = []
	# Держащий после поворота ушёл из передних клеток — бьёт вне очереди: сбоку — рана одна,
	# за спиной — две (сторона — по телу, решено автором 13 декабря 2026).
	for a: String in CombatStrikes._reactors(c):
		if CombatStrikes._can_react(c, a) and CombatStrikes._threatens(c, a, id) and not CombatStrikes._busy(c, a, id) \
				and CombatStrikes.side_of(me, old, _pos(c, a)) == "front" and CombatStrikes.side_of(me, dir, _pos(c, a)) != "front":
			behind.append(a)
	if id == NOAH:
		WorldState.noah_dir = dir
		WorldState.noah_heading = dir
	else:
		c["units"][id]["dir"] = dir
		_show({"k": "turn", "who": id, "dir": dir})
	for a: String in behind:
		if not _active(c, id):
			return
		CombatStrikes._react(c, a, id, "бьёт в открытую спину")


## Очередь хода (решено автором 13 декабря 2026): по одному бойцу с каждой стороны по очереди —
## свой, чужой, свой, чужой…; начинает напавшая сторона (attacker: данные боя, в драке — зачинщик);
## внутри стороны первым ходит тот, кто ближе к противнику, поровну — порядок в данных. Ной — в
## очереди своей стороны. Кончились бойцы у одной стороны — остальные другой ходят подряд.
## Небойцы (бегут или прячутся) — в конце. Считается в начале хода по положению, лежит в бою.
func _turn_order(c: Dictionary) -> Array[String]:
	var by_side: Dictionary = {}
	var tail: Array[String] = []
	var data_idx: Dictionary = {}
	for uid: Variant in c["units"]:
		data_idx[str(uid)] = int((c["units"][uid] as Dictionary)["order"])
	var ids: Array[String] = _ids(c)
	if bool(c["noah"]):
		ids.append(NOAH)
	for id: String in ids:
		if not _active(c, id):
			continue
		if _civilian(c, id):
			tail.append(id)
			continue
		var side: String = _side(c, id)
		var d: int = 1 << 20
		for o: String in ids:
			if _active(c, o) and _opponents(c, id, o) and not _civilian(c, o):
				d = mini(d, Rules.dist(_pos(c, id), _pos(c, o)))
		if not by_side.has(side):
			by_side[side] = []
		(by_side[side] as Array).append([d, int(data_idx.get(id, -1)), id])
	var sides: Array[String] = []
	for sd: Variant in by_side:
		sides.append(str(sd))
	sides.sort()
	var att: String = str(c["attacker"])
	if att == NOAH:
		att = CAMP  # напал сам Ной: его сторона начинает, и он — первым в ней (ниже)
	if sides.has(att):
		sides.erase(att)
		sides.push_front(att)
	for sd: String in sides:
		(by_side[sd] as Array).sort_custom(func(x: Array, y: Array) -> bool:
			return int(x[0]) < int(y[0]) or (int(x[0]) == int(y[0]) and int(x[1]) < int(y[1])))
	if str(c["attacker"]) == NOAH and by_side.has(CAMP):
		var camp: Array = by_side[CAMP]
		for j: int in range(camp.size()):
			if str((camp[j] as Array)[2]) == NOAH:
				camp.push_front(camp.pop_at(j))
				break
	var out: Array[String] = []
	var left: bool = true
	var k: int = 0
	while left:
		left = false
		for sd: String in sides:
			var lst: Array = by_side[sd]
			if k < lst.size():
				out.append(str((lst[k] as Array)[2]))
				left = true
		k += 1
	out.append_array(tail)
	return out


## Ход по очереди с места qi: до хода Ноя (время встаёт, остальные до него показаны), до хватки или
## до конца очереди — тогда мир живёт свои шаги раунда.
func _run_queue(c: Dictionary, s: int) -> void:
	if bool(c["noah"]):
		_show_begin(c)
	var queue: Array = c["queue"]
	while int(c["qi"]) < queue.size():
		if bool(c["ended"]) or (bool(c["noah"]) and LoopManager.has_pending_death()):
			break
		var uid: String = str(queue[int(c["qi"])])
		if uid == NOAH:
			if not _active(c, NOAH):
				c["qi"] = int(c["qi"]) + 1
				continue
			# Выдохся и сбит с ног — весь свой ход встаёт (раздел 15, «Усталость»).
			if _down(c, NOAH):
				c["noah_down"] = int(c["noah_down"]) - 1
				c["qi"] = int(c["qi"]) + 1
				tell("Ной поднимается")
				continue
			# Погоня: Ной за краем места боя. Никто из врагов его не видит или гонятся уже дольше,
			# чем гонятся в этом бою (chase_turns), — отстали: Ной ушёл.
			if int(c["chase"]) > 0 and not _noah_outside(c):
				c["chase"] = 0  # вернулся в место боя — погони больше нет
			if int(c["chase"]) > 0:
				var limit: int = int(combats.get(c["id"], {}).get("chase_turns", CHASE_TURNS))
				if not _enemy_sees_noah(c) or int(c["chase"]) > limit:
					_showing = false
					_escape(c)
					return
				c["chase"] = int(c["chase"]) + 1
			_showing = false
			if int(c["qi"]) > 0 and _check_end(c):
				return  # до Ноя уже ходили — может, бой кончился
			c["phase"] = "noah"
			# «Пуганый»: громкое случилось уже в этот ход, до хода Ноя, — действие потеряно сейчас.
			if bool(c["startled"]) and not bool(c["acted"]):
				c["startled"] = false
				c["acted"] = true
				tell("Ной никак не опомнится: действие потеряно")
			CombatMemory._compute_shown(c)
			return
		c["qi"] = int(c["qi"]) + 1
		if not _active(c, uid):
			continue
		_act_shown(c, uid)
		if str(c["phase"]) == "grab":
			_showing = false
			return  # показ встал: ждём ответа Ноя на хватку, потом очередь дальше
	_showing = false
	if LoopManager.has_pending_death() or not is_active():
		return
	if _check_end(c):
		return
	c["phase"] = "world"
	c["resume"] = s + int(combats[c["id"]]["round_steps"]) if combats.has(c["id"]) else s


## Все, кроме Ноя, ходят по коду, как до очереди сторон (для тестов: «Ной сходил — остальные»).
func _run_others(c: Dictionary) -> void:
	if bool(c["noah"]):
		_show_begin(c)
	for uid: String in _ids(c):
		if bool(c["ended"]) or (bool(c["noah"]) and LoopManager.has_pending_death()):
			break
		if _active(c, uid):
			_act_shown(c, uid)
			if str(c["phase"]) == "grab":
				break
	_showing = false


## Ной за краем места боя.
func _noah_outside(c: Dictionary) -> bool:
	return str(c["zone"]) != "" and not Rules.in_zone(WorldState.noah_cell(), str(c["zone"]))


## Видит ли Ноя хоть один враг, который ещё дерётся (не небоец, его сторона не бежит).
func _enemy_sees_noah(c: Dictionary) -> bool:
	for uid: String in _ids(c):
		if _active(c, uid) and _side(c, uid) != CAMP and not _civilian(c, uid) and not CombatAI._breaks(c, uid) \
				and _sees(c, uid, NOAH):
			return true
	return false


## Ной ушёл из боя незаметно: свои, которые ещё дерутся с врагами, досчитывают бой без него тем же
## кодом, что драка без Ноя (без пауз, итог — в мир), потом бой кончается для Ноя бегством.
func _escape(c: Dictionary) -> void:
	tell("Ной ушёл из боя")
	c["noah"] = false
	for _r: int in range(FINISH_ROUNDS):
		if not _sides_still_fight(c):
			break
		CombatFatigue._tire(c)
		c["turn"] = int(c["turn"]) + 1
		_begin_turn(c)
		_run_queue(c, WorldState.step)
	_sync_all(c)
	c["noah"] = true
	if not WorldState.combat.is_empty():
		_end(c, "flee")


## Ещё дерутся: есть свой боец (не Ной, не небоец) и враг, который знает хоть о ком-то из них.
func _sides_still_fight(c: Dictionary) -> bool:
	var camp: bool = false
	for uid: String in _ids(c):
		if _active(c, uid) and _side(c, uid) == CAMP and not _civilian(c, uid):
			camp = true
	if not camp:
		return false
	for uid: String in _ids(c):
		if not _active(c, uid) or _side(c, uid) == CAMP or _civilian(c, uid) or CombatAI._breaks(c, uid):
			continue
		for o: String in _known(c, uid):
			if o != NOAH and _side(c, o) == CAMP:
				return true
	return false


## Один боец делает свой ход (с показом и памятью боя).
func _act_shown(c: Dictionary, uid: String) -> void:
	var p: Dictionary = c["units"][uid]["plan"]
	# Скорость показа по новизне (#4): план, которого Ной у этого бойца ещё не видел, — медленно
	# (x1), знакомый — быстро (x5); хватка — всегда медленно. Удар по самому Ною — медленно (_show).
	var intent: String = CombatMemory._intent_of(c, uid)
	_show_slow = CombatHolds._wants_grab(c, uid) or (intent != "none"
			and not CombatMemory.IDLE_WAYS.has(str(p.get("way", ""))) and CombatMemory.seen_count(str(c["id"]), uid, intent) == 0)
	# Память боя: план засчитан, если боец был в конусе Ноя, когда его выполнял. Видел до
	# удара — запомнил до него (смертельный удар тоже: знание из жизни до смерти); вошёл в конус
	# по ходу — после, и в шаге смерти уже ничего (аудит 11.12, К5). Ударил, выстрелил или
	# схватил самого Ноя — засчитан всегда, и в спину, и насмерть: «меня ударили — я это помню»
	# (ревью Fable 11.12, Б1; новым в шаге смерти это не станет — Head.note_new молчит).
	var rec: bool = CombatMemory._records(c)
	var plan: String = CombatMemory._intent_of(c, uid) if rec else ""
	var seen: bool = rec and noah_sees(uid)
	if seen:
		CombatMemory._remember(c, uid, plan)
	_hit_noah = {}
	_actor = uid
	CombatAI._act(c, uid)
	_actor = ""
	var hit: bool = _hit_noah.has(uid)
	_hit_noah = {}
	if rec and not seen and (hit or noah_sees(uid)):
		CombatMemory._remember(c, uid, plan, hit)
	_sync(c, uid)


## Новая пачка показа: где кто стоит сейчас.
## Строка боя: в отладочный журнал (combat_log) и игроку (told) — сразу или в очереди показа.
## who — боец, над которым всплывает word (1–2 слова); пусто — только строка.
func tell(text: String, who: String = "", word: String = "") -> void:
	combat_log.emit(text)
	if _showing:
		_show({"k": "say", "who": who, "text": text, "word": word})
	else:
		told.emit(text, who, word)


## Очередь хода для показа (#4): [{uid, name, side, state}], state — done / now / next. Вне боя — пусто.
func queue_view() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return out
	var queue: Array = c["queue"]
	for i: int in range(queue.size()):
		var uid: String = str(queue[i])
		if uid != NOAH and (not (c["units"] as Dictionary).has(uid) or not _active(c, uid)):
			continue
		var state: String = "done" if i < int(c["qi"]) else ("now" if i == int(c["qi"]) else "next")
		out.append({"uid": uid, "name": "Ной" if uid == NOAH else _name(c, uid), "side": CAMP if uid == NOAH else _side(c, uid),
				"state": state})
	return out


## Боец на клетке, которого Ной сейчас видит (наведение мышью в бою). "" — нет такого.
func target_at(cell: Vector2i) -> String:
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return ""
	for uid: String in _ids(c):
		if _active(c, uid) and _pos(c, uid) == cell and noah_sees(uid):
			return uid
	return ""


## Сколько ран даст удар ножом Ноя по бойцу, если встать вплотную с каждой стороны его тела
## (сектора при наведении, #4): {front, side, back} — 0 значит «нож не возьмёт». Только показ.
func blow_preview(uid: String) -> Dictionary:
	var c: Dictionary = WorldState.combat
	var out: Dictionary = {}
	if c.is_empty() or not (c["units"] as Dictionary).has(uid):
		return out
	var tc: Vector2i = _pos(c, uid)
	var d: int = _dir(c, uid)
	for pair: Array in [["front", 0], ["side", 2], ["back", 4]]:
		out[pair[0]] = CombatStrikes._noah_blow(c, uid, tc + WorldState.DIRS[(d + int(pair[1])) % 8])
	return out


## Ход Ноя потрачен: шагов не осталось и действие сделано — остаётся только конец хода.
func noah_turn_spent() -> bool:
	return is_noah_turn() and CombatNoah.noah_cells_left() == 0 and bool(WorldState.combat["acted"])


## Чем кончился бой — строка для ленты (переписывается при конце боя).
static func end_line(outcome: String) -> String:
	return {"win": "Бой кончен: враги не держатся", "flee": ""}.get(outcome, "Бой кончен")  # уход — своя строка


func _show_begin(c: Dictionary) -> void:
	show_events.clear()
	show_from = {}
	for uid: String in _ids(c):
		show_from[uid] = [int(c["units"][uid]["x"]), int(c["units"][uid]["y"]), int(c["units"][uid]["dir"])]
	show_serial += 1
	_showing = true


func _show(e: Dictionary) -> void:
	if not _showing:
		return
	e["slow"] = _show_slow or str(e.get("target", "")) == NOAH
	show_events.append(e)


# --- щит из мяса и захват -------------------------------------------------


## Бой кончен, если у чужих не осталось бойцов. Возвращает true, если кончен.
func _check_end(c: Dictionary) -> bool:
	if not bool(c["noah"]):
		return bool(c["ended"])
	for uid: String in _ids(c):
		var u: Dictionary = c["units"][uid]
		if str(u["out"]) == "" and str(u["side"]) != CAMP and str(u["ai"]) != "civilian":
			return false
	_end(c, "win")
	return true


func _name(c: Dictionary, id: String) -> String:
	return "Ной" if id == NOAH else str(c["units"][id]["name"])


func _walk(c: Dictionary, uid: String, path: Array[Vector2i], limit: int) -> void:
	var u: Dictionary = c["units"][uid]
	var n: int = 0
	for cell: Vector2i in path:
		if n >= limit or not _active(c, uid):
			break
		# Уходит из-под удара — бьют по возможности (если бьющий не занят).
		CombatStrikes._provoke(c, uid)
		if not _active(c, uid):
			break
		var before: Vector2i = _pos(c, uid)
		u["dir"] = Rules.dir_towards(before, cell)
		u["x"] = cell.x
		u["y"] = cell.y
		u["hidden"] = false
		n += 1
		CombatFatigue._work(c, uid)
		_show({"k": "step", "who": uid, "cell": cell, "dir": int(u["dir"])})
		if _has_trait(c, uid, "thief") and ["flee", "steal"].has(str((u["plan"] as Dictionary).get("way", ""))):
			CombatNoah._pick_knife(c, uid, cell)
		CombatStrikes._zone_check(c, uid, before)
		if _active(c, uid) and _oil_at(c, cell):
			_slip(c, uid)
			break
		CombatNoah._ambush_check(c, uid)


func on_step(s: int) -> void:
	if not is_active():
		CombatFatigue._watch_quiet(s)
		return
	if WorldState.combat["phase"] != "world":
		return
	if s + 1 >= int(WorldState.combat["resume"]):
		var c: Dictionary = WorldState.combat
		CombatGoals._count_engaged(c)
		CombatFatigue._tire(c)
		CombatGoals._check_goals(c)
		if WorldState.combat.is_empty():
			return
		c["turn"] = int(c["turn"]) + 1
		_begin_turn(c)
		if CombatFatigue._maybe_quiet(c):
			return
		_run_queue(c, s)


# --- драка без Ноя --------------------------------------------------------

## Бой без Ноя между двумя людьми тем же кодом, без пауз, до первой раны.
## Раненый проиграл; оба злы. Клетки и раны — в мир.
## Насколько далеко слышна драка без Ноя (клеток).
const BRAWL_NOISE: int = 10


func brawl(a: String, b: String) -> void:
	var c: Dictionary = normalize({"id": "brawl", "turn": 1, "phase": "world", "units": {}, "noah": false,
			"until_wound": true, "zone": ""})
	_join(c, a)
	_join(c, b)
	if not ((c["units"] as Dictionary).has(a) and (c["units"] as Dictionary).has(b)):
		return
	c["units"][a]["side"] = "brawl_a"
	c["units"][b]["side"] = "brawl_b"
	c["attacker"] = "brawl_a"  # зачинщик — первый в start_brawl — бьёт первым
	for pair: Array in [[a, b], [b, a]]:
		var bp: Vector2i = _pos(c, str(pair[1]))
		(c["units"][pair[0]]["seen"] as Dictionary)[str(pair[1])] = [bp.x, bp.y]
		c["units"][pair[0]]["ai"] = "melee"
	var before: Dictionary = {a: int(c["units"][a]["wounds"]), b: int(c["units"][b]["wounds"])}
	for _r: int in range(BRAWL_ROUNDS):
		_begin_turn(c)
		_run_queue(c, WorldState.step)
		if bool(c["ended"]):
			break
		CombatFatigue._tire(c)
		c["turn"] = int(c["turn"]) + 1
	_sync_all(c)
	var loser: String = ""
	for id: String in [a, b]:
		if int(c["units"][id]["wounds"]) > int(before[id]):
			loser = id
	WorldState.set_npc_state(a, "mood", "angry")
	WorldState.set_npc_state(b, "mood", "angry")
	# После драки распорядок снова ведёт обоих (иначе стоят, где их бросило).
	for id: String in [a, b]:
		WorldState.npcs[id]["entry"] = -3
	# Драка шумит: кто слышит, оборачивается и идёт посмотреть (цепочка «драка отвлекает часового»).
	Perception.make_noise(WorldState.person_cell(a), BRAWL_NOISE, true)
	tell("Драка: %s и %s%s" % [ArcData.npc_name(a), ArcData.npc_name(b),
			", проиграл " + ArcData.npc_name(loser) if loser != "" else ""])


# --- Снаружи (интерфейс, тесты, другие модули): обёртки над частями боя в core/combat_*.gd ---

## Цели боя из данных: [{id, kind, turns, until, object, state, who, known_if, thought, on_success,
## on_fail}]. kind — GOAL_KINDS: hold (turns ходов или до until), reach (предмет на поле в состоянии
## state — сделано действием с ним), protect (who жив и не утащен), kill (who убит), leave (Ной ушёл
## за край поля). known_if — Ной знает цель (мысль в начале боя); без условий — знает всегда.
func compile_goals(raw: Array, units: Array, where: String, errors: Array[String]) -> Array[Dictionary]:
	return CombatGoals.compile_goals(raw, units, where, errors)

## Кого из затихшего боя Ной может атаковать сейчас (по коду).
func attack_targets() -> Array[String]:
	return CombatFatigue.attack_targets()

func quiet_name(uid: String) -> String:
	return CombatFatigue.quiet_name(uid)

## Ной нападает первым: бой снова, его сторона начинает, он — первый.
func attack(uid: String) -> void:
	CombatFatigue.attack(uid)

## Состояние цели боя для тестов и интерфейса отладки: done / failed / "".
func goal_status(id: String) -> String:
	return CombatGoals.goal_status(id)

## План бойца строкой для памяти намерений и значка: «strike:цель», «shoot:цель», «move», «flee», …
func intent(uid: String) -> String:
	return CombatMemory.intent(uid)

## Сколько раз Ной видел у этого бойца этот план (в этом бою).
func seen_count(cid: String, uid: String, plan: String) -> int:
	return CombatMemory.seen_count(cid, uid, plan)

## Значки хода (для тестов и интерфейса): боец -> {value, seen}.
func shown_icons() -> Dictionary:
	return CombatMemory.shown_icons()

## Значок над бойцом (только интерфейс), одинаково для врагов и своих: постоянно — только планы
## с Ноем, остальные — у бойца под курсором (решено 10 декабря 2026).
func icon(uid: String, hovered: bool) -> String:
	return CombatMemory.icon(uid, hovered)

## Насколько твёрд значок: 1 — бледный (видел раз), 2 — плотнее, 3 — твёрдый с контуром.
func icon_strength(uid: String) -> int:
	return CombatMemory.icon_strength(uid)

## «Увидел — знаю» (раздел 15): клетки, которые видимые противники Ноя держат под ударом, — только
## у тех, чей вид оружия Ной хоть раз видел в реакции (зона удара, удар вне очереди).
func known_threat_cells() -> Array[Vector2i]:
	return CombatMemory.known_threat_cells()

## С какой стороны удар по телу цели (решено автором 13 декабря 2026): по восьми направлениям от
## тела цели (у Ноя — noah_heading) к бьющему; удар издали — по направлению от цели к бьющему.
## Спереди — три клетки перед лицом, сбоку — две (слева и справа), сзади — три.
static func side_of(target_cell: Vector2i, target_dir: int, from: Vector2i) -> String:
	return CombatStrikes.side_of(target_cell, target_dir, from)

func command(verb: String, arg: String, s: int) -> void:
	CombatNoah.command(verb, arg, s)

## Поворот головы в бою (команда look в свой ход): без траты действия, конус идёт за взглядом,
## но голова не поворачивается дальше HEAD_TURN шагов (по 45°) от тела — назад не посмотреть
## (решено автором 10 декабря 2026). Тело — WorldState.noah_heading (шаг, удар, бросок или cface).
## За поворот головы удара вне очереди нет; в конце хода Ноя взгляд возвращается к телу (ревью
## избыточности B9).
func look(dir: int) -> void:
	CombatNoah.look(dir)

## Куда Ной может посмотреть, если хочет туда: ближайшее направление в пределах поворота головы.
static func head_dir(want: int) -> int:
	return CombatNoah.head_dir(want)

## Сколько клеток Ной ещё пройдёт в этот ход (крадучись — вдвое меньше).
func noah_cells_left() -> int:
	return CombatNoah.noah_cells_left()

## Затаиться (концепт, «Ход Ноя»): одна кнопка вместо «спрятаться» и «засады». Ной в укрытии;
## враг, вышедший на его линию, получает бросок сам (засада — до начала следующего хода).
func can_hide() -> bool:
	return CombatNoah.can_hide()

## Где Ной может затаиться: укрытие, а со «Скрытностью» 3 («Затаиться где угодно») — и тень
## (клетка не на свету).
func hide_spot(cell: Vector2i) -> bool:
	return CombatNoah.hide_spot(cell)

## Ширина зоны мини-игры для броска в бойца: -1 — брони нет, мини-игры нет;
## 0 — по этой броне сейчас не пробить. mode precise — точный бросок: объявляется до броска,
## вся зона сужается (мини-игра есть и по бездоспешному, можно промахнуться совсем).
func throw_zone(uid: String, mode: String = "body") -> float:
	return CombatStrikes.throw_zone(uid, mode)

## Порог «далеко» для броска Ноя: FAR_CELLS плюс клетка (число из данных) за ступень «Метания».
func far_cells() -> int:
	return CombatStrikes.far_cells()

## Первый бросок из укрытия попадает наверняка (концепт, «Скрытность в бою»): мини-игры нет.
func sure_hit() -> bool:
	return CombatStrikes.sure_hit()

## Что Ной может бросить сейчас: нож и вещи с боевым эффектом (items.json → combat), по порядку.
func throwables() -> Array[String]:
	return CombatStrikes.throwables()

func can_throw(uid: String, item: String = "knife") -> bool:
	return CombatStrikes.can_throw(uid, item)

## У цели в пределах броска броня может не пропускать нож. Интерфейс объяснит это при клике.
func can_target_throw(uid: String, item: String = "knife") -> bool:
	return CombatStrikes.can_target_throw(uid, item)

## Удар рядом. Схваченный Ной бьёт только держащего (даже своего) — со ступенью «Нож вблизи» 2.
func can_stab(uid: String) -> bool:
	return CombatStrikes.can_stab(uid)

func holder() -> String:
	return CombatHolds.holder()

func grip() -> String:
	return CombatHolds.grip()

func grab_zone() -> float:
	return CombatHolds.grab_zone()

## Вырваться: из слабого захвата — действие, из крепкого — весь ход.
func can_free() -> bool:
	return CombatHolds.can_free()

## Ступень усталости в идущем бою (для показа: поза, слово при наведении, значок Ноя). -1 — нет боя.
func tier(id: String) -> int:
	return CombatFatigue.tier(id)

## Слово при наведении: «запыхался», «выдохся»; свежий и вне боя — пусто. Чисел нет.
func tier_word(id: String) -> String:
	return CombatFatigue.tier_word(id)

## Значок Ноя в нижней полоске рядом с ранами, голодом и сном: ступень усталости словом, без чисел.
func noah_tired_icon() -> String:
	return CombatFatigue.noah_tired_icon()
