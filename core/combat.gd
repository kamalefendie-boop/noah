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

## Для интерфейса: что случилось в бою.
signal combat_log(text: String)
signal combat_ended(outcome: String)

const NOAH: String = "noah"
const CAMP: String = "camp"
const NOAH_MOVES: int = 4
## Крадущийся Ной в бою идёт вдвое медленнее, как в лагере: клетка стоит два шага хода
## (2 клетки за ход вместо 4); тишина шагов остаётся (решение автора, аудит 11.12, М5).
const SNEAK_STEP_COST: int = 2
## Здоровье Ноя — в полуранах (решено автором 10 декабря 2026): 4 полураны, удар в бою снимает
## одну рану — две полураны, удар в спину — четыре. Полурана — мелкие побои вне боя (wound:1,…).
const NOAH_WOUNDS_MAX: int = 4
const WOUND_HALVES: int = 2
## Насколько Ной в бою поворачивает голову без тела: шагов по 45° в каждую сторону.
const HEAD_TURN: int = 2
const THROW_RANGE: int = 6
## Сколько клеток проходит боец за ход, если в данных не сказано иное.
const UNIT_MOVES: int = 3
## Ширина зоны мини-игры (доля полосы): широкая, узкая; поправки.
const ZONE_WIDE: float = 0.4
const ZONE_NARROW: float = 0.2
const ZONE_SKILL_STEP: float = 0.1
const ZONE_NIGHT: float = 0.1
const ZONE_FAR: float = 0.05
## Дальше скольких клеток бросок считается «далёким» (штраф ZONE_FAR); «Метание» сдвигает порог
## на skills.json → throwing.numbers.far_cells за ступень (far_cells()).
const FAR_CELLS: int = 4
## Ключ реакции бойца в его памяти боя (не план: значком не показывается).
const REACT_KEY: String = "!react"
const ZONE_TREMOR: float = 0.05
## Точный бросок — центральная полоса такой доли от зоны.
const PRECISE_SHARE: float = 0.3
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
## ИИ: место, откуда удар не пробьёт цель (в лоб по броне), дороже — ищут бок или спину.
const PIERCE_MISS: int = 150
## Укрытие держит издалека: по цели в укрытии стреляют только с этой дистанции и ближе.
const COVER_CLOSE: int = 2
## Боевые эффекты брошенных вещей (items.json → combat): камень оглушает (цель теряет
## действие), горшок — дым на SMOKE_TURNS ходов, масло — лужа, вошедший падает.
const ITEM_EFFECTS: Array[String] = ["stun", "smoke", "oil"]
const SMOKE_TURNS: int = 2
## Хватка (щит из мяса): полоса той же мини-игры, что у броска; центр — PRECISE_SHARE полосы.
const GRAB_ZONE: float = 0.35
const GRAB_PANIC: float = 0.15
const GRAB_SURE: float = 0.1
## «Пуганый»: Ною легче увернуться от хватки (полоса шире) и затаившихся он видит дальше.
const GRAB_JUMPY: float = 0.1
const JUMPY_SIGHT: int = 2
## Гоблин с женщиной на руках тащит её медленнее (клеток за ход).
const CARRY_MOVES: int = 2
const MORALE_LABELS: Array[String] = ["держится", "дрогнула", "бежит"]
## Цели боя (раздел 15, «Цели боя»): код знает только виды, сами цели — данные боя.
const GOAL_KINDS: Array[String] = ["hold", "reach", "protect", "kill", "leave"]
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
## Планы без дела (ждёт, подойдёт, ищет): в память боя пишутся, но новым для цены застоя не считаются.
const IDLE_WAYS: Array[String] = ["wait", "move", "search"]
## Выносливость бойца (stamina; раздел 15, «Усталость»): по ней прибавка усталости за раунд.
const STAMINAS: Array[String] = ["tough", "normal", "weak"]
## Ступени усталости словами (при наведении): свежий — без слова.
const TIER_WORDS: Array[String] = ["", "запыхался", "выдохся"]
## Ступени: свежий, запыхался, выдохся.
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
			"camp": camp,
			"on_win": Rules.compile_effects(cd.get("on_win", []), where, errors),
			"on_flee": Rules.compile_effects(cd.get("on_flee", []), where, errors),
			"goals": compile_goals(cd.get("goals", []), units, where, errors),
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
	_check_fatigue(errors)
	for k: Variant in ArcData.kinds():
		for t: Variant in ((ArcData.kinds()[k] as Dictionary).get("traits", []) as Array):
			if not TRAITS.has(str(t)):
				errors.append("kinds.json: %s — неизвестная черта «%s»" % [k, t])


## Усталость (fatigue.json): прибавка по каждой выносливости, пороги по порядку. Нет файла — никто не устаёт.
func _check_fatigue(errors: Array[String]) -> void:
	var f: Dictionary = ArcData.fatigue_data()
	if f.is_empty():
		return
	var gain: Dictionary = f.get("gain", {})
	for st: String in STAMINAS:
		if not gain.has(st) or int(gain[st]) < 0:
			errors.append("fatigue.json: gain — нужна прибавка для %s (целое, не меньше 0)" % st)
	if int(f.get("winded", 0)) <= 0 or int(f.get("spent", 0)) <= int(f.get("winded", 0)):
		errors.append("fatigue.json: нужны winded > 0 и spent > winded")
	if not STAMINAS.has(str(f.get("noah_stamina", "weak"))):
		errors.append("fatigue.json: noah_stamina бывает %s" % ", ".join(STAMINAS))
	for k: String in ["noah_body_extra", "spent_moves"]:
		if int(f.get(k, 0)) < 0:
			errors.append("fatigue.json: %s — не меньше 0" % k)


## Цели боя из данных: [{id, kind, turns, until, object, state, who, known_if, thought, on_success,
## on_fail}]. kind — GOAL_KINDS: hold (turns ходов или до until), reach (предмет на поле в состоянии
## state — сделано действием с ним), protect (who жив и не утащен), kill (who убит), leave (Ной ушёл
## за край поля). known_if — Ной знает цель (мысль в начале боя); без условий — знает всегда.
func compile_goals(raw: Array, units: Array, where: String, errors: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Dictionary = {}
	var unit_ids: Dictionary = {}
	for u: Variant in units:
		unit_ids[str((u as Dictionary).get("id", ""))] = true
	for g: Variant in raw:
		var gd: Dictionary = g
		var gid: String = str(gd.get("id", ""))
		var at: String = "%s goals: %s" % [where, gid]
		if gid == "" or ids.has(gid):
			errors.append("%s — у цели нужен свой id" % at)
			continue
		ids[gid] = true
		var kind: String = str(gd.get("kind", ""))
		if not GOAL_KINDS.has(kind):
			errors.append("%s — kind бывает %s" % [at, ", ".join(GOAL_KINDS)])
			continue
		var until: int = -1
		if gd.has("until"):
			until = Clock.try_parse_time(str(gd["until"]))
			if until < 0:
				errors.append("%s — не разобрать until" % at)
		if kind == "hold" and int(gd.get("turns", 0)) <= 0 and until < 0:
			errors.append("%s — hold: нужно turns или until" % at)
		var obj: String = str(gd.get("object", ""))
		if kind == "reach":
			var states: Array = []
			for o: Variant in ArcData.objects():
				if str((o as Dictionary)["id"]) == obj:
					states = (o as Dictionary).get("states", [])
			if states.is_empty() or not states.has(str(gd.get("state", ""))):
				errors.append("%s — reach: нужен предмет (objects.json) и его состояние" % at)
		var who: String = str(gd.get("who", ""))
		if ["protect", "kill"].has(kind) and not unit_ids.has(who) and not ArcData.npcs().has(who):
			errors.append("%s — %s: нет бойца или человека «%s»" % [at, kind, who])
		out.append({
			"id": gid, "kind": kind, "turns": int(gd.get("turns", 0)), "until": until, "object": obj,
			"state": str(gd.get("state", "")), "who": who, "thought": str(gd.get("thought", "")),
			"known_if": Rules.compile_conditions(gd.get("known_if", []), at + " known_if", errors),
			"on_success": Rules.compile_effects(gd.get("on_success", []), at + " on_success", errors),
			"on_fail": Rules.compile_effects(gd.get("on_fail", []), at + " on_fail", errors),
		})
	return out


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
	return {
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
		"worked": bool(u.get("worked", false)),
	}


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
			combat_log.emit("Бой «%s» — после этого" % str(combats[id]["label"]))
		return
	# Затихший бой с тем же кодом начинается снова (первыми — враги); другой затихший — забыт.
	if not WorldState.quiet_combat.is_empty():
		if str(WorldState.quiet_combat["id"]) == id:
			_resume(WorldState.quiet_combat, "enemy", "")
			return
		_forget_quiet()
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
		units[str(ud["id"])] = _normalize_unit(unit)
	var goals: Dictionary = {}
	for g: Dictionary in cd.get("goals", []):
		goals[str(g["id"])] = ""
	var c: Dictionary = normalize({"id": id, "turn": 1, "phase": "noah", "units": units, "zone": cd["zone"], "noah": true,
			"goals": goals, "attacker": str(cd.get("attacker", "enemy"))})
	WorldState.combat = c
	_collect_knives(c)
	show_events.clear()
	show_from = {}
	for n: String in cd["camp"]:
		_join(c, n)
	_begin_turn(c)
	# Враги никого со стороны Ноя не заметили (тихий вход) — бой сразу затихает и ждёт в мире.
	if _maybe_quiet(c):
		return
	_enter_noah()
	combat_log.emit("Бой: %s" % cd["label"])
	c["announced"] = true
	_announce_goals(cd)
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

## Видел ли кто-то из врагов (ещё в бою) в этом бою кого-нибудь со стороны Ноя.
func _noticed(c: Dictionary) -> bool:
	for uid: String in _ids(c):
		if not _active(c, uid) or _side(c, uid) == CAMP:
			continue
		for k: Variant in c["units"][uid]["seen"]:
			var o: String = str(k)
			if o == NOAH or ((c["units"] as Dictionary).has(o) and _side(c, o) == CAMP):
				return true
	return false


## Начало хода: если враги никого со стороны Ноя в этом бою не видели — бой затихает. true — затих.
func _maybe_quiet(c: Dictionary) -> bool:
	if no_quiet or not bool(c["noah"]) or bool(c["ended"]) or _noticed(c):
		return false
	_go_quiet(c)
	return true


## Пошаговый режим кончается, бой ждёт в мире (WorldState.quiet_combat): враги на своих клетках и
## смотрят туда же, раны прежние, усталость сброшена. Люди лагеря возвращаются к распорядку (снова
## вступят, когда бой начнётся). Брошенные ножи — на землю. Отложенный бой начинается.
func _go_quiet(c: Dictionary) -> void:
	_sync_all(c)
	for uid: String in _ids(c):
		var u: Dictionary = c["units"][uid]
		if _side(c, uid) == CAMP:
			var code: String = str(u["npc"])
			if code != "" and WorldState.npcs.has(code):
				WorldState.npcs[code]["entry"] = -3
			(c["units"] as Dictionary).erase(uid)
			continue
		u["tired"] = 0
		u["worked"] = false
		u["down"] = 0
		u["lost"] = 0
		u["plan"] = {}
	c["noah_tired"] = 0
	c["noah_worked"] = false
	c["noah_down"] = 0
	for k: Variant in c["knives"]:
		WorldState.ground.append([int((k as Array)[0]), int((k as Array)[1]), KNIFE_ITEM])
	c["knives"] = []
	c["smoke"] = []
	c["oil"] = []
	c["chase"] = 0
	c["phase"] = "quiet"
	var pending: Array = (c["pending"] as Array).duplicate()
	c["pending"] = []
	WorldState.quiet_combat = c
	WorldState.combat = {}
	show_events.clear()
	_showing = false
	combat_log.emit("Бой затих: Ноя никто не заметил")
	for id: Variant in pending:
		start(str(id))


## Затихший бой забыт (начался другой): враги остаются, где стояли, — как люди в мире их больше нет.
func _forget_quiet() -> void:
	WorldState.quiet_combat = {}


## Каждый шаг мира: не видит ли кто-то из врагов затихшего боя Ноя или кого-то из лагеря — тогда бой
## снова, первыми ходят враги.
func _watch_quiet(_s: int) -> void:
	var c: Dictionary = WorldState.quiet_combat
	if c.is_empty() or LoopManager.has_pending_death():
		return
	var codes: Array[String] = ArcData.npc_codes()
	for uid: String in _ids(c):
		if not _active(c, uid) or _side(c, uid) == CAMP or _civilian(c, uid):
			continue
		if _sees(c, uid, NOAH):
			_resume(c, "enemy", "")
			return
		var at: Vector2i = _pos(c, uid)
		for code: String in codes:
			var w: Dictionary = WorldState.npcs[code]
			if str(w["out"]) != "":
				continue
			var cell: Vector2i = Vector2i(int(w["x"]), int(w["y"]))
			if Rules.dist(at, cell) <= Perception.view_range(cell) and _see(c, at, _dir(c, uid), cell):
				_resume(c, "enemy", code)
				return


## Затихший бой начинается снова. attacker — кто напал и ходит первым (enemy или noah); spotted — кого
## из лагеря увидели враги (вступает сразу).
func _resume(c: Dictionary, attacker: String, spotted: String) -> void:
	WorldState.quiet_combat = {}
	c["attacker"] = attacker
	c["turn"] = int(c["turn"]) + 1
	c["phase"] = "noah"
	WorldState.noah_dir = WorldState.noah_heading
	WorldState.combat = c
	_collect_knives(c)
	show_events.clear()
	show_from = {}
	if spotted != "":
		_join(c, spotted)
	for n: String in combats.get(str(c["id"]), {}).get("camp", []):
		_join(c, n)
	_begin_turn(c)
	_enter_noah()
	combat_log.emit(("Ной нападает: %s" if attacker == NOAH else "Бой снова: %s")
			% str(combats.get(str(c["id"]), {}).get("label", c["id"])))
	if not bool(c["announced"]) and combats.has(str(c["id"])):
		c["announced"] = true
		_announce_goals(combats[str(c["id"])])
	_run_queue(c, WorldState.step)


## «Напасть» (b:attack:<боец>): боец затихшего боя, которого Ной видит и до которого дотянется
## ножом вплотную или броском.
func can_attack(uid: String) -> bool:
	var c: Dictionary = WorldState.quiet_combat
	if c.is_empty() or is_active() or not (c["units"] as Dictionary).has(uid) or not _active(c, uid):
		return false
	if _side(c, uid) == CAMP or not _sees(c, NOAH, uid, true):
		return false
	var d: int = Rules.dist(WorldState.noah_cell(), _pos(c, uid))
	if d <= 1 and int(WorldState.items["knives"]) > 0:
		return true
	return not throwables().is_empty() and _can_hit_from(c, WorldState.noah_cell(), _pos(c, uid))


## Кого из затихшего боя Ной может атаковать сейчас (по коду).
func attack_targets() -> Array[String]:
	var out: Array[String] = []
	var c: Dictionary = WorldState.quiet_combat
	if c.is_empty():
		return out
	for uid: String in _ids(c):
		if can_attack(uid):
			out.append(uid)
	return out


func quiet_name(uid: String) -> String:
	var c: Dictionary = WorldState.quiet_combat
	return _name(c, uid) if not c.is_empty() and (c["units"] as Dictionary).has(uid) else uid


## Ной нападает первым: бой снова, его сторона начинает, он — первый.
func attack(uid: String) -> void:
	if can_attack(uid):
		_resume(WorldState.quiet_combat, NOAH, "")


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
		"stamina": str(nd.get("stamina", "normal")),
	})
	_prepared(c, code)
	combat_log.emit("%s вступает в бой" % nd.get("name", code) if fighter else "%s в бою — бежит" % nd.get("name", code))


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
	var closed: Array[Array] = _close_goals(c, outcome)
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

