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
## Ной в бою — боец «noah» стороны ours (свои), но его состояние живёт в WorldState (клетка, раны).
## Люди лагеря в бою — бойцы с кодом человека; их клетка и раны пишутся и в WorldState.npcs.
##
## Команды боя: cmove:x,y · cthrow:<боец>,<body|precise>,<auto|hit|miss> · cstab:<боец> · cend
##
## Бой разбит на части (13 декабря 2026). Здесь — данные, начало и конец боя, порядок хода, видимость,
## пути, ходьба и повороты, показ, драка и on_step. Остальное — статические классы рядом:
##   CombatAI       (combat_ai.gd)       боевой дух, выбор плана, срывы, выбор места, обход клеток под ударом, бегство
##   CombatStrikes  (combat_strikes.gd)  удары и броня, броски и мини-игра, раны, удары вне очереди, зоны удара
##   CombatHolds    (combat_holds.gd)    хватка («щит из мяса»), похищение и ношение
##   CombatNoah     (combat_noah.gd)     ход Ноя: команды, шаг, голова, затаиться, засада
##   CombatFatigue  (combat_fatigue.gd)  усталость, бой затихает, «Напасть»
##   CombatPush     (combat_push.gd)     толчок: что у врага за спиной
##   CombatDodge    (combat_dodge.gd)    уворот: удар по Ною ждёт ответа
##   CombatForce    (combat_force.gd)    силы Ноя: рывок, второе действие, вырваться, отдышаться
##   CombatMemory   (combat_memory.gd)   память боя, планы и значки, «увидел — знаю»
##   CombatGoals    (combat_goals.gd)    цели боя
## Состояние у всех одно: WorldState.combat и переменные этого файла. Части зовут друг друга напрямую
## (CombatAI.act → CombatStrikes.strike), общее — через Combat. Снаружи всё по-прежнему через Combat
## (обёртки — в конце файла); тесты внутренних функций зовут части напрямую.

## Для интерфейса: что случилось в бою.
signal combat_log(text: String)
signal combat_ended(outcome: String)
## Для игрока (лента боя, U13): строка, о ком она и слово над ним. Пока идёт расчёт хода остальных,
## строки не шлются сразу, а ложатся в показ (show_events, вид «say»): WorldView отдаёт их, когда
## доиграет до этого места. Только показ — в мир не пишет.
signal told(text: String, who: String, word: String)

const NOAH: String = "noah"
const OURS: String = CombatSchema.OURS
## Прежнее имя стороны своих (#138): данные со старым именем читаются как OURS, сторож их перечисляет.
const LEGACY_OURS: String = CombatSchema.LEGACY_OURS
const NOAH_MOVES: int = CombatSchema.NOAH_MOVES
## Здоровье Ноя — в полуранах (решено автором 10 декабря 2026): 4 полураны, удар в бою снимает
## одну рану — две полураны, удар в спину — четыре. Полурана — мелкие побои вне боя (wound:1,…).
const NOAH_WOUNDS_MAX: int = 4
const WOUND_HALVES: int = 2
## Насколько Ной в бою поворачивает голову без тела: шагов по 45° в каждую сторону.
const HEAD_TURN: int = 2
## Сколько клеток проходит боец за ход, если в данных не сказано иное.
const UNIT_MOVES: int = CombatSchema.UNIT_MOVES
static var ZONE_FAR: float  # data/combat.json (аудит В5)
## Ключ реакции бойца в его памяти боя (не план: значком не показывается).
const REACT_KEY: String = "!react"
static var ZONE_TREMOR: float  # data/combat.json (аудит В5)
## Бой слышно на столько клеток: люди лагеря в этом радиусе подтягиваются.
static var JOIN_HEAR: int  # data/combat.json (аудит В5)
## Драка без Ноя длится не дольше стольких ходов.
static var BRAWL_ROUNDS: int  # data/combat.json (аудит В5)
## Боевые черты, которые знает код. Описаны в data/traits.json → combat — один список с чертами людей
## (решение автора 17.12, #281); проверка при загрузке.
const TRAITS: Array[String] = ["coward", "berserk", "leader", "thief", "fearsome", "superstitious", "meat_shield",
		"abductor", "preys_on_weak"]
const AIS: Array[String] = ["melee", "ranged", "civilian"]
## Стиль боя из данных: keep_distance — держит дистанцию своей досягаемости; flanker — обходит,
## чтобы бить в спину; skirmisher — стрелок: бьёт открытых, отходит, если подошли.
const STYLES: Array[String] = ["", "keep_distance", "flanker", "skirmisher"]
## Насколько ИИ боится подставиться под удар вне очереди (на одну ожидаемую рану).
static var RISK: int  # data/combat.json (аудит В5)
## Поднять нож с земли или из тела — столько шагов (#585).
static var PICK_STEPS: int
## Погоня (решено автором 13 декабря 2026): сколько ходов враги гонятся за Ноем за краем места боя,
## пока видят его (по умолчанию; в данных боя — chase_turns). Потом отстают — Ной ушёл.
static var CHASE_TURNS: int  # data/combat.json (аудит В5)
## Свои с врагами дерутся без Ноя: досчитать не больше стольких ходов (тем же кодом, без пауз).
static var FINISH_ROUNDS: int  # data/combat.json (аудит В5)
## Укрытие держит издалека: по цели в укрытии стреляют только с этой дистанции и ближе.
static var COVER_CLOSE: int  # data/combat.json (аудит В5)
## Боевые эффекты брошенных вещей (items.json → combat): камень — цель оборачивается на стук,
## горшок — дым на SMOKE_TURNS ходов, масло — лужа: вошедший падает, от огня вспыхивает.
const ITEM_EFFECTS: Array[String] = ["stun", "smoke", "oil"]
static var SMOKE_TURNS: int  # data/combat.json (аудит В5)
## Угли из жаровни (#609): сколько ходов горят. Кто под ними или вошёл — рана; враги их обходят.
static var EMBER_TURNS: int
## «Пуганый» видит затаившихся дальше (из хватки ему легче вырваться — CombatForce.free_cost).
static var JUMPY_SIGHT: int  # data/combat.json (аудит В5)
## Подготовка доходит до боя (раздел 13): что состояние предмета делает с тем, кто им дерётся.
const GEAR_EFFECTS: Array[String] = ["breaks_on_first_hit", "no_shoot"]
## Что делает с бойцом доза из мирной фазы (items.json → dose → combat): weak — входит в бой раненым.
const DOSE_COMBAT: Array[String] = ["weak"]
## Действие с предметом на поле (objects.json → combat_actions): что творится вокруг предмета.
const FIELD_AREAS: Array[String] = ["", "smoke", "oil", "down", "embers"]
## Сколько предметов на поле подсвечено (раздел 15: не больше двух-трёх).
static var FIELD_SHOWN: int  # data/combat.json (аудит В5)
## Причина смерти Ноя в бою, если ранивший неизвестен или у него нет cause (свои, люди лагеря);
## проверяется при загрузке (deaths.json, аудит 11.12, О1).
const FALLBACK_CAUSE: String = "debug"


## Причина смерти в бою, когда ранивший неизвестен или у него нет своей: deaths.json → combat_fallback
## (аудит В9); нет поля — отладочная FALLBACK_CAUSE (у арки игры — в списке сторожа).
static func fallback_cause() -> String:
	var f: String = str((ArcData.load_json("deaths.json") as Dictionary).get("combat_fallback", ""))
	return f if f != "" else FALLBACK_CAUSE
## Смерть от огня, который Ной сам и пустил (#679).
const BURN_CAUSE: String = "embers"
## Причина смерти Ноя, когда им прикрылись (щит из мяса) и удар по держащему пришёлся в него.
const SHIELD_CAUSE: String = "used_as_shield"
## Выносливость бойца (stamina; раздел 15, «Усталость»): по ней прибавка усталости за раунд.
const STAMINAS: Array[String] = ["tough", "normal", "weak"]
## Ступени усталости: свежий, запыхался, выдохся.
const FRESH: int = 0
const WINDED: int = 1
const SPENT: int = 2

## Код боя -> {label, zone, round_steps, units, ours, on_win, on_flee}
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
var show_grid: Dictionary = {}
var show_serial: int = 0
## Последний состоявшийся бросок для вида. Как show_events, не попадает в мир и сохранение.
var knife_event: Dictionary = {}
var showing: bool = false
var _show_slow: bool = false
## Кто в этом действии ударил, выстрелил или схватил самого Ноя: боец -> true. Только на время
## одного _act в ходе остальных (в мир не входит): такой план Ной помнит, даже не видя бойца (Б1).
var hit_noah: Dictionary = {}
## Кто сейчас делает свой ход (_act_shown): шаги и удары в свой ход — работа, от неё устают.
var actor: String = ""
## Только для тестов систем: бой не затихает, даже если враги Ноя ещё не видели (проверяют другое —
## удар в спину, засаду, броню). TestKit.reset() возвращает false.
var no_quiet: bool = false


func load_arc(errors: Array[String]) -> void:
	load_tuning(errors)
	combats = {}
	var data: Dictionary = ArcData.combats()
	for id: Variant in data:
		combats[str(id)] = compile_fight(str(id), data[id], errors)
	_load_field(errors)
	if not ArcData.has_death_cause(fallback_cause()):
		errors.append("deaths.json: нет причины «%s» — ею умирает Ной в бою, когда ранивший неизвестен (combat_fallback)" % fallback_cause())
	if not ArcData.has_death_cause(SHIELD_CAUSE):
		errors.append("deaths.json: нет причины «%s» — ею умирает Ной, когда им прикрылись (Combat.SHIELD_CAUSE)" % SHIELD_CAUSE)
	if not ArcData.has_death_cause(BURN_CAUSE):
		errors.append("deaths.json: нет причины «%s» — ею умирает Ной на углях (Combat.BURN_CAUSE)" % BURN_CAUSE)
	if not ArcData.items().has(KNIFE_ITEM):
		errors.append("items.json: нет вещи «%s» — нож Ноя в бою (Combat.KNIFE_ITEM)" % KNIFE_ITEM)
	for it: Variant in ArcData.items():
		var eff: String = str((ArcData.items()[it] as Dictionary).get("combat", ""))
		if eff != "" and not ITEM_EFFECTS.has(eff):
			errors.append("items.json: %s — combat бывает %s" % [it, ", ".join(ITEM_EFFECTS)])
	for n: Variant in ArcData.npcs():
		if n != "_note" and not ["weak", "strong"].has(Dialogues.nerve(str(n))):
			errors.append("npcs.json: %s — nerve бывает weak или strong" % n)
		var nd: Dictionary = ArcData.npcs()[n]
		for t: Variant in nd.get("traits", []):
			if not TRAITS.has(str(t)):
				errors.append("npcs.json: %s — неизвестная черта «%s»" % [n, t])
		if not ["none", "light", "plate"].has(str(nd.get("armor", "none"))):
			errors.append("npcs.json: %s — armor бывает none, light, plate" % n)
		if not ["light", "heavy"].has(str(nd.get("weapon", "light"))):
			errors.append("npcs.json: %s — weapon бывает light, heavy" % n)
		CombatStrikes.check_damage(nd, "npcs.json: %s" % n, errors)
		if not STAMINAS.has(str(nd.get("stamina", "normal"))):
			errors.append("npcs.json: %s — stamina бывает %s" % [n, ", ".join(STAMINAS)])
		if nd.has("cause") and not ArcData.has_death_cause(str(nd["cause"])):
			errors.append("npcs.json: %s — cause: нет причины смерти «%s»" % [n, nd["cause"]])
		if nd.has("wake_kills") and not ArcData.has_death_cause(str(nd["wake_kills"])):
			errors.append("npcs.json: %s — wake_kills: нет причины смерти «%s»" % [n, nd["wake_kills"]])
	CombatFatigue.check_fatigue(errors)
	for k: Variant in ArcData.kinds():
		for t: Variant in ((ArcData.kinds()[k] as Dictionary).get("traits", []) as Array):
			if not TRAITS.has(str(t)):
				errors.append("kinds.json: %s — неизвестная черта «%s»" % [k, t])
	var described: Dictionary = ArcData.traits_catalog().get("combat", {})
	for t: String in TRAITS:
		if not described.has(t):
			errors.append("traits.json: combat — нет боевой черты «%s» (её читает код, Combat.TRAITS)" % t)
	for t: Variant in described:
		if not TRAITS.has(str(t)):
			errors.append("traits.json: combat — «%s»: такой боевой черты код не знает (%s)" % [t, ", ".join(TRAITS)])


