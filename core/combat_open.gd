class_name CombatOpen
## Бой: «открыт» — одно состояние вместо «не ждёт удара», «в спину», «лежит», «запыхался» (решение автора
## 25.12.2026, #638, #639), и таблица ран: оружие × броня × готов или открыт (data/combat.json → wounds).
## Прогноз, ИИ и сам удар спрашивают здесь: другого места, где считают раны, нет.

const NONE: Vector2i = Vector2i(-99, -99)
const ARMORS: Array[String] = ["none", "light", "plate"]
const WEAPONS: Array[String] = ["light", "heavy"]
## Строки таблицы: удары и бросок ножа Ноем (#643).
const ROWS: Array[String] = ["light", "heavy", "throw"]
## Строка -> броня -> [ран по готовому, ран по открытому].
static var WOUNDS: Dictionary = {}


## Почему боец открыт для этого удара; пусто — готов. from — откуда ударят, если не с места бьющего.
static func why(c: Dictionary, target: String, attacker: String, from: Vector2i = NONE) -> String:
	var own: String = state(c, target)
	if own != "":
		return own
	var at: Vector2i = Combat.pos(c, attacker) if from == NONE else from
	if CombatStrikes.side_of(Combat.pos(c, target), facing(c, target, attacker, at), at) == "back":
		return "back"
	return "" if aware(c, target, attacker, at) else "unseen"


## Куда смотрит цель, когда по ней бьют с at: за Ноем, который ещё только идёт туда, враг успеет повернуться.
static func facing(c: Dictionary, target: String, attacker: String, at: Vector2i) -> int:
	return CombatWatch.facing(c, target, at) if attacker == Combat.NOAH else Combat.unit_dir(c, target)


## Открыт сам по себе, с какой стороны ни бей: лежит, сбит (mark), выдохся; Ноя ещё и держат.
static func state(c: Dictionary, id: String) -> String:
	if Combat.down(c, id):
		return "down"
	var mark: String = str(c.get("noah_open", "")) if id == Combat.NOAH else str((c["units"][id] as Dictionary).get("open", ""))
	if mark != "":
		return mark
	if id == Combat.NOAH and CombatHolds.holder_in(c) != "":
		return "held"
	return "spent" if CombatFatigue.tier_in(c, id) >= Combat.SPENT else ""


## Знает ли цель о бьющем: видел его в этом бою, и тот не прячется. Ной о своих врагах знает всегда:
## открыть его могут только спина, усталость и падение — то, что игрок видит сам.
static func aware(c: Dictionary, target: String, attacker: String, at: Vector2i) -> bool:
	if target == Combat.NOAH:
		return true
	var tc: Vector2i = Combat.pos(c, target)
	if attacker == Combat.NOAH and CombatSmoke.lost(c, target, at):
		return false  # потерял Ноя в дыму и не видел, как тот подошёл
	if Combat.concealed(c, target, attacker, tc, at) or not CombatGrid.in_sight(c, tc, at) \
			or Rules.dist(tc, at) > 1 and Combat.smoke_between(c, tc, at):
		return false  # и повернувшись, не увидел бы: темно, стена, дым
	return (c["units"][target].get("seen", {}) as Dictionary).has(attacker) or Combat.see(c, tc, Combat.unit_dir(c, target), at)


## Сбит с толку до своего следующего хода (промахнулся, налетел на стену). Ключ есть, только пока открыт.
static func expose(c: Dictionary, id: String, reason: String) -> void:
	if not Combat.active(c, id):
		return
	if id == Combat.NOAH:
		c["noah_open"] = reason
	else:
		c["units"][id]["open"] = reason


static func clear(c: Dictionary, id: String) -> void:
	if id == Combat.NOAH:
		c.erase("noah_open")
	else:
		(c["units"][id] as Dictionary).erase("open")


static func wounds(weapon: String, armor: String, open: bool) -> int:
	return int(WOUNDS[weapon][armor][1 if open else 0])


static func load_table(d: Dictionary, errors: Array[String]) -> void:
	WOUNDS = {}
	for w: String in ROWS:
		WOUNDS[w] = {}
		for a: String in ARMORS:
			var row: Variant = ((d.get("wounds", {}) as Dictionary).get(w, {}) as Dictionary).get(a)
			if not row is Array or (row as Array).size() != 2 or int(row[0]) < 0 or int(row[1]) < int(row[0]):
				errors.append("combat.json — wounds.%s.%s: [по готовому, по открытому], открытому не меньше" % [w, a])
				row = [0, 0]
			WOUNDS[w][a] = [int(row[0]), int(row[1])]