## Начало боя: Ной вспоминает цель строкой мысли, если знает её (known_if), — первую такую по
## порядку в данных. На экране цели нет (раздел 15). Только интерфейс: в прогонах молчит.
func _announce_goals(cd: Dictionary) -> void:
	if SnapshotBuilder.building or Development.simulating:
		return
	for g: Dictionary in cd.get("goals", []):
		if str(g["thought"]) != "" and Rules.check(g["known_if"]):
			World.noah_thought.emit("combat_goal", str(g["thought"]))
			return


## Конец раунда: цели проверяются по миру; решённая — её последствия в мир. Проваленная цель
## бой не кончает (поражение одно — смерть Ноя).
func _check_goals(c: Dictionary) -> void:
	var fx: Array = []
	for g: Dictionary in combats.get(str(c["id"]), {}).get("goals", []):
		if str((c["goals"] as Dictionary).get(g["id"], "")) != "":
			continue
		var st: String = _goal_now(c, g)
		if st != "":
			c["goals"][g["id"]] = st
			combat_log.emit("Цель «%s»: %s" % [g["id"], "сделано" if st == "done" else "провалено"])
			fx.append(g["on_success"] if st == "done" else g["on_fail"])
			if st == "done" and str(g["kind"]) == "hold":
				_rout_enemies(c)  # продержались — враги отступают: их сторона бежит
	for f: Variant in fx:
		Rules.apply(f)


## Конец раунда: засчитать ход «продержаться», если хоть один враг (не бегущий) видит кого-то со
## стороны Ноя или знает, где его видел, — ищет (решено автором 13 декабря 2026: отсидеться не выйдет,
## но и ходы, пока о тебе не знают, не идут).
func _count_engaged(c: Dictionary) -> void:
	if not bool(c["noah"]):
		return
	for uid: String in _ids(c):
		if not _active(c, uid) or _side(c, uid) == CAMP or _civilian(c, uid) or _breaks(c, uid):
			continue
		for o: String in _all(c):
			if _active(c, o) and _side(c, o) == CAMP and (_sees(c, uid, o) or (c["units"][uid]["seen"] as Dictionary).has(o)):
				c["engaged_turns"] = int(c["engaged_turns"]) + 1
				return


## Враги отступают: их стороны бегут до конца боя (вожак уже не удержит).
func _rout_enemies(c: Dictionary) -> void:
	for uid: String in _ids(c):
		var side: String = _side(c, uid)
		if side != CAMP and not (c["routed"] as Array).has(side):
			(c["routed"] as Array).append(side)
	_update_morale(c)


## Что с целью сейчас: done / failed / "" (ещё не ясно).
func _goal_now(c: Dictionary, g: Dictionary) -> String:
	match str(g["kind"]):
		"hold":
			# Ходы «продержаться» идут, только пока враги знают о стороне Ноя (_count_engaged).
			if (int(g["turns"]) > 0 and int(c["engaged_turns"]) >= int(g["turns"])) \
					or (int(g["until"]) >= 0 and WorldState.step >= int(g["until"])):
				return "done"
		"reach":
			if str(WorldState.objects.get(g["object"], "")) == str(g["state"]):
				return "done"
		"protect":
			if ["dead", "abducted"].has(_goal_out(c, str(g["who"]))):
				return "failed"
		"kill":
			var out: String = _goal_out(c, str(g["who"]))
			if out == "dead":
				return "done"
			if out != "" and out != "carried":
				return "failed"
	return ""


## Конец боя: что осталось нерешённым, решается по исходу. Возвращает [[цель, последствия]] —
## применяются после того, как бой убран из мира.
func _close_goals(c: Dictionary, outcome: String) -> Array[Array]:
	var out: Array[Array] = []
	for g: Dictionary in combats.get(str(c["id"]), {}).get("goals", []):
		if str((c["goals"] as Dictionary).get(g["id"], "")) != "":
			continue
		var st: String = _goal_now(c, g)
		if st == "":
			match str(g["kind"]):
				"hold":
					st = "done" if outcome == "win" else "failed"
				"protect":
					st = "done"
				"leave":
					st = "done" if outcome == "flee" else "failed"
				_:
					st = "failed"
		c["goals"][g["id"]] = st
		out.append([g["id"], g["on_success"] if st == "done" else g["on_fail"]])
	return out


## Выбыл ли боец или человек лагеря (код бойца или человека): причина или "".
func _goal_out(c: Dictionary, who: String) -> String:
	if (c["units"] as Dictionary).has(who):
		return str(c["units"][who]["out"])
	if WorldState.npcs.has(who):
		return str(WorldState.npcs[who]["out"])
	return ""


## Состояние цели боя для тестов и интерфейса отладки: done / failed / "".
func goal_status(id: String) -> String:
	if not is_active():
		return ""
	return str((WorldState.combat["goals"] as Dictionary).get(id, ""))


# --- подготовка доходит до боя ------------------------------------------------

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
	if not is_noah_turn() or bool(WorldState.combat["acted"]) or _holder(WorldState.combat) != "":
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
	combat_log.emit("Ной: %s" % act["label"])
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
			combat_log.emit("Дым вокруг: %s" % what)
		"oil":
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var cell: Vector2i = at + Vector2i(dx, dy)
					if World.is_walkable(cell) and not _oil_at(c, cell):
						(c["oil"] as Array).append([cell.x, cell.y])
			combat_log.emit("Лужа под ногами: %s" % what)
			for id: String in _all(c):
				if id != NOAH and _active(c, id) and _oil_at(c, _pos(c, id)):
					_slip(c, id)
		"down":
			for id: String in _all(c):
				if id != NOAH and _active(c, id) and Rules.dist(_pos(c, id), at) <= 1:
					_slip(c, id)
			combat_log.emit("Рядом с ним все падают: %s" % what)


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
	_holder(c)
	_refresh_knowledge(c)
	_update_morale(c)
	c["start_fp"] = _fp(c)
	var order: Array[String] = _plan_order(c)
	for uid: String in order:
		var u: Dictionary = c["units"][uid]
		u["plan"] = {} if str(u["out"]) != "" else _choose_plan(c, uid)
		_face_plan(c, uid)
	# Хватка — тоже план, если Ной рядом уже в начале хода (значок «схватит Ноя»). Решается после
	# всех планов: страх смерти считается по тому, кто в кого метит.
	for uid: String in order:
		if _active(c, uid) and _wants_grab(c, uid):
			c["units"][uid]["plan"] = {"way": "grab", "target": NOAH, "cell": [0, 0]}
	c["queue"] = _turn_order(c)
	c["qi"] = 0
	if not bool(c["noah"]):
		return
	# Ход идёт по очереди (_run_queue); Ной — в очереди своей стороны. Первый в очереди — сразу его ход.
	c["phase"] = "noah" if not (c["queue"] as Array).is_empty() and str(c["queue"][0]) == NOAH else "others"
	c["moves"] = _noah_moves(c)
	c["acted"] = false
	c["second_knife"] = false
	# «Пуганый»: вздрогнул от громкого рядом — этот ход без действия, только шаги.
	if bool(c["startled"]):
		c["startled"] = false
		c["acted"] = true
		combat_log.emit("Ной никак не опомнится: действие потеряно")
	for uid: String in order:
		if _active(c, uid) and str((c["units"][uid]["plan"] as Dictionary).get("target", "")) == NOAH:
			_note_turn(c)  # кто-то целится в Ноя — ход не пустой
			break
	_compute_shown(c)


## Ход боя, до которого Ной раньше не доживал, — новое для цены застоя и «в этот раз — дальше», но
## только если в этот ход кто-то целился в Ноя или Ной нападал: пустые ходы нового не дают и
## двойную цену смерти не обходят (ревью Fable 11.12, П9). В шаге смерти — ничего (К5).
func _note_turn(c: Dictionary) -> void:
	if not _records(c) or LoopManager.has_pending_death():
		return
	var cid: String = str(c["id"])
	if int(c["turn"]) <= int(Head.combat_turns.get(cid, 0)):
		return
	Head.combat_turns[cid] = int(c["turn"])
	Head.note_new()
	Head.further += 1  # «В этот раз — дальше»


## План бойца строкой для памяти намерений и значка: «strike:цель», «shoot:цель», «move», «flee», …
func intent(uid: String) -> String:
	return _intent_of(WorldState.combat, uid)


func _intent_of(c: Dictionary, uid: String) -> String:
	var u: Dictionary = c["units"][uid]
	var p: Dictionary = u["plan"]
	if p.is_empty():
		return "none"
	var way: String = str(p["way"])
	return way + ":" + str(p["target"]) if str(p["target"]) != "" else way


## Подпись значка: «⚔ Ноя», «➶ Сивого»… target — код бойца.
func intent_label(value: String) -> String:
	var parts: PackedStringArray = value.split(":")
	var way: String = parts[0]
	var who: String = ""
	if parts.size() > 1:
		who = "Ноя" if parts[1] == NOAH else str((WorldState.combat.get("units", {}) as Dictionary).get(parts[1], {}).get("name", parts[1]))
	match way:
		"strike":
			return "⚔ ударит " + who
		"shoot":
			return "➶ выстрелит в " + who
		"move":
			return "→ подойдёт"
		"flee":
			return "↺ побежит"
		"search":
			return "? ищет " + who
		"steal":
			return "✋ стащит нож"
		"abduct":
			return "⇠ утащит " + who
		"guard":
			return "🛡 прикроет Ноя от " + who
		"grab":
			return "✋ схватит Ноя"
		"wait":
			return "· ждёт"
	return ""


# --- память боя и значки (раздел 15, «Память боя — по бойцам», «Ложные значки») -------------

## Значки этого хода: боец -> {value, seen}. Только интерфейс: в мир не входит, считается из
## Head.combat_memory в начале хода (после загрузки — заново, тем же способом).
var _shown: Dictionary = {}
var _shown_for: String = ""


func _shown_key(c: Dictionary) -> String:
	return "%s:%d:%d" % [str(c["id"]), int(c["turn"]), Head.total_lives]


## Пишет ли бой в голову: только бой с Ноем и не пассивный прогон.
func _records(c: Dictionary) -> bool:
	return bool(c["noah"]) and not SnapshotBuilder.building and not Development.simulating


## Ной видел, как боец выполнял план: +1 в памяти этого боя у этого бойца. hit — боец ударил,
## выстрелил или схватил самого Ноя: помнится и в шаге смерти (убийца). Новым для цены застоя
## план без дела (IDLE_WAYS) не считается, а в шаге смерти нового нет вовсе (Head.note_new).
func _remember(c: Dictionary, uid: String, plan: String, hit: bool = false) -> void:
	if not _records(c) or plan == "none" or (LoopManager.has_pending_death() and not hit):
		return
	var cid: String = str(c["id"])
	if not Head.combat_memory.has(cid):
		Head.combat_memory[cid] = {}
	var units: Dictionary = Head.combat_memory[cid]
	if not units.has(uid):
		units[uid] = {}
	var plans: Dictionary = units[uid]
	# Пустой план (ждёт, подойдёт, ищет) — не новое (ревью Fable 11.12, П9); в шаге смерти — тоже.
	var fresh: bool = not IDLE_WAYS.has(plan.get_slice(":", 0)) and not LoopManager.has_pending_death()
	if int(plans.get(plan, 0)) == 0 and fresh:
		SessionLog.combat_new(plan)  # лог: новое в памяти боя — награда жизни
	if int(plans.get(plan, 0)) < 3 and fresh:
		# План или реакция этого бойца в первый, второй или третий раз — для цены застоя это новое
		# («стало твёрже», ревью наград R1); с четвёртого — уже застой.
		Head.note_new()
	plans[plan] = int(plans.get(plan, 0)) + 1
	Head.dirty = true


## Сколько раз Ной видел у этого бойца этот план (в этом бою).
func seen_count(cid: String, uid: String, plan: String) -> int:
	return int(((Head.combat_memory.get(cid, {}) as Dictionary).get(uid, {}) as Dictionary).get(plan, 0))


## Вид оружия для «увидел — знаю»: копьё (досягаемость 2+), тяжёлое, лёгкое.
func weapon_kind(uid: String) -> String:
	return _weapon_kind(WorldState.combat, uid)


func _weapon_kind(c: Dictionary, uid: String) -> String:
	var u: Dictionary = c["units"][uid]
	if int(u["reach"]) >= 2:
		return "reach"
	return "heavy" if str(u["weapon"]) == "heavy" else "light"


## Значки хода: над бойцом — его настоящий план, если Ной этот план у него уже видел. На стрессе
## значок может врать (правило трёх раз): виденный раз — с шансом из stress.json, дважды — реже,
## трижды — никогда. Врёт ли — решает голова один раз за жизнь на план бойца (без мигания).
func _compute_shown(c: Dictionary) -> void:
	_shown = {}
	_shown_for = _shown_key(c)
	var cid: String = str(c["id"])
	for uid: String in _ids(c):
		var u: Dictionary = c["units"][uid]
		if str(u["out"]) != "" or (u["plan"] as Dictionary).is_empty():
			continue
		var real: String = intent(uid)
		var n: int = seen_count(cid, uid, real)
		if n <= 0:
			continue
		var value: String = real
		if _lies(cid, uid, real, n):
			value = _false_plan(cid, uid, real)
		_shown[uid] = {"value": value, "seen": mini(n, 3)}


func _lies(cid: String, uid: String, plan: String, seen: int) -> bool:
	if seen >= 3:
		return false
	var odds: Array = Development.stage().get("false_icons", [])
	if odds.size() < seen or int(odds[seen - 1]) <= 1:
		return false
	var key: String = "lie:%s:%d:%s:%s:%s" % [str(Rng.head.seed), Head.total_lives, cid, uid, plan]
	return Variants._roll(key, int(odds[seen - 1])) == 0


## Неверный значок: другой план, который Ной у этого бойца видел, а если других не было —
## «подойдёт» вместо удара и удар по Ною вместо всего остального.
func _false_plan(cid: String, uid: String, real: String) -> String:
	var others: Array = ((Head.combat_memory.get(cid, {}) as Dictionary).get(uid, {}) as Dictionary).keys()
	others.erase(real)
	others.erase(REACT_KEY)
	others.sort()
	if not others.is_empty():
		var key: String = "lie_pick:%s:%d:%s:%s:%s" % [str(Rng.head.seed), Head.total_lives, cid, uid, real]
		return str(others[Variants._roll(key, others.size())])
	return "move" if not real.begins_with("move") else "strike:" + NOAH


## Значки хода (для тестов и интерфейса): боец -> {value, seen}.
func shown_icons() -> Dictionary:
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return {}
	if _shown_for != _shown_key(c):
		_compute_shown(c)
	return _shown


## План с Ноем: ударит или выстрелит в Ноя, схватит, прикроет, утащит.
static func involves_noah(value: String) -> bool:
	return value.ends_with(":" + NOAH) or value.begins_with("guard") or value.begins_with("grab")


## Значок над бойцом (только интерфейс), одинаково для врагов и своих: постоянно — только планы
## с Ноем, остальные — у бойца под курсором (решено 10 декабря 2026).
func icon(uid: String, hovered: bool) -> String:
	var shown: Dictionary = shown_icons()
	if not shown.has(uid):
		return ""
	var value: String = str(shown[uid]["value"])
	if not hovered and not involves_noah(value):
		return ""
	return intent_label(value)


## Насколько твёрд значок: 1 — бледный (видел раз), 2 — плотнее, 3 — твёрдый с контуром.
func icon_strength(uid: String) -> int:
	var shown: Dictionary = shown_icons()
	return int(shown[uid]["seen"]) if shown.has(uid) else 0