## Один бой из данных: проверка и разбор. Им же собираются пробные бои (scenes/arena).
func compile_fight(id: String, cd: Dictionary, errors: Array[String]) -> Dictionary:
	# Снятые с игры бойцы из прежних составов не участвуют и в расчёте очереди.
	var retired: Dictionary = ArcData.combat_tuning().get("retired_units", {})
	var where: String = "combats/%s.json" % id
	var zone: String = str(cd.get("zone", ""))
	if not ArcData.zones().has(zone):
		errors.append("%s — нет зоны «%s»" % [where, zone])
	var units: Array = []
	for u: Variant in cd.get("units", []):
		var ud: Dictionary = u
		if ud.get("id", "") in retired.get(ud.get("kind", ""), []):
			continue
		if str(ud.get("side", "")) == LEGACY_OURS:
			# Старое имя стороны (серая арка до перевода, #138): читается как ours; сторож пишет в список.
			ud = ud.duplicate(true)
			ud["side"] = OURS
		var uid: String = str(ud.get("id", ""))
		var cell: Array = ud.get("cell", [0, 0])
		if ud.has("subcell") and (typeof(ud.subcell) not in [TYPE_INT, TYPE_FLOAT] \
				or int(ud.subcell) != ud.subcell or int(ud.subcell) not in [0, 1, 2, 3]):
			errors.append("%s — %s: subcell должна быть от 0 до 3" % [where, uid])
		if not Grid.is_walkable(Vector2i(int(cell[0]), int(cell[1]))):
			errors.append("%s — %s стоит на занятой клетке" % [where, uid])
		if str(ud.get("side", "enemy")) != OURS and not ArcData.has_death_cause(str(ud.get("cause", ""))):
			errors.append("%s — %s: нет причины смерти «%s»" % [where, uid, ud.get("cause", "")])
		if not ["none", "light", "plate"].has(str(ud.get("armor", "none"))):
			errors.append("%s — %s: armor бывает none, light, plate" % [where, uid])
		if not ["light", "heavy"].has(str(ud.get("weapon", "light"))):
			errors.append("%s — %s: weapon бывает light, heavy" % [where, uid])
		CombatStrikes.check_damage(ud, "%s — %s" % [where, uid], errors)
		if int(ud.get("poison_hours", 0)) > 0 and not ArcData.has_death_cause("poison"):
			errors.append("%s — %s: яд без причины смерти «poison» в deaths.json" % [where, uid])
		CombatBlows.check(ud.get("blows", []), "%s — %s" % [where, uid], errors)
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
	var ours: Array[String] = []
	for n: Variant in cd.get(OURS, cd.get(LEGACY_OURS, [])):
		if not ArcData.npcs().has(str(n)):
			errors.append("%s — ours: нет человека «%s»" % [where, n])
		else:
			ours.append(str(n))
	var guard: String = ""
	if cd.has("noah_guard"):
		guard = str(cd["noah_guard"])
		var ally: bool = ours.has(guard)
		# Как и при старте боя, участник из units имеет приоритет над ours.
		for unit: Dictionary in units:
			if str(unit.get("id", "")) == guard:
				ally = str(unit.get("side", "enemy")) == OURS
		if not cd["noah_guard"] is String or guard == "" or guard == NOAH or not ally:
			errors.append("%s — noah_guard: нужен свой боец или человек из ours этого боя" % where)
			guard = ""
	var attacker: String = str(cd.get("attacker", "enemy"))
	if attacker == LEGACY_OURS:
		attacker = OURS
	if not ["enemy", OURS, NOAH].has(attacker):
		errors.append("%s — attacker бывает enemy, ours или noah (кто напал — ходит первым; noah — сам Ной)" % where)
	return {
		"label": str(cd.get("label", id)),
		"attacker": attacker,
		"zone": zone,
		"round_steps": int(cd.get("round_steps", 16)),
		"chase_turns": int(cd.get("chase_turns", CHASE_TURNS)),
		"units": units,
		"ours": ours, "noah_guard": guard,
		"on_win": Rules.compile_effects(cd.get("on_win", []), where, errors),
		"on_flee": Rules.compile_effects(cd.get("on_flee", []), where, errors),
		"goals": CombatGoals.compile_goals(cd.get("goals", []), units, where, errors),
		"captive": CombatCaptive.compile(cd.get("captive"), units, where, errors),
		"lessons": CombatLessons.compile(cd.get("lessons"), units, where, errors),
	}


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
				errors.append("%s combat_actions.%s area — бывает smoke, oil, down, embers или пусто" % [at, ad.get("id", "")])
			acts.append({"id": str(ad.get("id", "")), "label": str(ad.get("label", ad.get("id", ""))), "from": from,
					"state": str(ad.get("state", "")), "area": str(ad.get("area", "")), "noise": int(ad.get("noise", 0)),
					"rect": _field_rect(ad.get("rect", []), at, errors)})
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

func normalize(c: Variant) -> Dictionary:
	return CombatSchema.combat(c)


static func _next_order(c: Dictionary) -> int:
	var next: int = 0
	for uid: Variant in c["units"]:
		next = maxi(next, int((c["units"][uid] as Dictionary)["order"]) + 1)
	return next


func is_active() -> bool:
	return not WorldState.combat.is_empty()


func is_noah_turn() -> bool:
	return is_active() and WorldState.combat["phase"] == "noah"


## Бой ждёт ввода Ноя: его ход, ответ на хватку или на удар. Время мира в это время стоит.
func waits_for_noah() -> bool:
	return is_active() and ["noah", "grab", CombatDodge.PHASE].has(str(WorldState.combat["phase"]))


func is_grab() -> bool:
	return is_active() and WorldState.combat["phase"] == "grab"


func handles(verb: String) -> bool:
	return ["cmove", "cthrow", "cstab", "cend", "chide", "cfree", "cgrab", "cface", "cuse", "crecover", "cpick", "cdash", "crest", "cdodge", "cpush"].has(verb)


## Нож из павшего рядом. В бою — действие хода, все ножи из одного тела сразу (решение автора
## 22.12, #474); вне боя ничего не стоит.
func can_recover(index: int) -> bool:
	if index < 0 or index >= FallenState.of().bodies.size():
		return false
	var body: Dictionary = FallenState.of().bodies[index]
	if body.knives.is_empty() or (is_active() and (not is_noah_turn() or not pick_paid(WorldState.combat) \
			or CombatHolds.holder_in(WorldState.combat) != "")):
		return false
	var at: Vector2i = Vector2i(body.x, body.y)
	return Grid.metres(WorldState.noah_cell(), at) <= 1 and Perception.can_see_cell(WorldState.noah_cell(), WorldState.noah_dir, at)


func recover_knives(index: int) -> void:
	if not can_recover(index):
		return
	var knives: Array = FallenState.of().bodies[index].knives
	var count: int = knives.size()
	knives.clear()
	WorldState.items["knives"] = int(WorldState.items["knives"]) + count
	if is_active():
		pay_pick(WorldState.combat)
		tell("Ной забрал нож" if count == 1 else "Ной забрал ножи", NOAH, "+%d" % count)


## Ной может сейчас сделать действие: своё ещё цело или хватит сил на второе (#640).
func action_ready(c: Dictionary) -> bool:
	if slipped(c, NOAH):
		return false
	return not bool(c["acted"]) or CombatForce.can_second(c)


## Прежнее имя для action_preview.gd: его файл занят (#649).
func can_trade(c: Dictionary) -> bool:
	return CombatForce.can_second(c)


func spend_action(c: Dictionary) -> void:
	if bool(c["acted"]) and CombatForce.can_second(c):
		CombatForce.second(c)
	c["acted"] = true


## Поднять ножи — PICK_STEPS шагов, а не действие (решение автора 23.12, #585): с земли и из тела одинаково.
func pick_steps(c: Dictionary) -> int:
	return CombatGrid.steps(PICK_STEPS, c)


func pick_paid(c: Dictionary) -> bool:
	return int(c["moves"]) >= pick_steps(c)


func pay_pick(c: Dictionary) -> void:
	c["moves"] = int(c["moves"]) - pick_steps(c)


## Нож с земли в бою — на своей клетке или на соседней, все ножи с клетки разом. Сам на ходу Ной не подбирает.
func can_pick(cell: Vector2i) -> bool:
	if not is_noah_turn() or not pick_paid(WorldState.combat) or CombatHolds.holder_in(WorldState.combat) != "" \
			or knives_at(cell) == 0:
		return false
	var me: Vector2i = CombatGrid.noah()
	return cell == me or (Rules.dist(me, cell) == 1 and see(WorldState.combat, me, WorldState.noah_dir, cell))


