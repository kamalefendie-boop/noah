class_name CombatChase
## Бой: погоня за краем поля (решения автора 13.12.2026 и 26.12.2026, #694). Часть автозагрузки Combat.
## Скрылся — ещё не ушёл. Кто видел Ноя в этом бою и дерётся, бежит за ним; бегущего видно издалека, пока
## между ними нет преграды. Ной ушёл, когда враги не видят его LOST ходов подряд, или гонятся дольше,
## чем гонятся в этом бою (chase_turns), или все о нём забыли. Состояние — c.chase (ходы погони, 0 — её
## нет) и c.chase_lost (сколько ходов подряд его не видят). Числа — data/combat.json → chase.

const NUMBERS: Array[String] = ["lost", "sight", "run"]

static var LOST: int = 0  # ходов подряд не видят — бросили
static var SIGHT: int = 0  # с какого расстояния видно бегущего, метров
static var RUN: int = 0  # на сколько метров за ход преследователь быстрее, чем в бою


static func load_table(d: Dictionary, errors: Array[String]) -> void:
	var t: Dictionary = d.get("chase", {})
	for key: String in NUMBERS:
		if not t.has(key) or int(t[key]) < (0 if key == "run" else 1):
			errors.append("combat.json: chase.%s — нужно целое число" % key)
	LOST = int(t.get("lost", 1))
	SIGHT = int(t.get("sight", 1))
	RUN = int(t.get("run", 0))


## Враг, который ещё дерётся и видел Ноя в этом бою.
static func hunts(c: Dictionary, uid: String) -> bool:
	return Combat.active(c, uid) and Combat.unit_side(c, uid) != Combat.OURS and not Combat.civilian(c, uid) \
			and (c["units"][uid]["seen"] as Dictionary).has(Combat.NOAH) and not CombatAI.breaks(c, uid)


static func hunted(c: Dictionary) -> bool:
	return Combat.unit_ids(c).any(func(uid: String) -> bool: return hunts(c, uid))


## Не упустил ли преследователь Ноя: видит его или видит, как тот бежит. Крадётся, спрятался или в кустах —
## издалека не видно.
static func follows(c: Dictionary, uid: String) -> bool:
	if Combat.sees(c, uid, Combat.NOAH):
		return true
	var from: Vector2i = Combat.pos(c, uid)
	var at: Vector2i = CombatGrid.noah(c)
	return hunts(c, uid) and not WorldState.sneak and not WorldState.hidden and not Grid.in_bush(WorldState.noah_cell()) \
			and Rules.dist(from, at) <= CombatGrid.cells(SIGHT, c) and CombatGrid.clear(c, from, at) \
			and not Combat.smoke_between(c, from, at)


## Кто не упустил Ноя, помнит, где он сейчас: сюда и побежит, если потеряет. true — хоть один такой есть.
static func track(c: Dictionary) -> bool:
	var at: Vector2i = CombatGrid.noah(c)
	var any: bool = false
	for uid: String in Combat.unit_ids(c):
		if hunts(c, uid) and follows(c, uid):
			(c["units"][uid]["seen"] as Dictionary)[Combat.NOAH] = [at.x, at.y]
			any = true
	return any


## Ной сделал шаг. Кто потерял его из виду, но близко, — слышит бег: крадущегося не слышно.
static func stepped(c: Dictionary) -> void:
	if not Combat.noah_outside(c):
		return
	track(c)
	if WorldState.sneak:
		return
	var at: Vector2i = CombatGrid.noah(c)
	var heard: int = CombatGrid.cells(Senses.step_noise("run", WorldState.noah_cell()), c)
	for uid: String in Combat.unit_ids(c):
		if hunts(c, uid) and Rules.dist(Combat.pos(c, uid), at) <= heard:
			(c["units"][uid]["seen"] as Dictionary)[Combat.NOAH] = [at.x, at.y]


## Ной кончил идти: за краем и о нём знают — погоня; никто его и не видел — ушёл.
static func moved(c: Dictionary) -> void:
	if not Combat.noah_outside(c):
		return
	if not hunted(c):
		Combat.escape(c)
	elif int(c["chase"]) == 0:
		c["chase"] = 1
		Combat.tell("Ной убегает — за ним гонятся")


## Видел, как Ной юркнул в куст, и ещё не дошёл проверить: след не потерян.
static func _heads_for_bush(c: Dictionary) -> bool:
	return Combat.unit_ids(c).any(func(uid: String) -> bool:
		if not hunts(c, uid) or not Combat.remembers_bush(c, uid, Combat.NOAH):
			return false
		var last: Array = c["units"][uid]["seen"][Combat.NOAH]
		return Rules.dist(Combat.pos(c, uid), Vector2i(int(last[0]), int(last[1]))) > 1)


## Начало хода Ноя. true — отстали: Ной ушёл.
static func gave_up(c: Dictionary, limit: int) -> bool:
	if int(c["chase"]) == 0 or not Combat.noah_outside(c):
		c["chase"] = 0  # вернулся в место боя — погони больше нет
		c.erase("chase_lost")
		return false
	if track(c) or _heads_for_bush(c):
		c.erase("chase_lost")
	else:
		c["chase_lost"] = int(c.get("chase_lost", 0)) + 1
		Combat.tell("Враги потеряли Ноя из виду")
	if not hunted(c) or int(c.get("chase_lost", 0)) >= LOST or int(c["chase"]) > limit:
		return true
	c["chase"] = int(c["chase"]) + 1
	return false


## Прибавка к шагам преследователя: в бою идут, в погоне бегут.
static func run_bonus(c: Dictionary, uid: String) -> int:
	return RUN if int(c.get("chase", 0)) > 0 and Combat.noah_outside(c) and hunts(c, uid) else 0