## «Увидел — знаю» (раздел 15): клетки, которые видимые противники Ноя держат под ударом, — только
## у тех, чей вид оружия Ной хоть раз видел в реакции (зона удара, удар вне очереди).
func known_threat_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c: Dictionary = WorldState.combat
	if c.is_empty() or not bool(c["noah"]):
		return out
	for uid: String in _ids(c):
		if not _active(c, uid) or not _opponents(c, uid, NOAH) or not noah_sees(uid):
			continue
		if int(Head.reactions_seen.get(_weapon_kind(c, uid), 0)) <= 0:
			continue
		var at: Vector2i = _pos(c, uid)
		var r: int = _reach(c, uid)
		for dx: int in range(-r, r + 1):
			for dy: int in range(-r, r + 1):
				var cell: Vector2i = at + Vector2i(dx, dy)
				if cell == at or out.has(cell) or not World.is_walkable(cell):
					continue
				var d: int = Rules.dist(at, cell)
				if d > 1 and not Perception.line_clear(at, cell):
					continue
				if _see(c, at, _dir(c, uid), cell):
					out.append(cell)
	return out


# --- кто где, кто кого видит ------------------------------------------------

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


func _armor(c: Dictionary, id: String) -> String:
	return "none" if id == NOAH else str(c["units"][id]["armor"])


## Броня против конкретного удара: щит спереди (armor_front) закрывает только перёд, и только когда
## цель видит бьющего.
func _armor_vs(c: Dictionary, target: String, attacker: String, from: Vector2i = Vector2i(-99, -99)) -> String:
	if target != NOAH and bool(c["units"][target]["armor_front"]):
		var k: Dictionary = _blow_kind(c, target, attacker, from)
		if str(k["side"]) != "front" or bool(k["unaware"]):
			return "none"
	return _armor(c, target)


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