func knives_at(cell: Vector2i) -> int:
	var n: int = 0
	for k: Array in WorldState.combat.get("knives", []):
		if int(k[0]) == cell.x and int(k[1]) == cell.y:
			n += 1
	return n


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
			CombatFatigue.resume(WorldState.quiet_combat, "enemy", "")
			return
		CombatFatigue.forget_quiet()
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
		units[str(ud["id"])] = CombatSchema.unit(unit)
	var goals: Dictionary = {}
	for g: Dictionary in cd.get("goals", []):
		goals[str(g["id"])] = ""
	var c: Dictionary = normalize({"id": id, "subdivision": int(cd.get("subdivision", CombatGrid.GRID)), "turn": 1, "phase": "noah", "units": units, "zone": cd["zone"], "noah": true,
			"goals": goals, "attacker": str(cd.get("attacker", "enemy")), "noah_guard": cd.get("noah_guard", "")})
	CombatForce.begin(c)
	CombatLessons.begin()
	WorldState.combat = c
	_space_arrivals(c)
	collect_knives(c)
	show_events.clear()
	show_from = {}
	for n: String in cd["ours"]:
		join(c, n)
	CombatCaptive.begin(c)
	begin_turn(c)
	# Враги никого со стороны Ноя не заметили (тихий вход) — бой сразу затихает и ждёт в мире.
	if CombatFatigue.maybe_quiet(c):
		return
	enter_noah()
	tell("Бой: %s" % cd["label"])
	c["announced"] = true
	CombatGoals.announce_goals(cd)
	run_queue(c, WorldState.step)


## Сначала занимаем свободные точки всех бойцов, затем ищем место для остальных.
func _space_arrivals(c: Dictionary) -> void:
	var offsets: Dictionary = {}
	if not CombatGrid.same(c):
		for entry: Dictionary in combats.get(c.id, {}).get("units", []):
			if entry.has("subcell"):
				var sub: int = int(entry.subcell)
				offsets[entry.id] = Vector2i(sub & 1, sub >> 1)
	var taken: Array[Vector2i] = [CombatGrid.noah(c)]
	var participants: Dictionary = {}
	for unit: Dictionary in c.units.values():
		if str(unit.get("npc", "")) != "":
			participants[str(unit.npc)] = true
	taken.append_array(_bystander_cells(c, participants))
	var later: Array[String] = []
	for uid: String in unit_ids(c):
		var at: Vector2i = CombatGrid.from_world(pos(c, uid), c) + offsets.get(uid, Vector2i.ZERO)
		if at in taken or (not CombatGrid.same(c) and not CombatGrid.walkable(at, c)):
			later.append(uid)
			continue
		place_unit(c, uid, at)
		taken.append(at)
	for uid: String in later:
		var at := CombatGrid.free_near(CombatGrid.from_world(pos(c, uid), c) + offsets.get(uid, Vector2i.ZERO), taken, c)
		place_unit(c, uid, at)
		taken.append(at)


## Ставит бойца на клетку боя. Досягаемость не меняет: она из данных арки
## (npcs.json → reach, combats/*.json → units[].reach) в клетках боя; длинное оружие — 2.
func place_unit(c: Dictionary, uid: String, at: Vector2i) -> void:
	var u: Dictionary = c.units[uid]
	u.x = at.x
	u.y = at.y


## Ножи, оставшиеся на земле в месте боя, — снова ножи на поле.
func collect_knives(c: Dictionary) -> void:
	for i: int in range(WorldState.ground.size() - 1, -1, -1):
		var g: Array = WorldState.ground[i]
		if str(g[2]) == KNIFE_ITEM and Rules.in_zone(Vector2i(int(g[0]), int(g[1])), str(c["zone"])):
			var spot: Vector2i = CombatGrid.from_world(Vector2i(int(g[0]), int(g[1])), c)
			(c["knives"] as Array).append([spot.x, spot.y])
			WorldState.ground.remove_at(i)


## Ной вступает в бой: просыпается, бросает автопоручение, путь, слежку и дело; крупная ноша мешает
## драться — падает под ноги (руки заняты — бросать нельзя, раздел 13).
func enter_noah() -> void:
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
func join(c: Dictionary, code: String) -> void:
	if (c["units"] as Dictionary).has(code) or not WorldState.npcs.has(code):
		return
	var w: Dictionary = WorldState.npcs[code]
	if str(w["out"]) != "":
		return
	var nd: Dictionary = ArcData.npcs()[code]
	var fighter: bool = bool(nd.get("fighter", false))
	c["units"][code] = CombatSchema.unit({
		"name": str(nd.get("name", code)), "side": OURS, "npc": code, "kind": "human",
		"x": int(w["x"]), "y": int(w["y"]), "dir": int(w["dir"]), "wounds": int(w["wounds"]),
		"wounds_max": int(nd.get("wounds_max", 3)), "armor": str(nd.get("armor", "none")),
		"ai": "melee" if fighter else "civilian", "reach": int(nd.get("reach", 1)),
		"power": int(nd.get("power", 1)) if fighter else 0, "traits": npc_traits(code),
		"weapon": str(nd.get("weapon", "light")), "damage": int(nd.get("damage", 1)), "woman": bool(nd.get("woman", false)),
		"stamina": str(nd.get("stamina", "normal")), "order": _next_order(c), "blows": nd.get("blows", []),
		# Чем убивает Ноя, если ударит его (свой в драке, прикрылся им): npcs.json → cause, иначе wake_kills (аудит В9).
		"cause": str(nd.get("cause", nd.get("wake_kills", ""))),
	})
	if not CombatGrid.same(c):
		var at := CombatGrid.free_near(CombatGrid.from_world(pos(c, code), c), occupied(c, code), c)
		place_unit(c, code, at)
	_prepared(c, code)
	if not CombatCaptive.is_captive(c, code):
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
		for uid: String in unit_ids(c):
			var u: Dictionary = c["units"][uid]
			if str(u["out"]) != "" or str(u["side"]) == OURS:
				continue
			var there: Vector2i = CombatGrid.world(pos(c, uid), c)
			if Grid.metres(here, there) <= JOIN_HEAR or Perception.can_see_cell(here, int(w["dir"]), there):
				join(c, code)
				break


func _end(c: Dictionary, outcome: String) -> void:
	sync_all(c)
	# После боя распорядок снова ведёт людей лагеря — иначе стоят, где их бросил бой (как в brawl()).
	for uid: String in unit_ids(c):
		var code: String = str(c["units"][uid]["npc"])
		if code != "" and WorldState.npcs.has(code):
			WorldState.npcs[code]["entry"] = -3
	if not bool(c["noah"]):
		c["ended"] = true
		return
	var cd: Dictionary = combats.get(c["id"], {})
	# Брошенные и не подобранные ножи остаются лежать: их можно поднять и после боя. Нож в живом
	# раненом уходит вместе с ним (решение автора 21.12); из павшего его забирают («Забрать нож»).
	for k: Variant in c["knives"]:
		var ground := CombatGrid.world(Vector2i(k[0], k[1]), c)
		WorldState.ground.append([ground.x, ground.y, KNIFE_ITEM])
	var closed: Array[Array] = CombatGoals.close_goals(c, outcome)
	if end_line(outcome) != "":
		tell(end_line(outcome))
	for g: Array in closed:
		tell(CombatGoals.goal_line(str(c["id"]), str(g[0]), str(c["goals"][g[0]])))
	# Копилка: бой кончился, а Ной жив — очко за новых противников (#284) и «выжить» с теми, кто уже
	# убивал Ноя (#120).
	var foes: Array[String] = []
	var ways: Dictionary = {}  # чем грозил — для карт на пробуждении (#695)
	for uid: String in unit_ids(c):
		if uid != NOAH and unit_side(c, uid) != unit_side(c, NOAH):
			var u: Dictionary = c["units"][uid]
			foes.append(str(u["npc"]) if str(u["npc"]) != "" else "kind:" + str(u["kind"]))
			ways[foes[-1]] = ArcData.death_way(str(u["cause"]))
	Growth.fought(foes, outcome == "flee" and not bool(c.get("noah_earned", false)), ways)
	for foe: String in foes:
		Growth.survived(foe, "combat")
	var pending: Array = (c["pending"] as Array).duplicate()
	WorldState.combat = {}
	if not CombatGrid.same(c):
		Occupancy.separate(WorldState.step)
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
		var dose: String = Actions.dose_tier(code, str(it))
		if str((_dose_combat[it] as Dictionary).get(dose, "")) == "weak":
			# Ослаб (живот крутит, вялый) — входит в бой раненым, но на ногах.
			u["wounds"] = mini(int(u["wounds"]) + 1, maxi(int(u["wounds"]), int(u["wounds_max"]) - 1))


# --- предметы на поле ---------------------------------------------------------

## Где сработает действие предмета (combat_actions → rect [x, y, ширина, высота] в клетках мира):
## верёвка роняет не вокруг колышка, а там, где натянута. Нет — 3×3 вокруг предмета.
static func _field_rect(raw: Variant, at: String, errors: Array[String]) -> Rect2i:
	if not raw is Array or not (raw as Array).size() in [0, 4]:
		errors.append("%s combat_actions rect — [x, y, ширина, высота]" % at)
		return Rect2i()
	return Rect2i() if (raw as Array).is_empty() else Rect2i(int(raw[0]), int(raw[1]), int(raw[2]), int(raw[3]))


## Первая клетка задаёт направление опрокинутой бочки. Сохраняем её,
## чтобы после хода Ноя и загрузки горловина оставалась на месте.
const ARENA_CASK := "arena_cask"


func cask_axis(cell: Vector2i, tip: Vector2i, c: Dictionary) -> Vector3:
	var base := Vector3(cell.x+.5,0.,cell.y+.5) / Grid.per_metre
	return base.direction_to(CombatGrid.center(tip,c))


## Не переливаем через стену. Сама бочка занимает непроходимую клетку.
func _pour_clear(c: Dictionary, cell: Vector2i, base: Vector3, to: Vector3) -> bool:
	var steps := ceili(base.distance_to(to)*3./CombatGrid.size(c))
	for i: int in range(1,steps+1):
		var at := CombatGrid.pick(base.lerp(to,float(i)/steps),c)
		if CombatGrid.world(at,c) != cell and not CombatGrid.walkable(at,c):
			return false
	return true


