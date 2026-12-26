class_name BattleReach
extends RefCounted
## Кто достанет Ноя на клетке и как подойти к врагу для удара (#511). Только видимые враги и только
## досягаемость — шаги, длина оружия, выстрел. Планов и скрытых бойцов здесь нет: их Ной узнаёт
## памятью боя. У каждого врага — ответ Ноя (#646): хватит ли сил увернуться, если они пойдут по очереди.
## Мир не меняем.
const Forecast = preload("res://scenes/battle_forecast.gd")
## Чем Ной ответит на удар: увернётся; стрела — не увернуться; нечем — нет сил, открыт или некуда.
const DODGE: String = "dodge"
const SHOT: String = "shot"
const NONE: String = "none"
var _key: String = ""
## Боец → {клетка, куда он дойдёт за ход: шагов до неё}.
var _spots: Dictionary = {}
var _answers: Dictionary = {}


## Видимые враги, которые за свой ход дойдут и ударят (или выстрелят), если Ной останется на клетке —
## в порядке хода. spend — сколько сил уйдёт на путь туда, heading — куда он будет смотреть (-1 — как сейчас).
func threats(cell: Vector2i, key: String, spend: int = 0, heading: int = -1) -> Array[Dictionary]:
	var c: Dictionary = WorldState.combat
	if _key != key:
		_key = key
		_spots.clear()
		_answers.clear()
		var order: Array = _by_turn(c, _visible_enemies(c))
		for i: int in order.size():
			_spots[order[i]] = _walk(c, order[i], order.slice(0, i))
	if not _answers.has(cell):
		var out: Array[Dictionary] = []
		for uid: String in _by_turn(c, _spots.keys()):
			var stands: Dictionary = _stands(c, uid, _spots[uid], cell)
			if not stands.is_empty():
				out.append({"uid": uid, "from": Combat.pos(c, uid), "shot": _shoots(c, uid), "stands": stands})
		var foes: Array[String] = _visible_enemies(c, true)
		_answer(c, out, cell, CombatForce.left(c) - spend,
				CombatNoah.stance(c, cell, WorldState.noah_heading if heading < 0 else heading, foes))
		_answers[cell] = out
	return _answers[cell]


## Кто ходит раньше, тот и спросит силы первым.
static func _by_turn(c: Dictionary, ids: Array) -> Array:
	var queue: Array = c["queue"]
	var now: int = int(c["qi"])
	ids.sort_custom(func(a: String, b: String) -> bool:
		return posmod(queue.find(a) - now, queue.size() + 1) < posmod(queue.find(b) - now, queue.size() + 1))
	return ids


## Ответы по очереди: силы тратятся, удары запоминаются — второй такой же стоит дешевле. Правила — CombatDodge.
static func _answer(c: Dictionary, list: Array[Dictionary], cell: Vector2i, force: int, heading: int) -> void:
	var stuck: bool = str(CombatOpen.state(c, Combat.NOAH)) not in ["", "spent"]
	var smoky: bool = Combat.smoke_between(c, cell, cell)
	var learned: Array[String] = []
	for t: Dictionary in list:
		var uid: String = t["uid"]
		t["answer"] = SHOT if t["shot"] else NONE
		if t["shot"] or stuck:
			continue
		var kinds: Array = _kinds(c, uid)
		var known: bool = not smoky and kinds.all(func(k: String) -> bool:
			return learned.has(k) or CombatMemory.seen_count(str(c["id"]), CombatDodge.BLOWS, k) > 0)
		if not smoky and kinds.size() == 1:
			learned.append(kinds[0])
		var cost: int = CombatForce.N["dodge_known" if known else "dodge_new"]
		if force < cost or not _may_dodge(c, uid, t["stands"], cell, heading):
			continue
		force -= cost
		t["answer"] = DODGE


## Какие удары может нанести боец: свои у сильного (какой именно — не говорим), иначе по оружию.
static func _kinds(c: Dictionary, uid: String) -> Array:
	var own: Array = c["units"][uid].get("blows", [])
	return own if not own.is_empty() else [CombatMemory.weapon_kind(c, uid)]