## Видит ли Ной бойца сейчас (конус головы, свет, дым, затаившийся).
func noah_sees(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	return not c.is_empty() and (c["units"] as Dictionary).has(uid) and _active(c, NOAH) and _sees(c, NOAH, uid, true)


## Громкое рядом с Ноем (удар тяжёлым, чья-то смерть): «Пуганый» вздрагивает.
func _loud(c: Dictionary, cell: Vector2i, by: String, death: bool = false) -> void:
	# «Пуганый» вздрагивает один раз за бой — от первого громкого (решено автором 13 декабря 2026).
	if not bool(c["noah"]) or by == NOAH or bool(c["startled"]) or bool(c["jumped"]) or not _active(c, NOAH):
		return
	# «Онемевший» (шрам «кошмаров»): смерть и кровь рядом больше не пугают — только шум.
	if death and Development.has_scar("numb"):
		return
	if Development.has_scar("jumpy") and Rules.dist(cell, WorldState.noah_cell()) <= Perception.JUMPY_NEAR:
		c["startled"] = true
		c["jumped"] = true
		combat_log.emit("Ной вздрагивает")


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
		combat_log.emit("Ной поскользнулся в масле")
		return
	var u: Dictionary = c["units"][id]
	if int(u["down"]) > 0:
		return
	u["down"] = 1
	combat_log.emit("%s поскользнулся и упал" % u["name"])
	_release(c, id)


## Удар b по a: a его не ждёт, если не видит b (или лежит).
## Ждёт ли a удара от b (лежит, сбоку, сзади или не видит спереди — не ждёт).
func _unaware_of(c: Dictionary, a: String, b: String) -> bool:
	return bool(_blow_kind(c, a, b)["unaware"])


## С какой стороны удар по телу цели (решено автором 13 декабря 2026): по восьми направлениям от
## тела цели (у Ноя — noah_heading) к бьющему; удар издали — по направлению от цели к бьющему.
## Спереди — три клетки перед лицом, сбоку — две (слева и справа), сзади — три.
static func side_of(target_cell: Vector2i, target_dir: int, from: Vector2i) -> String:
	var rel: int = posmod(Rules.dir_towards(target_cell, from) - target_dir, 8)
	if rel <= 1 or rel == 7:
		return "front"
	if rel == 2 or rel == 6:
		return "side"
	return "back"


## Удар бьющего (с его клетки или с клетки from) по цели: ждёт ли цель удара и сколько ран.
## Спереди и видит — ждёт, рана одна; спереди и не видит (темнота, дым, затаился) или сбоку — не ждёт,
## рана одна; сзади — не ждёт, две раны; лежащий — не ждёт, две раны. «Сбоку — не закрылся, со спины — насмерть».
func _blow_kind(c: Dictionary, target: String, attacker: String, from: Vector2i = Vector2i(-99, -99)) -> Dictionary:
	if _down(c, target):
		return {"unaware": true, "n": 2, "side": "down"}
	var at: Vector2i = _pos(c, attacker) if from == Vector2i(-99, -99) else from
	var tc: Vector2i = _pos(c, target)
	var side: String = side_of(tc, _dir(c, target), at)
	match side:
		"back":
			return {"unaware": true, "n": 2, "side": side}
		"side":
			return {"unaware": true, "n": 1, "side": side}
	var sees: bool = _sees(c, target, attacker) if from == Vector2i(-99, -99) else _see(c, tc, _dir(c, target), at)
	# Запыхался — закрыться не успевает: для брони не ждёт удара и спереди (латы держат — правило брони).
	return {"unaware": not sees or _tier(c, target) >= WINDED, "n": 1, "side": side}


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
	var moves: int = _moves(c, uid)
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
		return d <= int(u["range"]) + _moves(c, uid)
	return d <= _moves(c, uid) + int(u["reach"])


## Если стоять в from лицом по dir, будут ли видны все эти бойцы.
func _cone_has(c: Dictionary, from: Vector2i, dir: int, ids: Array[String]) -> bool:
	for id: String in ids:
		if not Perception.can_see_cell(from, dir, _pos(c, id)):
			return false
	return true


## Свободный противник: может ударить меня, ничем другим не занят — его план на меня
## или без цели, а сам он рядом.
func _free_threat(c: Dictionary, o: String, me: String) -> bool:
	if o == NOAH or not _active(c, o) or _civilian(c, o):
		return false
	var p: Dictionary = c["units"][o]["plan"]
	if p.is_empty():
		return false
	if str(p["target"]) == me:
		return true
	return str(p["target"]) == "" and Rules.dist(_pos(c, o), _pos(c, me)) <= 2


# --- боевой дух -------------------------------------------------------------

## Три состояния стороны: 0 держится, 1 дрогнула, 2 бежит. Сдвигают: выбыл вожак,
## выбыла половина, остался один из нескольких, для своих — нечисть или огонь (черта fearsome у
## противника). Живой вожак на виду у своих держит сторону не ниже «дрогнула»; berserk не бежит.
func _update_morale(c: Dictionary) -> void:
	var sides: Dictionary = {}
	for uid: String in _ids(c):
		sides[str(c["units"][uid]["side"])] = true
	for s: Variant in sides:
		var side: String = str(s)
		var total: int = 0
		var gone: int = 0
		var leader_out: bool = false
		var leaders: Array[String] = []
		var fear: bool = false
		for uid: String in _ids(c):
			var u: Dictionary = c["units"][uid]
			if str(u["side"]) != side:
				if str(u["out"]) == "" and (u["traits"] as Array).has("fearsome"):
					fear = true
				continue
			if str(u["ai"]) == "civilian":
				continue
			total += 1
			if (u["traits"] as Array).has("leader"):
				if str(u["out"]) != "":
					leader_out = true
				else:
					leaders.append(uid)
			if str(u["out"]) != "":
				gone += 1
		var level: int = 0
		if leader_out:
			level += 1  # вожак выбыл — сторона на ступень ниже
		if total > 0 and gone * 2 >= total:
			level += 1
		# Второй порог потерь: остался один — бежит (ревью Fable 11.12, Б6). Рядом с живым Ноем свой не
		# один: последний из своих встаёт за Ноя («защищать больше некого», раздел 15).
		if gone > 0 and total - gone == 1 and not (side == CAMP and _active(c, NOAH)):
			level += 1
		if fear and side == CAMP:
			level += 1
		level = mini(level, 2)
		# Вожак (раздел 15, решено 10 декабря 2026): пока он жив и его видят свои, сторона не
		# бежит — самое большее дрогнет.
		if level >= 2 and _leader_seen(c, side, leaders):
			level = 1
		if (c["routed"] as Array).has(side):
			level = 2  # «продержаться» выполнено — враги отступают
		var before: int = int((c["morale"] as Dictionary).get(side, 0))
		c["morale"][side] = level
		if level > before:
			combat_log.emit("Сторона %s: %s" % ["своих" if side == CAMP else "врага", MORALE_LABELS[level]])


## Живого вожака видит хоть кто-то из своих (не он сам и не небоец).
func _leader_seen(c: Dictionary, side: String, leaders: Array[String]) -> bool:
	for l: String in leaders:
		for uid: String in _ids(c):
			var u: Dictionary = c["units"][uid]
			if uid != l and str(u["side"]) == side and str(u["out"]) == "" and str(u["ai"]) != "civilian" \
					and _sees(c, uid, l):
				return true
	return false


func _morale(c: Dictionary, uid: String) -> int:
	return int((c["morale"] as Dictionary).get(str(c["units"][uid]["side"]), 0))


func _breaks(c: Dictionary, uid: String) -> bool:
	if _has_trait(c, uid, "berserk"):
		return false
	var m: int = _morale(c, uid)
	return m >= 2 or (m == 1 and _has_trait(c, uid, "coward"))


# --- план -------------------------------------------------------------------

## План в начале хода — только из отпечатка боя (раздел 15, «Поведение бойцов»).
func _choose_plan(c: Dictionary, uid: String) -> Dictionary:
	var u: Dictionary = c["units"][uid]
	var known: Array[String] = _known(c, uid)
	if _civilian(c, uid):
		return {"way": "flee" if not known.is_empty() else "wait", "target": "", "cell": [0, 0]}
	# С женщиной на руках — тащит её прочь, что бы ни было.
	if str(u["carry"]) != "":
		return {"way": "abduct", "target": str(u["carry"]), "cell": [0, 0]}
	if int(u["loot"]) > 0:
		return {"way": "flee", "target": "", "cell": [0, 0]}
	if _breaks(c, uid):
		# Вор подбирает нож, только когда его сторона бежит, и только если нож на пути прочь.
		return _steal_plan(c, uid, {"way": "flee", "target": "", "cell": [0, 0]})
	var way: String = "shoot" if str(u["ai"]) == "ranged" else "strike"
	if known.is_empty():
		return {"way": "wait", "target": "", "cell": [0, 0]}
	# Аура смерти на «грани»: Ной рядом — суеверный пятится.
	if _aura(c, uid) >= 2 and known.has(NOAH) and Rules.dist(_pos(c, uid), _pos(c, NOAH)) <= 2:
		return {"way": "flee", "target": "", "cell": [0, 0]}
	known = _aura_filter(c, uid, known)
	# 0. Похитители (черта abductor, у гоблинов — kinds.json) мужчин убивают, а женщин утаскивают
	# живыми (концепт, «Гоблины»).
	if _has_trait(c, uid, "abductor"):
		var women: Array[String] = []
		for o: String in known:
			if _is_woman(c, o):
				women.append(o)
		if not women.is_empty():
			return {"way": "abduct", "target": _nearest(c, uid, women), "cell": [0, 0]}
	# 0а. Кто видел, как Ной режет своих, бьёт его первым (занятый бережёт спину — в _act).
	if (c["avengers"] as Array).has(uid) and known.has(NOAH) and _active(c, NOAH) and _can_hurt(c, uid, NOAH):
		return {"way": way, "target": NOAH, "cell": [0, 0]}
	# 1. Открытая спина рядом — две раны без риска.
	var backs: Array[String] = []
	for o: String in known:
		if _can_hurt(c, uid, o) and _reachable_now(c, uid, o) and not _sees(c, o, uid) and not _civilian(c, o) \
				and not (_has_trait(c, uid, "abductor") and _is_woman(c, o)):
			backs.append(o)
	if not backs.is_empty():
		return {"way": way, "target": _nearest(c, uid, backs), "cell": [0, 0]}
	# 2. Кто бьёт по слабости (preys_on_weak), не мстит; остальные бьют того, кто их ранил.
	var grudge: String = str(u["grudge"])
	if not _has_trait(c, uid, "preys_on_weak") and known.has(grudge):
		return {"way": way, "target": grudge, "cell": [0, 0]}
	# 3. Свои защищают Ноя низшим приоритетом: если им самим ничего не грозит, если между ними
	# долг (в любую сторону) или если защищать больше некого. Изгоя (после публичной порки)
	# защищают, только если между ними долг.
	var guards: bool = _in_debt(uid) if Catches.is_outcast() else \
			(not _threatened(c, uid) or _in_debt(uid) or _alone_with_noah(c, uid))
	if str(u["side"]) == CAMP and _active(c, NOAH) and guards:
		var at_noah: Array[String] = []
		for o: String in known:
			var op: Dictionary = c["units"][o]["plan"] if o != NOAH else {}
			if not op.is_empty() and str(op["target"]) == NOAH:
				at_noah.append(o)
		if not at_noah.is_empty():
			return {"way": "guard", "target": _nearest(c, uid, at_noah), "cell": [0, 0]}
	# 4. По повадке: бьющий по слабости — самого слабого, остальные — самого опасного.
	var target: String = _weak_target(c, uid, known) if _has_trait(c, uid, "preys_on_weak") else _human_target(c, uid, known)
	# Стрелок-перебежчик бьёт тех, кто не в укрытии, если такие есть.
	if str(u["style"]) == "skirmisher" and target != "" and _covered(c, target):
		var open: Array[String] = []
		for o: String in known:
			if not _covered(c, o) and _can_hurt(c, uid, o) and _reachable_now(c, uid, o):
				open.append(o)
		if not open.is_empty():
			target = _nearest(c, uid, open)
	if target == "":
		return {"way": "wait", "target": "", "cell": [0, 0]}
	return {"way": way, "target": target, "cell": [0, 0]}


## Вор (черта thief): когда его сторона бежит, подбирает брошенный нож, если тот лежит на пути
## прочь — достать в этот ход и не ближе к противникам, чем он сейчас (решено 10 декабря 2026:
## посреди боя ножи не таскают, нож — единственное оружие Ноя).
func _steal_plan(c: Dictionary, uid: String, plan: Dictionary) -> Dictionary:
	if not _has_trait(c, uid, "thief") or (c["knives"] as Array).is_empty():
		return plan
	var known: Array[String] = _known(c, uid)
	var here: int = _foe_distance(c, known, _pos(c, uid))
	var reach: Dictionary = _reachable(c, uid)
	var best: Array = []
	for k: Variant in c["knives"]:
		var cell: Vector2i = Vector2i(int((k as Array)[0]), int((k as Array)[1]))
		if not reach.has(cell) or _foe_distance(c, known, cell) < here:
			continue
		if best.is_empty() or int(reach[cell]) < int(best[1]):
			best = [cell, int(reach[cell])]
	if best.is_empty():
		return plan
	var at: Vector2i = best[0]
	return {"way": "steal", "target": "", "cell": [at.x, at.y]}


## До ближайшего известного противника из клетки (никого не знает — далеко).
func _foe_distance(c: Dictionary, known: Array[String], cell: Vector2i) -> int:
	var d: int = 1 << 20
	for o: String in known:
		d = mini(d, Rules.dist(cell, _pos(c, o)))
	return d


## Ной должен этому человеку, и срок ещё не вышел: кредитор бережёт должника — мёртвый не заплатит
## (раздел 15, «Защита Ноя»; изменено по ревью наград R5: раньше долг в любую сторону).
func _in_debt(uid: String) -> bool:
	return Catches.owed_in_time(uid)


## Из своих в бою больше некого защищать, кроме Ноя.
func _alone_with_noah(c: Dictionary, uid: String) -> bool:
	for o: String in _ids(c):
		if o != uid and _active(c, o) and str(c["units"][o]["side"]) == CAMP:
			return false
	return true


func _covered(c: Dictionary, id: String) -> bool:
	return Perception.zone_flag(_pos(c, id), "cover") != ""


## Кому сейчас что-то грозит: кто-то из противников планирует бить его.
func _threatened(c: Dictionary, uid: String) -> bool:
	for o: String in _all(c):
		if o == NOAH or not _opponents(c, uid, o):
			continue
		var p: Dictionary = c["units"][o]["plan"]
		if not p.is_empty() and str(p["target"]) == uid:
			return true
	return false


## Лёгким оружием латника не ранить, пока он стоит: такого не выбирают целью
## (гоблины латника не трогают — у них всё оружие лёгкое).
func _can_hurt(c: Dictionary, uid: String, o: String) -> bool:
	if str(c["units"][uid]["weapon"]) != "heavy" and _armor(c, o) == "plate" and not _down(c, o):
		return false
	return true


## Гоблины: самого слабого, до кого дотянутся — небойца, лежащего, потом без брони, потом
## в лёгкой. Никого не достать — ближайшего из тех, кого можно.
func _weak_target(c: Dictionary, uid: String, known: Array[String]) -> String:
	var tiers: Dictionary = {}
	var fallback: Array[String] = []
	for o: String in known:
		if not _can_hurt(c, uid, o) or _is_woman(c, o):
			continue
		fallback.append(o)
		if not _reachable_now(c, uid, o):
			continue
		var tier: int = 0 if (_civilian(c, o) or _down(c, o)) else (1 if _armor(c, o) == "none" else 2)
		if not tiers.has(tier):
			tiers[tier] = [] as Array[String]
		(tiers[tier] as Array[String]).append(o)
	for t: int in [0, 1, 2]:
		if tiers.has(t):
			return _nearest(c, uid, tiers[t])
	return _nearest(c, uid, fallback) if not fallback.is_empty() else ""


## Люди: самого опасного, потом ближайшего. Небойцов не бьют, пока есть бойцы.
func _human_target(c: Dictionary, uid: String, known: Array[String]) -> String:
	var fighters: Array[String] = []
	for o: String in known:
		if not _civilian(c, o):
			fighters.append(o)
	if fighters.is_empty():
		fighters = known
	var best: Array[String] = []
	var top: int = -1
	for o: String in fighters:
		var d: int = _danger(c, o)
		if d > top:
			top = d
			best = [o]
		elif d == top:
			best.append(o)
	return _nearest(c, uid, best)


## Ближайший; между равными — поток боя.
func _nearest(c: Dictionary, uid: String, ids: Array[String]) -> String:
	if ids.is_empty():
		return ""
	var me: Vector2i = _pos(c, uid)
	var best: Array[String] = []
	var bd: int = 1 << 20
	for o: String in ids:
		var d: int = Rules.dist(me, _pos(c, o))
		if d < bd:
			bd = d
			best = [o]
		elif d == bd:
			best.append(o)
	best.sort()
	return best[Rng.combat_roll(str(c["start_fp"]), uid, 0, best.size())]


## В начале хода боец поворачивается к цели плана: так он и стоит, пока ходит Ной.
func _face_plan(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var p: Dictionary = u["plan"]
	if p.is_empty() or str(p["target"]) == "" or not _active(c, str(p["target"])):
		return
	if Rules.dist(_pos(c, uid), _pos(c, str(p["target"]))) > _moves(c, uid) + int(u["reach"]) + 1:
		return
	var dir: int = Rules.dir_towards(_pos(c, uid), _pos(c, str(p["target"])))
	# В начале хода боец не поворачивается спиной к тому, кто его держит: это он сделает
	# только в свой ход, под удар вне очереди.
	var me: Vector2i = _pos(c, uid)
	for a: String in _reactors(c):
		if _can_react(c, a) and _threatens(c, a, uid) and not _busy(c, a, uid) \
				and Perception.can_see_cell(me, int(u["dir"]), _pos(c, a)) and not Perception.can_see_cell(me, dir, _pos(c, a)):
			return
	u["dir"] = dir


# --- команды Ноя ----------------------------------------------------------
# Ход Ноя — перемещение и одно действие (концепт, «Ход Ноя»). Действий три: идти (cmove),
# ударить или бросить (клик по врагу: рядом — cstab, дальше — cthrow того, что выбрано в
# полоске; пригвоздить и точный — режимы броска), затаиться (chide). Схватили — cfree
# (вырваться) или, со ступенью навыка, удар по держащему. Ответ на хватку — cgrab.

func command(verb: String, arg: String, s: int) -> void:
	if is_grab():
		if verb == "cgrab":
			_resolve_grab(arg, s)
		return
	if not is_noah_turn():
		return
	# Шаг, удар, бросок, предмет на поле, вырваться — работа Ноя в свой ход (усталость).
	var c: Dictionary = WorldState.combat
	var before: Array = [WorldState.noah_x, WorldState.noah_y, bool(c["acted"])]
	_command_noah(verb, arg, s)
	if is_active() and is_same(WorldState.combat, c) and not ["cend", "chide", "cface"].has(verb) \
			and (before != [WorldState.noah_x, WorldState.noah_y, bool(c["acted"])]):
		c["noah_worked"] = true


func _command_noah(verb: String, arg: String, s: int) -> void:
	match verb:
		"cmove":
			var p: PackedStringArray = arg.split(",")
			if p.size() == 2:
				_noah_move(Vector2i(p[0].to_int(), p[1].to_int()))
		"cthrow":
			# cthrow:боец,часть,результат[,вещь]; часть — body / arm / leg / precise (точный).
			var p: PackedStringArray = arg.split(",")
			if p.size() >= 1:
				_noah_throw(p[0], p[1] if p.size() > 1 else "body", p[2] if p.size() > 2 else "auto",
						p[3] if p.size() > 3 else "knife")
		"cstab":
			_noah_stab(arg)
		"cface":
			# Повернуться всем телом в свой ход: через _turn, со всеми ударами вне очереди за спину.
			if is_noah_turn() and arg.is_valid_int() and _active(WorldState.combat, NOAH):
				_turn(WorldState.combat, NOAH, posmod(arg.to_int(), 8))
		"chide":
			_noah_hide()
		"cfree":
			_noah_free()
		"cuse":
			# cuse:предмет,действие — сделать что-то с предметом на поле (objects.json → combat_actions).
			var p: PackedStringArray = arg.split(",")
			if p.size() == 2:
				_noah_use(p[0], p[1])
		"cend":
			_end_noah_turn(s)


## Поворот головы в бою (команда look в свой ход): без траты действия, конус идёт за взглядом,
## но голова не поворачивается дальше HEAD_TURN шагов (по 45°) от тела — назад не посмотреть
## (решено автором 10 декабря 2026). Тело — WorldState.noah_heading (шаг, удар, бросок или cface).
## За поворот головы удара вне очереди нет; в конце хода Ноя взгляд возвращается к телу (ревью
## избыточности B9).
func look(dir: int) -> void:
	if not is_noah_turn() or not _active(WorldState.combat, NOAH):
		return
	WorldState.noah_dir = head_dir(dir)


## Куда Ной может посмотреть, если хочет туда: ближайшее направление в пределах поворота головы.
static func head_dir(want: int) -> int:
	var body: int = WorldState.noah_heading
	var diff: int = posmod(want - body + 4, 8) - 4
	return posmod(body + clampi(diff, -HEAD_TURN, HEAD_TURN), 8)


func path_for_noah(target: Vector2i) -> Array[Vector2i]:
	return _path(WorldState.combat, NOAH, target)


## Сколько клеток Ной ещё пройдёт в этот ход (крадучись — вдвое меньше).
func noah_cells_left() -> int:
	if WorldState.combat.is_empty():
		return 0
	return int(WorldState.combat["moves"]) / _noah_step_cost()


static func _noah_step_cost() -> int:
	return SNEAK_STEP_COST if WorldState.sneak else 1


func _noah_move(target: Vector2i) -> void:
	var c: Dictionary = WorldState.combat
	if not _holder(c).is_empty():
		SessionLog.blocked("cmove", "held")
		return
	var p: Array[Vector2i] = path_for_noah(target)
	var cost: int = _noah_step_cost()
	if p.is_empty():
		SessionLog.blocked("cmove", "no_path")
		return
	if p.size() * cost > int(c["moves"]):
		SessionLog.blocked("cmove", "too_far")
		return
	var walked: int = 0
	for cell: Vector2i in p:
		if int(c["moves"]) - walked < cost:
			break
		# Уходит из-под удара — бьют по возможности; входит в зону — бьёт зона.
		_provoke(c, NOAH)
		if not _active(c, NOAH):
			break
		var before: Vector2i = WorldState.noah_cell()
		WorldState.noah_dir = Rules.dir_towards(before, cell)
		WorldState.noah_heading = WorldState.noah_dir
		WorldState.noah_x = cell.x
		WorldState.noah_y = cell.y
		walked += cost
		_pick_knife(c, NOAH, cell)
		_zone_check(c, NOAH, before)
		if not _active(c, NOAH):
			break
		if _oil_at(c, cell):
			_slip(c, NOAH)
			walked = 0
			break
	c["moves"] = maxi(0, int(c["moves"]) - walked)
	if not _active(c, NOAH):
		return
	WorldState.hidden = false  # вышел из укрытия — его снова видно
	c["ambush"] = false
	if not WorldState.sneak:
		_noise(c, WorldState.noah_cell(), Perception.NOISE_WALK)
	# Погоня и приманка (решено автором 13 декабря 2026): за краем, а враг его видит, — бой идёт за
	# ним; не видит никто — Ной ушёл (свои с врагами досчитываются без него).
	if _noah_outside(c) and not _enemy_sees_noah(c):
		_escape(c)
	elif _noah_outside(c) and int(c["chase"]) == 0:
		c["chase"] = 1
		combat_log.emit("Ной убегает — за ним гонятся")


## Затаиться (концепт, «Ход Ноя»): одна кнопка вместо «спрятаться» и «засады». Ной в укрытии;
## враг, вышедший на его линию, получает бросок сам (засада — до начала следующего хода).
func can_hide() -> bool:
	var c: Dictionary = WorldState.combat
	return is_noah_turn() and not bool(c["acted"]) and _holder(c).is_empty() and hide_spot(WorldState.noah_cell())


## Где Ной может затаиться: укрытие, а со «Скрытностью» 3 («Затаиться где угодно») — и тень
## (клетка не на свету).
func hide_spot(cell: Vector2i) -> bool:
	return Perception.zone_flag(cell, "cover") != "" \
			or (Head.skill_rank("stealth") >= 3 and Senses.light_at(cell) < Senses.BRIGHT)


func _noah_hide() -> void:
	if not can_hide():
		return
	var c: Dictionary = WorldState.combat
	c["acted"] = true
	c["ambush"] = true
	WorldState.hidden = true
	combat_log.emit("Ной затаился")


## Засада: враг шагнул на линию Ноя — бросок ножа сам, наверняка; первый бросок выдаёт Ноя
## (с навыком метания из укрытия — нет).
func _ambush_check(c: Dictionary, mover: String) -> void:
	if not bool(c["ambush"]) or not _active(c, NOAH) or not _active(c, mover) or not _enemy_of_noah(mover):
		return
	if int(WorldState.items["knives"]) <= 0:
		return
	var me: Vector2i = WorldState.noah_cell()
	var at: Vector2i = _pos(c, mover)
	if not _see(c, me, WorldState.noah_dir, at) or not _can_hit_from(c, me, at) or throw_zone(mover) == 0.0:
		return
	c["ambush"] = false
	combat_log.emit("Ной бросает из засады: %s" % _name(c, mover))
	_throw(c, mover, "body", "hit", "knife")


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


## Подбор на ходу: нож на клетке. Ной подбирает свой, гоблин-вор утаскивает.
func _pick_knife(c: Dictionary, who: String, cell: Vector2i) -> void:
	var knives: Array = c["knives"]
	for i: int in range(knives.size() - 1, -1, -1):
		var k: Array = knives[i]
		if int(k[0]) == cell.x and int(k[1]) == cell.y:
			knives.remove_at(i)
			if who == NOAH:
				WorldState.items["knives"] = int(WorldState.items["knives"]) + 1
			else:
				c["units"][who]["loot"] = int(c["units"][who]["loot"]) + 1
				combat_log.emit("%s утащил нож" % c["units"][who]["name"])


func _unit_sees_noah(u: Dictionary) -> bool:
	if WorldState.hidden and Rules.dist(Vector2i(int(u["x"]), int(u["y"])), WorldState.noah_cell()) > Perception.VIEW_HIDDEN:
		return false
	return _see(WorldState.combat, Vector2i(int(u["x"]), int(u["y"])), int(u["dir"]), WorldState.noah_cell())


## Ширина зоны мини-игры для броска в бойца: -1 — брони нет, мини-игры нет;
## 0 — по этой броне сейчас не пробить. mode precise — точный бросок: объявляется до броска,
## вся зона сужается (мини-игра есть и по бездоспешному, можно промахнуться совсем).
func throw_zone(uid: String, mode: String = "body") -> float:
	var zone: float = _zone_base(uid)
	if mode != "precise":
		return zone
	if zone == 0.0:
		return 0.0
	return maxf(0.04, (ZONE_WIDE if zone < 0.0 else zone) * PRECISE_SHARE)


## Порог «далеко» для броска Ноя: FAR_CELLS плюс клетка (число из данных) за ступень «Метания».
func far_cells() -> int:
	return FAR_CELLS + roundi(Development.per_rank("throwing", "far_cells"))


func _zone_base(uid: String) -> float:
	var u: Dictionary = WorldState.combat["units"][uid]
	# Сбоку и сзади цель удара не ждёт (сторона — по телу цели, решено автором 13 декабря 2026).
	var unaware: bool = not _unit_sees_noah(u) \
			or side_of(Vector2i(int(u["x"]), int(u["y"])), int(u["dir"]), WorldState.noah_cell()) != "front"
	# Запыхался — лёгкая броня и щит его не спасают, как не ждущего удара; латы держат, как прежде.
	var open: bool = unaware or _tier(WorldState.combat, uid) >= WINDED
	var armor: String = "none" if bool(u["armor_front"]) and open else str(u["armor"])
	if armor == "none":
		return -1.0
	var in_cover: bool = Perception.zone_flag(WorldState.noah_cell(), "cover") != ""
	var down: bool = int(u["down"]) > 0
	var base: float = 0.0
	if armor == "light":
		base = ZONE_WIDE if (open or in_cover or down) else ZONE_NARROW
	elif armor == "plate":
		if unaware or down or Head.skill_rank("throwing") >= 2:
			base = ZONE_NARROW
	if base <= 0.0:
		return 0.0
	base += ZONE_SKILL_STEP * Head.skill_rank("throwing")
	# Темнота сужает зону: цель в тёмной клетке (свет по клеткам, Senses).
	if Senses.light_at(Vector2i(int(u["x"]), int(u["y"]))) == Senses.DARK:
		base -= ZONE_NIGHT
	if Rules.dist(WorldState.noah_cell(), Vector2i(int(u["x"]), int(u["y"]))) > far_cells():
		base -= ZONE_FAR
	# «Холодные руки» (шрам «на грани»): стресс больше не сужает полосу броска.
	if Development.stage_index() >= 1 and not Development.has_scar("cold_hands"):
		base -= ZONE_TREMOR
	return clampf(base, 0.05, 0.9)


## Первый бросок из укрытия попадает наверняка (концепт, «Скрытность в бою»): мини-игры нет.
func sure_hit() -> bool:
	return WorldState.hidden


## Ной бьёт только чужих: удар по своим — отдельная история (раздел 9).
func _enemy_of_noah(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	return (c["units"] as Dictionary).has(uid) and str(c["units"][uid]["side"]) != CAMP and str(c["units"][uid]["out"]) == ""


## Что Ной может бросить сейчас: нож и вещи с боевым эффектом (items.json → combat), по порядку.
func throwables() -> Array[String]:
	var out: Array[String] = []
	if int(WorldState.items["knives"]) > 0:
		out.append("knife")
	var have: Array = [WorldState.items["hands"]] + (WorldState.items["pockets"] as Array)
	for it: Variant in have:
		var id: String = str(it)
		if id != "" and item_effect(id) != "" and not out.has(id):
			out.append(id)
	return out


func item_effect(id: String) -> String:
	return str((ArcData.items().get(id, {}) as Dictionary).get("combat", ""))


func _can_hit_from(c: Dictionary, from: Vector2i, to: Vector2i) -> bool:
	return Rules.dist(from, to) <= THROW_RANGE and Perception.line_clear(from, to) and not _smoke_between(c, from, to)


func can_throw(uid: String, item: String = "knife") -> bool:
	return can_target_throw(uid, item) and (item != KNIFE_ITEM or throw_zone(uid) != 0.0)


## У цели в пределах броска броня может не пропускать нож. Интерфейс объяснит это при клике.
func can_target_throw(uid: String, item: String = "knife") -> bool:
	var c: Dictionary = WorldState.combat
	# «Метание» 3: два ножа за действие — после первого ножа можно метнуть второй.
	var second: bool = item == "knife" and bool(c["second_knife"])
	if not is_noah_turn() or not _enemy_of_noah(uid) or (bool(c["acted"]) and not second) \
			or not _holder(c).is_empty():
		return false
	if item == "knife":
		if int(WorldState.items["knives"]) <= 0:
			return false
	elif item_effect(item) == "" or not WorldState.has_item(item):
		return false
	if not _sees(c, NOAH, uid, true):
		return false  # бросок — только в того, кого Ной видит (за спиной, в дыму, затаившийся — нет)
	return _can_hit_from(c, WorldState.noah_cell(), _pos(c, uid))


## Удар рядом. Схваченный Ной бьёт только держащего (даже своего) — со ступенью «Нож вблизи» 2.
func can_stab(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	if not is_noah_turn() or bool(c["acted"]):
		return false
	var holder: String = _holder(c)
	if holder != "":
		# Схваченный бьёт только держащего — и своего тоже: на глазах отряда это
		# убийство или нападение в лагере (Perception.crime).
		if uid != holder or Head.skill_rank("knife_close") < 2:
			return false
	elif not _enemy_of_noah(uid):
		return false
	if int(WorldState.items["knives"]) <= 0:
		return false  # удар ножом — только если есть хотя бы один нож
	return Rules.dist(WorldState.noah_cell(), _pos(c, uid)) == 1


## result — ввод игрока из мини-игры (hit / miss; auto — без мини-игры), пишется вместе с командой.
func _noah_throw(uid: String, part: String, result: String, item: String) -> void:
	if not can_throw(uid, item):
		if can_target_throw(uid, item):
			SessionLog.blocked("cthrow", "no_zone")  # нож не возьмёт (U14а): ни полосы, ни траты ножа
		return
	if item != "knife":
		part = "body"
	var c: Dictionary = WorldState.combat
	if bool(c["acted"]):
		c["second_knife"] = false  # второй нож того же действия
	else:
		c["acted"] = true
		c["second_knife"] = item == "knife" and Head.skill_rank("throwing") >= 3
	_throw(c, uid, part, result, item)


## Бросок Ноя (свой ход или засада).
func _throw(c: Dictionary, uid: String, part: String, result: String, item: String) -> void:
	var u: Dictionary = c["units"][uid]
	var cell: Vector2i = _pos(c, uid)
	var sure: bool = sure_hit()
	var zone: float = throw_zone(uid, "precise" if part == "precise" else "body")
	var blow: int = int(_blow_kind(c, uid, NOAH)["n"])  # сбоку — одна рана, в спину — две
	var light: bool = _armor_vs(c, uid, NOAH) == "light"
	var in_cover: bool = Perception.zone_flag(WorldState.noah_cell(), "cover") != ""
	_note_turn(c)  # Ной нападает — ход не пустой
	_turn(c, NOAH, Rules.dir_towards(WorldState.noah_cell(), cell))
	if not _active(c, NOAH):
		return
	# Бросок из укрытия с навыком не выдаёт Ноя.
	var reveal: bool = not (in_cover and Head.skill_rank("throwing") >= 1)
	if reveal:
		WorldState.hidden = false
		(u["seen"] as Dictionary)[NOAH] = [WorldState.noah_x, WorldState.noah_y]
	if item != "knife":
		WorldState.take_item(item)
		_throw_item(c, uid, item)
		return
	WorldState.items["knives"] = int(WorldState.items["knives"]) - 1
	(c["knives"] as Array).append([cell.x, cell.y])
	var hit: bool = zone < 0.0 or (zone > 0.0 and (sure or result == "hit" or result == "precise"))
	if not hit:
		combat_log.emit(("Нож мимо: %s" if part == "precise" else "Нож отскочил: %s") % u["name"])
		if zone == 0.0:
			_knock(c, uid)  # броня удержала — удар всё равно пришёлся
		return
	if part == "arm" or part == "leg":
		if str(u["armor"]) == "plate":
			combat_log.emit("Латы: пригвоздить нельзя")
			return
		u["lost"] = 1
		combat_log.emit("%s пригвождён и теряет действие" % u["name"])
		return
	# В спину — две раны, сбоку и спереди — одна (решено автором 13 декабря 2026).
	_wound(c, uid, blow, NOAH if reveal else "", true)
	_knock(c, uid)
	if not reveal and str(u["out"]) == "dead" and str(u["npc"]) != "":
		Development.on_kill(str(u["npc"]))  # бросок из укрытия: жертва не знает, Ной — знает
	if not reveal and str(u["out"]) == "dead" and _camp_person(u) != "":
		Perception.crime(_camp_person(u), cell, true, _npc_witnesses(c, uid), false)
	# Точный бросок по лёгкой броне: рана, и цель вдобавок теряет действие.
	if part == "precise" and light and str(u["out"]) == "":
		u["lost"] = 1
		combat_log.emit("%s теряет действие" % u["name"])


## Брошенная вещь: камень оглушает, горшок даёт дым 3×3, масло — лужу 3×3 (кто в ней — падает).
func _throw_item(c: Dictionary, uid: String, item: String) -> void:
	var u: Dictionary = c["units"][uid]
	var at: Vector2i = _pos(c, uid)
	match item_effect(item):
		"stun":
			u["lost"] = maxi(1, int(u["lost"]))
			combat_log.emit("%s оглушён камнем и теряет действие" % u["name"])
		"smoke", "oil":
			_area(c, item_effect(item), at, str(u["name"]))


func _noah_stab(uid: String) -> void:
	if not can_stab(uid):
		return
	var c: Dictionary = WorldState.combat
	c["acted"] = true
	_turn(c, NOAH, Rules.dir_towards(WorldState.noah_cell(), _pos(c, uid)))
	if _active(c, NOAH) and _active(c, uid):
		_noah_hit(c, uid)


## Удар Ноя ножом вблизи (свой ход или вне очереди). Броня — правило Ноя.
func _noah_hit(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var n: int = _noah_blow(c, uid)
	(u["seen"] as Dictionary)[NOAH] = [WorldState.noah_x, WorldState.noah_y]
	WorldState.hidden = false
	_note_turn(c)  # Ной нападает — ход не пустой
	if n == 0:
		combat_log.emit("Нож не берёт: %s" % u["name"])
		u["hurt_by"] = NOAH
		_knock(c, uid)
		return
	_wound(c, uid, n, NOAH)
	_knock(c, uid)


## Сколько ран нанесёт удар Ноя ножом вблизи по uid прямо сейчас (0 — нож не берёт). Сторона —
## по телу цели: в спину — две раны, сбоку и спереди — одна; сбоку, сзади или не видя Ноя цель
## удара не ждёт. «Нож вблизи»: 1 «добить лежащего» — упавшему ещё одна; 2 «В щель» — тот, кто не
## видит Ноя или держит его (даже свой), считается не ждущим удара: нож проходит любую броню, латы
## тоже; 3 «Наверняка» — сзади по тому, кто не видит, три раны вместо двух (сбоку — по-прежнему одна).
func _noah_blow(c: Dictionary, uid: String) -> int:
	var rank: int = Head.skill_rank("knife_close")
	var sees: bool = _sees(c, uid, NOAH)
	var down: bool = _down(c, uid)
	var kind: Dictionary = _blow_kind(c, uid, NOAH)
	var unaware: bool = bool(kind["unaware"]) or (uid == _holder(c) and rank >= 2)
	var armor: String = _armor_vs(c, uid, NOAH)
	var ok: bool = armor == "none" or down or (armor == "light" and unaware) \
			or (armor == "plate" and (not sees or uid == _holder(c)) and rank >= 2)
	if not ok:
		return 0
	var n: int = int(kind["n"])
	if down and rank >= 1:
		n += 1
	if str(kind["side"]) == "back" and not sees and rank >= 3:
		n = maxi(n, 3)  # «Наверняка»: сзади по не видящему — три раны вместо двух
	return n


## Люди лагеря в этом бою, которые сейчас видят Ноя (свидетели убийства в лагере, раздел 9):
## коды из npcs.json, а безымянные свои — одной отметкой Perception.SQUAD.
func _npc_witnesses(c: Dictionary, target: String) -> Array:
	var out: Array = []
	for id: String in _ids(c):
		var u: Dictionary = c["units"][id]
		if id == target or not _active(c, id) or not _sees(c, id, NOAH):
			continue
		if str(u["npc"]) != "":
			out.append(str(u["npc"]))
		elif str(u["kind"]) == "human" and str(u["side"]) == CAMP and not out.has(Perception.SQUAD):
			out.append(Perception.SQUAD)
	return out


## Человек лагеря (код из npcs.json или безымянный свой) — для убийства в лагере; «~имя» у безымянных.
func _camp_person(u: Dictionary) -> String:
	if str(u["npc"]) != "":
		return str(u["npc"])
	if str(u["kind"]) == "human" and str(u["side"]) == CAMP:
		return "~" + str(u["name"])
	return ""


## Рана бойцу или Ною. by — кто ранил (пусто — не знает кто); noah_hand — ранил Ной, даже если жертва
## этого не знает (бросок из укрытия): свой удар «Пуганого» не пугает. cause — причина смерти Ноя
## вместо причины бьющего (щит из мяса: удар по держащему пришёлся в Ноя).
func _wound(c: Dictionary, target: String, n: int, by: String, noah_hand: bool = false, cause_override: String = "") -> void:
	if target == NOAH:
		WorldState.noah_wounds += n * WOUND_HALVES
		var cause: String = str(c["units"][by]["cause"]) if (c["units"] as Dictionary).has(by) else FALLBACK_CAUSE
		if cause_override != "":
			cause = cause_override
		# Отравленная рана сама не проходит: не вылечат за N часов — смерть от яда.
		if (c["units"] as Dictionary).has(by) and int(c["units"][by]["poison_hours"]) > 0:
			WorldState.poison(Development.poison_hours(int(c["units"][by]["poison_hours"])))  # «Травы и раны» 3: срок дольше
		combat_log.emit("%s ранит Ноя%s" % [c["units"][by]["name"] if (c["units"] as Dictionary).has(by) else "Кто-то",
				" в спину" if n >= 2 else ""])
		if WorldState.noah_wounds >= NOAH_WOUNDS_MAX and bool(c["noah"]):
			# Откуда пришёл удар — только для показа смерти (падение назад или вперёд).
			var from: Vector2i = _pos(c, by) if (c["units"] as Dictionary).has(by) else LoopManager.NO_CELL
			LoopManager.die(cause if cause != "" else FALLBACK_CAUSE, from)
		return
	var u: Dictionary = c["units"][target]
	u["wounds"] = int(u["wounds"]) + n
	if by == NOAH or noah_hand:
		_mark_avengers(c, target)
	if by != "":
		u["hurt_by"] = by
		u["grudge"] = by
		var bp: Vector2i = _pos(c, by)
		(u["seen"] as Dictionary)[by] = [bp.x, bp.y]
	if int(u["wounds"]) >= int(u["wounds_max"]):
		u["out"] = "dead"
		combat_log.emit("%s убит%s" % [u["name"], " ударом в спину" if n >= 2 else ""])
		_release(c, target)
		if by == NOAH and _camp_person(u) != "":
			Development.on_kill(str(u["npc"]))  # безымянный свой — жестокость без обиды
			Perception.crime(_camp_person(u), _pos(c, target), true, _npc_witnesses(c, target))
		_loud(c, _pos(c, target), NOAH if noah_hand else by, true)
		_death_noise(c, _pos(c, target))
	else:
		combat_log.emit("%s ранен%s" % [u["name"], " в спину" if n >= 2 else ""])
		# Ной ранил человека лагеря (например, того, кто прикрылся им): тот знает, кто бил.
		if by == NOAH and _camp_person(u) != "":
			Perception.crime(_camp_person(u), _pos(c, target), false, _npc_witnesses(c, target))
	if bool(c["until_wound"]):
		c["ended"] = true
	_sync(c, target)


## «Кто режет наших — того бьют первым» (решено автором 13 декабря 2026): кто видит Ноя в миг,
## когда тот ранит или убивает бойца его стороны, до конца боя ставит Ноя первой целью.
func _mark_avengers(c: Dictionary, victim: String) -> void:
	var side: String = _side(c, victim)
	if side == CAMP:
		return
	for w: String in _ids(c):
		if w == victim or not _active(c, w) or _side(c, w) != side or _civilian(c, w):
			continue
		if _sees(c, w, NOAH) and not (c["avengers"] as Array).has(w):
			(c["avengers"] as Array).append(w)
			combat_log.emit("%s видел, как Ной режет своих" % c["units"][w]["name"])


# --- вне очереди: атака по возможности и зона удара ----------------------

## Может ли боец ответить вне очереди: в бою, дерётся, не лежит, реакция за ход не потрачена,
## действие не потеряно (камень, пригвоздили, «вздрогнул»). Ной — ещё и не затаившись и с ножом.
func _can_react(c: Dictionary, a: String) -> bool:
	if a == NOAH:
		return _active(c, NOAH) and not bool(c["noah_reacted"]) and not WorldState.hidden \
				and not bool(c["startled"]) and int(WorldState.items["knives"]) > 0 \
				and not _down(c, NOAH) and _tier(c, NOAH) < SPENT
	if not _active(c, a) or _civilian(c, a) or _down(c, a) or str(c["units"][a]["carry"]) != "":
		return false  # руки заняты — тащит женщину
	# Выдохся — вне очереди не бьёт (раздел 15, «Усталость»).
	return not bool(c["units"][a]["reacted"]) and int(c["units"][a]["lost"]) <= 0 and _tier(c, a) < SPENT


func _reach(c: Dictionary, a: String) -> int:
	return 1 if a == NOAH else maxi(1, int(c["units"][a]["reach"]))


## a держит b под ударом: противники, b в досягаемости a, и a его видит.
func _threatens(c: Dictionary, a: String, b: String, b_cell: Vector2i = Vector2i(-99, -99)) -> bool:
	if a == b or not _opponents(c, a, b):
		return false
	var at: Vector2i = _pos(c, b) if b_cell == Vector2i(-99, -99) else b_cell
	var d: int = Rules.dist(_pos(c, a), at)
	if d < 1 or d > _reach(c, a) or (d > 1 and not Perception.line_clear(_pos(c, a), at)):
		return false
	if b == NOAH and WorldState.hidden and d > Perception.VIEW_HIDDEN:
		return false
	return _see(c, _pos(c, a), _dir(c, a), at)


## a занят: кроме b у него в досягаемости есть ещё противник, который дерётся.
func _busy(c: Dictionary, a: String, b: String) -> bool:
	for o: String in _all(c):
		if o == a or o == b or not _opponents(c, a, o) or _civilian(c, o):
			continue
		if Rules.dist(_pos(c, a), _pos(c, o)) <= _reach(c, a):
			return true
	return false


## Зона удара: копьё (досягаемость 2+) или тяжёлое оружие, если боец не пьян.
func _has_zone(c: Dictionary, a: String) -> bool:
	if a == NOAH:
		return false
	var u: Dictionary = c["units"][a]
	if str(u["weapon"]) != "heavy" and int(u["reach"]) < 2:
		return false
	if _tier(c, a) >= SPENT:
		return false  # выдохся — зону не держит
	var code: String = str(u["npc"])
	if code != "" and WorldState.npcs.has(code) and int((WorldState.npcs[code]["states"] as Dictionary).get("drunk", 0)) > 0:
		return false
	return true


## Кто может ответить вне очереди, в постоянном порядке: бойцы по коду, потом Ной.
func _reactors(c: Dictionary) -> Array[String]:
	var out: Array[String] = _ids(c)
	out.append(NOAH)
	return out


func _react(c: Dictionary, a: String, t: String, why: String) -> void:
	if a == NOAH:
		c["noah_reacted"] = true
	else:
		c["units"][a]["reacted"] = true
		# «Увидел — знаю»: Ной видел реакцию этого вида оружия — дальше видит, какие клетки держат.
		if _records(c) and _active(c, NOAH) and _sees(c, NOAH, a, true):
			var kind: String = _weapon_kind(c, a)
			Head.reactions_seen[kind] = int(Head.reactions_seen.get(kind, 0)) + 1
			Head.dirty = true
			_remember(c, a, REACT_KEY)  # реакция этого бойца — в его память (новое — один раз)
	combat_log.emit("%s %s: %s" % [_name(c, a), why, _name(c, t)])
	if a == NOAH:
		_noah_hit(c, t)
	else:
		_strike(c, a, t)


## mover уходит из-под удара (шаг с места, где его держат): бьют все, кто держит и не занят.
func _provoke(c: Dictionary, mover: String) -> void:
	for a: String in _reactors(c):
		if not _active(c, mover):
			return
		if _can_react(c, a) and _threatens(c, a, mover) and not _busy(c, a, mover):
			_react(c, a, mover, "бьёт вне очереди")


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
	for a: String in _reactors(c):
		if _can_react(c, a) and _threatens(c, a, id) and not _busy(c, a, id) \
				and side_of(me, old, _pos(c, a)) == "front" and side_of(me, dir, _pos(c, a)) != "front":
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
		_react(c, a, id, "бьёт в открытую спину")


## mover вошёл в клетку: кто держит зону и раньше его не доставал, а теперь достаёт и видит, — бьёт.
func _zone_check(c: Dictionary, mover: String, before: Vector2i) -> void:
	for a: String in _reactors(c):
		if not _active(c, mover):
			return
		if not _has_zone(c, a) or not _can_react(c, a) or not _threatens(c, a, mover):
			continue
		if Rules.dist(_pos(c, a), before) <= _reach(c, a):
			continue
		_react(c, a, mover, "встречает ударом зоны")


## Сколько ран ждёт бойца, если он уйдёт с клетки from (для ИИ: стоит ли подставляться).
func _leave_cost(c: Dictionary, uid: String, from: Vector2i) -> int:
	var cost: int = 0
	for a: String in _reactors(c):
		if a == uid or not _can_react(c, a) or not _opponents(c, a, uid):
			continue
		var d: int = Rules.dist(_pos(c, a), from)
		if d < 1 or d > _reach(c, a) or not _see(c, _pos(c, a), _dir(c, a), from):
			continue
		if _busy(c, a, uid):
			continue
		cost += _would_wound(c, a, uid)
	return cost


## Сколько ран зона противника нанесёт бойцу, вставшему в cell (для ИИ).
func _zone_cost(c: Dictionary, uid: String, from: Vector2i, cell: Vector2i) -> int:
	var cost: int = 0
	for a: String in _reactors(c):
		if a == uid or not _has_zone(c, a) or not _can_react(c, a) or not _opponents(c, a, uid):
			continue
		var r: int = _reach(c, a)
		if Rules.dist(_pos(c, a), cell) > r or Rules.dist(_pos(c, a), from) <= r:
			continue
		if _see(c, _pos(c, a), _dir(c, a), cell):
			cost += _would_wound(c, a, uid)
	return cost


## Клетки, уйти с которых бойцу стоит удара: в досягаемости и в конусе не занятого противника.
func _threat_cells(c: Dictionary, uid: String) -> Dictionary:
	var out: Dictionary = {}
	for a: String in _reactors(c):
		if a == uid or not _can_react(c, a) or not _opponents(c, a, uid) or _busy(c, a, uid):
			continue
		var at: Vector2i = _pos(c, a)
		var r: int = _reach(c, a)
		for dx: int in range(-r, r + 1):
			for dy: int in range(-r, r + 1):
				var cell: Vector2i = at + Vector2i(dx, dy)
				if cell != at and _see(c, at, _dir(c, a), cell) \
						and (Rules.dist(at, cell) <= 1 or Perception.line_clear(at, cell)):
					out[cell] = true
	return out


## Путь к клетке в обход клеток под ударом: они не закрыты, а дороги, поэтому мимо них
## можно пройти по диагонали, а сквозь — только если обхода нет.
## threats и occ — клетки под ударом и занятые клетки, если уже посчитаны для этого бойца (поиск места
## перебирает десятки клеток при том же положении всех; аудит Fable 11 декабря 2026, П7).
func _route(c: Dictionary, uid: String, to: Vector2i, threats: Variant = null, occ: Variant = null) -> Array[Vector2i]:
	var me: Vector2i = _pos(c, uid)
	if to == me:
		return []
	var marked: Array[Vector2i] = []
	var tc: Dictionary = threats if threats != null else _threat_cells(c, uid)
	for cell: Variant in tc:
		var v: Vector2i = cell
		if v != to and v != me and World.grid.is_in_boundsv(v):
			World.grid.set_point_weight_scale(v, 100.0)
			marked.append(v)
	for k: Variant in c["oil"]:
		var v: Vector2i = Vector2i(int((k as Array)[0]), int((k as Array)[1]))
		if v != to and not marked.has(v) and World.grid.is_in_boundsv(v):
			World.grid.set_point_weight_scale(v, 50.0)
			marked.append(v)
	var p: Array[Vector2i] = _path(c, uid, to, true, occ)
	for v: Vector2i in marked:
		World.grid.set_point_weight_scale(v, 1.0)
	return p


## Цена пути в ранах: уход с клеток под ударом и вход в чужие зоны.
func _route_risk(c: Dictionary, uid: String, route: Array[Vector2i]) -> int:
	var cost: int = 0
	var prev: Vector2i = _pos(c, uid)
	for cell: Vector2i in route:
		cost += _leave_cost(c, uid, prev) + _zone_cost(c, uid, prev, cell)
		prev = cell
	return cost


## Сколько ран нанесёт удар a по t прямо сейчас (для ИИ): броня, видит ли t бьющего, лежит ли.
func _would_wound(c: Dictionary, a: String, t: String, from: Vector2i = Vector2i(-99, -99)) -> int:
	if a == NOAH and from == Vector2i(-99, -99):
		return _noah_blow(c, t)
	var kind: Dictionary = _blow_kind(c, t, a, from)
	var unaware: bool = bool(kind["unaware"])
	var armor: String = _armor_vs(c, t, a, from)
	var down: bool = _down(c, t)
	var heavy: bool = a != NOAH and str(c["units"][a]["weapon"]) == "heavy"
	var ok: bool = heavy or armor == "none" or (armor == "light" and unaware) or (armor == "plate" and down)
	if not ok:
		return 0
	return int(kind["n"])


# --- ход остальных ----------------------------------------------------------

func _end_noah_turn(s: int) -> void:
	var c: Dictionary = WorldState.combat
	WorldState.noah_dir = WorldState.noah_heading  # взгляд возвращается к телу (B9)
	if _check_end(c):
		return
	c["phase"] = "others"
	c["qi"] = int(c["qi"]) + 1  # Ной сходил — очередь дальше
	_run_queue(c, s)


## Очередь хода (решено автором 13 декабря 2026): по одному бойцу с каждой стороны по очереди —
## свой, чужой, свой, чужой…; начинает напавшая сторона (attacker: данные боя, в драке — зачинщик);
## внутри стороны первым ходит тот, кто ближе к противнику, поровну — порядок в данных. Ной — в
## очереди своей стороны. Кончились бойцы у одной стороны — остальные другой ходят подряд.
## Небойцы (бегут или прячутся) — в конце. Считается в начале хода по положению, лежит в бою.
func _turn_order(c: Dictionary) -> Array[String]:
	var by_side: Dictionary = {}
	var tail: Array[String] = []
	var data_idx: Dictionary = {}
	var i: int = 0
	for uid: Variant in c["units"]:
		data_idx[str(uid)] = i
		i += 1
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
				combat_log.emit("Ной поднимается")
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
				combat_log.emit("Ной никак не опомнится: действие потеряно")
			_compute_shown(c)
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
		if _active(c, uid) and _side(c, uid) != CAMP and not _civilian(c, uid) and not _breaks(c, uid) \
				and _sees(c, uid, NOAH):
			return true
	return false


## Ной ушёл из боя незаметно: свои, которые ещё дерутся с врагами, досчитывают бой без него тем же
## кодом, что драка без Ноя (без пауз, итог — в мир), потом бой кончается для Ноя бегством.
func _escape(c: Dictionary) -> void:
	combat_log.emit("Ной ушёл из боя")
	c["noah"] = false
	for _r: int in range(FINISH_ROUNDS):
		if not _sides_still_fight(c):
			break
		_tire(c)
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
		if not _active(c, uid) or _side(c, uid) == CAMP or _civilian(c, uid) or _breaks(c, uid):
			continue
		for o: String in _known(c, uid):
			if o != NOAH and _side(c, o) == CAMP:
				return true
	return false


## Один боец делает свой ход (с показом и памятью боя).
func _act_shown(c: Dictionary, uid: String) -> void:
	var p: Dictionary = c["units"][uid]["plan"]
	_show_slow = (not p.is_empty() and str(p["target"]) == NOAH) or _wants_grab(c, uid)
	# Память боя: план засчитан, если боец был в конусе Ноя, когда его выполнял. Видел до
	# удара — запомнил до него (смертельный удар тоже: знание из жизни до смерти); вошёл в конус
	# по ходу — после, и в шаге смерти уже ничего (аудит 11.12, К5). Ударил, выстрелил или
	# схватил самого Ноя — засчитан всегда, и в спину, и насмерть: «меня ударили — я это помню»
	# (ревью Fable 11.12, Б1; новым в шаге смерти это не станет — Head.note_new молчит).
	var rec: bool = _records(c)
	var plan: String = _intent_of(c, uid) if rec else ""
	var seen: bool = rec and noah_sees(uid)
	if seen:
		_remember(c, uid, plan)
	_hit_noah = {}
	_actor = uid
	_act(c, uid)
	_actor = ""
	var hit: bool = _hit_noah.has(uid)
	_hit_noah = {}
	if rec and not seen and (hit or noah_sees(uid)):
		_remember(c, uid, plan, hit)
	_sync(c, uid)


## Новая пачка показа: где кто стоит сейчас.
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

## Кто держит Ноя (пусто — никто). Держащий выбыл, упал или бежит — хватка разжата.
func _holder(c: Dictionary) -> String:
	var h: Dictionary = c["held"]
	if h.is_empty():
		return ""
	var by: String = str(h["by"])
	if not _active(c, by) or _down(c, by) or not _active(c, NOAH):
		c["held"] = {}
		return ""
	return by


func holder() -> String:
	return "" if not is_active() else _holder(WorldState.combat)


func grip() -> String:
	return "" if holder() == "" else str(WorldState.combat["held"]["grip"])


## Хватает Ноя: черта meat_shield, человек, ранен, Ной рядом, а в бойца целятся (концепт,
## «Щит из мяса»). Гоблины не хватают.
func _wants_grab(c: Dictionary, uid: String) -> bool:
	var u: Dictionary = c["units"][uid]
	if not bool(c["noah"]) or not _has_trait(c, uid, "meat_shield") or str(u["kind"]) != "human":
		return false
	if not _active(c, NOAH) or not _holder(c).is_empty():
		return false
	if Rules.dist(_pos(c, uid), WorldState.noah_cell()) != 1:
		return false
	return _about_to_die(c, uid)


## Думает, что сейчас умрёт: удары тех, кто в него метит и дотянется в этот ход, его добьют.
## Считает только тех, кого видел; Ной не в счёт — им от Ноя не прикроешься.
func _about_to_die(c: Dictionary, uid: String) -> bool:
	var known: Array[String] = _known(c, uid)
	var total: int = 0
	for o: String in _ids(c):
		if o == uid or not _active(c, o) or not _opponents(c, o, uid) or not known.has(o):
			continue
		var p: Dictionary = c["units"][o]["plan"]
		# Гоблин, который идёт утащить женщину, её не убьёт: это не «сейчас умру».
		if p.is_empty() or str(p["target"]) != uid or str(p["way"]) == "abduct" or not _reachable_now(c, o, uid):
			continue
		total += _would_wound(c, o, uid)
	return total > 0 and total >= _wounds_left(c, uid)


## Полоса хватки: шире, если хватающий в панике (сторона дрогнула или трус), уже, если уверен;
## стресс Ноя её сужает.
func _grab_zone(c: Dictionary, uid: String) -> float:
	var z: float = GRAB_ZONE
	if _morale(c, uid) >= 1 or _has_trait(c, uid, "coward"):
		z += GRAB_PANIC
	else:
		z -= GRAB_SURE
	z -= ZONE_TREMOR * Development.stage_index()
	if Development.has_scar("jumpy"):
		z += GRAB_JUMPY
	return clampf(z, 0.1, 0.9)


func grab_zone() -> float:
	return 0.0 if not is_grab() else float(WorldState.combat["grab"]["zone"])


## Хватает, не оборачиваясь: тянет Ноя к себе, лицом к тому, кто в него целится.
func _start_grab(c: Dictionary, uid: String) -> void:
	_hit_noah[uid] = true
	_note_turn(c)
	_show({"k": "grab", "who": uid, "target": NOAH})
	c["grab"] = {"by": uid, "zone": _grab_zone(c, uid)}
	_work(c, uid)
	c["phase"] = "grab"
	combat_log.emit("%s хватает Ноя" % c["units"][uid]["name"])


## Ответ Ноя на хватку — ввод игрока из той же полосы: center — не схватили, band — схватили
## слабо, miss — крепко. «Вырваться из захвата» (Нож вблизи 3) поднимает результат на уровень.
func _resolve_grab(result: String, s: int) -> void:
	var c: Dictionary = WorldState.combat
	var by: String = str(c["grab"]["by"])
	var level: int = 0 if result == "center" else (1 if result == "band" else 2)
	if Head.skill_rank("knife_close") >= 3:
		level = maxi(0, level - 1)
	c["grab"] = {}
	c["phase"] = "others"
	if level == 0:
		combat_log.emit("Ной вывернулся")
	else:
		c["held"] = {"by": by, "grip": "weak" if level == 1 else "firm"}
		combat_log.emit("%s держит Ноя %s" % [_name(c, by), "слабо" if level == 1 else "крепко"])
	_run_queue(c, s)  # очередь — дальше с того, кто шёл за хватавшим


## Вырваться: из слабого захвата — действие, из крепкого — весь ход.
func can_free() -> bool:
	var c: Dictionary = WorldState.combat
	return is_noah_turn() and not bool(c["acted"]) and _holder(c) != ""


func _noah_free() -> void:
	if not can_free():
		return
	var c: Dictionary = WorldState.combat
	c["acted"] = true
	if str(c["held"]["grip"]) == "firm":
		c["moves"] = 0
	combat_log.emit("Ной вырвался")
	c["held"] = {}


# --- гоблины утаскивают женщин ---------------------------------------------

func _is_woman(c: Dictionary, id: String) -> bool:
	return id != NOAH and bool(c["units"][id]["woman"])


## Подойти к женщине и схватить (вплотную). Схваченная выбывает из боя на время: её тащат.
func _abduct(c: Dictionary, uid: String, target: String) -> void:
	var u: Dictionary = c["units"][uid]
	if not _active(c, target):
		return
	if Rules.dist(_pos(c, uid), _pos(c, target)) > 1:
		var spot: Vector2i = _next_to(c, uid, target)
		if spot != Vector2i(-1, -1):
			_walk(c, uid, _route(c, uid, spot), _moves(c, uid))
		else:
			_approach(c, uid, target)
	if _active(c, uid) and not _down(c, uid) and _active(c, target) and Rules.dist(_pos(c, uid), _pos(c, target)) <= 1:
		var w: Dictionary = c["units"][target]
		w["out"] = "carried"
		u["carry"] = target
		_show({"k": "hit", "who": uid, "target": target})
		combat_log.emit("%s хватает %s и тащит прочь" % [u["name"], w["name"]])
		_carry_along(c, uid)


## Клетка рядом с целью, куда дойти за ход, не подставившись насмерть.
func _next_to(c: Dictionary, uid: String, target: String) -> Vector2i:
	var moves: int = _moves(c, uid)
	var occ: Array[Vector2i] = _occupied(c, uid)
	var tc: Dictionary = _threat_cells(c, uid)
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: int = 1 << 20
	for d: Vector2i in WorldState.DIRS:
		var cell: Vector2i = _pos(c, target) + d
		if occ.has(cell) or not World.is_walkable(cell):
			continue
		var route: Array[Vector2i] = _route(c, uid, cell, tc, occ)
		if cell != _pos(c, uid) and (route.is_empty() or route.size() > moves):
			continue
		var risk: int = _route_risk(c, uid, route)
		if risk > 0 and risk >= _wounds_left(c, uid):
			continue
		var score: int = risk * RISK + route.size()
		if score < best_score:
			best_score = score
			best = cell
	return best


## Тащит прочь от тех, кого видел, медленнее обычного; вышел из места боя — утащил.
func _drag(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var known: Array[String] = _known(c, uid)
	var reach: Dictionary = _reachable(c, uid)
	var cells: Array = reach.keys()
	cells.sort()
	var best: Vector2i = _pos(c, uid)
	var best_d: int = -1
	for cv: Variant in cells:
		var cell: Vector2i = cv
		if int(reach[cell]) > CARRY_MOVES:
			continue
		var d: int = 1 << 20
		for o: String in known:
			d = mini(d, Rules.dist(cell, _pos(c, o)))
		if known.is_empty():
			d = 0
		var outside: bool = str(c["zone"]) != "" and not Rules.in_zone(cell, str(c["zone"]))
		d += 100 if outside else 0
		if d > best_d:
			best_d = d
			best = cell
	_walk(c, uid, _path(c, uid, best), CARRY_MOVES)
	if not _active(c, uid) or str(u["carry"]) == "":
		return
	_carry_along(c, uid)
	var zone: String = str(c["zone"])
	if zone != "" and not Rules.in_zone(_pos(c, uid), zone):
		var w: Dictionary = c["units"][u["carry"]]
		w["out"] = "abducted"
		combat_log.emit("%s утащил %s" % [u["name"], w["name"]])
		_sync(c, str(u["carry"]))
		u["carry"] = ""
		u["out"] = "fled"


## Схваченная — там же, где тот, кто её тащит.
func _carry_along(c: Dictionary, uid: String) -> void:
	var w: Dictionary = c["units"][c["units"][uid]["carry"]]
	w["x"] = int(c["units"][uid]["x"])
	w["y"] = int(c["units"][uid]["y"])
	_sync(c, str(c["units"][uid]["carry"]))


## Того, кто тащит, убили или свалили — схваченная вырывается рядом.
func _release(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	if str(u["carry"]) == "":
		return
	var wid: String = str(u["carry"])
	var w: Dictionary = c["units"][wid]
	u["carry"] = ""
	w["out"] = ""
	var at: Vector2i = _pos(c, uid)
	var occ: Array[Vector2i] = _occupied(c, wid)
	var spot: Vector2i = at
	for d: Vector2i in WorldState.DIRS:
		if World.is_walkable(at + d) and not occ.has(at + d):
			spot = at + d
			break
	w["x"] = spot.x
	w["y"] = spot.y
	combat_log.emit("%s вырвалась" % w["name"])
	_sync(c, wid)


## Держащий Ноя стоит и бьёт того из противников, кто рядом (не Ноя).
func _hold_act(c: Dictionary, uid: String) -> void:
	_work(c, uid)  # держать Ноя — тоже работа
	var near: Array[String] = []
	for o: String in _known(c, uid):
		if o != NOAH and _active(c, o) and _in_reach(c, uid, _pos(c, uid), o):
			near.append(o)
	var t: String = _nearest(c, uid, near)
	if t != "":
		_face_and_strike(c, uid, t)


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


## Ход бойца: план или его срыв (четыре причины), с бережением спины.
func _act(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	if int(u["lost"]) > 0:
		u["lost"] = int(u["lost"]) - 1
		combat_log.emit("%s пропускает действие" % u["name"])
		return
	if int(u["down"]) > 0:
		u["down"] = int(u["down"]) - 1
		return
	if _holder(c) == uid:
		if not _breaks(c, uid):
			_hold_act(c, uid)
			return
		c["held"] = {}  # сторона бежит — бросает Ноя и бежит сам
	if _wants_grab(c, uid):
		_start_grab(c, uid)
		return
	var plan: Dictionary = u["plan"]
	if plan.is_empty():
		return
	var way: String = str(plan["way"])
	if str(u["carry"]) != "":
		_drag(c, uid)
		return
	if way == "abduct" and not _breaks(c, uid):
		_abduct(c, uid, str(plan["target"]))
		return
	# Срыв: сторона дрогнула или бежит (вор при бегстве сначала хватает нож — план steal).
	if way == "flee" or (way != "steal" and _breaks(c, uid)):
		_flee(c, uid)
		return
	if way == "grab":
		# Схватить не вышло (Ной отошёл или смерть уже не грозит) — бьёт того, кто метит в него.
		var at_me: Array[String] = []
		for o: String in _known(c, uid):
			var op: Dictionary = c["units"][o]["plan"] if o != NOAH else {}
			if not op.is_empty() and str(op["target"]) == uid and _active(c, o):
				at_me.append(o)
		var t: String = _nearest(c, uid, at_me)
		if t != "":
			_engage(c, uid, t)
		return
	if way == "wait":
		if str(u["hurt_by"]) != "" and _active(c, str(u["hurt_by"])):
			_engage(c, uid, str(u["hurt_by"]))
		return
	if way == "steal":
		_steal(c, uid, Vector2i(int((plan["cell"] as Array)[0]), int((plan["cell"] as Array)[1])))
		return
	var target: String = str(plan["target"])
	if not _active(c, target):
		var known: Array[String] = _known(c, uid)
		target = _nearest(c, uid, known)
		if target == "":
			return
	# «Кто режет наших»: занятый (на него метит свободный противник) к Ною поворачивается, только если
	# найдёт место, откуда видны оба; не нашёл — держит фронт, Ной у него следующий.
	if target == NOAH and (c["avengers"] as Array).has(uid):
		var busy: Array[String] = _free_threats(c, uid, NOAH)
		if not busy.is_empty():
			var front: String = _nearest(c, uid, busy)
			if _cover_both(c, uid, NOAH, front):
				return
			combat_log.emit("%s держит фронт: перед ним %s, Ной — следующий" % [u["name"], _name(c, front)])
			_engage(c, uid, front)
			return
	# Срыв: ранили в этот ход — бьёт обидчика. Но спину свободному противнику не подставит.
	var x: String = str(u["hurt_by"])
	if x != "" and x != target and _active(c, x):
		if _free_threat(c, target, uid):
			if _cover_both(c, uid, x, target):
				return
			combat_log.emit("%s не оборачивается: перед ним %s" % [u["name"], _name(c, target)])
		else:
			target = x
	# Срыв: цель спряталась — идёт туда, где видел её последний раз.
	if target == NOAH and WorldState.hidden and Rules.dist(_pos(c, uid), _pos(c, NOAH)) > Perception.VIEW_HIDDEN:
		var seen: Dictionary = u["seen"]
		if seen.has(NOAH):
			var last: Vector2i = _free_near(c, uid, Vector2i(int((seen[NOAH] as Array)[0]), int((seen[NOAH] as Array)[1])))
			if last != Vector2i(-1, -1):
				_walk(c, uid, _path(c, uid, last), _moves(c, uid))
		return
	_engage(c, uid, target)


## Куда идти к клетке cell: она сама, если свободна (или боец уже там); занята — соседняя свободная
## с самым коротким путём (первая по WorldState.DIRS из равных); некуда — (-1, -1).
func _free_near(c: Dictionary, uid: String, cell: Vector2i) -> Vector2i:
	var me: Vector2i = _pos(c, uid)
	var occ: Array[Vector2i] = _occupied(c, uid)
	if cell == me or (World.is_walkable(cell) and not occ.has(cell)):
		return cell
	var best: Vector2i = Vector2i(-1, -1)
	var best_len: int = 1 << 20
	for d: Vector2i in WorldState.DIRS:
		var near: Vector2i = cell + d
		if near == me:
			return me
		if occ.has(near) or not World.is_walkable(near):
			continue
		var p: Array[Vector2i] = _path(c, uid, near, true, occ)
		if not p.is_empty() and p.size() < best_len:
			best_len = p.size()
			best = near
	return best


func _name(c: Dictionary, id: String) -> String:
	return "Ной" if id == NOAH else str(c["units"][id]["name"])


## Подойти и ударить (или выстрелить). Место выбирается так, чтобы свободные противники
## оставались в конусе; путь перекрыт противником — бьёт того, кто перекрыл.
func _engage(c: Dictionary, uid: String, target: String) -> void:
	var u: Dictionary = c["units"][uid]
	if str(u["ai"]) == "ranged":
		_engage_ranged(c, uid, target)
		return
	if _in_reach(c, uid, _pos(c, uid), target):
		# Копейщик вплотную отступает на свою дистанцию, обходчик заходит за спину —
		# если это не стоит удара вне очереди (место выбирает _best_spot с ценой риска).
		if str(u["style"]) != "":
			var spot: Vector2i = _best_spot(c, uid, target)
			if spot != Vector2i(-1, -1) and spot != _pos(c, uid):
				_walk(c, uid, _route(c, uid, spot), _moves(c, uid))
		_face_and_strike(c, uid, target)
		return
	var cell: Vector2i = _best_spot(c, uid, target)
	if cell != Vector2i(-1, -1):
		_walk(c, uid, _route(c, uid, cell), _moves(c, uid))
		_face_and_strike(c, uid, target)
		return
	# Цель не достать за ход: путь перекрыт противником — бьёт его.
	var blocker: String = _blocker(c, uid, target)
	if blocker != "":
		combat_log.emit("%s бьёт того, кто встал на пути: %s" % [u["name"], _name(c, blocker)])
		if _in_reach(c, uid, _pos(c, uid), blocker):
			_face_and_strike(c, uid, blocker)
			return
		var bspot: Vector2i = _best_spot(c, uid, blocker)
		if bspot != Vector2i(-1, -1):
			_walk(c, uid, _route(c, uid, bspot), _moves(c, uid))
			_face_and_strike(c, uid, blocker)
			return
	# Иначе — ближе к цели одним из одинаково коротких подходов.
	_approach(c, uid, target)
	if _active(c, uid) and _active(c, target):
		_turn(c, uid, Rules.dir_towards(_pos(c, uid), _pos(c, target)))


func _engage_ranged(c: Dictionary, uid: String, target: String) -> void:
	var u: Dictionary = c["units"][uid]
	# Перебежчик: к нему подошли — отходит, если отход не стоит удара вне очереди.
	if str(u["style"]) == "skirmisher":
		_skirmish_back(c, uid, target)
		if not _active(c, uid) or not _active(c, target):
			return
	if not _can_shoot_from(c, uid, _pos(c, uid), target):
		# Цель далеко или за укрытием (оно держит издалека) — перебегает туда, откуда достанет.
		var spot: Vector2i = _shot_spot(c, uid, target)
		if spot != Vector2i(-1, -1):
			combat_log.emit("%s перебегает" % u["name"])
			_walk(c, uid, _route(c, uid, spot), _moves(c, uid))
		else:
			_approach(c, uid, target)
	if not _active(c, uid) or not _active(c, target):
		return
	_turn(c, uid, Rules.dir_towards(_pos(c, uid), _pos(c, target)))
	if _active(c, uid) and _active(c, target) and _can_shoot_from(c, uid, _pos(c, uid), target):
		_strike(c, uid, target)


## Выстрел из клетки: в дальности, линия чиста, дыма нет; по цели в укрытии — только вблизи.
func _can_shoot_from(c: Dictionary, uid: String, from: Vector2i, target: String) -> bool:
	var to: Vector2i = _pos(c, target)
	var d: int = Rules.dist(from, to)
	if d > int(c["units"][uid]["range"]) or not Perception.line_clear(from, to) or _smoke_between(c, from, to):
		return false
	return not _covered(c, target) or d <= COVER_CLOSE


## Куда перебежать за ход, чтобы выстрелить: меньше ран по пути, короче путь.
func _shot_spot(c: Dictionary, uid: String, target: String) -> Vector2i:
	var reach: Dictionary = _reachable(c, uid)
	var cells: Array = reach.keys()
	cells.sort()
	var tc: Dictionary = _threat_cells(c, uid)
	var occ: Array[Vector2i] = _occupied(c, uid)
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: int = 1 << 20
	for cv: Variant in cells:
		var cell: Vector2i = cv
		if not _can_shoot_from(c, uid, cell, target):
			continue
		var route: Array[Vector2i] = _route(c, uid, cell, tc, occ)
		if cell != _pos(c, uid) and (route.is_empty() or route.size() > _moves(c, uid)):
			continue
		var risk: int = _route_risk(c, uid, route)
		if risk > 0 and risk >= _wounds_left(c, uid):
			continue
		var score: int = risk * RISK + route.size()
		if score < best_score:
			best_score = score
			best = cell
	return best


## Стрелок отходит от тех, кто подошёл вплотную, на клетку, откуда цель ещё в досягаемости.
func _skirmish_back(c: Dictionary, uid: String, target: String) -> void:
	var u: Dictionary = c["units"][uid]
	var close: Array[String] = []
	for o: String in _all(c):
		if o != uid and _opponents(c, uid, o) and not _civilian(c, o) and Rules.dist(_pos(c, uid), _pos(c, o)) <= 1:
			close.append(o)
	if close.is_empty() or _leave_cost(c, uid, _pos(c, uid)) > 0:
		return
	var reach: Dictionary = _reachable(c, uid)
	var cells: Array = reach.keys()
	cells.sort()
	var best: Vector2i = _pos(c, uid)
	var best_score: int = 1 << 20
	for cv: Variant in cells:
		var cell: Vector2i = cv
		var near: int = 1 << 20
		for o: String in close:
			near = mini(near, Rules.dist(cell, _pos(c, o)))
		if near < 2:
			continue
		var tgt: Vector2i = _pos(c, target)
		var shoots: bool = Rules.dist(cell, tgt) <= int(u["range"]) and Perception.line_clear(cell, tgt)
		var score: int = (0 if shoots else 100) + _zone_cost(c, uid, _pos(c, uid), cell) * RISK + int(reach[cell])
		if score < best_score:
			best_score = score
			best = cell
	if best != _pos(c, uid):
		combat_log.emit("%s отходит" % u["name"])
		_walk(c, uid, _path(c, uid, best), _moves(c, uid))


## Лучшее место для удара по цели в пределах хода: меньше ран по пути (атака по возможности,
## зоны), меньше открытой спины, короче путь, плюс стиль бойца; между равными — поток боя.
## (-1, -1) — не дойти, не подставившись насмерть.
func _best_spot(c: Dictionary, uid: String, target: String) -> Vector2i:
	var me: Vector2i = _pos(c, uid)
	var moves: int = _moves(c, uid)
	var occ: Array[Vector2i] = _occupied(c, uid)
	var threats: Array[String] = _free_threats(c, uid, target)
	var tc: Dictionary = _threat_cells(c, uid)
	var best: Array[Vector2i] = []
	var best_score: int = 1 << 20
	for dy: int in range(-moves, moves + 1):
		for dx: int in range(-moves, moves + 1):
			var cell: Vector2i = me + Vector2i(dx, dy)
			if cell != me and (occ.has(cell) or not World.is_walkable(cell)):
				continue
			if not _in_reach(c, uid, cell, target):
				continue
			var route: Array[Vector2i] = _route(c, uid, cell, tc, occ)
			if cell != me and (route.is_empty() or route.size() > moves):
				continue
			var risk: int = _route_risk(c, uid, route)
			if risk > 0 and risk >= _wounds_left(c, uid):
				continue
			var dir: int = Rules.dir_towards(cell, _pos(c, target))
			var exposed: int = 0
			for t: String in threats:
				if not Perception.can_see_cell(cell, dir, _pos(c, t)):
					exposed += 1
			# Кто не пробивает цель с этой клетки (в лоб), ищет место сбоку или сзади, как обходчик.
			var pierce: int = 0 if str(c["units"][uid]["ai"]) == "ranged" else (0 if _would_wound(c, uid, target, cell) > 0 else PIERCE_MISS)
			var score: int = risk * RISK + exposed * 100 + pierce + route.size() + _style_score(c, uid, cell, target)
			if score < best_score:
				best_score = score
				best = [cell]
			elif score == best_score:
				best.append(cell)
	if best.is_empty():
		return Vector2i(-1, -1)
	return best[Rng.combat_roll(str(c["start_fp"]), uid, 1, best.size())]


## Стиль из данных: копейщик держится на своей досягаемости, обходчик ищет спину цели.
func _style_score(c: Dictionary, uid: String, cell: Vector2i, target: String) -> int:
	match str(c["units"][uid]["style"]):
		"keep_distance":
			return 40 if Rules.dist(cell, _pos(c, target)) < int(c["units"][uid]["reach"]) else 0
		"flanker":
			return -60 if not Perception.can_see_cell(_pos(c, target), _dir(c, target), cell) else 0
	return 0


## Аура смерти (раздел 16): суеверные и трусы при стадии «кошмары» и выше ставят Ноя
## последней целью, на «грани» отступают, когда он рядом.
func _aura(c: Dictionary, uid: String) -> int:
	if not bool(c["noah"]) or not (_has_trait(c, uid, "superstitious") or _has_trait(c, uid, "coward")):
		return 0
	return maxi(0, Development.stage_index() - 1)


func _aura_filter(c: Dictionary, uid: String, ids: Array[String]) -> Array[String]:
	if _aura(c, uid) <= 0 or not ids.has(NOAH) or ids.size() < 2:
		return ids
	var out: Array[String] = ids.duplicate()
	out.erase(NOAH)
	return out


## Свободные противники бойца, кроме цели: те, кто может ударить его в спину.
func _free_threats(c: Dictionary, uid: String, target: String) -> Array[String]:
	var out: Array[String] = []
	for o: String in _all(c):
		if o != target and o != uid and _opponents(c, uid, o) and _free_threat(c, o, uid):
			out.append(o)
	return out


## Бережёт спину: ищет место в пределах хода, откуда видны и обидчик x, и свободный
## противник t. Нашёл — встаёт туда и бьёт обидчика (или t, если x не достать). Нет — false.
func _cover_both(c: Dictionary, uid: String, x: String, t: String) -> bool:
	var me: Vector2i = _pos(c, uid)
	var moves: int = _moves(c, uid)
	var occ: Array[Vector2i] = _occupied(c, uid)
	var tc: Dictionary = _threat_cells(c, uid)
	var best: Array = []
	var best_score: int = 1 << 20
	for dy: int in range(-moves, moves + 1):
		for dx: int in range(-moves, moves + 1):
			var cell: Vector2i = me + Vector2i(dx, dy)
			if cell != me and (occ.has(cell) or not World.is_walkable(cell)):
				continue
			var route: Array[Vector2i] = _route(c, uid, cell, tc, occ)
			if cell != me and (route.is_empty() or route.size() > moves):
				continue
			var risk: int = _route_risk(c, uid, route)
			# Уйти можно, только если удары вне очереди не добьют.
			if risk >= _wounds_left(c, uid):
				continue
			for d: int in range(8):
				if not _cone_has(c, cell, d, [x, t] as Array[String]):
					continue
				var can_hit: bool = _in_reach(c, uid, cell, x) or _in_reach(c, uid, cell, t)
				var score: int = risk * RISK + (0 if can_hit else 1000) + route.size() * 10 \
						+ (0 if d == Rules.dir_towards(cell, _pos(c, x)) else 1)
				if score < best_score:
					best_score = score
					best = [[cell, d]]
				elif score == best_score:
					best.append([cell, d])
	if best.is_empty():
		return false
	var pick: Array = best[Rng.combat_roll(str(c["start_fp"]), uid, 2, best.size())]
	var u: Dictionary = c["units"][uid]
	_walk(c, uid, _route(c, uid, pick[0]), moves)
	if not _active(c, uid):
		return true
	_turn(c, uid, int(pick[1]))
	if not _active(c, uid):
		return true
	combat_log.emit("%s пятится, чтобы видеть обоих: %s и %s" % [u["name"], _name(c, x), _name(c, t)])
	if _in_reach(c, uid, _pos(c, uid), x):
		_strike(c, uid, x)
	elif _in_reach(c, uid, _pos(c, uid), t):
		_strike(c, uid, t)
	return true


## Кто стоит на пути к цели: первая занятая противником клетка на пути без учёта бойцов.
func _blocker(c: Dictionary, uid: String, target: String) -> String:
	var free_path: Array[Vector2i] = _path(c, uid, _pos(c, target), false)
	for cell: Vector2i in free_path:
		for o: String in _all(c):
			if o != uid and o != target and _pos(c, o) == cell:
				return o if _opponents(c, uid, o) else ""
	return ""


## Ближе к цели: все кратчайшие подходы, между равными — поток боя.
func _approach(c: Dictionary, uid: String, target: String) -> void:
	var ties: Array = []
	var to: Vector2i = _pos(c, target)
	for d: Vector2i in WorldState.DIRS:
		var goal: Vector2i = to + d
		if not World.is_walkable(goal):
			continue
		var p: Array[Vector2i] = _path(c, uid, goal)
		if p.is_empty():
			continue
		if ties.is_empty() or p.size() < (ties[0] as Array).size():
			ties = [p]
		elif p.size() == (ties[0] as Array).size():
			ties.append(p)
	if ties.is_empty():
		return
	var best: Array = ties[Rng.combat_roll(str(c["start_fp"]), uid, 0, ties.size())]
	var path: Array[Vector2i] = []
	for cell: Variant in best:
		path.append(cell)
	_walk(c, uid, path, _moves(c, uid))


func _walk(c: Dictionary, uid: String, path: Array[Vector2i], limit: int) -> void:
	var u: Dictionary = c["units"][uid]
	var n: int = 0
	for cell: Vector2i in path:
		if n >= limit or not _active(c, uid):
			break
		# Уходит из-под удара — бьют по возможности (если бьющий не занят).
		_provoke(c, uid)
		if not _active(c, uid):
			break
		var before: Vector2i = _pos(c, uid)
		u["dir"] = Rules.dir_towards(before, cell)
		u["x"] = cell.x
		u["y"] = cell.y
		u["hidden"] = false
		n += 1
		_work(c, uid)
		_show({"k": "step", "who": uid, "cell": cell, "dir": int(u["dir"])})
		if _has_trait(c, uid, "thief") and ["flee", "steal"].has(str((u["plan"] as Dictionary).get("way", ""))):
			_pick_knife(c, uid, cell)
		_zone_check(c, uid, before)
		if _active(c, uid) and _oil_at(c, cell):
			_slip(c, uid)
			break
		_ambush_check(c, uid)


func _face_and_strike(c: Dictionary, uid: String, target: String) -> void:
	if not _active(c, uid) or not _active(c, target):
		return
	_turn(c, uid, Rules.dir_towards(_pos(c, uid), _pos(c, target)))
	if _active(c, uid) and _in_reach(c, uid, _pos(c, uid), target):
		_strike(c, uid, target)


## Удар бойца. Броня — одно правило для всех (раздел 15): лёгкое оружие ранит лёгкую броню,
## только если цель не ждёт удара, латника — только лежащего; тяжёлое ранит всех.
## Тот, кто не ждёт удара, получает две раны.
func _strike(c: Dictionary, uid: String, target: String) -> void:
	if _down(c, uid):
		return
	# Щит из мяса: удар по тому, кто держит Ноя, приходится в Ноя — и смерть от него своя («прикрылись мной»).
	var cause: String = ""
	if target != NOAH and target == _holder(c) and _active(c, NOAH):
		combat_log.emit("%s бьёт %s, а попадает в Ноя" % [c["units"][uid]["name"], _name(c, target)])
		target = NOAH
		cause = SHIELD_CAUSE
	if target == NOAH:
		_hit_noah[uid] = true
		_note_turn(c)
	_show({"k": "hit", "who": uid, "target": target})
	_work(c, uid)
	# Подпиленное древко ломается на первом ударе (раздел 13): удар впустую, дальше — вблизи и лёгким.
	var att: Dictionary = c["units"][uid]
	if str(att["gear"]) == "breaks_on_first_hit" and not bool(att["broken"]):
		att["broken"] = true
		att["reach"] = 1
		att["weapon"] = "light"
		combat_log.emit("%s бьёт %s — оружие ломается" % [att["name"], _name(c, target)])
		return
	var kind: Dictionary = _blow_kind(c, target, uid)
	var unaware: bool = bool(kind["unaware"])
	var heavy: bool = str(c["units"][uid]["weapon"]) == "heavy"
	c["units"][uid]["hidden"] = false
	if heavy:
		_loud(c, _pos(c, target), uid)
	var armor: String = _armor_vs(c, target, uid)
	var through: bool = heavy or armor == "none" or (armor == "light" and unaware) or (armor == "plate" and _down(c, target))
	if not through:
		combat_log.emit("%s бьёт %s — броня держит" % [c["units"][uid]["name"], _name(c, target)])
		if target != NOAH:
			c["units"][target]["hurt_by"] = uid
		_knock(c, target)
		return
	_wound(c, target, int(kind["n"]), uid, false, cause)  # сбоку — одна, в спину — две
	_knock(c, target)


func _steal(c: Dictionary, uid: String, cell: Vector2i) -> void:
	_walk(c, uid, _path(c, uid, cell), _moves(c, uid))


## Бежит: подальше от известных противников; ушёл из места боя — выбыл.
func _flee(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var known: Array[String] = _known(c, uid)
	var reach: Dictionary = _reachable(c, uid)
	var cells: Array = reach.keys()
	cells.sort()
	var best: Vector2i = _pos(c, uid)
	var best_d: int = -1
	for cv: Variant in cells:
		var cell: Vector2i = cv
		var d: int = 1 << 20
		for o: String in known:
			d = mini(d, Rules.dist(cell, _pos(c, o)))
		if known.is_empty():
			d = 0
		if d > best_d:
			best_d = d
			best = cell
	_walk(c, uid, _path(c, uid, best), _moves(c, uid))
	var zone: String = str(c["zone"])
	if zone != "" and not Rules.in_zone(_pos(c, uid), zone):
		u["out"] = "fled"
		combat_log.emit("%s сбежал%s" % [u["name"], " с ножом" if int(u["loot"]) > 0 else ""])


# --- усталость ----------------------------------------------------------------

## Ступень усталости бойца или Ноя: свежий, запыхался, выдохся (fatigue.json → winded, spent).
func _tier(c: Dictionary, id: String) -> int:
	var f: Dictionary = ArcData.fatigue_data()
	if f.is_empty():
		return FRESH
	var t: int = int(c.get("noah_tired", 0)) if id == NOAH else int((c["units"][id] as Dictionary).get("tired", 0))
	if t >= int(f.get("spent", 1 << 20)):
		return SPENT
	if t >= int(f.get("winded", 1 << 20)):
		return WINDED
	return FRESH


## Ступень усталости в идущем бою (для показа: поза, слово при наведении, значок Ноя). -1 — нет боя.
func tier(id: String) -> int:
	var c: Dictionary = WorldState.combat
	if c.is_empty() or (id != NOAH and not (c["units"] as Dictionary).has(id)):
		return -1
	return _tier(c, id)


## Слово при наведении: «запыхался», «выдохся»; свежий и вне боя — пусто. Чисел нет.
func tier_word(id: String) -> String:
	var t: int = tier(id)
	return TIER_WORDS[t] if t > 0 else ""


## Значок Ноя в нижней полоске рядом с ранами, голодом и сном: ступень усталости словом, без чисел.
func noah_tired_icon() -> String:
	var t: int = tier(NOAH)
	return "≈ " + TIER_WORDS[t] if t > 0 else ""


## Шагов за ход: выдохся — меньше на fatigue.json → spent_moves (не меньше одного).
func _moves(c: Dictionary, uid: String) -> int:
	var m: int = int(c["units"][uid]["moves"])
	if _tier(c, uid) >= SPENT:
		m = maxi(1, m - int(ArcData.fatigue_data().get("spent_moves", 0)))
	return m


func _noah_moves(c: Dictionary) -> int:
	if _tier(c, NOAH) >= SPENT:
		return maxi(1, NOAH_MOVES - int(ArcData.fatigue_data().get("spent_moves", 0)) * _noah_step_cost())
	return NOAH_MOVES


## Шаг или удар в свой ход — работа: от неё устают в конце раунда (удар вне очереди не в счёт).
func _work(c: Dictionary, uid: String) -> void:
	if uid == _actor and (c["units"] as Dictionary).has(uid):
		c["units"][uid]["worked"] = true


## Выдохся — любой пришедшийся удар, даже не ранивший, сбивает с ног: лежит до своего хода и весь
## свой ход встаёт (раздел 15, «Усталость»).
func _knock(c: Dictionary, target: String) -> void:
	if not _active(c, target) or _tier(c, target) < SPENT or _down(c, target):
		return
	if target == NOAH:
		c["noah_down"] = 1
	else:
		c["units"][target]["down"] = 1
	combat_log.emit("%s падает без сил" % _name(c, target))


## Конец раунда: кто в свой ход шагал или бил, устаёт на прибавку по выносливости; Ной голоден или
## клюёт носом — сверху fatigue.json → noah_body_extra. Стоял, затаился, держит засаду — не устаёт.
func _tire(c: Dictionary) -> void:
	var f: Dictionary = ArcData.fatigue_data()
	if f.is_empty():
		return
	var gain: Dictionary = f.get("gain", {})
	for uid: String in _ids(c):
		var u: Dictionary = c["units"][uid]
		if _active(c, uid) and bool(u["worked"]):
			u["tired"] = int(u["tired"]) + int(gain.get(str(u["stamina"]), 0))
	if _active(c, NOAH) and bool(c["noah_worked"]):
		var g: int = int(gain.get(str(f.get("noah_stamina", "weak")), 0))
		if Body.hungry() or Body.tiredness() >= 1:
			g += int(f.get("noah_body_extra", 0))
		c["noah_tired"] = int(c["noah_tired"]) + g


# --- мир между ходами -----------------------------------------------------

func on_step(s: int) -> void:
	if not is_active():
		_watch_quiet(s)
		return
	if WorldState.combat["phase"] != "world":
		return
	if s + 1 >= int(WorldState.combat["resume"]):
		var c: Dictionary = WorldState.combat
		_count_engaged(c)
		_tire(c)
		_check_goals(c)
		if WorldState.combat.is_empty():
			return
		c["turn"] = int(c["turn"]) + 1
		_begin_turn(c)
		if _maybe_quiet(c):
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
		_tire(c)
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
	combat_log.emit("Драка: %s и %s%s" % [ArcData.npc_name(a), ArcData.npc_name(b),
			", проиграл " + ArcData.npc_name(loser) if loser != "" else ""])