## Центр потока отстоит от основания примерно на длину бочки и полметра
## свободного хода струи. Проверяем центры клеток в метрах на каждой сетке.
func cask_cells(c: Dictionary, cell: Vector2i, tip: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = [tip]
	var base := Vector3(cell.x+.5,0.,cell.y+.5) / Grid.per_metre
	var axis := cask_axis(cell,tip,c)
	var middle := CombatGrid.pick(base+axis*1.78,c)
	var extent := ceili(1.2/CombatGrid.size(c))
	for y: int in range(-extent,extent+1):
		for x: int in range(-extent,extent+1):
			var at := middle + Vector2i(x,y)
			if at == tip or not CombatGrid.walkable(at,c):
				continue
			var to := CombatGrid.center(at,c)
			var delta := to-base
			var relative := Vector2((delta.dot(axis)-1.78)/.96,delta.dot(Vector3.UP.cross(axis))/.77)
			if relative.length_squared() <= 1. and _pour_clear(c,cell,base,to):
				out.append(at)
	return out


func _cask_pour(c: Dictionary, cell: Vector2i, from: Vector2i) -> Array[Vector2i]:
	var base := Vector3(cell.x+.5,0.,cell.y+.5) / Grid.per_metre
	var push := CombatGrid.center(from,c).direction_to(base)
	var best := -INF
	var tip := Vector2i(-1,-1)
	var near := CombatGrid.pick(base+push*1.18,c)
	var radius := ceili(1.25/CombatGrid.size(c))
	for y: int in range(-radius,radius+1):
		for x: int in range(-radius,radius+1):
			var at := near + Vector2i(x,y)
			var to := CombatGrid.center(at,c)
			var length := base.distance_to(to)
			if length < .84 or length > 1.62 or not CombatGrid.walkable(at,c):
				continue
			var alignment := push.dot(base.direction_to(to))
			var score := alignment - .18*absf(length-1.2)
			if alignment > .73 and score > best and _pour_clear(c,cell,base,to):
				best = score
				tip = at
	if best == -INF:
		return []
	return cask_cells(c,cell,tip)


## Клетки боя, которых коснётся действие предмета из клетки from.
func field_cells(oid: String, aid: String, from: Vector2i) -> Array[Vector2i]:
	var c: Dictionary = WorldState.combat
	var at: Vector2i = CombatGrid.from_world(Actions.object_cells[oid], c)
	var out: Array[Vector2i] = []
	for a: Dictionary in field_actions_data.get(oid, []):
		if a["id"] != aid or a["area"] == "":
			continue
		if oid == ARENA_CASK and aid == "tip" and a["area"] == "oil":
			return _cask_pour(c,Actions.object_cells[oid],from)
		var rect: Rect2i = a["rect"]
		if rect.has_area():
			for y: int in range(rect.position.y, rect.end.y):
				for x: int in range(rect.position.x, rect.end.x):
					out.append_array(CombatGrid.spots(Vector2i(x, y), c))
		else:
			if a["area"] == "embers" and from != at:
				# Сразу за жаровней, а не под ней: она сама занимает свои клетки.
				var push: Vector2i = (at - from).sign()
				var body: Array[Vector2i] = CombatGrid.spots(Actions.object_cells[oid], c)
				while body.has(at + push):
					at += push
				at += push * (CombatGrid.cells(1, c) + 1)
			out.append_array(CombatGrid.area(at, c))
			if a["area"] == "embers":
				return CombatFire.spread(c, out.filter(func(cell: Vector2i) -> bool: return CombatGrid.walkable(cell, c)))
	return out.filter(func(cell: Vector2i) -> bool: return CombatGrid.walkable(cell, c))

## Что Ной может сделать с предметами на поле сейчас (раздел 15: подсвечено не больше двух-трёх):
## [{object, action, label, cell, near}] — ближние первыми. near — дотянется в этот ход (рядом).
func field_actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_noah_turn() or not action_ready(WorldState.combat) or CombatHolds.holder_in(WorldState.combat) != "":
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
				var near := Grid.metres(WorldState.noah_cell(), cell) <= 1
				if near and oid == ARENA_CASK and a.id == "tip" and a.area == "oil":
					near = not field_cells(ARENA_CASK,"tip",CombatGrid.noah()).is_empty()
				out.append({"object": str(oid), "action": str(a["id"]), "label": str(a["label"]), "cell": cell, "area": str(a["area"]),
						"near": near})
				break
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da: int = Rules.dist(WorldState.noah_cell(), a["cell"])
		var db: int = Rules.dist(WorldState.noah_cell(), b["cell"])
		return da < db if da != db else str(a["object"]) < str(b["object"]))
	return out.slice(0, FIELD_SHOWN)


## Действие Ноя с предметом на поле (команда cuse:предмет,действие): рядом, своим действием хода.
func noah_use(oid: String, aid: String) -> void:
	var c: Dictionary = WorldState.combat
	var act: Dictionary = {}
	for fa: Dictionary in field_actions():
		if fa["object"] == oid and fa["action"] == aid and bool(fa["near"]):
			for a: Dictionary in field_actions_data[oid]:
				if a["id"] == aid:
					act = a
	if act.is_empty():
		return
	var touched: Array[Vector2i] = field_cells(oid, aid, CombatGrid.noah(c))
	var directed: bool = oid == ARENA_CASK and aid == "tip" and act["area"] == "oil"
	if directed and touched.is_empty():
		return
	if not CombatNoah.face(c, Rules.dir_towards(WorldState.noah_cell(), Actions.object_cells[oid])):
		return
	spend_action(c)
	CombatLessons.note(c, oid, "use")
	WorldState.hidden = false
	c["ambush"] = false
	var cell: Vector2i = Actions.object_cells[oid]
	WorldState.objects[oid] = str(act["state"])
	tell("Ной: %s" % act["label"])
	if int(act["noise"]) > 0:
		noise(c, CombatGrid.from_world(cell, c), int(act["noise"]))
	var what: String = str(Actions.object_labels.get(oid, oid))
	if directed:
		c["oil_tip"] = [touched[0].x,touched[0].y]
		# Отделяем след этой бочки от будущих бросков в том же месте.
		c["oil_field"] = touched.map(func(p: Vector2i) -> Array: return [p.x,p.y])
		_spill(c,touched,what,true)
		return
	match str(act["area"]):
		"embers":
			tell("Угли на земле: %s" % what)
			CombatFire.burn(c, touched, CombatGrid.from_world(cell,c))
		"down":
			if (act["rect"] as Rect2i).has_area():
				for id: String in all(c):
					if id != NOAH and active(c, id) and touched.has(pos(c, id)):
						slip(c, id, "сбит с ног")
			else:
				area(c, "down", CombatGrid.from_world(cell, c), what)
		_:
			area(c, str(act["area"]), CombatGrid.from_world(cell, c), what)


func embers_at(c: Dictionary, cell: Vector2i) -> bool:
	for k: Variant in c.get("embers", []):
		if int((k as Array)[0]) == cell.x and int((k as Array)[1]) == cell.y:
			return true
	return false


func _spill(c: Dictionary, cells: Array[Vector2i], what: String, directed: bool) -> void:
	var puddle: Array[Vector2i] = []
	for cell: Vector2i in cells:
		if CombatGrid.walkable(cell,c) and not oil_at(c,cell):
			(c["oil"] as Array).append([cell.x,cell.y])
		if oil_at(c,cell):
			puddle.append(cell)
	tell("Лужа под ногами: %s" % what)
	if CombatFire.catches(c,puddle):
		tell("Масло вспыхнуло: %s" % what)
		CombatFire.burn(c,CombatFire.spread(c,puddle))
		return
	# Лужа у стоящего меняет опору только при следующем шаге.
	if directed:
		return
	# При обычном броске сбивает сама порция, попавшая в бойца.
	# Другие пятна на поле от повторного броска не двигаются.
	for id: String in all(c):
		if id != NOAH and active(c,id) and puddle.has(pos(c,id)):
			slip(c,id)


## Что творится вокруг клетки: дым 3×3, лужа 3×3 (поскользнулись), или все рядом падают.
func area(c: Dictionary, kind: String, at: Vector2i, what: String) -> void:
	match kind:
		"smoke":
			var until: int = int(c["turn"]) + SMOKE_TURNS
			for cell: Vector2i in CombatGrid.area(at, c):
				if _smoke_at(c, cell):
					for k: Variant in c["smoke"]:
						if int((k as Array)[0]) == cell.x and int((k as Array)[1]) == cell.y:
							(k as Array)[2] = maxi(int((k as Array)[2]), until)
				else:
					(c["smoke"] as Array).append([cell.x, cell.y, until])
			for uid: String in unit_ids(c):
				check_bush_watch(c, uid)
			CombatSmoke.watch(c)
			tell("Дым вокруг: %s" % what)
		"oil":
			_spill(c,CombatGrid.area(at,c),what,false)
		"down":
			for id: String in all(c):
				if id != NOAH and active(c, id) and Grid.metres(CombatGrid.world(pos(c, id), c), CombatGrid.world(at, c)) <= 1:
					slip(c, id)
			tell("Рядом с ним все падают: %s" % what)


## Люди лагеря: клетка, взгляд, раны, смерть — обратно в мир.
func sync_all(c: Dictionary) -> void:
	for uid: String in unit_ids(c):
		sync(c, uid)