## Увернётся ли, откуда бы враг ни ударил: замах виден, не в спину и есть куда уйти. Место для удара враг берёт
## ближайшее (CombatAI._best_spot), обходчик — ближайшее из тех, где Ной его не видит.
static func _may_dodge(c: Dictionary, uid: String, stands: Dictionary, cell: Vector2i, heading: int) -> bool:
	var pool: Array = stands.keys()
	if str(c["units"][uid]["style"]) == "flanker":
		var unseen: Array = pool.filter(func(from: Vector2i) -> bool: return not CombatGrid.sees(c, cell, heading, from))
		if not unseen.is_empty():
			pool = unseen
	var least: int = pool.map(func(from: Vector2i) -> int: return int(stands[from])).min()
	return pool.all(func(from: Vector2i) -> bool:
		return int(stands[from]) > least or CombatStrikes.side_of(cell, heading, from) != "back" \
				and _seen(c, uid, from, cell, heading) and _room(c, uid, from, cell))


## Увидит ли Ной замах с этой клетки: на своём месте — как сейчас, на новом — тем же взглядом по ходу.
static func _seen(c: Dictionary, uid: String, from: Vector2i, cell: Vector2i, heading: int) -> bool:
	if Combat.bush_conceals(c, Combat.NOAH, uid, cell, from):
		return false
	if cell == CombatGrid.noah(c):
		return Combat.noah_sees_cell(c, from)
	return Rules.dist(cell, from) <= 1 or CombatGrid.sees(c, cell, heading, from)  # рядом и не за спиной — видно


## Есть ли куда уйти с cell, если бьют с from. Условия — как в CombatDodge.cells.
static func _room(c: Dictionary, uid: String, from: Vector2i, cell: Vector2i) -> bool:
	var taken: Array[Vector2i] = Forecast.visible_occupied(c)
	taken.erase(Combat.pos(c, uid))
	taken.append(from)
	var under: Array[Vector2i] = CombatBlows.widest(c, uid, from, cell)
	for d: Vector2i in WorldState.DIRS:
		var to: Vector2i = cell + d
		if taken.has(to) or under.has(to) or not CombatGrid.walkable(to, c) or Combat.oil_at(c, to) or Combat.embers_at(c, to) \
				or str(c["zone"]) != "" and not Rules.in_zone(CombatGrid.world(to, c), str(c["zone"])):
			continue
		var corners: Array[Vector2i] = [cell + Vector2i(d.x, 0), cell + Vector2i(0, d.y)]
		if d.x == 0 or d.y == 0 or corners.all(func(k: Vector2i) -> bool: return CombatGrid.walkable(k, c) and not taken.has(k)):
			return true
	return false


## Видит ли Ной хоть одного врага: без них «никто не достанет» говорить нечестно.
func sees_enemies() -> bool:
	return not _spots.is_empty()


## hurt — вместе с теми, кто ранен и в этот ход не ударит.
static func _visible_enemies(c: Dictionary, hurt: bool = false) -> Array[String]:
	var out: Array[String] = []
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.noah_sees(uid) and Combat.opponents(c, uid, Combat.NOAH) \
				and not Combat.civilian(c, uid) and (hurt or int(c["units"][uid]["lost"]) == 0):
			out.append(uid)
	return out


static func _shoots(c: Dictionary, uid: String) -> bool:
	return str(c["units"][uid]["ai"]) == "ranged"


## Обход в ширину от бойца: тот же шаг, что в бою, — без срезания углов. Клетка Ноя свободна: он уйдёт.
## before — кто ходит раньше: не дотягивается с места — отойдёт и освободит дорогу (#678).
static func _walk(c: Dictionary, uid: String, before: Array) -> Dictionary:
	var taken: Dictionary = {}
	for cell: Vector2i in Forecast.visible_occupied(c):
		taken[cell] = true
	for o: String in before:
		if not Combat.down(c, o) and not Combat.in_reach(c, o, Combat.pos(c, o), Combat.NOAH):
			taken.erase(Combat.pos(c, o))
	var start: Vector2i = Combat.pos(c, uid)
	taken.erase(start)
	var out: Dictionary = {start: 0}
	var edge: Array[Vector2i] = [start]
	for step: int in CombatFatigue.moves(c, uid):
		var next: Array[Vector2i] = []
		for at: Vector2i in edge:
			for d: Vector2i in WorldState.DIRS:
				var cell: Vector2i = at + d
				if out.has(cell) or taken.has(cell) or not CombatGrid.walkable(cell, c):
					continue
				if d.x != 0 and d.y != 0 and (_shut(c, taken, at + Vector2i(d.x, 0)) or _shut(c, taken, at + Vector2i(0, d.y))):
					continue
				out[cell] = step + 1
				next.append(cell)
		edge = next
	return out