func sync(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c["units"][uid]
	var code: String = str(u["npc"])
	if code == "" or not WorldState.npcs.has(code):
		return
	var w: Dictionary = WorldState.npcs[code]
	var world := CombatGrid.world(pos(c, uid), c)
	w["x"] = world.x
	w["y"] = world.y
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
		lit[uid] = Senses.light_at(CombatGrid.world(pos(c, uid), c))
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
	if not (c.get("embers", []) as Array).is_empty():
		data["embers"] = c["embers"]
	if CombatForce.left(c) < CombatForce.FULL:
		data["noah_force"] = CombatForce.left(c)  # только когда потратил: иначе отпечатки прежних боёв не меняются
	if int(c["noah_down"]) > 0:
		data["noah_down"] = c["noah_down"]
	if bool(c["jumped"]):
		data["jumped"] = true  # только когда уже вздрогнул: иначе отпечатки прежних боёв не меняются
	if Catches.is_outcast():
		data["outcast"] = true  # только когда изгой: иначе память прошлых боёв не сбивается
	if bool(c["noah"]):
		# Стадия стресса Ноя меняет решения только суеверных и трусов (аура смерти): она часть
		# положения, только если такие в бою есть — иначе смена стадии стирала бы всю память боя.
		var hero := CombatGrid.noah(c)
		data["noah"] = [hero.x, hero.y, WorldState.noah_dir, WorldState.noah_heading, WorldState.noah_wounds,
				WorldState.items["knives"], WorldState.hidden, Growth.stage_index() if aura else -1,
				Senses.light_at(WorldState.noah_cell())]
	return JSON.stringify(data, "", true).sha256_text()


## Начало хода: кто вступил, кто кого видит, боевой дух, отпечаток, планы, память и значки.
func begin_turn(c: Dictionary) -> void:
	_join_nearby(c)
	for uid: String in unit_ids(c):
		(c["units"][uid] as Dictionary)["hurt_by"] = ""
		(c["units"][uid] as Dictionary)["reacted"] = false
		(c["units"][uid] as Dictionary)["worked"] = false
	c["noah_reacted"] = false
	c["ambush"] = false
	var smoke: Array = []
	for k: Variant in c["smoke"]:
		if int((k as Array)[2]) > int(c["turn"]):
			smoke.append(k)
	c["smoke"] = smoke
	CombatSmoke.watch(c)
	if c.has("embers"):
		var turn_now: int = int(c["turn"])
		if c.has("oil_fire") and int(c.oil_fire.until) <= turn_now:
			c.erase("oil_fire")
		c["embers"] = (c["embers"] as Array).filter(func(k: Array) -> bool: return int(k[2]) > turn_now)
		if (c["embers"] as Array).is_empty():
			c.erase("embers")
	CombatHolds.holder_in(c)
	_refresh_knowledge(c)
	CombatAI.update_morale(c)
	c["start_fp"] = _fp(c)
	var order: Array[String] = _plan_order(c)
	for uid: String in order:
		var u: Dictionary = c["units"][uid]
		u["plan"] = {} if str(u["out"]) != "" else CombatAI.choose_plan(c, uid)
		if not (u["plan"] as Dictionary).is_empty() and CombatAI.aims(c, uid, u["plan"]):
			u["plan"]["aimed"] = true
		CombatAI.face_plan(c, uid)
	# Хватка — тоже план, если Ной рядом уже в начале хода (значок «схватит Ноя»). Решается после
	# всех планов: страх смерти считается по тому, кто в кого метит.
	for uid: String in order:
		if active(c, uid) and CombatHolds.wants_grab(c, uid):
			c["units"][uid]["plan"] = {"way": "grab", "target": NOAH, "cell": [0, 0]}
	c["queue"] = _turn_order(c)
	c["qi"] = 0
	if not bool(c["noah"]):
		return
	# Ход идёт по очереди (run_queue); Ной — в очереди своей стороны. Первый в очереди — сразу его ход.
	c["phase"] = "noah" if not (c["queue"] as Array).is_empty() and str(c["queue"][0]) == NOAH else "others"
	c["moves"] = CombatFatigue.noah_moves(c)
	c["acted"] = false
	c.erase("act_lost")
	c["second_knife"] = false
	# «Пуганый»: вздрогнул от громкого рядом — этот ход без действия, только шаги.
	if bool(c["startled"]):
		c["startled"] = false
		c["acted"] = true
		c["act_lost"] = true
		tell("Ной никак не опомнится: действие потеряно")
	for uid: String in order:
		if active(c, uid) and str((c["units"][uid]["plan"] as Dictionary).get("target", "")) == NOAH:
			CombatMemory.note_turn(c)  # кто-то целится в Ноя — ход не пустой
			break
	CombatMemory.compute_shown(c)
	CombatMemory.observe_bushes(c)


## Значки этого хода: боец -> {value, seen}. Только интерфейс: в мир не входит, считается из
## Head.combat_memory в начале хода (после загрузки — заново, тем же способом).
var shown: Dictionary = {}
var shown_for: String = ""


func unit_ids(c: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for uid: Variant in c["units"]:
		out.append(str(uid))
	out.sort()
	return out


## Порядок выбора планов: сначала чужие стороны, потом свои — свои видят, кто целится в Ноя.
func _plan_order(c: Dictionary) -> Array[String]:
	var first: Array[String] = []
	var last: Array[String] = []
	for uid: String in unit_ids(c):
		if str(c["units"][uid]["side"]) == OURS:
			last.append(uid)
		else:
			first.append(uid)
	return first + last


func active(c: Dictionary, id: String) -> bool:
	# Драка до первой раны кончилась — даже удар вне очереди посреди шага её не продолжит.
	if bool(c["ended"]):
		return false
	if id == NOAH:
		return bool(c["noah"]) and WorldState.noah_wounds < NOAH_WOUNDS_MAX
	return (c["units"] as Dictionary).has(id) and str(c["units"][id]["out"]) == ""


func pos(c: Dictionary, id: String) -> Vector2i:
	if id == NOAH:
		return CombatGrid.noah(c)
	return Vector2i(int(c["units"][id]["x"]), int(c["units"][id]["y"]))


## Куда боец смотрит телом. У Ноя — тело (noah_heading), а не голова: голова за курсором — только
## для того, что видит игрок (noah_sees), спина и удары вне очереди — по телу (B9: «взгляд не наказуем»).
func unit_dir(c: Dictionary, id: String) -> int:
	return WorldState.noah_heading if id == NOAH else int(c["units"][id]["dir"])


func unit_side(c: Dictionary, id: String) -> String:
	return OURS if id == NOAH else str(c["units"][id]["side"])


func civilian(c: Dictionary, id: String) -> bool:
	return id != NOAH and str(c["units"][id]["ai"]) == "civilian"


func down(c: Dictionary, id: String) -> bool:
	if id == NOAH:
		return int(c["noah_down"]) > 0
	return int(c["units"][id]["down"]) > 0


## Боевые черты человека (#281): npcs.json → traits и черты характера (character), у которых есть боевая
## запись — один список черт: суеверный суеверен и в бою.
static func npc_traits(code: String) -> Array:
	var nd: Dictionary = ArcData.npcs().get(code, {})
	var out: Array = (nd.get("traits", []) as Array).duplicate()
	for t: String in (nd.get("character", {}) as Dictionary):
		var base: String = t.get_slice(":", 0)
		if TRAITS.has(base) and not out.has(base):
			out.append(base)
	return out


func has_trait(c: Dictionary, id: String, t: String) -> bool:
	return id != NOAH and (c["units"][id]["traits"] as Array).has(t)


func wounds_left(c: Dictionary, id: String) -> int:
	if id == NOAH:
		# Сколько ещё ударов выдержит: полураны округляются вверх (одна полурана — ещё один удар).
		return (NOAH_WOUNDS_MAX - WorldState.noah_wounds + WOUND_HALVES - 1) / WOUND_HALVES
	return int(c["units"][id]["wounds_max"]) - int(c["units"][id]["wounds"])


## Насколько боец опасен для людей: сила × оставшиеся раны. Ной слаб.
func danger(c: Dictionary, id: String) -> int:
	if id == NOAH:
		return 1
	return int(c["units"][id]["power"]) * wounds_left(c, id)


## Все, кто сейчас в бою (и Ной).
func all(c: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if active(c, NOAH):
		out.append(NOAH)
	for uid: String in unit_ids(c):
		if active(c, uid):
			out.append(uid)
	return out


func opponents(c: Dictionary, a: String, b: String) -> bool:
	return unit_side(c, a) != unit_side(c, b)


## a видит b прямо сейчас: конус a, свет, луч. Спрятавшегося Ноя — только вплотную.
## head — конус Ноя по голове (что видит игрок); иначе — по телу.
func sees(c: Dictionary, a: String, b: String, head: bool = false) -> bool:
	var pa: Vector2i = pos(c, a)
	var pb: Vector2i = pos(c, b)
	if concealed(c, a, b, pa, pb):
		return false
	if head and a == NOAH:
		return noah_sees_cell(c, pb)
	return see(c, pa, unit_dir(c, a), pb)


## Прячется ли b от a: куст, укрытие. Затаившегося видно только вблизи; «Пуганый» Ной замечает дальше.
func concealed(c: Dictionary, a: String, b: String, pa: Vector2i, pb: Vector2i) -> bool:
	if bush_conceals(c, a, b, pa, pb):
		return true
	var hidden: bool = WorldState.hidden if b == NOAH else bool(c["units"][b]["hidden"])
	var near: int = Senses.hidden_view() if b == NOAH else _hidden_sight(a)
	return hidden and Rules.dist(pa, pb) > CombatGrid.cells(near, c)


func noah_sees_cell(c: Dictionary, cell: Vector2i) -> bool:
	var origin := CombatGrid.noah(c)
	return CombatGrid.visible(c, cell) and (c.is_empty() or Rules.dist(origin, cell) <= 1 or not smoke_between(c, origin, cell))


## Запомнить шум и непрерывно видеть вход в куст — разные сведения для каждого бойца.
func bush_conceals(c: Dictionary, a: String, b: String, from: Vector2i, at: Vector2i) -> bool:
	if b == NOAH and a != NOAH and at == CombatGrid.noah(c) and c.units[a].get("watching_bush", false):
		return false
	return Perception.bush_hides(CombatGrid.world(from, c), CombatGrid.world(at, c), b == NOAH)


func check_bush_watch(c: Dictionary, uid: String) -> void:
	var u: Dictionary = c.units[uid]
	if u.has("watching_bush") and (not active(c, uid) or not see(c, pos(c, uid), unit_dir(c, uid), CombatGrid.noah(c))):
		u.erase("watching_bush")


func _hidden_sight(a: String) -> int:
	return Senses.hidden_view() + (JUMPY_SIGHT if a == NOAH and Growth.has_scar("jumpy") else 0)


## Исполнитель смерти Ноя от бойца (каркас, раздел 2; #116): человек — его код, безымянный —
## «kind:вид», не видел Ной этого бойца — «неизвестный».
func executor(uid: String) -> String:
	var c: Dictionary = WorldState.combat
	if c.is_empty() or not (c["units"] as Dictionary).has(uid) or not noah_sees(uid):
		return StateSchema.UNKNOWN_EXECUTOR
	var u: Dictionary = c["units"][uid]
	if str(u["npc"]) != "":
		return str(u["npc"])
	return "kind:" + str(u["kind"]) if str(u["kind"]) != "" else StateSchema.UNKNOWN_EXECUTOR


## Видит ли Ной бойца сейчас (конус головы, свет, дым, затаившийся).
func noah_sees(uid: String) -> bool:
	var c: Dictionary = WorldState.combat
	return not c.is_empty() and (c["units"] as Dictionary).has(uid) and active(c, NOAH) and sees(c, NOAH, uid, true)


## Видит ли взгляд из from клетку to в бою: конус, свет, стены — и дым (сквозь него и внутри
## него не видно; вплотную — видно).
func see(c: Dictionary, from: Vector2i, dir: int, to: Vector2i) -> bool:
	return CombatGrid.sees(c, from, dir, to) and (Rules.dist(from, to) <= 1 or not smoke_between(c, from, to))


func _smoke_at(c: Dictionary, cell: Vector2i) -> bool:
	for k: Variant in c["smoke"]:
		if int((k as Array)[0]) == cell.x and int((k as Array)[1]) == cell.y:
			return true
	return false


## Дым на линии между клетками, включая их самих. В обе стороны одинаково, как CombatGrid.clear.
func smoke_between(c: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	return not (c["smoke"] as Array).is_empty() and _smoke_line(c, a, b) and _smoke_line(c, b, a)


func _smoke_line(c: Dictionary, a: Vector2i, b: Vector2i) -> bool:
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


func oil_at(c: Dictionary, cell: Vector2i) -> bool:
	for k: Variant in c["oil"]:
		if int((k as Array)[0]) == cell.x and int((k as Array)[1]) == cell.y:
			return true
	return false


## Масло именно опрокинутой бочки. У дёгтя, вина и брошенных вещей
## остаются собственные правила, в том числе в старых сохранениях.
func slick(c: Dictionary, at: Vector2i) -> bool:
	if not c.has("oil_tip") or not oil_at(c,at) or not Actions.object_cells.has(ARENA_CASK):
		return false
	if c.has("oil_field"):
		return [at.x,at.y] in c.oil_field
	var tip: Array = c.oil_tip
	return at in cask_cells(c,Actions.object_cells[ARENA_CASK],Vector2i(tip[0],tip[1]))


## Цена шага в очках движения. Отрицательная цена означает потерю опоры.
## Один шаг или крадущийся ход — осторожно. При разгоне скользит
## как ведущая нога на входе, так и толчковая при выходе из масла.
func footing(c: Dictionary, before: Vector2i, to: Vector2i, heading: int, running: bool) -> int:
	var on_oil := slick(c,before)
	if not on_oil and not slick(c,to):
		return 1
	var d := to-before
	var prev: Vector2i = WorldState.DIRS[heading]
	if running or (on_oil and prev.x*d.x+prev.y*d.y <= 0):
		return -1
	return 2


func slipped(c: Dictionary, id: String) -> bool:
	return c.get("oil_slips",{}).has(id) and down(c,id)


func stood(c: Dictionary, id: String) -> void:
	if c.has("oil_slips"):
		c.oil_slips.erase(id)
		if c.oil_slips.is_empty():
			c.erase("oil_slips")


func lose_footing(c: Dictionary, id: String, dir: int) -> void:
	if down(c,id):
		return
	if not c.has("oil_slips"):
		c["oil_slips"] = {}
	c.oil_slips[id] = dir
	if id == NOAH:
		c["noah_down"] = 1
		c["moves"] = 0
		tell("Ной поскользнулся и упал")
	else:
		c.units[id].down = 1
		tell("%s поскользнулся и упал" % c.units[id].name)
		CombatHolds.release(c,id)


## Толчок в разлив и прежние причины падения.
func slip(c: Dictionary, id: String, how: String = "поскользнулся и упал") -> void:
	if id == NOAH:
		c["moves"] = 0
		tell("Ной поскользнулся в масле")
		return
	var u: Dictionary = c["units"][id]
	if int(u["down"]) > 0:
		return
	u["down"] = 1
	tell("%s %s" % [u["name"], how])
	CombatHolds.release(c, id)


## Каждый боец запоминает, где видел противников (последнее место).
func _refresh_knowledge(c: Dictionary) -> void:
	for uid: String in unit_ids(c):
		if not active(c, uid):
			continue
		var u: Dictionary = c["units"][uid]
		check_bush_watch(c, uid)
		for o: String in all(c):
			if o != uid and opponents(c, uid, o) and sees(c, uid, o):
				var p: Vector2i = pos(c, o)
				(u["seen"] as Dictionary)[o] = [p.x, p.y]


## Противники, о которых боец знает (видел в этом бою) и которые ещё в бою.
func known(c: Dictionary, uid: String) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = c["units"][uid]["seen"]
	for o: String in all(c):
		if o != uid and opponents(c, uid, o) and seen.has(o):
			out.append(o)
	return out


func occupied(c: Dictionary, except: String = "") -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for id: String in all(c):
		if id != except:
			out.append(pos(c, id))
	# Спящие и другие жители, ещё не вступившие в бой, тоже занимают место.
	# Код бойца может отличаться от кода жителя. Переносимый персонаж
	# остаётся участником, но не занимает ещё одну клетку под носильщиком.
	var participants: Dictionary = {}
	for unit: Dictionary in c.units.values():
		var npc: String = str(unit.get("npc", ""))
		if npc != "":
			participants[npc] = true
	out.append_array(_bystander_cells(c, participants))
	if except != NOAH:
		for k: Variant in c.get("embers", []):  # по углям никто, кроме Ноя, не пойдёт
			out.append(Vector2i(int((k as Array)[0]), int((k as Array)[1])))
	return out


## Жители не в бою стоят в центре своей метровой клетки: на сетке боя занято всё, что в ней.
func _bystander_cells(c: Dictionary, participants: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for code: String in WorldState.npcs:
		if participants.has(code) or WorldState.npcs[code].out != "":
			continue
		out.append_array(CombatGrid.spots(WorldState.person_cell(code), c))
	return out


## Путь по клеткам с занятыми клетками бойцов. Без первой клетки (где стоит).
## occ_in — занятые клетки, если уже посчитаны (occupied того же бойца; копируется).
## Конечная клетка должна быть свободна: на клетку другого бойца пути нет (двое на одной клетке не стоят).
func unit_path(c: Dictionary, who: String, to: Vector2i, solid_units: bool = true, occ_in: Variant = null) -> Array[Vector2i]:
	var occ: Array[Vector2i] = []
	if solid_units:
		occ = (occ_in as Array[Vector2i]).duplicate() if occ_in != null else occupied(c, who)
	var from: Vector2i = pos(c, who)
	if to != from and occ.has(to):
		return [] as Array[Vector2i]
	var graph := CombatGrid.graph(c)
	var blocked: Array[Vector2i] = []
	for cell: Vector2i in occ:
		if cell != from and CombatGrid.walkable(cell, c):
			graph.set_point_solid(cell, true)
			blocked.append(cell)
	var p: Array[Vector2i] = []
	if CombatGrid.walkable(to, c) and (to == from or not occ.has(to)):
		p = graph.get_id_path(from, to)
	for cell: Vector2i in blocked:
		graph.set_point_solid(cell, false)
	if not p.is_empty():
		p.remove_at(0)
	return p


## Клетки, куда боец дойдёт за ход (с самой клеткой, где стоит): клетка -> длина пути.
func reachable(c: Dictionary, uid: String) -> Dictionary:
	var out: Dictionary = {}
	var me: Vector2i = pos(c, uid)
	var moves: int = CombatFatigue.moves(c, uid)
	var occ: Array[Vector2i] = occupied(c, uid)
	out[me] = 0
	for dx: int in range(-moves, moves + 1):
		for dy: int in range(-moves, moves + 1):
			var cell: Vector2i = me + Vector2i(dx, dy)
			if cell == me or occ.has(cell) or not CombatGrid.walkable(cell, c):
				continue
			var p: Array[Vector2i] = unit_path(c, uid, cell, true, occ)
			if not p.is_empty() and p.size() <= moves:
				out[cell] = p.size()
	return out


func in_reach(c: Dictionary, uid: String, from: Vector2i, target: String) -> bool:
	var to: Vector2i = pos(c, target)
	var d: int = Rules.dist(from, to)
	return d >= CombatStrikes.nearest_reach(c, uid) and d <= CombatStrikes.reach(c, uid) and (d <= 1 or CombatGrid.clear(c, from, to))


## Дотянется ли за этот ход (грубо: дальность хода плюс досягаемость).
## at — где цель будет стоять, если не там, где сейчас.
func reachable_now(c: Dictionary, uid: String, target: String, at: Vector2i = CombatOpen.NONE) -> bool:
	var u: Dictionary = c["units"][uid]
	var d: int = Rules.dist(pos(c, uid), pos(c, target) if at == CombatOpen.NONE else at)
	if str(u["ai"]) == "ranged":
		return d <= CombatGrid.cells(int(u["range"]), c) + CombatFatigue.moves(c, uid)
	return d <= CombatFatigue.moves(c, uid) + int(u["reach"])


## Если стоять в from лицом по dir, будут ли видны все эти бойцы.
func cone_has(c: Dictionary, from: Vector2i, dir: int, ids: Array[String]) -> bool:
	for id: String in ids:
		if not CombatGrid.sees(c, from, dir, pos(c, id)):
			return false
	return true


## Шум: оборачивается только тот, у кого нет цели. Занятый боец на шаги не смотрит.
func noise(c: Dictionary, cell: Vector2i, radius: int) -> void:
	for uid: String in unit_ids(c):
		if not active(c, uid) or not opponents(c, uid, NOAH):
			continue
		var u: Dictionary = c["units"][uid]
		var p: Dictionary = u["plan"]
		if not p.is_empty() and str(p["target"]) != "":
			continue
		if Rules.dist(pos(c, uid), cell) <= CombatGrid.cells(radius, c):
			turn(c, uid, Rules.dir_towards(pos(c, uid), cell))
			(u["seen"] as Dictionary)[NOAH] = [cell.x, cell.y]


## Чья-то смерть рядом — шум: кто без цели и в пределах DEATH_NOISE клеток, оборачивается
## на упавшего (раздел 15: боец без цели оборачивается на шум). Где Ной, он от этого не знает.
const DEATH_NOISE: int = 6


func death_noise(c: Dictionary, cell: Vector2i) -> void:
	for uid: String in unit_ids(c):
		if not active(c, uid):
			continue
		var p: Dictionary = c["units"][uid]["plan"]
		if not p.is_empty() and str(p["target"]) != "":
			continue
		if Rules.dist(pos(c, uid), cell) <= CombatGrid.cells(DEATH_NOISE, c) and pos(c, uid) != cell:
			turn(c, uid, Rules.dir_towards(pos(c, uid), cell))


func unit_sees_noah(u: Dictionary) -> bool:
	if not u.get("watching_bush", false) and Perception.bush_hides(CombatGrid.world(Vector2i(int(u["x"]), int(u["y"]))), WorldState.noah_cell(), true):
		return false
	if WorldState.hidden and Rules.dist(Vector2i(int(u["x"]), int(u["y"])), CombatGrid.noah()) > CombatGrid.cells(Senses.hidden_view()):
		return false
	return see(WorldState.combat, Vector2i(int(u["x"]), int(u["y"])), int(u["dir"]), CombatGrid.noah())


## Поворот: кто держит бойца и оказывается у него за спиной, бьёт вне очереди (уже в спину).
## Поворот всем телом (у Ноя — и голова к телу). Кто держит поворачивающегося под ударом и оказался
## у него за спиной, бьёт вне очереди. Голова Ноя в свой ход (look) сюда не ходит: за взгляд удара нет
## (ревью избыточности B9). В свой ход от удара сбоку Ной может увернуться — тогда остальные ждут (#679).
func turn(c: Dictionary, id: String, dir: int) -> void:
	var old: int = WorldState.noah_heading if id == NOAH else unit_dir(c, id)
	if id == NOAH:
		WorldState.noah_dir = old  # сначала голова к телу: спина — по телу
	if dir == old:
		return
	var behind: Array[String] = strikers_on_turn(c, id, pos(c, id), old, dir)
	if id == NOAH:
		WorldState.noah_dir = dir
		WorldState.noah_heading = dir
	else:
		face_to(c, id, dir)
	for a: String in behind:
		if not active(c, id) or CombatDodge.is_asking():
			return
		var back: bool = CombatStrikes.side_of(pos(c, id), dir, pos(c, a)) == "back"
		CombatStrikes.react(c, a, id, "бьёт в открытую спину" if back else "бьёт в открытый бок", back or not is_noah_turn())
		CombatDodge.part(c)


## Кто ударит вне очереди, если боец на клетке at повернётся с old на dir: держащий, который после поворота
## ушёл из передних клеток (сторона — по телу).
func strikers_on_turn(c: Dictionary, id: String, at: Vector2i, old: int, dir: int) -> Array[String]:
	var out: Array[String] = []
	for a: String in CombatStrikes.reactors(c):
		if CombatStrikes.can_react(c, a) and CombatStrikes.threatens(c, a, id, at) and not CombatStrikes.busy(c, a, id) \
				and CombatStrikes.side_of(at, old, pos(c, a)) == "front" and CombatStrikes.side_of(at, dir, pos(c, a)) != "front":
			out.append(a)
	return out


## Боец смотрит в эту сторону. Ударов вне очереди нет: их даёт turn — когда спину подставил сам.
func face_to(c: Dictionary, uid: String, dir: int) -> void:
	c["units"][uid]["dir"] = dir
	check_bush_watch(c, uid)
	show({"k": "turn", "who": uid, "dir": dir})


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
	var ids: Array[String] = unit_ids(c)
	if bool(c["noah"]):
		ids.append(NOAH)
	for id: String in ids:
		if not active(c, id):
			continue
		if civilian(c, id):
			tail.append(id)
			continue
		var side: String = unit_side(c, id)
		var d: int = 1 << 20
		for o: String in ids:
			if active(c, o) and opponents(c, id, o) and not civilian(c, o):
				d = mini(d, Rules.dist(pos(c, id), pos(c, o)))
		if not by_side.has(side):
			by_side[side] = []
		(by_side[side] as Array).append([d, int(data_idx.get(id, -1)), id])
	var sides: Array[String] = []
	for sd: Variant in by_side:
		sides.append(str(sd))
	sides.sort()
	var att: String = str(c["attacker"])
	if att == NOAH:
		att = OURS  # напал сам Ной: его сторона начинает, и он — первым в ней (ниже)
	if sides.has(att):
		sides.erase(att)
		sides.push_front(att)
	for sd: String in sides:
		(by_side[sd] as Array).sort_custom(func(x: Array, y: Array) -> bool:
			return int(x[0]) < int(y[0]) or (int(x[0]) == int(y[0]) and int(x[1]) < int(y[1])))
	if str(c["attacker"]) == NOAH and by_side.has(OURS):
		var own: Array = by_side[OURS]
		for j: int in range(own.size()):
			if str((own[j] as Array)[2]) == NOAH:
				own.push_front(own.pop_at(j))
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
func run_queue(c: Dictionary, s: int, fresh_show: bool = true) -> void:
	if bool(c["noah"]) and fresh_show:
		_show_begin(c)
	var queue: Array = c["queue"]
	while int(c["qi"]) < queue.size():
		if bool(c["ended"]) or (bool(c["noah"]) and DeathMark.pending()):
			break
		var uid: String = str(queue[int(c["qi"])])
		if uid == NOAH:
			if not active(c, NOAH):
				c["qi"] = int(c["qi"]) + 1
				continue
			CombatOpen.clear(c, NOAH)  # свой ход — снова в стойке
			# Выдохся и сбит с ног — весь свой ход встаёт (раздел 15, «Усталость»).
			if down(c, NOAH):
				c["noah_down"] = int(c["noah_down"]) - 1
				stood(c,NOAH)
				c["qi"] = int(c["qi"]) + 1
				tell("Ной поднимается")
				continue
			if CombatChase.gave_up(c, int(combats.get(c["id"], {}).get("chase_turns", CHASE_TURNS))):
				showing = false
				escape(c)
				return
			showing = false
			if int(c["qi"]) > 0 and check_end(c):
				return  # до Ноя уже ходили — может, бой кончился
			c["phase"] = "noah"
			# «Пуганый»: громкое случилось уже в этот ход, до хода Ноя, — действие потеряно сейчас.
			if bool(c["startled"]) and not bool(c["acted"]):
				c["startled"] = false
				c["acted"] = true
				c["act_lost"] = true
				tell("Ной никак не опомнится: действие потеряно")
			CombatMemory.compute_shown(c)
			return
		c["qi"] = int(c["qi"]) + 1
		if not active(c, uid):
			continue
		_act_shown(c, uid)
		if ["grab", CombatDodge.PHASE].has(str(c["phase"])):
			showing = false
			return  # показ встал: ждём ответа Ноя, потом очередь дальше
	showing = false
	if DeathMark.pending() or not is_active():
		return
	if check_end(c):
		return
	c["phase"] = "world"
	c["resume"] = s + int(combats[c["id"]]["round_steps"]) if combats.has(c["id"]) else s


## Все, кроме Ноя, ходят по коду, как до очереди сторон (для тестов: «Ной сходил — остальные»).
func _run_others(c: Dictionary) -> void:
	if bool(c["noah"]):
		_show_begin(c)
	for uid: String in unit_ids(c):
		if bool(c["ended"]) or (bool(c["noah"]) and DeathMark.pending()):
			break
		if active(c, uid):
			_act_shown(c, uid)
			if ["grab", CombatDodge.PHASE].has(str(c["phase"])):
				break
	showing = false


## Ной за краем места боя.
func noah_outside(c: Dictionary) -> bool:
	return str(c["zone"]) != "" and not Rules.in_zone(WorldState.noah_cell(), str(c["zone"]))


func remembers_bush(c: Dictionary, uid: String, target: String) -> bool:
	var last: Array = c.units[uid].seen.get(target, [])
	return not last.is_empty() and Grid.in_bush(CombatGrid.world(Vector2i(last[0],last[1]), c))


## Видит ли Ноя хоть один враг, который ещё дерётся (не небоец, его сторона не бежит).
func enemy_sees_noah(c: Dictionary) -> bool:
	for uid: String in unit_ids(c):
		if active(c, uid) and unit_side(c, uid) != OURS and not civilian(c, uid) and not CombatAI.breaks(c, uid) \
				and sees(c, uid, NOAH):
			return true
	return false


## Ной ушёл из боя незаметно: свои, которые ещё дерутся с врагами, досчитывают бой без него тем же
## кодом, что драка без Ноя (без пауз, итог — в мир), потом бой кончается для Ноя бегством.
func escape(c: Dictionary) -> void:
	tell("Ной ушёл из боя")
	c["noah"] = false
	for _r: int in range(FINISH_ROUNDS):
		if not _sides_still_fight(c):
			break
		CombatFatigue.tire(c)
		c["turn"] = int(c["turn"]) + 1
		begin_turn(c)
		run_queue(c, WorldState.step)
	sync_all(c)
	c["noah"] = true
	if not WorldState.combat.is_empty():
		_end(c, "flee")


## Ещё дерутся: есть свой боец (не Ной, не небоец) и враг, который знает хоть о ком-то из них.
func _sides_still_fight(c: Dictionary) -> bool:
	var own: bool = false
	for uid: String in unit_ids(c):
		if active(c, uid) and unit_side(c, uid) == OURS and not civilian(c, uid):
			own = true
	if not own:
		return false
	for uid: String in unit_ids(c):
		if not active(c, uid) or unit_side(c, uid) == OURS or civilian(c, uid) or CombatAI.breaks(c, uid):
			continue
		for o: String in known(c, uid):
			if o != NOAH and unit_side(c, o) == OURS:
				return true
	return false


## Один боец делает свой ход (с показом и памятью боя).
func _act_shown(c: Dictionary, uid: String) -> void:
	var p: Dictionary = c["units"][uid]["plan"]
	# Медленно показываем только то, что касается Ноя (решение автора 23.12.2026, #511): боец идёт к
	# нему или хватает его. Удар по самому Ною — медленно всегда (show).
	_show_slow = CombatHolds.wants_grab(c, uid) or str(p.get("target", "")) == NOAH
	# Память боя: план засчитан, если боец был в конусе Ноя, когда его выполнял. Видел до
	# удара — запомнил до него (смертельный удар тоже: знание из жизни до смерти); вошёл в конус
	# по ходу — после, и в шаге смерти уже ничего (аудит 11.12, К5). Ударил, выстрелил или
	# схватил самого Ноя — засчитан всегда, и в спину, и насмерть: «меня ударили — я это помню»
	# (ревью Fable 11.12, Б1; новым в шаге смерти это не станет — Head.note_new молчит).
	var rec: bool = CombatMemory.records(c)
	var plan: String = CombatMemory.intent_of(c, uid) if rec else ""
	var seen: bool = rec and noah_sees(uid)
	if seen:
		CombatMemory.observe_bushes(c,uid)
		CombatMemory.remember(c, uid, plan)
	CombatOpen.clear(c, uid)
	hit_noah = {}
	actor = uid
	CombatAI.act(c, uid)
	actor = ""
	var hit: bool = hit_noah.has(uid)
	hit_noah = {}
	if rec and not seen and (hit or noah_sees(uid)):
		CombatMemory.remember(c, uid, plan, hit)
	if rec:
		CombatMemory.observe_bushes(c,uid)
	sync(c, uid)


## Новая пачка показа: где кто стоит сейчас.
## Строка боя: в отладочный журнал (combat_log) и игроку (told) — сразу или в очереди показа.
## who — боец, над которым всплывает word (1–2 слова); пусто — только строка.
func tell(text: String, who: String = "", word: String = "") -> void:
	combat_log.emit(text)
	if showing:
		show({"k": "say", "who": who, "text": text, "word": word})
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
		if uid != NOAH and (not (c["units"] as Dictionary).has(uid) or not active(c, uid)):
			continue
		var state: String = "done" if i < int(c["qi"]) else ("now" if i == int(c["qi"]) else "next")
		out.append({"uid": uid, "name": "Ной" if uid == NOAH else unit_name(c, uid), "side": OURS if uid == NOAH else unit_side(c, uid),
				"state": state})
	return out


## Боец на клетке, которого Ной сейчас видит (наведение мышью в бою). "" — нет такого.
func target_at(cell: Vector2i) -> String:
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return ""
	for uid: String in unit_ids(c):
		if active(c, uid) and pos(c, uid) == cell and noah_sees(uid):
			return uid
	return ""


## Сколько ран даст удар ножом Ноя по бойцу, если встать вплотную с каждой стороны его тела
## (сектора при наведении, #4): {front, side, back} — 0 значит «нож не возьмёт». Только показ.
func blow_preview(uid: String) -> Dictionary:
	var c: Dictionary = WorldState.combat
	var out: Dictionary = {}
	if c.is_empty() or not (c["units"] as Dictionary).has(uid):
		return out
	var tc: Vector2i = pos(c, uid)
	var d: int = unit_dir(c, uid)
	for pair: Array in [["front", 0], ["side", 2], ["back", 4]]:
		out[pair[0]] = CombatStrikes.noah_blow(c, uid, tc + WorldState.DIRS[(d + int(pair[1])) % 8])
	return out


## Ход Ноя потрачен: шагов не осталось и действие сделано — остаётся только конец хода.
## Силы держат ход, только пока на них есть что купить (#678): второе действие — если есть на кого, рывок —
## если кто-то из видимых врагов достанет.
func noah_turn_spent() -> bool:
	var c: Dictionary = WorldState.combat
	if is_noah_turn() and slipped(c,NOAH):
		return true
	return is_noah_turn() and CombatNoah.noah_cells_left() == 0 and bool(c["acted"]) \
			and not CombatHolds.can_free() and not CombatNoah.second_worth(c) \
			and (CombatForce.dashes(c) == 0 or not CombatNoah.in_danger(c))


## Чем кончился бой — строка для ленты (переписывается при конце боя).
static func end_line(outcome: String) -> String:
	return {"win": "Бой кончен: враги не держатся", "flee": ""}.get(outcome, "Бой кончен")  # уход — своя строка


func _show_begin(c: Dictionary) -> void:
	show_grid = {"subdivision": CombatGrid.kind(c), "subcell": c.get("subcell", 0)}
	show_events.clear()
	show_from = {}
	for uid: String in unit_ids(c):
		show_from[uid] = [int(c["units"][uid]["x"]), int(c["units"][uid]["y"]), int(c["units"][uid]["dir"])]
	show_serial += 1
	showing = true


func show(e: Dictionary) -> void:
	if not showing:
		return
	e["slow"] = _show_slow or str(e.get("target", "")) == NOAH
	show_events.append(e)


# --- щит из мяса и захват -------------------------------------------------


## Бой кончен, если у чужих не осталось бойцов. Возвращает true, если кончен.
func check_end(c: Dictionary) -> bool:
	if not bool(c["noah"]):
		return bool(c["ended"])
	if not is_won(c):
		return false
	_end(c, "win")
	return true


## У чужих не осталось бойцов: драться больше не с кем.
func is_won(c: Dictionary) -> bool:
	return not unit_ids(c).any(func(uid: String) -> bool:
		var u: Dictionary = c["units"][uid]
		return str(u["out"]) == "" and str(u["side"]) != OURS and str(u["ai"]) != "civilian")


func unit_name(c: Dictionary, id: String) -> String:
	return "Ной" if id == NOAH else str(c["units"][id]["name"])


## За время между поиском пути и шагом клетку могли занять.
## Как в Grid.astar, на диагонали свободны оба угла. Отказ до удара вне очереди.
func can_step(c: Dictionary, uid: String, cell: Vector2i) -> bool:
	var origin := pos(c, uid)
	var delta := cell - origin
	if maxi(absi(delta.x), absi(delta.y)) != 1 or not CombatGrid.walkable(cell, c):
		return false
	var taken := occupied(c, uid)
	if taken.has(cell):
		return false
	if delta.x != 0 and delta.y != 0:
		var a := Vector2i(origin.x, cell.y)
		var b := Vector2i(cell.x, origin.y)
		return CombatGrid.walkable(a, c) and CombatGrid.walkable(b, c) and not taken.has(a) and not taken.has(b)
	return true


func walk(c: Dictionary, uid: String, path: Array[Vector2i], limit: int) -> void:
	var u: Dictionary = c["units"][uid]
	if slipped(c,uid):
		return
	var n: int = 0
	var running := mini(path.size(),limit) > 1 or CombatChase.run_bonus(c,uid) > 0
	for cell: Vector2i in path:
		if n >= limit or not active(c, uid) or not can_step(c, uid, cell):
			break
		var price := footing(c,pos(c,uid),cell,int(u.dir),running)
		if n+price > limit:
			break
		# Уходит из-под удара — бьют по возможности (если бьющий не занят).
		CombatStrikes.provoke(c, uid)
		if not active(c, uid):
			break
		var before: Vector2i = pos(c, uid)
		u["dir"] = Rules.dir_towards(before, cell)
		u["x"] = cell.x
		u["y"] = cell.y
		u["hidden"] = false
		check_bush_watch(c, uid)
		if Grid.in_bush(CombatGrid.world(cell, c)) and unit_side(c, uid) != OURS:
			var step_at := CombatGrid.world(cell, c)
			var rustle := Senses.step_noise("walk", step_at)
			if Perception.heard_from(WorldState.noah_cell(), step_at, rustle):
				Perception.footstep.emit(step_at, rustle - Senses.ambient_at(step_at))
		n += maxi(price,1)
		if CombatChase.run_bonus(c, uid) > 0:
			CombatFatigue.work(c, uid)  # в погоне бегут — и устают; шаг в бою не в счёт (#707)
		show({"k": "step", "who": uid, "cell": cell, "dir": int(u["dir"])})
		if has_trait(c, uid, "thief") and ["flee", "steal"].has(str((u["plan"] as Dictionary).get("way", ""))):
			CombatNoah.pick_knife(c, uid, cell)
		CombatStrikes.zone_check(c, uid, before)
		if active(c,uid) and price < 0:
			lose_footing(c,uid,int(u.dir))
			break
		if active(c, uid) and price == 1 and oil_at(c, cell):
			slip(c, uid)
			break
		CombatNoah.ambush_check(c, uid)


func on_step(s: int) -> void:
	if not is_active():
		CombatFatigue.watch_quiet(s)
		return
	if WorldState.combat["phase"] != "world":
		return
	if s + 1 >= int(WorldState.combat["resume"]):
		var c: Dictionary = WorldState.combat
		CombatGoals.count_engaged(c)
		CombatFatigue.tire(c)
		CombatGoals.check_goals(c)
		if WorldState.combat.is_empty():
			return
		c["turn"] = int(c["turn"]) + 1
		begin_turn(c)
		if CombatFatigue.maybe_quiet(c):
			return
		run_queue(c, s)


# --- драка без Ноя --------------------------------------------------------

## Бой без Ноя между двумя людьми тем же кодом, без пауз, до первой раны.
## Раненый проиграл; оба злы. Клетки и раны — в мир.
## Насколько далеко слышна драка без Ноя (клеток).
const BRAWL_NOISE: int = 10


func brawl(a: String, b: String) -> void:
	var c: Dictionary = normalize({"id": "brawl", "turn": 1, "phase": "world", "units": {}, "noah": false,
			"until_wound": true, "zone": ""})
	join(c, a)
	join(c, b)
	if not ((c["units"] as Dictionary).has(a) and (c["units"] as Dictionary).has(b)):
		return
	c["units"][a]["side"] = "brawl_a"
	c["units"][b]["side"] = "brawl_b"
	c["attacker"] = "brawl_a"  # зачинщик — первый в start_brawl — бьёт первым
	for pair: Array in [[a, b], [b, a]]:
		var bp: Vector2i = pos(c, str(pair[1]))
		(c["units"][pair[0]]["seen"] as Dictionary)[str(pair[1])] = [bp.x, bp.y]
		c["units"][pair[0]]["ai"] = "melee"
	var before: Dictionary = {a: int(c["units"][a]["wounds"]), b: int(c["units"][b]["wounds"])}
	for _r: int in range(BRAWL_ROUNDS):
		begin_turn(c)
		run_queue(c, WorldState.step)
		if bool(c["ended"]):
			break
		CombatFatigue.tire(c)
		c["turn"] = int(c["turn"]) + 1
	sync_all(c)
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
	CombatMemory.observe_bushes(WorldState.combat)

## Поворот головы в бою (команда look в свой ход): без траты действия, конус идёт за взглядом,
## но голова не поворачивается дальше HEAD_TURN шагов (по 45°) от тела — назад не посмотреть
## (решено автором 10 декабря 2026). Тело — WorldState.noah_heading (шаг, удар, бросок или cface).
## За поворот головы удара вне очереди нет; в конце хода Ноя взгляд возвращается к телу (ревью
## избыточности B9).
func look(dir: int) -> void:
	CombatNoah.look(dir)
	CombatMemory.observe_bushes(WorldState.combat)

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

func can_throw(uid: String, item: String = "knife", mode: String = "body") -> bool:
	return CombatStrikes.can_throw(uid, item, mode)

## У цели в пределах броска броня может не пропускать нож. Интерфейс объяснит это при клике.
func can_target_throw(uid: String, item: String = "knife") -> bool:
	return CombatStrikes.can_target_throw(uid, item)

## Удар рядом. Схваченный Ной бьёт только держащего (даже своего) — со ступенью «Нож вблизи» 2.
func can_stab(uid: String) -> bool:
	return CombatStrikes.can_stab(uid)

func holder() -> String:
	return CombatHolds.holder()

## Вырваться из хватки: силами, не действием.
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


## Числа подгонки боя — data/combat.json (аудит В5, #113): общие для всех арок, без запасных значений.
static func load_tuning(errors: Array[String]) -> void:
	var d: Dictionary = ArcData.combat_tuning()
	ZONE_FAR = _tune_f(d, "zone_far", errors)
	ZONE_TREMOR = _tune_f(d, "zone_tremor", errors)
	JOIN_HEAR = _tune_i(d, "join_hear", errors)
	BRAWL_ROUNDS = _tune_i(d, "brawl_rounds", errors)
	RISK = _tune_i(d, "risk", errors)
	PICK_STEPS = _tune_i(d, "pick_steps", errors)
	CHASE_TURNS = _tune_i(d, "chase_turns", errors)
	FINISH_ROUNDS = _tune_i(d, "finish_rounds", errors)
	COVER_CLOSE = _tune_i(d, "cover_close", errors)
	SMOKE_TURNS = _tune_i(d, "smoke_turns", errors)
	EMBER_TURNS = _tune_i(d, "ember_turns", errors)
	JUMPY_SIGHT = _tune_i(d, "jumpy_sight", errors)
	FIELD_SHOWN = _tune_i(d, "field_shown", errors)
	CombatStrikes.THROW_RANGE = _tune_i(d, "throw_range", errors)
	CombatStrikes.ZONE_WIDE = _tune_f(d, "zone_wide", errors)
	CombatStrikes.ZONE_NARROW = _tune_f(d, "zone_narrow", errors)
	CombatStrikes.ZONE_FLOOR = _tune_f(d, "zone_floor", errors)
	CombatStrikes.ZONE_SKILL_STEP = _tune_f(d, "zone_skill_step", errors)
	CombatStrikes.ZONE_NIGHT = _tune_f(d, "zone_night", errors)
	CombatStrikes.FAR_CELLS = _tune_i(d, "far_cells", errors)
	CombatHolds.CARRY_MOVES = _tune_i(d, "carry_moves", errors)
	CombatAI.PIERCE_MISS = _tune_i(d, "pierce_miss", errors)
	CombatAI.THREAT_WEIGHT = _tune_f(d, "threat_weight", errors)
	CombatAI.OIL_WEIGHT = _tune_f(d, "oil_weight", errors)
	CombatOpen.load_table(d, errors)
	CombatChase.load_table(d, errors)
	CombatBlows.load_kinds(d, errors)
	CombatForce.load_numbers(d, errors)
	CombatPush.load_numbers(d, errors)


static func _tune_i(d: Dictionary, k: String, errors: Array[String]) -> int:
	var v: Variant = d.get(k)
	if not (v is int or v is float) or int(v) != v or int(v) < 0:
		errors.append("combat.json — %s: целое от нуля" % k)
		return 0
	return int(v)


static func _tune_f(d: Dictionary, k: String, errors: Array[String]) -> float:
	var v: Variant = d.get(k)
	if not (v is int or v is float) or float(v) < 0.0:
		errors.append("combat.json — %s: число от нуля" % k)
		return 0.0
	return float(v)