static func _shut(c: Dictionary, taken: Dictionary, cell: Vector2i) -> bool:
	return taken.has(cell) or not CombatGrid.walkable(cell, c)


## С каких клеток он достанет Ноя на cell. Копью вплотную не размахнуться (CombatStrikes.nearest_reach).
static func _stands(c: Dictionary, uid: String, spots: Dictionary, cell: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	var shot: bool = _shoots(c, uid)
	var far: int = CombatGrid.cells(int(c["units"][uid]["range"]), c) if shot else CombatStrikes.reach(c, uid)
	if shot and Perception.zone_flag(CombatGrid.world(cell, c), "cover") != "":
		far = mini(far, CombatGrid.cells(Combat.COVER_CLOSE, c))
	var near: int = 1 if shot else CombatStrikes.nearest_reach(c, uid)
	for from: Vector2i in spots:
		var d: int = Rules.dist(from, cell)
		if d < near or d > far:
			continue
		if d > 1 and (not CombatGrid.clear(c, from, cell) or shot and Combat.smoke_between(c, from, cell)):
			continue
		out[from] = spots[from]
	return out


## Лучшее место для удара ножом: сперва без известных ответных ударов, потом больше ран, потом короче.
## at — встать именно сюда. Пусто — не подойти или нож не возьмёт.
static func approach(uid: String, routes: Dictionary, at: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var c: Dictionary = WorldState.combat
	if not Combat.is_noah_turn() or not c["units"].has(uid) or not Combat.action_ready(c) or Combat.holder() != "" \
			or int(WorldState.items["knives"]) <= 0 or not Combat.active(c, uid) or not Combat.noah_sees(uid) \
			or not CombatStrikes.enemy_of_noah(uid):
		return {}
	var target: Vector2i = Combat.pos(c, uid)
	var me: Vector2i = CombatGrid.noah(c)
	var best: Dictionary = {}
	var best_score: Array = []
	for d: Vector2i in WorldState.DIRS:
		var cell: Vector2i = target + d
		if at != Vector2i(-1, -1) and cell != at:
			continue
		if cell != me and not routes.has(cell):
			continue
		var wounds: int = CombatStrikes.noah_blow(c, uid, cell)
		if wounds <= 0:
			continue
		var path: Array[Vector2i] = []
		if cell != me:
			path = routes[cell]
		var move: Dictionary = {} if path.is_empty() else Forecast.movement(path)
		if not move.is_empty() and bool(move["oil"]):
			continue
		if not CombatStrikes.may_strike(c, uid, cell):
			continue
		var risks: Dictionary = move.get("risks", {})
		var score: Array = [-risks.size(), wounds, -path.size()]
		if best.is_empty() or score > best_score:
			best_score = score
			best = {"uid": uid, "cell": cell, "path": path, "wounds": wounds, "risks": risks,
					"side": CombatStrikes.side_of(target, Combat.unit_dir(c, uid), cell),
					"killed": int(c["units"][uid]["wounds"]) + wounds >= int(c["units"][uid]["wounds_max"])}
	return best


static func approach_words(plan: Dictionary) -> String:
	var side: String = {"front": "спереди", "side": "сбоку", "back": "сзади"}[plan["side"]]
	var result: String = "смертельно" if plan["killed"] else ["", "рана", "две раны", "три раны"][clampi(int(plan["wounds"]), 0, 3)]
	return "Подойти, удар %s · %s" % [side, result]


## Почему Ной не дойдёт до клетки. Пусто — дойдёт. О скрытых бойцах не проговаривается.
static func refusal(cell: Vector2i, routes: Dictionary) -> String:
	var c: Dictionary = WorldState.combat
	if routes.has(cell) or cell == CombatGrid.noah(c):
		return ""
	if Combat.holder() != "":
		return "Ноя держат"
	if not CombatGrid.walkable(cell, c):
		return "Туда не пройти"
	var taken: Array[Vector2i] = Forecast.visible_occupied(c)
	if taken.has(cell):
		return "Занято"
	if Combat.noah_cells_left() <= 0:
		return "Шагов не осталось"
	var path: Array[Vector2i] = Combat.unit_path(c, Combat.NOAH, cell, true, taken)
	if path.is_empty():
		return "Туда не дойти"
	return "Далеко: %d, а шагов %d" % [path.size(), Combat.noah_cells_left()]
